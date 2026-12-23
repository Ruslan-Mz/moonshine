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
  @State private var shown: ISOWeek?
  @State private var chosen: TimeCell?
  /// Shown by default; ⌃⌘I hides it (`InspectorCommands`).
  @SceneStorage("time.inspectorShown") private var inspectorShown = true
  @Environment(\.locale) private var locale

  var body: some View {
    let screen = TimeWeekScreen(overview, week: shown, unreadable: unreadable)
    let stepper = WeekStepper(navigation: screen.navigation, shown: $shown)
    let rows = TimeTableRow.rows(screen.table, locale)
    TimeWeekTable(screen: screen, rows: rows, chosen: $chosen)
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
      }
      .modifier(AddTimeHost(addTime: addTime, zone: overview.workspace.timeZone))
      .inspector(isPresented: $inspectorShown) {
        TimeInspector(screen: screen, rows: rows, chosen: chosen)
          .inspectorColumnWidth(
            min: TimeColumns.inspectorMinimum, ideal: TimeColumns.inspectorIdeal)
      }
      .focusedSceneValue(\.weekStepper, stepper)
      .onAppear { stepper.hold() }
      .onChange(of: shown) { chosen = nil }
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

  private func present() { addTime?.open(undoManager: undoManager) }

  /// ⌘L's action; nil disables View ▸ Add Time….
  private var action: OpenAddTime? {
    guard let addTime else { return nil }
    return OpenAddTime(model: ObjectIdentifier(addTime)) { present() }
  }

  func body(content: Content) -> some View {
    content
      .toolbar { ToolbarItem { button } }
      .sheet(isPresented: shown) { sheet }
      .overlay(alignment: .bottom) { notice }
      .focusedSceneValue(\.openAddTime, action)
  }

  private var button: some View {
    Button {
      present()
    } label: {
      Label("Add time", systemImage: "clock.badge.plus")
    }
    .help(Text("Add time (⌘L)"))
    .disabled(addTime == nil)
  }

  @ViewBuilder private var sheet: some View {
    if let addTime { AddTimeView(model: addTime) }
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

/// A chosen cell: a row by what it counts, so an import that adds or removes a row never moves
/// the choice to another (PR #97 round 1), and a column, 0…6 the days, 7 the week.
struct TimeCell: Hashable {
  static let weekColumn = 7
  let row: TimeWeek.Row.Kind
  let column: Int
}

/// One row of the drawn table, by its position.
struct TimeTableRow: Identifiable {
  enum Kind {
    case header(String)
    case data(TimeWeek.Row)
    case total(String, [String], String)
  }

  let id: Int
  let kind: Kind

  var data: TimeWeek.Row? {
    if case .data(let row) = kind { row } else { nil }
  }

  /// The tiers, then Life ops and Not mapped, then the totals the week has.
  static func rows(_ table: TimeWeek, _ locale: Locale) -> [TimeTableRow] {
    var kinds: [Kind] = []
    for group in table.lineGroups {
      kinds.append(.header(tier(group.kind, locale)))
      kinds += group.rows.map(Kind.data)
    }
    if let removed = table.removedLines { kinds.append(.data(removed)) }
    if !table.lifeOps.isEmpty {
      kinds.append(.header(TodayFormat.localized("Life ops", locale)))
      kinds += table.lifeOps.map(Kind.data)
    }
    if let notMapped = table.notMapped { kinds.append(.data(notMapped)) }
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
    return kinds.enumerated().map { TimeTableRow(id: $0.offset, kind: $0.element) }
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
          if let cell { vertical.scrollTo(cell.row) }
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
      switch press.key {
      case .upArrow: move(rows: -1)
      case .downArrow: move(rows: 1)
      case .leftArrow: move(columns: -1)
      default: move(columns: 1)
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
          case .data(let data): Text(verbatim: TimeWeekScreen.name(data.kind, locale))
          case .total(let name, _, _): Text(verbatim: name).fontWeight(.medium)
          }
        }
        .lineLimit(1)
        .truncationMode(.tail)
        .frame(width: columns.line, height: TimeColumns.rowHeight, alignment: .leading)
        .id(row.data.map { AnyHashable($0.kind) } ?? AnyHashable(row.id))
      }
    }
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
          case .total(_, let days, let week):
            ForEach(Array(days.enumerated()), id: \.offset) { index, text in
              cell(Text(verbatim: text), width: columns.day, today: isToday(index))
            }
            cell(Text(verbatim: week), width: columns.week, today: false)
          }
        }
        .fontWeight(row.data == nil ? .medium : .regular)
      }
    }
    .monospacedDigit()
  }

  @ViewBuilder
  private func dataCells(_ data: TimeWeek.Row, _ columns: TimeColumns) -> some View {
    let id = data.kind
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

  private func move(rows delta: Int) {
    let selectable = rows.compactMap { $0.data?.kind }
    guard !selectable.isEmpty else { return }
    let column = chosen?.column ?? 0
    guard let current = chosen.flatMap({ selectable.firstIndex(of: $0.row) }) else {
      let first = delta > 0 ? selectable.first : selectable.last
      chosen = first.map { TimeCell(row: $0, column: column) }
      return
    }
    let next = min(max(current + delta, 0), selectable.count - 1)
    chosen = TimeCell(row: selectable[next], column: column)
  }

  private func move(columns delta: Int) {
    guard let current = chosen else { return move(rows: 1) }
    let column = min(max(current.column + delta, 0), TimeCell.weekColumn)
    chosen = TimeCell(row: current.row, column: column)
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
        Text("↑↓←→ cell · ⌘← ⌘→ week")
          .font(.caption)
          .foregroundStyle(.tertiary)
      }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  @ViewBuilder private var content: some View {
    if let chosen, let row = rows.lazy.compactMap(\.data).first(where: { $0.kind == chosen.row }) {
      let column =
        screen.columns.indices.contains(chosen.column) ? screen.columns[chosen.column] : nil
      Text(verbatim: screen.detailTitle(row.kind, column, locale)).font(.headline)
      if let detail = screen.table.detail(row.kind, day: column?.day) {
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
