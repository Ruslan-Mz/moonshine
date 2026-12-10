import MoonShineCore
import SwiftUI

/// One row of the Today table: a task, an action group, or the summary row of a disclosure
/// (From earlier, Life ops, the older done tasks).
enum TodayTableRow: Identifiable, Hashable {
  case task(TodayScreen.Row)
  case group(TodayScreen.ActionGroup)
  case fromEarlier(count: Int)
  case lifeOps(count: Int, estimateMinutes: Int)
  case moreDone(count: Int)

  enum ID: Hashable {
    case task(TaskItemID)
    case group(TodayScreen.GroupID)
    case fromEarlier
    case lifeOps
    case moreDone

    /// The task whose rail rows take the selection: a task row's, a group row's own task.
    var railTask: TaskItemID? {
      switch self {
      case .task(let id): id
      case .group(let id): id.head
      case .fromEarlier, .lifeOps, .moreDone: nil
      }
    }
  }

  var id: ID {
    switch self {
    case .task(let row): .task(row.id)
    case .group(let group): .group(group.id)
    case .fromEarlier: .fromEarlier
    case .lifeOps: .lifeOps
    case .moreDone: .moreDone
    }
  }
}

/// Column widths (`design/screens/today.md` § SwiftUI). On a narrow window the trace column
/// gives way first, down to its minimum; the task keeps about 15 characters.
enum TodayColumns {
  static let checkbox: CGFloat = 34
  static let taskMinimum: CGFloat = 120
  static let traceMinimum: CGFloat = 120
  static let traceIdeal: CGFloat = 290
  static let estimate: CGFloat = 100
  /// The When column's minimum; its ideal is measured (`WhenWidth`).
  static let when: CGFloat = 118
  /// The inset table style's side margins and the spacing between five columns.
  static let margins: CGFloat = 40
  /// The right rail's width (the inspector).
  static let rail: CGFloat = 300

  /// The narrowest Today: every column at its minimum.
  static var minimumWidth: CGFloat {
    checkbox + taskMinimum + traceMinimum + estimate + when + margins
  }
}

/// The collapsed group rows as `@SceneStorage` keeps them: their storage keys, one per line,
/// sorted (U-1, U-2).
struct CollapsedGroups: Equatable {
  let keys: Set<String>

  init(text: String) {
    keys = Set(text.split(separator: "\n").map(String.init))
  }

  private init(keys: Set<String>) {
    self.keys = keys
  }

  var text: String { keys.sorted().joined(separator: "\n") }

  func contains(_ key: String) -> Bool { keys.contains(key) }

  /// The row collapsed or expanded; only the rows shown are kept.
  func setting(_ key: String, expanded: Bool, shown: Set<String>) -> CollapsedGroups {
    var keys = keys.intersection(shown)
    if expanded { keys.remove(key) } else { keys.insert(key) }
    return CollapsedGroups(keys: keys)
  }

  /// Only the rows shown.
  func trimmed(to shown: Set<String>) -> CollapsedGroups {
    CollapsedGroups(keys: keys.intersection(shown))
  }
}

/// "Show all" of Top 3, as the View menu's command sees it in the key window.
struct FlaggedToggle {
  let isAvailable: Bool
  let showsAll: Binding<Bool>
}

extension FocusedValues {
  @Entry var flaggedToggle: FlaggedToggle?
}

/// ⌥⌘F in the View menu: it works wherever the list is scrolled, unlike a shortcut on the
/// Top 3 header, which is drawn only while visible.
struct TodayCommands: Commands {
  @FocusedValue(\.flaggedToggle) private var toggle

  var body: some Commands {
    CommandGroup(after: .sidebar) {
      Button {
        toggle?.showsAll.wrappedValue.toggle()
      } label: {
        if toggle?.showsAll.wrappedValue == true {
          Text("Show Fewer Flagged Tasks")
        } else {
          Text("Show All Flagged Tasks")
        }
      }
      .keyboardShortcut("f", modifiers: [.option, .command])
      .disabled(toggle?.isAvailable != true)
    }
  }
}

/// Builds Today from the store's overview with the scene's own state, so "Show all" and a
/// stored choice take effect.
struct TodayContainer<Notice: View>: View {
  let overview: Overview
  /// Above the table, with its own divider; the app's notices (`TodayDetail`).
  @ViewBuilder let notice: Notice
  @SceneStorage("today.showAllFlagged") private var showAllFlagged = false
  @Environment(\.dayRailInput) private var railInput

  var body: some View {
    // The Day rail's clock; the day itself stays the overview's.
    TimelineView(.everyMinute) { context in
      let screen = TodayScreen(overview, showAllFlagged: showAllFlagged)
      let now = railInput.isFrozen ? overview.now : context.date
      TodayView(
        screen: screen,
        keptGroups: TodayScreen.keptGroupIDs(
          overview, shown: screen, showAllFlagged: showAllFlagged),
        rail: screen.rail(now: now, input: railInput), now: now,
        calendars: railInput.calendars, notice: notice, showAllFlagged: $showAllFlagged
      )
      .focusedSceneValue(
        \.flaggedToggle,
        FlaggedToggle(isAvailable: screen.showsFlaggedCaption, showsAll: $showAllFlagged)
      )
    }
  }
}

/// `design/screens/today.md`, draft-2 list. Checkboxes show state only and write nothing; a
/// click on one, ↵ and a double-click open the task in OmniFocus through the opener (S4-5).
struct TodayView<Notice: View>: View {
  let screen: TodayScreen
  /// The group rows the stored collapsed ones are trimmed to, with Show all on and off.
  let keptGroups: Set<TodayScreen.GroupID>
  let rail: DayRail
  let now: Date
  let calendars: [CalendarInfo]
  let notice: Notice
  @Binding var showAllFlagged: Bool
  /// Collapsed by default (owner, 2026-11-24); a window that stored it open keeps it open.
  @SceneStorage("today.fromEarlierExpanded") private var fromEarlierExpanded = false
  @SceneStorage("today.lifeOpsExpanded") private var lifeOpsExpanded = false
  @SceneStorage("today.moreDoneExpanded") private var moreDoneExpanded = false
  /// Action groups are expanded by default (U-1); the collapsed ones' internal ids, one per
  /// line, only of groups on today's screen.
  @SceneStorage("today.collapsedGroups") private var collapsedGroups = ""
  /// The rail is shown by default, at 1100×700 too (owner, 2026-10-27); ⌃⌘I hides it.
  @SceneStorage("today.railShown") private var railShown = true
  @State private var selection: TodayTableRow.ID?
  /// The list has the keyboard from launch, and again after any row is clicked, so ↑↓ work
  /// even when an earlier click went to the sidebar.
  @FocusState private var listFocused: Bool
  @Environment(\.locale) private var locale
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    VStack(spacing: 0) {
      notice
      if !screen.anchors.isEmpty {
        AnchorStrip(anchors: screen.anchors, total: screen.anchorsTotal, done: screen.anchorsDone)
        Divider()
      }
      table
    }
    .frame(minWidth: TodayColumns.minimumWidth)
    .navigationTitle("Today")
    .navigationSubtitle(subtitle)
    .inspector(isPresented: $railShown) {
      TodayRail(
        screen: screen, rail: rail, now: now, calendars: calendars, selected: selectedTask,
        reveal: reveal
      )
      .inspectorColumnWidth(TodayColumns.rail)
    }
    .toolbar {
      Button {
        railShown.toggle()
      } label: {
        Label("Right Rail", systemImage: "sidebar.trailing")
      }
      .help(Text("Show or hide the right rail (⌃⌘I)"))
    }
  }

  private var table: some View {
    Table(of: TodayTableRow.self, selection: $selection) {
      TableColumn(Text(verbatim: "")) { row in
        if case .task(let task) = row { OpeningCheckbox(isDone: task.isDone, id: task.id) }
      }
      .width(TodayColumns.checkbox)
      TableColumn("Task") { row in
        switch row {
        case .task(let task):
          if let group = task.inGroup {
            // A child's trace cell is empty, so its title may take two lines: the table gives
            // the row its height (U-2's probe). Its full title is its tooltip; the empty hint is
            // meant to keep VoiceOver from reading it again (the owner's live check confirms).
            title(task)
              .lineLimit(2)
              .fixedSize(horizontal: false, vertical: true)
              .help(Text(verbatim: task.title))
              .accessibilityHint(Text(verbatim: ""))
              .accessibilityValue(Text("in \(group)"))
          } else {
            title(task)
          }
        case .group(let group):
          HStack(spacing: 6) {
            Text(group.title).fontWeight(.semibold)
            Text("\(group.done) of \(group.total)").foregroundStyle(.secondary).monospacedDigit()
          }
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(Text(group.title))
          .accessibilityValue(Text("\(group.done) of \(group.total), group"))
        case .fromEarlier(let count):
          Label("From earlier (\(count))", systemImage: "arrow.uturn.backward")
            .fontWeight(.semibold)
        case .lifeOps: Text("\(Text(verbatim: "🧺")) Life ops").fontWeight(.semibold)
        case .moreDone(let count): Text("\(count) more").foregroundStyle(.secondary)
        }
      }
      .width(min: TodayColumns.taskMinimum)
      TableColumn("Project → Line → Artifact") { row in
        switch row {
        case .task(let task):
          Text(task.trace.joined(separator: " → "))
            .foregroundStyle(Tokens.chipText)
            .lineLimit(1)
        case .group(let group):
          Text(group.trace.joined(separator: " → "))
            .foregroundStyle(Tokens.chipText)
            .lineLimit(1)
        case .lifeOps(let count, _):
          Text("\(count) tasks").foregroundStyle(.secondary)
        case .fromEarlier, .moreDone: EmptyView()
        }
      }
      .width(min: TodayColumns.traceMinimum, ideal: TodayColumns.traceIdeal)
      TableColumn("Estimate") { row in
        switch row {
        case .task(let task): EstimateText(minutes: task.estimateMinutes)
        case .group(let group): EstimateText(minutes: group.estimateMinutes)
        case .lifeOps(_, let minutes): EstimateText(minutes: minutes)
        case .fromEarlier, .moreDone: EmptyView()
        }
      }
      .width(TodayColumns.estimate)
      TableColumn("When") { row in
        if case .task(let task) = row { WhenText(row: task, timeZone: screen.timeZone) }
      }
      // Wide enough for its longest text; the trace column gives way first (owner, 2026-11-24).
      .width(min: TodayColumns.when, ideal: WhenWidth.ideal(screen, locale: locale))
    } rows: {
      if !screen.top.isEmpty {
        Section {
          ForEach(screen.top) { TableRow(TodayTableRow.task($0)) }
        } header: {
          topHeader
        }
      }
      ForEach(screen.sections) { section in
        Section {
          entryRows(section.entries)
        } header: {
          sectionHeader(section)
        }
      }
      if !screen.fromEarlier.isEmpty {
        DisclosureTableRow(
          TodayTableRow.fromEarlier(count: screen.fromEarlierCount),
          isExpanded: $fromEarlierExpanded
        ) {
          entryRows(screen.fromEarlierEntries)
        }
      }
      if !screen.lifeOps.isEmpty {
        DisclosureTableRow(
          TodayTableRow.lifeOps(
            count: screen.lifeOpsCount, estimateMinutes: screen.lifeOpsEstimateMinutes),
          isExpanded: $lifeOpsExpanded
        ) {
          entryRows(screen.lifeOpsEntries)
        }
      }
      if !screen.doneToday.isEmpty {
        Section {
          ForEach(screen.doneVisible) { TableRow(TodayTableRow.task($0)) }
          if !screen.doneMore.isEmpty {
            DisclosureTableRow(
              TodayTableRow.moreDone(count: screen.doneMore.count),
              isExpanded: $moreDoneExpanded
            ) {
              ForEach(screen.doneMore) { TableRow(TodayTableRow.task($0)) }
            }
          }
        } header: {
          Label("Done today", systemImage: "checkmark.circle")
        }
      }
    }
    .tableStyle(.inset)
    .alternatingRowBackgrounds(.disabled)
    // ↵ and a double-click open a task row or an action group in OmniFocus; disclosure rows
    // only expand. ← and → open and close a group row, as the table's outline does.
    .contextMenu(forSelectionType: TodayTableRow.ID.self) { _ in
    } primaryAction: { ids in
      for id in ids {
        switch id {
        case .task(let task): openTarget(.task(task))
        case .group(let group): openTarget(.task(group.head))
        case .fromEarlier, .lifeOps, .moreDone: break
        }
      }
    }
    .focused($listFocused)
    .defaultFocus($listFocused, true)
    .onChange(of: selection) { _, selected in
      if selected != nil { listFocused = true }
    }
    // Only the rows shown, with Show all on or off, are kept, at each change of the groups;
    // never on appearance, so a switch to Demo and back keeps Live's (U-2).
    .onChange(of: keptGroups) { _, ids in
      let trimmed = stored.trimmed(to: Set(ids.map(\.storageKey)))
      if trimmed != stored { collapsedGroups = trimmed.text }
    }
  }

  private func title(_ task: TodayScreen.Row) -> some View {
    Text(task.title)
      .strikethrough(task.isDone)
      .foregroundStyle(task.isDone ? Tokens.doneText : Color.primary)
  }

  /// `🎻 Violin`, then `4 open · ≈ 1 h 35 min est.` on the right, as Top 3's caption.
  private func sectionHeader(_ section: TodayScreen.Section) -> some View {
    HStack(spacing: 8) {
      Text(verbatim: [section.emoji, section.name].compactMap { $0 }.joined(separator: " "))
      Spacer()
      Text(
        verbatim: TodayFormat.sectionSummary(
          count: section.taskCount, estimateMinutes: section.estimateMinutes, locale: locale)
      )
      .fontWeight(.regular)
      .foregroundStyle(.secondary)
    }
    .accessibilityElement(children: .combine)
  }

  /// A list's rows: a task, or an action group's row with its children under it.
  @TableRowBuilder<TodayTableRow>
  private func entryRows(_ entries: [TodayScreen.Entry]) -> some TableRowContent<TodayTableRow> {
    ForEach(entries) { entry in
      switch entry {
      case .row(let row):
        TableRow(TodayTableRow.task(row))
      case .group(let group):
        DisclosureTableRow(TodayTableRow.group(group), isExpanded: expanded(group.id)) {
          ForEach(group.children) { TableRow(TodayTableRow.task($0)) }
        }
      }
    }
  }

  private var stored: CollapsedGroups { CollapsedGroups(text: collapsedGroups) }

  /// A group row's state: expanded unless its row id is stored as collapsed, so two rows of one
  /// group (in two lists) keep their own. A write keeps only the group rows on today's screen,
  /// so the stored value never outgrows the day's groups.
  private func expanded(_ id: TodayScreen.GroupID) -> Binding<Bool> {
    let key = id.storageKey
    return Binding {
      !stored.contains(key)
    } set: { isExpanded in
      let shown = Set(keptGroups.map(\.storageKey))
      collapsedGroups = stored.setting(key, expanded: isExpanded, shown: shown).text
    }
  }

  /// `Top 3 today`, and with more flagged tasks than that, the caption and its toggle for the
  /// mouse; the keyboard has ⌥⌘F in the View menu (`TodayCommands`).
  private var topHeader: some View {
    HStack(spacing: 8) {
      Text("Top 3 today")
      Spacer()
      if screen.showsFlaggedCaption {
        Text("\(screen.flaggedCount) flagged — \(screen.top.count) shown")
          .fontWeight(.regular)
          .foregroundStyle(.secondary)
        Button {
          showAllFlagged.toggle()
        } label: {
          if showAllFlagged { Text("Show fewer") } else { Text("Show all") }
        }
        .buttonStyle(.link)
      }
    }
  }

  /// A rail mark's task: its row is selected, and the disclosure that holds it opens. A task
  /// shown only in the Anchors strip has no row. The list does not scroll to it.
  /// The selected row's task, for the rail.
  private var selectedTask: TaskItemID? { selection?.railTask }

  private func reveal(_ id: TaskItemID) {
    guard let (row, opens) = screen.reveal(id) else { return }
    for opening in opens {
      switch opening {
      case .disclosure(.fromEarlier): fromEarlierExpanded = true
      case .disclosure(.lifeOps): lifeOpsExpanded = true
      case .disclosure(.moreDone): moreDoneExpanded = true
      case .group(let id): expanded(id).wrappedValue = true
      }
    }
    selection = row
  }

  /// `Thursday 1 October · Week 40 · 23 open · 6 done · ≈ 11 h 15 min est.`; the estimate is
  /// left out when no open task has one. Then, after a hairline, the day fact (`today.md`
  /// § Calendar); with no term the hairline goes too.
  private var subtitle: Text {
    let day = TodayFormat.day(screen.day, timeZone: screen.timeZone, locale: locale)
    let open = Text("\(screen.totals.open) open")
    let done = Text("\(screen.totals.done) done")
    var facts = Text("\(day) · Week \(screen.week) · \(open) · \(done)")
    if let estimate = TodayFormat.estimate(screen.totals.estimateMinutes) {
      facts = Text("\(facts) · \(EstimateText.text(estimate, total: true))")
    }
    let terms = TodayFormat.dayFact(rail.load)
    guard let dayFact = DayFactText.joined(terms, timeZone: screen.timeZone, locale: locale)
    else { return facts }
    return Text("\(facts) │ \(dayFact)")
  }
}

/// The read-only checkbox of a task: a click opens the task in OmniFocus, never completes it
/// (`today.md` § Behaviour).
struct OpeningCheckbox: View {
  let isDone: Bool
  let id: TaskItemID
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    Button {
      openTarget(.task(id))
    } label: {
      Checkbox(isDone: isDone)
    }
    .buttonStyle(.plain)
    .accessibilityHint(Text("Opens in OmniFocus"))
  }
}

/// Read-only in phase 1: it shows the state and writes nothing.
struct Checkbox: View {
  let isDone: Bool

  var body: some View {
    if isDone {
      Image(systemName: "checkmark.circle.fill")
        .symbolRenderingMode(.palette)
        .foregroundStyle(Color.white, Color.accentColor)
        .accessibilityLabel(Text("Completed"))
    } else {
      Image(systemName: "circle")
        .foregroundStyle(Tokens.checkboxStroke)
        .accessibilityLabel(Text("Not completed"))
    }
  }
}

/// `TodayFormat.estimate`, in the catalog's words; empty without an estimate.
struct EstimateText: View {
  let minutes: Int?

  var body: some View {
    if let estimate = TodayFormat.estimate(minutes) {
      Self.text(estimate)
        .foregroundStyle(.secondary)
        .monospacedDigit()
    }
  }

  /// A cell reads `≈ 45 min`; a total names itself an estimate, `≈ 1 h 15 min est.`.
  static func text(_ estimate: TodayFormat.Estimate, total: Bool = false) -> Text {
    switch (estimate, total) {
    case (.minutes(let minutes), false): Text("≈ \(minutes) min")
    case (.hours(let hours), false): Text("≈ \(hours) h")
    case (.hoursAndMinutes(let hours, let minutes), false): Text("≈ \(hours) h \(minutes) min")
    case (.minutes(let minutes), true): Text("≈ \(minutes) min est.")
    case (.hours(let hours), true): Text("≈ \(hours) h est.")
    case (.hoursAndMinutes(let hours, let minutes), true): Text("≈ \(hours) h \(minutes) min est.")
    }
  }
}

/// A due date (amber only when urgent; today's with its time), else a planned time today, and
/// for a task from earlier its planned age (`today.md` § Calendar), as its tooltip when the
/// task has a due date (`WhenWidth.ageIsTooltip`).
struct WhenText: View {
  let row: TodayScreen.Row
  let timeZone: TimeZone
  @Environment(\.locale) private var locale

  var body: some View {
    let when = TodayFormat.when(row, timeZone: timeZone, locale: locale)
    if let days = row.plannedDaysAgo, WhenWidth.ageIsTooltip(row, when: when) {
      cell(when, age: nil)
        .help(Text("planned \(days) days ago"))
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("planned \(days) days ago"))
    } else {
      cell(when, age: row.plannedDaysAgo)
    }
  }

  private func cell(_ when: TodayFormat.When?, age: Int?) -> some View {
    HStack(spacing: 6) {
      if let days = age {
        Text("planned \(days) days ago").foregroundStyle(.secondary)
      }
      switch when {
      case .due(let date):
        switch TodayFormat.dueStyle(isUrgent: row.isUrgent) {
        case .deadline:
          Text("Due \(date)")
            .fontWeight(.semibold)
            .foregroundStyle(Tokens.dueText)
            .padding(.horizontal, 5)
            .background(Tokens.dueFill, in: RoundedRectangle(cornerRadius: 4))
        case .plain:
          Text("due \(date)").foregroundStyle(.secondary)
        }
      case .planned(let time):
        Text(verbatim: time).foregroundStyle(.secondary).monospacedDigit()
      case nil: EmptyView()
      }
    }
    .lineLimit(1)
  }
}
