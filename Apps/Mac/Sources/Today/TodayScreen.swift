import Foundation
import MoonShineCore

/// What Today shows, as values: dates, counts and titles. The views format them in
/// `timeZone`, the workspace's zone, never the Mac's.
struct TodayScreen: Equatable {
  struct Row: Identifiable, Hashable {
    let id: TaskItemID
    let title: String
    /// project → line → artifact (or the line's parent note); a missing step is left out.
    let trace: [String]
    let estimateMinutes: Int?
    /// The effective due date.
    let due: Date?
    /// The due date has a time: it is not OmniFocus' default due time.
    let dueHasTime: Bool
    /// The due date is on the screen's day; only then does the When column show its time.
    let dueIsToday: Bool
    let isUrgent: Bool
    let plannedDaysAgo: Int?
    /// The effective planned date when it has a time on the screen's day.
    let plannedTime: Date?
    let isDone: Bool
    /// The group of a child under its group row, which VoiceOver reads once; nil elsewhere.
    var inGroup: String? = nil
  }

  /// The collapsed group a row may sit in (`TodayView`'s disclosure rows).
  enum Disclosure: Hashable {
    case fromEarlier, lifeOps, moreDone
  }

  /// A task's line as the Day rail reads it: Life ops in the UI language, else its name.
  enum LineName: Hashable {
    case lifeOps
    case named(String)
  }

  /// One chip of the Anchors strip.
  struct Anchor: Identifiable, Hashable {
    let id: TaskItemID
    let title: String
    let emoji: String?
    let isDone: Bool
  }

  /// An action group's row: the group, the list it stands in and its children's line, which is
  /// what tells apart its rows on one screen (`TaskAncestry.entries`; the trace target follows
  /// the line). A child coming or going keeps it (U-2).
  struct GroupID: Hashable {
    enum List: Hashable {
      case section(LineID)
      case fromEarlier, lifeOps
    }

    let head: TaskItemID
    let list: List
    let line: LineAssignment

    /// Its line in the stored collapsed state: internal ids only.
    var storageKey: String {
      let list =
        switch self.list {
        case .section(let id): "line:\(id.uuid.uuidString)"
        case .fromEarlier: "earlier"
        case .lifeOps: "lifeops"
        }
      let line =
        switch self.line {
        case .line(let id): id.uuid.uuidString
        case .lifeOps: "lifeops"
        }
      return "\(head.uuid.uuidString)/\(list)/\(line)"
    }
  }

  /// An action group with two or more of its children in one list (U-1; `today.md` § Action
  /// groups): its row shows the trace once, and its children follow with an empty trace.
  struct ActionGroup: Identifiable, Hashable {
    let id: GroupID
    let title: String
    /// project › outer groups → line → artifact.
    let trace: [String]
    /// Its children on Today that are done, of all of them.
    let done: Int
    let total: Int
    let children: [Row]
    /// The sum of its children's positive estimates here; nil when none has one. The group has
    /// no estimate of its own.
    let estimateMinutes: Int?

    var head: TaskItemID { id.head }
  }

  /// One row of a list: a task, or an action group with its children.
  enum Entry: Identifiable, Hashable {
    case row(Row)
    case group(ActionGroup)

    enum ID: Hashable {
      case row(TaskItemID)
      case group(GroupID)
    }

    var id: ID {
      switch self {
      case .row(let row): .row(row.id)
      case .group(let group): .group(group.id)
      }
    }

    /// Its task rows, the group's children for a group.
    var rows: [Row] {
      switch self {
      case .row(let row): [row]
      case .group(let group): group.children
      }
    }
  }

  /// Where the rail's reveal leads: the row to select, and what opens on the way to it.
  enum Opening: Hashable {
    case disclosure(Disclosure)
    case group(GroupID)
  }

  struct Section: Identifiable, Hashable {
    let id: LineID
    let emoji: String?
    let name: String
    let entries: [Entry]

    /// Its tasks, a group's own task included: grouping never changes a count (owner,
    /// 2026-11-30, PR #84 round 1).
    let taskCount: Int
    /// Their positive estimates, summed; nil when none has one.
    let estimateMinutes: Int?

    var rows: [Row] { entries.flatMap(\.rows) }
  }

  /// A row of Touched today: the day's sessions and tasks, never summed.
  struct Touched: Identifiable, Hashable {
    let id: LineAssignment
    let emoji: String?
    /// Nil for Life ops, which the view names in the UI language.
    let name: String?
    let sessions: Int
    let tasks: Int
  }

  /// The line's first available next action in source order (owner, 2026-10-24).
  struct NextStep: Hashable {
    /// The task "Open in OmniFocus" opens (S4-5).
    let id: TaskItemID
    let title: String
    let estimateMinutes: Int?
  }

  struct Quiet: Identifiable, Hashable {
    let id: LineID
    let emoji: String?
    let name: String
    let days: Int
    let last: Last
    let next: NextStep?

    /// The card's `Last:`: a completed task, or a day with logged time (U-3).
    enum Last: Hashable {
      case task(title: String, date: Date)
      case logged(LoggedDay)
    }
  }

  struct NoActivity: Identifiable, Hashable {
    let id: LineID
    let emoji: String?
    let name: String
    /// The start of OmniFocus' completed-task window; nil when not known (S4-4c-3).
    let since: Date?
    let next: NextStep?
  }

  struct Paused: Identifiable, Hashable {
    let id: LineID
    let emoji: String?
    let name: String
  }

  /// The Quarter focus card: the current quarter note's artifacts, dropped ones left out.
  struct QuarterFocus: Equatable {
    struct Row: Identifiable, Hashable {
      let id: ArtifactID
      let emoji: String?
      let title: String
      let isDone: Bool
    }

    /// The quarter note "Open quarter note" opens (S4-5).
    let note: NoteID
    /// 1–4, from the note's period in the workspace's time zone.
    let quarter: Int
    let rows: [Row]
    var done: Int { rows.filter(\.isDone).count }
  }

  let day: Date
  let week: Int
  let timeZone: TimeZone
  /// The strip's chips: the first `Overview.anchorsShown` of today's anchors.
  let anchors: [Anchor]
  let anchorsTotal: Int
  let anchorsDone: Int
  let top: [Row]
  let flaggedCount: Int
  /// Foundation lines first, then vault order; Life ops is not among them.
  let sections: [Section]
  let fromEarlierEntries: [Entry]
  let lifeOpsEntries: [Entry]
  var fromEarlier: [Row] { fromEarlierEntries.flatMap(\.rows) }
  var lifeOps: [Row] { lifeOpsEntries.flatMap(\.rows) }
  /// `From earlier (N)` and Life ops' `N tasks`: their tasks, a group's own task included.
  let fromEarlierCount: Int
  let lifeOpsCount: Int
  /// Sum of the Life ops estimates, a group's own included; an estimate, over the tasks that
  /// have a positive one. The snapshot validator bounds each estimate; the sum still never traps.
  let lifeOpsEstimateMinutes: Int
  /// Most recent first.
  let doneToday: [Row]
  let totals: TodayTotals
  /// The rail: vault order, Life ops last; paused lines are not touched (owner, 2026-10-27).
  let touched: [Touched]
  let quiet: [Quiet]
  let noActivity: [NoActivity]
  let paused: [Paused]
  let quarterFocus: QuarterFocus?
  /// The quarter the rail offers to review, in a quarter's first 14 and last 21 days (Q7).
  let reviewInvite: ReviewPeriod?
  /// The day's items as tasks, open and done today, in source order: the Day rail's tasks.
  let railTasks: [TaskItem]
  /// The tasks whose due mark is amber: Today's urgent items (CLAUDE.md rule 8).
  let deadlines: Set<TaskItemID>
  /// A task's line emoji on the rail; 🧺 for Life ops.
  let emoji: [TaskItemID: String]
  /// A task's line for the rail's reading; absent when its line is not found.
  let lineNames: [TaskItemID: LineName]
  let defaultTimes: DefaultTimes
  let calendar: Calendar

  /// With nothing to show, the rail holds one calm line (owner, 2026-10-27).
  var railIsEmpty: Bool {
    quarterFocus == nil && reviewInvite == nil && touched.isEmpty && quiet.isEmpty
      && noActivity.isEmpty && paused.isEmpty
  }

  /// Done today shows the most recent ones; the rest sit behind "N more".
  static let doneShown = 3

  /// The action group rows on the screen.
  var groupIDs: Set<GroupID> {
    let entries = sections.flatMap(\.entries) + fromEarlierEntries + lifeOpsEntries
    return Set(entries.compactMap { if case .group(let group) = $0 { group.id } else { nil } })
  }

  /// The group rows the stored collapsed rows are trimmed to: the shown screen's and those of
  /// the same day with Show all toggled, so a toggle never drops a collapsed group (owner,
  /// PR #91 round 1).
  static func keptGroupIDs(
    _ overview: Overview, shown: TodayScreen, showAllFlagged: Bool
  ) -> Set<GroupID> {
    shown.groupIDs.union(TodayScreen(overview, showAllFlagged: !showAllFlagged).groupIDs)
  }

  /// Every row the table can show, in a collapsed group or not.
  var tableRows: [Row] { top + sections.flatMap(\.rows) + fromEarlier + lifeOps + doneToday }

  var doneVisible: [Row] { Array(doneToday.prefix(Self.doneShown)) }
  var doneMore: [Row] { Array(doneToday.dropFirst(Self.doneShown)) }

  /// `5 flagged — 3 shown` and its toggle, only with more candidates than Top 3 holds.
  var showsFlaggedCaption: Bool { flaggedCount > Overview.topShown }

  /// The Day rail at `now` over the input's day window.
  func rail(now: Date, input: DayRailInput) -> DayRail {
    DayRail.compute(
      day: day, now: now, window: input.window, events: input.events,
      visibility: input.visibility, tasks: railTasks, deadlines: deadlines,
      defaultTimes: defaultTimes, calendar: calendar)
  }

  /// A rail mark's row in the table, and what opens on the way to it: the disclosure that holds
  /// it, then its action group. A group's own task selects the group row, which stands for it.
  /// Nil for a task the table does not list (an anchor shown only in the strip).
  func reveal(_ id: TaskItemID) -> (row: TodayTableRow.ID, opens: [Opening])? {
    let plain = top.map(Entry.row) + sections.flatMap(\.entries) + doneVisible.map(Entry.row)
    let lists: [(entries: [Entry], disclosure: Disclosure?)] = [
      (plain, nil), (fromEarlierEntries, .fromEarlier), (lifeOpsEntries, .lifeOps),
      (doneMore.map(Entry.row), .moreDone),
    ]
    for list in lists {
      let outer = list.disclosure.map { [Opening.disclosure($0)] } ?? []
      for entry in list.entries {
        switch entry {
        case .row(let row) where row.id == id:
          return (.task(row.id), outer)
        case .group(let group) where group.head == id:
          return (.group(group.id), outer)
        case .group(let group) where group.children.contains(where: { $0.id == id }):
          return (.task(id), outer + [Opening.group(group.id)])
        default: continue
        }
      }
    }
    return nil
  }

  init(_ overview: Overview, showAllFlagged: Bool = false) {
    let today = overview.today(showAllFlagged: showAllFlagged)
    let defaultTimes = overview.workspace.defaultTimes
    day = overview.now
    week = ISOWeek(containing: overview.now, calendar: overview.calendar).week
    timeZone = overview.workspace.timeZone
    calendar = overview.calendar
    self.defaultTimes = defaultTimes
    let ids = Set(today.items.map(\.task.id))
    railTasks = overview.workspace.tasks.filter { ids.contains($0.id) }
    deadlines = Set(today.items.filter(\.isUrgent).map(\.task.id))
    emoji = Dictionary(
      today.items.compactMap { item in
        (item.task.line == .lifeOps ? "🧺" : item.trace.lineEntity?.emoji).map { (item.task.id, $0) }
      }, uniquingKeysWith: { first, _ in first })
    lineNames = Dictionary(
      today.items.compactMap { item -> (TaskItemID, LineName)? in
        if item.task.line == .lifeOps { return (item.task.id, .lifeOps) }
        return item.trace.lineEntity.map { (item.task.id, .named($0.name)) }
      }, uniquingKeysWith: { first, _ in first })
    let ancestry = TaskAncestry(tasks: overview.workspace.tasks)
    let row = { (item: TodayItem) in
      Self.row(
        item, trace: Self.trace(item.trace, groups: ancestry.groupPath(of: item.trace.taskID)),
        day: today.day, defaultTimes: defaultTimes)
    }
    let entries = { (list: [TodayItem], place: GroupID.List) -> [Entry] in
      ancestry.entries(list, today: today).map { entry in
        switch entry {
        case .item(let item): return .row(row(item))
        case .group(let group):
          let children = group.children.map {
            Self.row(
              $0, trace: [], day: today.day, defaultTimes: defaultTimes,
              inGroup: group.head.title)
          }
          let first = group.children[0]
          return .group(
            ActionGroup(
              id: GroupID(head: group.head.id, list: place, line: first.trace.line),
              title: group.head.title,
              trace: Self.trace(first.trace, groups: ancestry.groupPath(of: group.head.id)),
              done: group.done,
              total: group.total, children: children,
              estimateMinutes: Self.estimateSum(children.map(\.estimateMinutes))))
        }
      }
    }
    let lines = Dictionary(
      overview.workspace.lines.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    sections = today.groups.compactMap { group in
      guard case .line(let id) = group.line, let line = lines[id] else { return nil }
      return Section(
        id: id, emoji: line.emoji, name: line.name, entries: entries(group.items, .section(id)),
        taskCount: group.items.count,
        estimateMinutes: Self.estimateSum(group.items.map(\.task.estimateMinutes)))
    }
    // The headers count the lists' items, not their rows: a group row never changes a count.
    let lifeOpsItems = today.groups.first { $0.line == .lifeOps }?.items ?? []
    fromEarlierEntries = entries(today.fromEarlier, .fromEarlier)
    fromEarlierCount = today.fromEarlier.count
    lifeOpsEntries = entries(lifeOpsItems, .lifeOps)
    lifeOpsCount = lifeOpsItems.count
    lifeOpsEstimateMinutes = Self.estimateSum(lifeOpsItems.map(\.task.estimateMinutes)) ?? 0
    anchors = today.anchors.prefix(Overview.anchorsShown).map { item in
      Anchor(
        id: item.task.id, title: item.task.title,
        emoji: item.task.line == .lifeOps ? "🧺" : item.trace.lineEntity?.emoji,
        isDone: item.isDone)
    }
    anchorsTotal = today.anchors.count
    anchorsDone = today.anchors.filter(\.isDone).count
    top = today.top.map(row)
    flaggedCount = today.flaggedCount
    doneToday = today.doneToday.map(row)
    totals = today.totals
    touched = today.touchedToday.compactMap { row in
      let (sessions, tasks) = (row.counts.rhythm, row.counts.progress)
      guard case .line(let id) = row.line else {
        return Touched(id: row.line, emoji: "🧺", name: nil, sessions: sessions, tasks: tasks)
      }
      guard let line = lines[id] else { return nil }
      return Touched(
        id: row.line, emoji: line.emoji, name: line.name, sessions: sessions, tasks: tasks)
    }
    var quiet: [Quiet] = []
    var noActivity: [NoActivity] = []
    for line in today.quietLines {
      let next = line.nextStep.map {
        NextStep(id: $0.id, title: $0.title, estimateMinutes: $0.estimateMinutes)
      }
      switch line.reason {
      case .quiet(let days, let event):
        let last: Quiet.Last
        switch event {
        case .completed(let task, _):
          guard let done = task.completedAt else { continue }
          last = .task(title: task.title, date: done)
        case .logged(let logged): last = .logged(logged)
        }
        quiet.append(
          Quiet(
            id: line.line.id, emoji: line.line.emoji, name: line.line.name, days: days,
            last: last, next: next))
      case .noActivity(let since):
        noActivity.append(
          NoActivity(
            id: line.line.id, emoji: line.line.emoji, name: line.line.name, since: since,
            next: next))
      }
    }
    self.quiet = quiet
    self.noActivity = noActivity
    paused = today.pausedLines.map { Paused(id: $0.id, emoji: $0.emoji, name: $0.name) }
    quarterFocus = today.quarterFocus.flatMap { focus in
      guard let start = focus.note.period?.start else { return nil }
      let month = overview.calendar.component(.month, from: start)
      return QuarterFocus(
        note: focus.note.id, quarter: (month - 1) / 3 + 1,
        rows: focus.artifacts.map { artifact in
          QuarterFocus.Row(
            id: artifact.id, emoji: artifact.lineIDs.lazy.compactMap { lines[$0]?.emoji }.first,
            title: artifact.title, isDone: artifact.status == .done)
        })
    }
    reviewInvite = .invite(
      now: overview.now, calendar: overview.calendar, bounds: overview.reviewableQuarters)
  }

  /// The positive estimates, summed with `Int.max` for an overflow; nil when none has one.
  static func estimateSum(_ minutes: [Int?]) -> Int? {
    let positive = minutes.compactMap { $0 }.filter { $0 > 0 }
    guard !positive.isEmpty else { return nil }
    return positive.reduce(0) { sum, minutes in
      let (total, overflow) = sum.addingReportingOverflow(minutes)
      return overflow ? .max : total
    }
  }

  private static func row(
    _ item: TodayItem, trace: [String], day: Horizon, defaultTimes: DefaultTimes,
    inGroup: String? = nil
  ) -> Row {
    let due = item.task.effectiveDueAt
    let planned = item.task.effectivePlannedAt.flatMap {
      day.contains($0) && !defaultTimes.isDateOnly($0, kind: .planned) ? $0 : nil
    }
    return Row(
      id: item.task.id, title: item.task.title, trace: trace,
      estimateMinutes: item.task.estimateMinutes, due: due,
      dueHasTime: due.map { !defaultTimes.isDateOnly($0, kind: .due) } ?? false,
      dueIsToday: due.map(day.contains) ?? false, isUrgent: item.isUrgent,
      plannedDaysAgo: item.plannedDaysAgo, plannedTime: planned, isDone: item.isDone,
      inGroup: inGroup)
  }

  /// `Project › Outer › Group`, then the line, then its target; `groups` outermost first. A
  /// missing step is left out.
  private static func trace(_ trace: Trace, groups: [String]) -> [String] {
    let path = ([trace.project?.title].compactMap { $0 } + groups).joined(separator: " › ")
    let line = trace.lineEntity.map {
      [$0.emoji, $0.name].compactMap { $0 }.joined(separator: " ")
    }
    let target: String? =
      switch trace.target {
      case .artifact(let artifact): artifact.title
      case .note(let note): note.title
      case nil: nil
      }
    return [path.isEmpty ? nil : path, line, target].compactMap { $0 }
  }
}
