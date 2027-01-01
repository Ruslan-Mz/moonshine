import MoonShineCore
import SwiftUI

/// `design/screens/time.md` § Week (X5): the Time view's Week mode, the only mode until TM5 or
/// P2-RV adds Day or Routine (owner, 2026-12-12). Lines by days by tier, Life ops, Not mapped,
/// the Week and Budget columns and the totals; ‹ This week › and ⌘← ⌘→; the inspector shows a
/// selected cell. Two sources are marked, never chosen here (Time reconcile).
struct TimeWeekView: View {
  let overview: Overview
  let unreadable: Bool
  /// The add-time window (LT2c); nil when the source has no environment.
  var addTime: AddTimeModel?
  /// ⇧⌘C and the toolbar's Copy (U-15); nil disables both.
  var copier: WeekCopier? = nil
  /// The status bar's workbook and aTimeLogger notes, for the copied text (decision A).
  var reads: [WeekHoursText.Read] = []
  var demo = false
  @State private var shown: ISOWeek?
  @State private var chosen: TimeCell?
  /// Shown by default; ⌃⌘I hides it (`InspectorCommands`).
  @SceneStorage("time.inspectorShown") private var inspectorShown = true
  /// The rows whose activities show (U-10): one set for the app, kept across weeks and restarts
  /// (decision 1), changed only when the owner opens or closes a row.
  @AppStorage("time.openRows") private var openRows = ""
  @Environment(\.locale) private var locale

  var body: some View {
    let screen = TimeWeekScreen(overview, week: shown, unreadable: unreadable)
    let stepper = WeekStepper(navigation: screen.navigation, shown: $shown)
    let rows = TimeTableRow.rows(screen.table, locale, open: OpenTimeRows(text: openRows))
    let copy = copier.map {
      CopyWeek(screen: screen, reads: reads, demo: demo, locale: locale, copier: $0)
    }
    TimeWeekTable(screen: screen, rows: rows, chosen: $chosen, openRows: $openRows)
      .navigationTitle(Text("Time"))
      .navigationSubtitle(Text(verbatim: screen.subtitle(locale)))
      .toolbar {
        ToolbarItem(placement: .navigation) {
          ControlGroup {
            Button {
              stepper.step(by: -1)
            } label: {
              Label("Previous Week", systemImage: "chevron.left")
            }
            .help(Text("Previous week (⌘←)"))
            .disabled(!stepper.canStep(by: -1))
            Button("This week") { stepper.goToThisWeek() }
              .disabled(stepper.isCurrent)
            Button {
              stepper.step(by: 1)
            } label: {
              Label("Next Week", systemImage: "chevron.right")
            }
            .help(Text("Next week (⌘→)"))
            .disabled(!stepper.canStep(by: 1))
          }
        }
        ToolbarItem {
          Button {
            copy?()
          } label: {
            Label("Copy", systemImage: "doc.on.doc")
          }
          .help(Text("Copy the week as Markdown (⇧⌘C)"))
          .disabled(copy == nil)
        }
      }
      .modifier(AddTimeHost(addTime: addTime, zone: overview.workspace.timeZone))
      .inspector(isPresented: $inspectorShown) {
        TimeInspector(screen: screen, rows: rows, chosen: TimeTableRow.fallback(chosen, in: rows))
          .inspectorColumnWidth(
            min: TimeColumns.inspectorMinimum, ideal: TimeColumns.inspectorIdeal)
      }
      .focusedSceneValue(\.weekStepper, stepper)
      .focusedSceneValue(\.copyWeek, copy)
      .onAppear { stepper.hold() }
      .onChange(of: shown) { chosen = nil }
      .onChange(of: rows.compactMap(\.rowID)) { chosen = TimeTableRow.fallback(chosen, in: rows) }
  }
}

/// Time's part of the add-time window (LT2c): the toolbar button, ⌘L, the sheet, and the notice
/// after Confirm.
private struct AddTimeHost: ViewModifier {
  let addTime: AddTimeModel?
  let zone: TimeZone
  @Environment(\.locale) private var locale
  /// The Time window's, taken when the sheet opens: ⌘Z on Time undoes the confirmation.
  @Environment(\.undoManager) private var undoManager
  /// ⌘L from any screen (U-19a): this window's request, taken once Time shows.
  @Environment(\.addTimeAsk) private var ask

  private func present() { addTime?.open(undoManager: undoManager) }

  func body(content: Content) -> some View {
    content
      .toolbar { ToolbarItem { button } }
      .sheet(isPresented: shown) { sheet }
      .overlay(alignment: .bottom) { notice }
      .onChange(of: ask?.pending ?? false, initial: true) { take() }
  }

  /// ⌘L's request, once: the window opens, or stays as it is when it is open already.
  private func take() {
    guard let ask, ask.pending else { return }
    ask.pending = false
    present()
  }

  private var button: some View {
    Button {
      present()
    } label: {
      Label("Add time", systemImage: "plus.circle")
    }
    .help(Text("Add time (⌘L)"))
    .disabled(addTime == nil)
  }

  @ViewBuilder private var sheet: some View {
    if let addTime {
      AddTimeView(model: addTime)
        // A sheet stops ⌘Q without a word; the app's delegate asks instead (`lt4b-quit.md`).
        .background(WindowReader { $0?.preventsApplicationTerminationWhenModal = false })
    }
  }

  private var shown: Binding<Bool> {
    Binding(get: { addTime?.isPresented ?? false }, set: { if !$0 { addTime?.close() } })
  }

  /// `✓ Stored 5 entries for Wed 3 Feb · 2 h 15 min  Undo ⌘Z`, for 8 s; ⌘Z keeps working from
  /// Edit ▸ Undo Add Time after it fades.
  @ViewBuilder private var notice: some View {
    if let addTime, let notice = addTime.notice {
      let count = addTime.noticeCount
      HStack(spacing: 10) {
        Text(verbatim: AddTimeWords.notice(notice, zone, locale))
        if case .stored = notice {
          Button("Undo ⌘Z") { undoManager?.undo() }.buttonStyle(.link)
        }
      }
      .padding(.horizontal, 14).padding(.vertical, 8)
      .background(.regularMaterial, in: Capsule())
      .padding(.bottom, 12)
      .task(id: count) {
        try? await Task.sleep(for: .seconds(8))
        addTime.clearNotice(count)
      }
    }
  }
}

/// A row a cell can stand on: a table row by what it counts, or one of its activities (U-10).
struct TimeRowID: Hashable {
  let kind: TimeWeek.Row.Kind
  var part: TimeWeek.Part.Name? = nil
}

/// A chosen cell: a row by what it counts, so an import that adds or removes a row never moves
/// the choice to another (PR #97 round 1), and a column, 0…6 the days, 7 the week.
struct TimeCell: Hashable {
  static let weekColumn = 7
  let row: TimeRowID
  let column: Int
}

/// The rows whose activities show, as `@AppStorage` keeps them: one key per line, sorted (U-10).
/// Never trimmed: Demo, or a workspace still loading, cannot drop the owner's Live choices.
struct OpenTimeRows: Equatable {
  let keys: Set<String>

  init(text: String) {
    keys = Set(text.split(separator: "\n").map(String.init))
  }

  private init(keys: Set<String>) {
    self.keys = keys
  }

  var text: String { keys.sorted().joined(separator: "\n") }

  func contains(_ kind: TimeWeek.Row.Kind) -> Bool {
    Self.key(kind).map(keys.contains) ?? false
  }

  func setting(_ kind: TimeWeek.Row.Kind, open: Bool) -> OpenTimeRows {
    guard let key = Self.key(kind) else { return self }
    var keys = keys
    if open { keys.insert(key) } else { keys.remove(key) }
    return OpenTimeRows(keys: keys)
  }

  /// Internal ids only: `line:<id>`, `lifeOps:<key>` (`lifeOps:` for Uncategorised),
  /// `notMapped`; removed lines have no activities.
  static func key(_ kind: TimeWeek.Row.Kind) -> String? {
    switch kind {
    case .line(let line): "line:\(line.id.uuid.uuidString)"
    case .lifeOps(let category): "lifeOps:\(category?.rawValue ?? "")"
    case .notMapped: "notMapped"
    case .removedLines: nil
    }
  }
}

/// One row of the drawn table, by its position.
struct TimeTableRow: Identifiable {
  enum Kind {
    case header(String)
    case data(TimeWeek.Row)
    /// One activity of an open row (U-10).
    case part(TimeWeek.Row.Kind, TimeWeek.Part)
    case total(String, [String], String)
  }

  let id: Int
  let kind: Kind
  /// A data row with two or more activities this week.
  var expandable = false
  var isOpen = false

  var data: TimeWeek.Row? {
    if case .data(let row) = kind { row } else { nil }
  }

  /// The row a cell of it stands on; nil for headers and totals.
  var rowID: TimeRowID? {
    switch kind {
    case .data(let row): TimeRowID(kind: row.kind)
    case .part(let parent, let part): TimeRowID(kind: parent, part: part.name)
    case .header, .total: nil
    }
  }

  /// The tiers, then Life ops and Not mapped, then the totals the week has; under an open row
  /// with two or more activities, its activities.
  static func rows(
    _ table: TimeWeek, _ locale: Locale, open: OpenTimeRows = OpenTimeRows(text: "")
  ) -> [TimeTableRow] {
    var drawn: [TimeTableRow] = []
    func add(_ kind: Kind, expandable: Bool = false, isOpen: Bool = false) {
      drawn.append(
        TimeTableRow(id: drawn.count, kind: kind, expandable: expandable, isOpen: isOpen))
    }
    func data(_ row: TimeWeek.Row) {
      let parts = table.parts(row.kind)
      let expandable = parts.count > 1
      let isOpen = expandable && open.contains(row.kind)
      add(.data(row), expandable: expandable, isOpen: isOpen)
      guard isOpen else { return }
      for part in parts { add(.part(row.kind, part)) }
    }
    var kinds: [Kind] = []
    for group in table.lineGroups {
      add(.header(tier(group.kind, locale)))
      for row in group.rows { data(row) }
    }
    if let removed = table.removedLines { data(removed) }
    if !table.lifeOps.isEmpty {
      add(.header(TodayFormat.localized("Life ops", locale)))
      for row in table.lifeOps { data(row) }
    }
    if let notMapped = table.notMapped { data(notMapped) }
    kinds.append(
      .total(
        TodayFormat.localized("Tracked", locale), table.tracked.map(TimeWeekScreen.cell),
        TimeWeekScreen.length(table.trackedWeek, locale)))
    if let week = table.clockWeek {
      func total(_ name: String.LocalizationValue, _ value: (TimeWeek.ClockTotals) -> Int) -> Kind {
        .total(
          TodayFormat.localized(name, locale),
          table.clock.map { $0.map { TimeWeekScreen.total(value($0)) } ?? "" },
          TimeWeekScreen.amount(value(week), locale))
      }
      kinds.append(total("By the clock", \.byTheClock))
      kinds.append(total("In parallel", \.inParallel))
      kinds.append(
        .total(
          TodayFormat.localized("Intervals", locale),
          table.clock.map { $0.map { "\($0.intervals)" } ?? "" }, "\(week.intervals)"))
    }
    for kind in kinds { add(kind) }
    return drawn
  }

  /// ↑↓: the next row up or down, activities included, in the same column; the first or last
  /// row with no choice.
  static func moved(_ chosen: TimeCell?, rows delta: Int, in rows: [TimeTableRow]) -> TimeCell? {
    let selectable = rows.compactMap(\.rowID)
    guard !selectable.isEmpty else { return chosen }
    let column = chosen?.column ?? 0
    guard let current = chosen.flatMap({ selectable.firstIndex(of: $0.row) }) else {
      let first = delta > 0 ? selectable.first : selectable.last
      return first.map { TimeCell(row: $0, column: column) }
    }
    let next = min(max(current + delta, 0), selectable.count - 1)
    return TimeCell(row: selectable[next], column: column)
  }

  /// ←→: the next column in the same row; with no choice, the first row.
  static func moved(_ chosen: TimeCell?, columns delta: Int, in rows: [TimeTableRow])
    -> TimeCell?
  {
    guard let current = chosen else { return moved(nil, rows: 1, in: rows) }
    let column = min(max(current.column + delta, 0), TimeCell.weekColumn)
    return TimeCell(row: current.row, column: column)
  }

  /// A chosen activity the table no longer shows (its row closed, an import left the row one
  /// activity, U-10): the choice moves to its row, same column. Rows keep their choice as before.
  static func fallback(_ chosen: TimeCell?, in rows: [TimeTableRow]) -> TimeCell? {
    guard let chosen, chosen.row.part != nil,
      !rows.contains(where: { $0.rowID == chosen.row })
    else { return chosen }
    return TimeCell(row: TimeRowID(kind: chosen.row.kind), column: chosen.column)
  }

  /// ⌥→ opens the chosen row's activities and ⌥← closes them; on an activity, ⌥← closes its row
  /// and chooses it. Nil when the key does nothing: no choice, a row with fewer than two
  /// activities, or ⌥→ on an activity.
  static func disclosing(
    _ chosen: TimeCell?, open: Bool, rows: [TimeTableRow], stored: OpenTimeRows
  ) -> (open: OpenTimeRows, chosen: TimeCell)? {
    guard let chosen else { return nil }
    let parent = TimeRowID(kind: chosen.row.kind)
    if chosen.row.part != nil {
      guard !open else { return nil }
      return (
        stored.setting(chosen.row.kind, open: false), TimeCell(row: parent, column: chosen.column)
      )
    }
    guard rows.contains(where: { $0.rowID == parent && $0.expandable }) else { return nil }
    return (stored.setting(chosen.row.kind, open: open), chosen)
  }

  /// Lines' tier names; paused lines are "on purpose" (CLAUDE.md rule 8).
  static func tier(_ kind: LineTier.Kind, _ locale: Locale) -> String {
    switch kind {
    case .foundation: TodayFormat.localized("Foundation", locale)
    case .active: TodayFormat.localized("Active this season", locale)
    case .maintenance: TodayFormat.localized("Maintenance", locale)
    case .paused: TodayFormat.localized("Not in focus — on purpose", locale)
    }
  }
}

/// Column widths (`design/screens/time.md` § Narrow windows): full, or narrow below 864.
struct TimeColumns {
  let line: CGFloat
  let day: CGFloat
  let week: CGFloat
  let budget: CGFloat

  static let full = TimeColumns(line: 184, day: 64, week: 92, budget: 140)
  static let narrow = TimeColumns(line: 140, day: 52, week: 80, budget: 90)
  static let rowHeight: CGFloat = 22
  /// The chevron's room at the start of every data row (U-10).
  static let disclosure: CGFloat = 14
  /// An activity's name, under its row's.
  static let partIndent: CGFloat = 16
  /// The table's padding on each side.
  static let padding: CGFloat = 16
  static let inspectorMinimum: CGFloat = 260
  static let inspectorIdeal: CGFloat = 300

  var table: CGFloat { line + 7 * day + week + budget }

  /// `width` is the view's, padding included.
  static func fitting(_ width: CGFloat) -> TimeColumns {
    width - 2 * padding >= full.table ? full : narrow
  }
}

private struct TimeWeekTable: View {
  let screen: TimeWeekScreen
  let rows: [TimeTableRow]
  @Binding var chosen: TimeCell?
  @Binding var openRows: String
  @Environment(\.locale) private var locale
  @FocusState private var focused: Bool

  var body: some View {
    GeometryReader { proxy in
      let columns = TimeColumns.fitting(proxy.size.width)
      ScrollViewReader { vertical in
        ScrollView(.vertical) {
          VStack(alignment: .leading, spacing: 12) {
            // The Line column stays put while the days scroll sideways (one vertical scroll).
            HStack(alignment: .top, spacing: 0) {
              names(columns)
              ScrollViewReader { horizontal in
                ScrollView(.horizontal) { cells(columns) }
                  // A chosen cell is scrolled into view (PR #97 round 1).
                  .onChange(of: chosen) { _, cell in
                    if let cell { horizontal.scrollTo(cell.column) }
                  }
              }
            }
            notes
          }
          .padding(TimeColumns.padding)
        }
        .onChange(of: chosen) { _, cell in
          if let cell { vertical.scrollTo(AnyHashable(cell.row)) }
        }
      }
    }
    .focusable()
    .focused($focused)
    .focusEffectDisabled()
    // The arrows work as soon as Time shows, as on Week (PR #97 round 1).
    .onAppear { focused = true }
    .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow]) { press in
      guard !press.modifiers.contains(.command) else { return .ignored }
      // ⌥→ ⌥← open and close a row's activities; ⌥ with an arrow never moves a cell (U-10).
      if press.modifiers.contains(.option) {
        if press.key == .leftArrow || press.key == .rightArrow {
          disclose(open: press.key == .rightArrow)
        }
        return .handled
      }
      switch press.key {
      case .upArrow: chosen = TimeTableRow.moved(chosen, rows: -1, in: rows)
      case .downArrow: chosen = TimeTableRow.moved(chosen, rows: 1, in: rows)
      case .leftArrow: chosen = TimeTableRow.moved(chosen, columns: -1, in: rows)
      default: chosen = TimeTableRow.moved(chosen, columns: 1, in: rows)
      }
      return .handled
    }
    .frame(minWidth: 480)
  }

  private func names(_ columns: TimeColumns) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      header(Text("Line"), width: columns.line, alignment: .leading)
      ForEach(rows) { row in
        Group {
          switch row.kind {
          case .header(let name): Text(verbatim: name).font(.caption.weight(.semibold))
          case .data(let data):
            HStack(spacing: 0) {
              disclosure(row, data.kind)
              Text(verbatim: TimeWeekScreen.name(data.kind, locale))
            }
          case .part(let parent, let part):
            Text(verbatim: TimeWeekScreen.partName(part.name, locale))
              .foregroundStyle(.secondary)
              .padding(.leading, TimeColumns.disclosure + TimeColumns.partIndent)
              .accessibilityLabel(
                Text(verbatim: TimeWeekScreen.partLabel(part.name, of: parent, locale)))
          case .total(let name, _, _): Text(verbatim: name).fontWeight(.medium)
          }
        }
        .lineLimit(1)
        .truncationMode(.tail)
        .frame(width: columns.line, height: TimeColumns.rowHeight, alignment: .leading)
        .id(row.rowID.map { AnyHashable($0) } ?? AnyHashable(row.id))
      }
    }
  }

  /// The chevron of a row with two or more activities; the same room on every other data row.
  @ViewBuilder private func disclosure(_ row: TimeTableRow, _ kind: TimeWeek.Row.Kind) -> some View
  {
    if row.expandable {
      Button {
        openRows = OpenTimeRows(text: openRows).setting(kind, open: !row.isOpen).text
      } label: {
        Image(systemName: row.isOpen ? "chevron.down" : "chevron.right")
          .font(.system(size: 10))
          .frame(width: TimeColumns.disclosure, height: TimeColumns.rowHeight)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .foregroundStyle(.secondary)
      .accessibilityLabel(row.isOpen ? Text("Hide activities") : Text("Show activities"))
    } else {
      Color.clear.frame(width: TimeColumns.disclosure, height: TimeColumns.rowHeight)
    }
  }

  private func disclose(open: Bool) {
    let stored = OpenTimeRows(text: openRows)
    guard let result = TimeTableRow.disclosing(chosen, open: open, rows: rows, stored: stored)
    else { return }
    openRows = result.open.text
    chosen = result.chosen
  }

  private func cells(_ columns: TimeColumns) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 0) {
        ForEach(Array(screen.columns.enumerated()), id: \.offset) { index, column in
          header(Text(verbatim: screen.header(column, locale)), width: columns.day)
            .background(column.isToday ? Tokens.track : .clear)
            .help(Text(verbatim: screen.help(column, locale)))
            .accessibilityLabel(Text(verbatim: screen.help(column, locale)))
            .id(index)
        }
        header(Text("Week"), width: columns.week).id(TimeCell.weekColumn)
        header(Text("Budget"), width: columns.budget, alignment: .leading).padding(.leading, 12)
      }
      ForEach(rows) { row in
        HStack(spacing: 0) {
          switch row.kind {
          case .header: Color.clear.frame(height: TimeColumns.rowHeight)
          case .data(let data): dataCells(data, columns)
          case .part(let parent, let part): partCells(parent, part, columns)
          case .total(_, let days, let week):
            ForEach(Array(days.enumerated()), id: \.offset) { index, text in
              cell(Text(verbatim: text), width: columns.day, today: isToday(index))
            }
            cell(Text(verbatim: week), width: columns.week, today: false)
          }
        }
        .fontWeight(row.rowID == nil ? .medium : .regular)
      }
    }
    .monospacedDigit()
  }

  @ViewBuilder
  private func dataCells(_ data: TimeWeek.Row, _ columns: TimeColumns) -> some View {
    let id = TimeRowID(kind: data.kind)
    ForEach(Array(data.days.enumerated()), id: \.offset) { index, minutes in
      cell(
        Text(verbatim: TimeWeekScreen.cell(minutes)), width: columns.day, today: isToday(index),
        mark: data.twoSources[index], chosen: chosen == TimeCell(row: id, column: index)
      )
      .onTapGesture { choose(TimeCell(row: id, column: index)) }
    }
    cell(
      Text(verbatim: TimeWeekScreen.length(data.week, locale)), width: columns.week, today: false,
      chosen: chosen == TimeCell(row: id, column: TimeCell.weekColumn)
    )
    .onTapGesture { choose(TimeCell(row: id, column: TimeCell.weekColumn)) }
    // Nothing joins Week and Budget: no word, colour or bar (time.md § Acceptance).
    let budget = budget(data)
    Text(verbatim: budget)
      .foregroundStyle(.secondary)
      .lineLimit(1)
      .truncationMode(.tail)
      .help(Text(verbatim: budget))
      .frame(width: columns.budget, height: TimeColumns.rowHeight, alignment: .leading)
      .padding(.leading, 12)
  }

  /// An activity's cells: its figures in the secondary colour, no two-sources mark (the row
  /// carries it) and no budget.
  @ViewBuilder
  private func partCells(
    _ parent: TimeWeek.Row.Kind, _ part: TimeWeek.Part, _ columns: TimeColumns
  ) -> some View {
    let id = TimeRowID(kind: parent, part: part.name)
    ForEach(Array(part.days.enumerated()), id: \.offset) { index, minutes in
      cell(
        Text(verbatim: TimeWeekScreen.cell(minutes)), width: columns.day, today: isToday(index),
        chosen: chosen == TimeCell(row: id, column: index)
      )
      .foregroundStyle(.secondary)
      .onTapGesture { choose(TimeCell(row: id, column: index)) }
    }
    cell(
      Text(verbatim: TimeWeekScreen.length(part.week, locale)), width: columns.week, today: false,
      chosen: chosen == TimeCell(row: id, column: TimeCell.weekColumn)
    )
    .foregroundStyle(.secondary)
    .onTapGesture { choose(TimeCell(row: id, column: TimeCell.weekColumn)) }
    Color.clear
      .frame(width: columns.budget, height: TimeColumns.rowHeight)
      .padding(.leading, 12)
  }

  private func budget(_ row: TimeWeek.Row) -> String {
    if case .line(let line) = row.kind { TimeWeekScreen.budget(line, locale) } else { "" }
  }

  private func isToday(_ index: Int) -> Bool {
    screen.columns.indices.contains(index) && screen.columns[index].isToday
  }

  private func header(
    _ text: Text, width: CGFloat, alignment: Alignment = .trailing
  ) -> some View {
    text.font(.caption)
      .foregroundStyle(.secondary)
      .lineLimit(1)
      .frame(width: width, height: TimeColumns.rowHeight, alignment: alignment)
  }

  private func cell(
    _ text: Text, width: CGFloat, today: Bool, mark: Bool = false, chosen: Bool = false
  ) -> some View {
    HStack(spacing: 2) {
      // Two sources differ beyond the tolerance (ADR-0016); the counted figure is shown.
      if mark {
        Image(systemName: "square.on.square")
          .font(.caption2)
          .foregroundStyle(.secondary)
          .accessibilityLabel(Text("Two sources"))
      }
      // A long total shrinks rather than clips in the narrow Week column (PR #97 round 1).
      text.lineLimit(1).minimumScaleFactor(0.75)
    }
    .padding(.trailing, 4)
    .frame(width: width, height: TimeColumns.rowHeight, alignment: .trailing)
    .background(chosen ? Tokens.selection : today ? Tokens.track : .clear)
    .contentShape(Rectangle())
  }

  @ViewBuilder private var notes: some View {
    VStack(alignment: .leading, spacing: 4) {
      ForEach(screen.notes, id: \.self) { note in
        switch note {
        case .noHours: Text("No hours stored for this week.")
        case .unreadable: Text("Stored hours can't be read — totals may be short")
        case .noClockTimes:
          Text(
            "By the clock, in parallel, not tracked and intervals need start and end times; these hours have none."
          )
        case .notTrackedNeedsWake: Text("Not tracked needs the day's wake time.")
        }
      }
      if screen.table.hasEntries { definitions }
    }
    .font(.caption)
    .foregroundStyle(.secondary)
  }

  /// The definitions of the totals shown (`design/copy.md` § Week table — definitions).
  private var definitions: Text {
    let tracked = Text("Tracked = every entry in full")
    guard screen.table.clockWeek != nil else { return tracked }
    return LinesView.joined([
      tracked, Text("By the clock = overlaps once"),
      Text("In parallel = timed entries in full − by the clock"),
    ])
  }

  private func choose(_ cell: TimeCell) {
    chosen = cell
    focused = true
  }

}

/// The inspector (300): the chosen cell's sides and the workbook's items, or the week's
/// unmapped labels.
private struct TimeInspector: View {
  let screen: TimeWeekScreen
  let rows: [TimeTableRow]
  let chosen: TimeCell?
  @Environment(\.locale) private var locale

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        content
        Text("↑↓←→ cell · ⌥→ ⌥← activities · ⌘← ⌘→ week")
          .font(.caption)
          .foregroundStyle(.tertiary)
      }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  @ViewBuilder private var content: some View {
    if let chosen, rows.contains(where: { $0.rowID == chosen.row }) {
      let column =
        screen.columns.indices.contains(chosen.column) ? screen.columns[chosen.column] : nil
      Text(verbatim: screen.detailTitle(chosen.row.kind, column, locale, part: chosen.row.part))
        .font(.headline)
      if let detail = screen.detail(chosen.row, column) {
        cell(detail)
      } else {
        Text("No hours in this cell.").foregroundStyle(.secondary)
      }
    } else if let unmapped = screen.table.detail(.notMapped, day: nil) {
      Text("Not mapped").font(.headline)
      TimeItemsList(detail: unmapped)
      Group {
        // The hint names the mapping file the items come from (AT).
        if !unmapped.groups.isEmpty {
          Text("Add these labels to excel-mapping.yaml to count them on a line.")
        }
        // Only aTimeLogger's activities: a typed or dictated name gets its line elsewhere (LT2c).
        if unmapped.hasTimeLogItems {
          Text("Add these activities to atimelogger-mapping.yaml to count them on a line.")
        }
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    } else {
      Text("Select a cell to see its entries.").foregroundStyle(.secondary)
    }
  }

  @ViewBuilder private func cell(_ detail: TimeWeek.Detail) -> some View {
    TimeItemsList(detail: detail, totals: TimeWeekScreen.sources(detail, locale))
    if let sentence = TimeWeekScreen.twoSources(detail, tolerance: screen.table.tolerance, locale) {
      VStack(alignment: .leading, spacing: 4) {
        Label("Two sources", systemImage: "square.on.square").font(.subheadline.weight(.medium))
        Text(verbatim: sentence).font(.callout).fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}

/// A detail's items, most minutes first: MoonShine's side (aTimeLogger's activities, typed
/// names), then the workbook's by group. With `totals` (the inspector's lines, MoonShine's first),
/// each side's total sits directly above its own items (owner, PR #113 round 1); without them,
/// each side's items sit under its name when both have items. Time's inspector and the year
/// review's (`year-review.md` § Inspector, "same component").
struct TimeItemsList: View {
  let detail: TimeWeek.Detail
  var totals: [String]? = nil
  /// The year review shows its totals in the secondary colour.
  var secondaryTotals = false

  private var bothSides: Bool { !detail.nativeItems.isEmpty && !detail.groups.isEmpty }
  private var hasNative: Bool { (detail.native ?? 0) > 0 }
  private var hasWorkbook: Bool { (detail.workbook ?? 0) > 0 }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if hasNative || !detail.nativeItems.isEmpty {
        VStack(alignment: .leading, spacing: 2) {
          header(total: hasNative ? totals?.first : nil, side: "MoonShine")
          ForEach(detail.nativeItems, id: \.self) { item in
            HStack {
              Text(verbatim: item.name).lineLimit(1).truncationMode(.tail)
              Spacer()
              Text(verbatim: TimeWeekScreen.cell(item.minutes)).monospacedDigit()
            }
          }
        }
      }
      if hasWorkbook || !detail.groups.isEmpty {
        header(total: hasWorkbook ? totals?.last : nil, side: "Workbook")
      }
      ForEach(detail.groups, id: \.self) { group in
        VStack(alignment: .leading, spacing: 2) {
          if let title = TimeWeekScreen.groupTitle(group, manySections: detail.manySections) {
            Text(verbatim: title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
          }
          ForEach(group.items, id: \.self) { item in
            HStack {
              Text(verbatim: item.name).lineLimit(1).truncationMode(.tail)
              Spacer()
              Text(verbatim: TimeWeekScreen.cell(item.minutes)).monospacedDigit()
            }
          }
        }
      }
    }
  }

  /// A side's total line when the inspector gives one; otherwise its name, only when both sides
  /// have items.
  @ViewBuilder private func header(total: String?, side: LocalizedStringKey) -> some View {
    if let total {
      Text(verbatim: total).foregroundStyle(secondaryTotals ? .secondary : .primary)
    } else if totals == nil && bothSides {
      Text(side).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
    }
  }
}
