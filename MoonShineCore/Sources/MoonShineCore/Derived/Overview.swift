import Foundation

// MARK: - Today

public enum TodayReason: Hashable, Sendable {
  case planned, deferred, flagged, due
}

public struct TodayItem: Hashable, Sendable {
  public let task: TaskItem
  public let trace: Trace
  public let reasons: Set<TodayReason>
  /// Only a real due date on or before today makes an item urgent.
  public let isUrgent: Bool
  /// Calendar days since the planned date, for items carried over from earlier days.
  public let plannedDaysAgo: Int?
  public let isDone: Bool
}

public struct LineGroup: Hashable, Sendable {
  public let line: LineAssignment
  public let items: [TodayItem]
}

/// A line's last activity (U-3, owner 2026-12-07): its last completion or its last day with
/// logged minutes, the later of the two; on the same day, the completion.
public enum ActivityEvent: Hashable, Sendable {
  /// A completed task, with its completion's day in the workspace's zone.
  case completed(TaskItem, on: LocalDay)
  case logged(LoggedDay)

  public var day: LocalDay {
    switch self {
    case .completed(_, let day): day
    case .logged(let logged): logged.day
    }
  }
}

/// An active line without recent activity: a fact with a next step, never a warning.
/// Foundation lines are never quiet.
public struct QuietLine: Hashable, Sendable {
  public enum Reason: Hashable, Sendable {
    /// Calendar days since the line's last activity, and that activity.
    case quiet(days: Int, last: ActivityEvent)
    /// No completed task in the store since `since`, the start of the task provider's
    /// window; nil when the window start is not known (owner, 2026-10-27; S4-4c-3).
    case noActivity(since: Date?)
  }

  public let line: Line
  public let reason: Reason
  /// The line's first available next action in source order (owner, 2026-10-24); nil when
  /// it has none.
  public let nextStep: TaskItem?
}

/// A line with a task completed today, with that day's sessions and tasks.
public struct TouchedLine: Hashable, Sendable {
  public let line: LineAssignment
  public let counts: WeekCounts
}

/// The current quarter's focus: its quarter note and that note's artifacts, dropped ones left
/// out (owner, 2026-10-28).
public struct QuarterFocus: Hashable, Sendable {
  public let note: NoteRef
  /// Source order.
  public let artifacts: [Artifact]

  public var doneCount: Int { artifacts.filter { $0.status == .done }.count }
}

public struct TodayTotals: Hashable, Sendable {
  public let open: Int
  public let done: Int
  /// Sum of the open items' positive estimates: an estimate, never a measured time.
  public let estimateMinutes: Int

  public init(open: Int, done: Int, estimateMinutes: Int) {
    self.open = open
    self.done = done
    self.estimateMinutes = estimateMinutes
  }
}

public struct TodayOverview: Hashable, Sendable {
  public let day: Horizon
  /// Every item of the day once, in source order: the open items and every task done today.
  public let items: [TodayItem]
  /// Every anchor among `items`, open and done, in source order; the strip shows the first
  /// `Overview.anchorsShown`, and only those leave their sections.
  public let anchors: [TodayItem]
  /// Top 3: open flagged items not shown in the strip, a due date today or earlier first,
  /// then source order; the first three, or all of them when asked.
  public let top: [TodayItem]
  /// Every Top 3 candidate, shown or not.
  public let flaggedCount: Int
  /// Foundation lines first, then vault line order, Life ops last; open items only, without
  /// the strip's and Top 3's.
  public let groups: [LineGroup]
  /// Planned on an earlier day and still open; oldest first.
  public let fromEarlier: [TodayItem]
  /// Every task completed today but the done anchors in the strip, most recent first; in no
  /// other section.
  public let doneToday: [TodayItem]
  public let totals: TodayTotals
  /// Vault order, Life ops last; paused lines are left out (owner, 2026-10-27).
  public let touchedToday: [TouchedLine]
  /// Vault order.
  public let quietLines: [QuietLine]
  /// Lines paused on purpose, in vault order.
  public let pausedLines: [Line]
  /// Nil without a current quarter note, or when it has no artifacts (owner, 2026-10-28).
  public let quarterFocus: QuarterFocus?
}

/// One row of a Today list: an item, or an action group standing for two or more of its
/// children in that list (U-1; `design/screens/today.md` § Action groups).
public enum TodayEntry: Hashable, Sendable {
  case item(TodayItem)
  case group(TodayActionGroup)
}

public struct TodayActionGroup: Hashable, Sendable {
  /// The group itself.
  public let head: TaskItem
  /// Its children in this list, in the list's order.
  public let children: [TodayItem]
  /// Its children on Today that are done.
  public let done: Int
  /// Its children on Today, open and done.
  public let total: Int
}

/// A task's parents and Today's action groups (U-1): the store's tasks by id, walked up
/// `parentTaskID`; a parent outside the store or a repeat ends the walk.
public struct TaskAncestry: Sendable {
  private let byID: [TaskItemID: TaskItem]

  public init(tasks: [TaskItem]) {
    byID = Dictionary(tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
  }

  /// Nearest first.
  public func ancestors(of task: TaskItem) -> [TaskItem] {
    var seen: Set<TaskItemID> = [task.id]
    var chain: [TaskItem] = []
    var next = task.parentTaskID
    while let id = next, !seen.contains(id), let parent = byID[id] {
      seen.insert(id)
      chain.append(parent)
      next = parent.parentTaskID
    }
    return chain
  }

  /// The titles of a task's groups, outermost first: the trace's `Outer › Group` steps. Empty
  /// for a task outside the store.
  public func groupPath(of id: TaskItemID) -> [String] {
    guard let task = byID[id] else { return [] }
    return ancestors(of: task).reversed().map(\.title)
  }

  /// One list of Today (a line section, From earlier, Life ops) as entries: the children of one
  /// group, two or more in this list with the same line and trace target, become one group entry
  /// at the first child's place; the group's own item in this list is left out (the group row
  /// stands for it). Only an item with no child in the list groups, so a parent in the list
  /// whose children do not form a group stays an ordinary item.
  public func entries(_ list: [TodayItem], today: TodayOverview) -> [TodayEntry] {
    struct Key: Hashable {
      let head: TaskItemID
      let line: LineAssignment
      let target: TraceTarget?
    }
    let parentsInList = Set(list.compactMap(\.task.parentTaskID))
    func key(_ item: TodayItem) -> Key? {
      guard !parentsInList.contains(item.task.id), let head = item.task.parentTaskID,
        byID[head] != nil
      else { return nil }
      return Key(head: head, line: item.trace.line, target: item.trace.target)
    }
    var members: [Key: [TodayItem]] = [:]
    for item in list {
      if let key = key(item) { members[key, default: []].append(item) }
    }
    let formed = members.filter { $0.value.count >= 2 }
    let heads = Set(formed.keys.map(\.head))

    var entries: [TodayEntry] = []
    var placed: Set<Key> = []
    for item in list {
      if let key = key(item), let children = formed[key], let head = byID[key.head] {
        guard placed.insert(key).inserted else { continue }
        let all = today.items.filter { $0.task.parentTaskID == key.head }
        entries.append(
          .group(
            TodayActionGroup(
              head: head, children: children, done: all.filter(\.isDone).count,
              total: all.count)))
      } else if !heads.contains(item.task.id) {
        entries.append(.item(item))
      }
    }
    return entries
  }
}

// MARK: - Week

public struct WeekItem: Hashable, Sendable {
  public let task: TaskItem
  public let trace: Trace
  /// A deadline due inside the week, on an open task.
  public let hasDueBadge: Bool
  /// Completed on its day: drawn checked and dimmed.
  public let isCompleted: Bool
}

public struct WeekDay: Hashable, Sendable {
  public let day: Horizon
  /// The open tasks placed on the day, then the tasks completed on it, each in source order.
  public let items: [WeekItem]
  /// The positive estimates of the open items, summed; `Int.max` instead of an overflow.
  public let estimateMinutes: Int

  public var doneCount: Int { items.filter(\.isCompleted).count }
}

/// A line's week, for every line and Life ops; Week's screen picks the strip's cells.
public struct LineWeekHeader: Hashable, Sendable {
  public let line: LineAssignment
  /// Nil on a future week, which has no count yet (owner, 2026-11-28).
  public let thisWeek: WeekCounts?
  /// Over the known weeks only; nil when none of them is known (owner, 2026-11-28).
  public let previousAverage: WeekAverage?
  /// The store holds a completed occurrence of the line: rhythm applies (owner, 2026-11-27).
  public let hasRhythm: Bool
  /// The store holds a completed one-off task of the line: progress applies. Neither: the
  /// line has no completion in the store.
  public let hasProgress: Bool
  /// The line's last activity as of now, whatever the week, in Lines' words: the strip shows it
  /// when neither series applies (owner, 2026-12-07, U-3).
  public let last: LastActivity
  public let lastEvent: ActivityEvent?
}

public struct WeekOverview: Hashable, Sendable {
  public let week: ISOWeek
  /// Monday to Sunday.
  public let days: [WeekDay]
  /// Available tasks in active lines without any date.
  public let noPlan: [WeekItem]
  public let header: [LineWeekHeader]
}

// MARK: - Lines

/// A line's last activity (`ActivityEvent`) as Lines shows it; the same rule as Today's quiet
/// lines.
public enum LastActivity: Hashable, Sendable {
  case today
  case yesterday
  /// Two days or more, and not quiet: maintenance and foundation lines are never quiet.
  case daysAgo(Int)
  case quiet(days: Int)
  /// No completed task and no logged minute in the store; `since` is the start of the task
  /// provider's window, nil when not known.
  case noCompletions(since: Date?)
  /// Paused on purpose; the day of its last activity, nil when there is none (owner, 2026-10-30).
  case paused(last: LocalDay?)
}

public struct LineActivity: Hashable, Sendable {
  /// 8 weeks, oldest first; the last one is the current, partial week.
  public let sparkline: [WeekPoint]
  public let last: LastActivity
  /// What `last` counts from; nil without one. Life ops' is its last completion only.
  public let lastEvent: ActivityEvent?
  public let nextActions: Int
  /// Sum of the positive estimates of the tasks placed in the current week: an estimate
  /// (`Overview.estimatedThisWeek`).
  public let estimatedThisWeekMinutes: Int
}

public struct LineRow: Hashable, Sendable {
  public let line: Line
  public let activity: LineActivity
}

/// A section of Lines (design draft-2): tiers replace blocks.
public struct LineTier: Hashable, Sendable {
  public enum Kind: Hashable, Sendable, CaseIterable {
    case foundation, active, maintenance, paused

    /// Paused wins over foundation: "on purpose" (owner, 2026-10-30).
    public init(_ line: Line) {
      switch line.state {
      case .paused: self = .paused
      case _ where line.foundation: self = .foundation
      case .active: self = .active
      case .maintenance: self = .maintenance
      }
    }
  }

  public let kind: Kind
  /// Vault order.
  public let rows: [LineRow]
  /// Sum of the rows' weekly budgets; nil when no row has one.
  public let weeklyBudgetHours: Double?
  /// The foundation tier only: sum of the rows' daily floors above zero; nil when none.
  public let dailyFloorHours: Double?
}

public struct LineCounts: Hashable, Sendable {
  public let lines: Int
  public let foundation: Int
  public let active: Int
  public let maintenance: Int
  public let paused: Int

  public init(lines: Int, foundation: Int, active: Int, maintenance: Int, paused: Int) {
    self.lines = lines
    self.foundation = foundation
    self.active = active
    self.maintenance = maintenance
    self.paused = paused
  }
}

public struct LinesOverview: Hashable, Sendable {
  /// Foundation, active, maintenance, paused; empty tiers left out.
  public let tiers: [LineTier]
  public let counts: LineCounts
  public let lifeOps: LineActivity
}

// MARK: - Line detail

/// A project of the line (`design/screens/line-detail.md` § Layout 3). Its numbers count only
/// the line's own tasks: a task of another line in the same project counts there (owner,
/// 2026-11-16).
public struct LineProjectRow: Hashable, Sendable {
  /// No repeat flag is stored: repeating when one of its open tasks has a completed occurrence
  /// in the store (Q1.2, owner 2026-10-30).
  public enum Kind: Hashable, Sendable {
    case repeatingSessions, oneOffTasks
  }

  public let project: Project
  public let kind: Kind
  public let nextActions: Int
  /// Sum of the positive estimates of its open leaf tasks: an estimate, saturating.
  public let remainingMinutes: Int
}

/// A next action of the line, in source order.
public struct LineDetailItem: Hashable, Sendable {
  public let task: TaskItem
  public let project: Project?
  /// Planned, else defer, else due (effective dates): where Week places it.
  public let placement: Date?
  /// A date puts it on Today's list: planned before the day ends, deferred to today without a
  /// planned date, or due by the day's end; the rule of `Overview.today()`, flags aside.
  public let isToday: Bool
  /// Only a real due date before the day ends makes it urgent.
  public let isUrgent: Bool
}

/// A completion of the line: a one-off task, or a completed repeating group as one session at
/// its first completion, the date Stats counts it on.
public struct LineCompletion: Hashable, Sendable {
  public enum Kind: Hashable, Sendable {
    case session, oneOff
  }

  /// A group's outermost occurrence.
  public let task: TaskItem
  public let completedAt: Date
  public let kind: Kind
}

public struct LineDetail: Hashable, Sendable {
  public let line: Line
  /// The same values Lines shows.
  public let last: LastActivity
  public let lastEvent: ActivityEvent?
  public let target: TraceTarget?
  /// The target artifact's note, or the parent note itself; nil without a target.
  public let targetNote: NoteRef?
  /// Active and on-hold projects of the line, source order.
  public let projects: [LineProjectRow]
  public let nextActions: [LineDetailItem]
  /// Most recent first, at most `Overview.completionsShown`.
  public let completions: [LineCompletion]
  /// 8 weeks, oldest first; the last one is the current, partial week.
  public let weeks: [WeekPoint]
  /// The 4 weeks before the current one.
  public let average: WeekAverage
  /// The line's logged time in each of `weeks`, Monday to Sunday, the current week through
  /// today (U-4).
  public let hours: [LoggedTotal]
  /// The workbook's minutes this calendar month through today; nil when today has no day.
  public let monthHours: LoggedTotal?
  /// aTimeLogger's own minutes and days this calendar month through today, as stored (U-9); nil
  /// when today has no day.
  public let monthTimeLog: LoggedTotal?
  /// The typed and dictated entries' own minutes and days this month, as stored (U-9; owner,
  /// 2026-12-22, decision 1); nil when today has no day.
  public let monthTyped: LoggedTotal?
  /// The note that defines the lines (`Workspace.budgetNoteID`); nil while it is not known.
  public let budgetNote: NoteRef?
  /// The line's `omnifocus:` rules: folders, then projects, then tags, each in note order.
  public let binding: [LineBindingRule]
  /// Its milestones and next dated tasks (U-5).
  public let ahead: LineAhead
}

/// What a milestone is read from (U-5). No type holds the tag, which is only `Overview`'s
/// reading rule: MoonShine's own milestone records become one more case, a one-time import
/// replaces the rule, and `confirm` (Act) writes a date back through the id, all without
/// changing `LineMilestone`.
public enum MilestoneSource: Hashable, Sendable {
  case task(TaskItemID)
  case project(ProjectID)
}

/// A task with its own due date under a milestone (U-5).
public struct MilestoneStep: Hashable, Sendable {
  public let task: TaskItem
  /// The task's own due date.
  public let due: Date
  public let isDone: Bool
}

/// A dated task, action group or project with the milestone tag (U-5).
public struct LineMilestone: Hashable, Sendable {
  public let source: MilestoneSource
  public let title: String
  /// Its own due date.
  public let due: Date
  /// Calendar days from today to the due day in the workspace's zone; negative once past.
  public let daysLeft: Int
  /// A deadline under the active rule, 6 days or fewer before its day, or past it while open
  /// (owner, 2026-12-10).
  public let isUrgent: Bool
  /// By due date, then source order; done ones stay.
  public let steps: [MilestoneStep]
  public var done: Int { steps.filter(\.isDone).count }
  public var total: Int { steps.count }
}

/// One of a line's next dated tasks outside every milestone (U-5).
public struct AheadTask: Hashable, Sendable {
  public enum Kind: Hashable, Sendable {
    case due, planned
  }

  public let task: TaskItem
  /// The earliest of its own planned and due dates on or after today's start.
  public let date: Date
  public let kind: Kind
}

/// Line detail's Ahead (U-5).
public struct LineAhead: Hashable, Sendable {
  public static let none = LineAhead(milestones: [], next: [], nearest: nil)

  /// Open milestones due within `Overview.aheadDays`, or with an open step due within them;
  /// past-due ones too. By due date; on a tie, projects first, then source order.
  public let milestones: [LineMilestone]
  /// At most `Overview.nextShown`.
  public let next: [AheadTask]
  /// The header's milestone: the line's first open one in the same order, past due included
  /// (owner, 2026-12-10), and whatever its distance, so one `milestones` leaves out too
  /// (PR #94 round 1).
  public let nearest: LineMilestone?
}

/// One rule of a line's `omnifocus:` binding (U-4), as Line detail's Sources show it.
public struct LineBindingRule: Hashable, Sendable {
  /// Named as `LineMapper` names its rules: `tag violin`.
  public enum Kind: String, Hashable, Sendable {
    case folder, project, tag
  }

  public let kind: Kind
  public let name: String
  /// A project rule's stored project on this line: active or on hold first, then any, each in
  /// source order; nil for a folder, a tag, or a name with none.
  public let project: ProjectID?
  /// The line the rule went to instead (`ImportIssue.ruleClaimedTwice`): it maps nothing here.
  public let claimedBy: LineKey?

  public init(kind: Kind, name: String, project: ProjectID?, claimedBy: LineKey?) {
    self.kind = kind
    self.name = name
    self.project = project
    self.claimedBy = claimedBy
  }
}

// MARK: - Service

/// Today, Week and Lines, computed from the store's workspace at `now` in its time zone.
public struct Overview: Sendable {
  public let workspace: Workspace
  public let now: Date
  public let calendar: Calendar
  public let stats: Stats
  public let tracer: Tracer
  public let deadlineRule: DeadlineRule
  /// Which tag makes a milestone (U-5).
  public let milestoneRule: MilestoneRule
  /// Where the store's completions are known from: the earlier of the provider's window start
  /// and the earliest completion the store keeps (ADR-0002; owner, 2026-11-28). It assumes an
  /// import at least every 12 weeks, so the kept completions have no gap from the earliest on.
  /// Nil when neither is known.
  public let knownSince: Date?
  /// The store's logged minutes per line (U-3); a rebuild from what is shown passes it back.
  public let logged: LoggedTime
  /// Nil when every due date is a deadline.
  private let deadlines: Set<TaskItemID>?
  /// `now`'s day in the workspace's zone; nil outside year 1…9999.
  private let today: LocalDay?

  public static let quietAfterDays = 14
  public static let anchorsShown = 5
  public static let topShown = 3
  /// The tag that makes a task an anchor, matched by leaf name on the task's own tags.
  public static let anchorTag = "anchor"
  public static let sparklineWeeks = 8
  /// Ahead's window: today and the 8 weeks after it (U-5).
  public static let aheadDays = 56
  /// The days before its day a hard date turns amber: 6 is, 7 is not (owner, 2026-12-10).
  public static let urgentDays = 6
  public static let nextShown = 3

  /// The app passes its rules and its logged time through one builder that has no default for
  /// any (`SourceFeed.overview`); the defaults here are for tests: the spec's rule with English
  /// names and no logged time.
  public init(
    workspace: Workspace, now: Date, deadlineRule: DeadlineRule = .allDueDates,
    milestoneRule: MilestoneRule = .english, logged: LoggedTime = .none
  ) {
    self.workspace = workspace
    self.now = now
    self.calendar = .iso8601(in: workspace.timeZone)
    self.stats = Stats(workspace: workspace, now: now)
    self.tracer = Tracer(workspace: workspace, now: now)
    self.deadlineRule = deadlineRule
    self.milestoneRule = milestoneRule
    self.deadlines = deadlineRule.deadlineTasks(in: workspace)
    self.knownSince = Self.knownSince(workspace)
    self.logged = logged
    self.today = LocalDay(containing: now, timeZone: workspace.timeZone)
  }

  /// The earlier of the provider's window start and the earliest completion the store keeps.
  static func knownSince(_ workspace: Workspace) -> Date? {
    let earliest = workspace.tasks.lazy.filter { $0.status == .completed }.compactMap(\.completedAt)
      .min()
    return [workspace.completedSince, earliest].compactMap { $0 }.min()
  }

  /// Whether a task's due date counts as a deadline under the rule; urgency and the due badge
  /// read it, Top 3's order does not.
  private func isDeadline(_ task: TaskItem) -> Bool {
    deadlines?.contains(task.id) ?? true
  }

  /// Vault line order, Life ops last.
  private var lineOrder: [LineAssignment] {
    workspace.lines.map { .line($0.id) } + [.lifeOps]
  }

  private var available: [TaskItem] {
    workspace.tasks.filter { $0.status == .available }
  }

  /// Available tasks that are not the parent of another available task, in source order; the
  /// quarterly review's (f) reads it too (R1b).
  var nextActions: [TaskItem] {
    let available = available
    let parents = Set(available.compactMap(\.parentTaskID))
    return available.filter { !parents.contains($0.id) }
  }

  private func day(containing date: Date) -> Horizon {
    Horizon.containing(date, scale: .day, calendar: calendar)
      ?? Horizon(scale: .day, start: date, end: date)
  }

  private func calendarDays(from date: Date, to day: Horizon) -> Int {
    calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: day.start).day ?? 0
  }

  // MARK: Today

  /// Foundation lines, then the other lines, each in vault order; Life ops last.
  private var todayLineOrder: [LineAssignment] {
    let lines = workspace.lines.filter(\.foundation) + workspace.lines.filter { !$0.foundation }
    return lines.map { .line($0.id) } + [.lifeOps]
  }

  /// Today's open items and every task completed today, in source order.
  private func todayItems(_ day: Horizon) -> [TodayItem] {
    workspace.tasks.compactMap { task in
      let isDone = task.status == .completed && task.completedAt.map(day.contains) == true
      guard task.status == .available || isDone else { return nil }
      let reasons = todayReasons(task, day)
      guard isDone || !reasons.isEmpty else { return nil }
      let plannedEarlier = task.effectivePlannedAt.flatMap { $0 < day.start ? $0 : nil }
      return TodayItem(
        task: task, trace: tracer.trace(task), reasons: reasons,
        isUrgent: !isDone && reasons.contains(.due) && isDeadline(task),
        plannedDaysAgo: isDone ? nil : plannedEarlier.map { calendarDays(from: $0, to: day) },
        isDone: isDone)
    }
  }

  /// Why a task is on the day's list; Line detail reads the same rule. The planned date is the
  /// stronger intent: a defer date counts only without one (owner, 2026-11-28, S4-TD).
  private func todayReasons(_ task: TaskItem, _ day: Horizon) -> Set<TodayReason> {
    var reasons: Set<TodayReason> = []
    if let due = task.effectiveDueAt, due < day.end { reasons.insert(.due) }
    if task.flagged { reasons.insert(.flagged) }
    if let planned = task.effectivePlannedAt {
      if planned < day.end { reasons.insert(.planned) }
    } else if let deferUntil = task.effectiveDeferUntil, day.contains(deferUntil) {
      reasons.insert(.deferred)
    }
    return reasons
  }

  /// The positive estimates, summed; `Int.max` instead of an overflow.
  private static func estimateSum(_ minutes: [Int?]) -> Int {
    minutes.compactMap { $0 }.filter { $0 > 0 }.reduce(0) {
      let (total, overflow) = $0.addingReportingOverflow($1)
      return overflow ? .max : total
    }
  }

  public func today(showAllFlagged: Bool = false) -> TodayOverview {
    let day = day(containing: now)
    let items = todayItems(day)
    let open = items.filter { !$0.isDone }

    let anchorTags = Set(workspace.tags.filter { $0.matchesLeafName(Self.anchorTag) }.map(\.id))
    let anchors = items.filter { $0.task.tagIDs.contains(where: anchorTags.contains) }
    let inStrip = Set(anchors.prefix(Self.anchorsShown).map(\.task.id))
    let candidates = open.filter { $0.task.flagged && !inStrip.contains($0.task.id) }
    let dueByToday = { (item: TodayItem) in item.task.effectiveDueAt.map { $0 < day.end } == true }
    let ranked = candidates.filter(dueByToday) + candidates.filter { !dueByToday($0) }
    let top = showAllFlagged ? ranked : Array(ranked.prefix(Self.topShown))
    let lifted = inStrip.union(top.map(\.task.id))

    var byLine: [LineAssignment: [TodayItem]] = [:]
    var earlier: [TodayItem] = []
    for item in open where !lifted.contains(item.task.id) {
      if item.plannedDaysAgo != nil {
        earlier.append(item)
      } else {
        byLine[item.task.line, default: []].append(item)
      }
    }
    // Most recent first; the same completion time keeps source order. A done anchor in the
    // strip stays only there (owner, 2026-10-26).
    let done = items.filter(\.isDone)
    let doneToday = done.enumerated().filter { !inStrip.contains($0.element.task.id) }.sorted {
      let (a, b) = ($0.element.task.completedAt ?? now, $1.element.task.completedAt ?? now)
      return a != b ? a > b : $0.offset < $1.offset
    }.map(\.element)
    let estimate = Self.estimateSum(open.map(\.task.estimateMinutes))

    let paused = workspace.lines.filter { $0.state == .paused }
    let touched = Set(done.map(\.task.line)).subtracting(paused.map { .line($0.id) })
    return TodayOverview(
      day: day, items: items, anchors: anchors, top: top, flaggedCount: candidates.count,
      groups: todayLineOrder.compactMap { line in
        byLine[line].map { LineGroup(line: line, items: $0) }
      },
      fromEarlier: earlier.sorted {
        ($0.task.effectivePlannedAt ?? now) < ($1.task.effectivePlannedAt ?? now)
      },
      doneToday: doneToday,
      totals: TodayTotals(open: open.count, done: done.count, estimateMinutes: estimate),
      touchedToday: lineOrder.filter(touched.contains).map {
        TouchedLine(line: $0, counts: stats.dayCounts($0, on: now))
      },
      quietLines: quietLines(day), pausedLines: paused, quarterFocus: quarterFocus())
  }

  /// The first quarter note by path whose quarter holds `now`, chosen by type as the Tracer
  /// chooses year notes, and only with a quarter period: the reader keeps a `quarter_focus`
  /// note with any period, and the card's quarter comes from it. Its artifacts in source
  /// order, dropped ones left out.
  private func quarterFocus() -> QuarterFocus? {
    guard
      let note = workspace.notes.first(where: {
        $0.type == "quarter_focus" && $0.period?.scale == .quarter
          && $0.period?.contains(now) == true
      })
    else { return nil }
    let artifacts = workspace.artifacts.filter { $0.noteID == note.id && $0.status != .dropped }
    return artifacts.isEmpty ? nil : QuarterFocus(note: note, artifacts: artifacts)
  }

  /// Active lines with no activity for `quietAfterDays`, foundation lines never (owner,
  /// 2026-10-24), or with none at all, foundation lines included (owner, 2026-10-28).
  private func quietLines(_ day: Horizon) -> [QuietLine] {
    let lastDone = lastCompletions
    let firstNext = Dictionary(
      nextActions.map { ($0.line, $0) }, uniquingKeysWith: { first, _ in first })
    return workspace.lines.filter { $0.state == .active }.compactMap { line in
      let next = firstNext[.line(line.id)]
      guard let last = latest(.line(line.id), completed: lastDone[.line(line.id)], day: day) else {
        return QuietLine(
          line: line, reason: .noActivity(since: workspace.completedSince), nextStep: next)
      }
      guard isQuiet(line, days: last.days) else { return nil }
      return QuietLine(
        line: line, reason: .quiet(days: last.days, last: last.event), nextStep: next)
    }
  }

  /// A line's last activity and the calendar days since it (U-3): the later of its last
  /// completion and its last logged day on or before today; on the same day, the completion.
  /// Life ops reads its completions only. A completion outside year 1…9999 has no day and counts
  /// for nothing.
  private func latest(_ line: LineAssignment, completed task: TaskItem?, day: Horizon) -> (
    event: ActivityEvent, days: Int
  )? {
    var completion: (event: ActivityEvent, days: Int)?
    if let task, let done = task.completedAt,
      let doneDay = LocalDay(containing: done, timeZone: workspace.timeZone)
    {
      completion = (.completed(task, on: doneDay), calendarDays(from: done, to: day))
    }
    guard case .line(let id) = line, let today,
      let loggedDay = logged.last(id, onOrBefore: today)
    else { return completion }
    if let completion, loggedDay.day <= completion.event.day { return completion }
    // On the labels: a day the zone skipped still counts as its calendar day (owner, 2026-12-07).
    return (.logged(loggedDay), loggedDay.day.days(to: today))
  }

  /// Each line's latest completion; the first in source order on a tie. Today, Lines, Line
  /// detail and Week read it through `latest`, so they cannot disagree.
  private var lastCompletions: [LineAssignment: TaskItem] {
    var lastDone: [LineAssignment: TaskItem] = [:]
    for task in workspace.tasks where task.status == .completed {
      guard let done = task.completedAt else { continue }
      if let current = lastDone[task.line]?.completedAt, current >= done { continue }
      lastDone[task.line] = task
    }
    return lastDone
  }

  /// Quiet: an active line, not foundation, `quietAfterDays` or more since its last completion.
  private func isQuiet(_ line: Line, days: Int) -> Bool {
    line.state == .active && !line.foundation && days >= Self.quietAfterDays
  }

  // MARK: Week

  /// Planned, else defer, else due (effective dates): where Week places a task.
  private static func weekAnchor(_ task: TaskItem) -> Date? {
    task.effectivePlannedAt ?? task.effectiveDeferUntil ?? task.effectiveDueAt
  }

  /// The tasks Week's columns and its No plan tray place, and Estimated this week sums (owner,
  /// 2026-11-12, 2026-11-13 and 2026-11-27; `docs/specs/phase-1-see.md` → S4-2a, S5-1): open
  /// leaf tasks (not the parent of another available or blocked task), available, or blocked
  /// with an effective defer date after now, outside on-hold projects. The store cannot tell
  /// a deferred task from one a sequential project blocks, so that clause stands in for
  /// "blocked only by its own defer date". In source order.
  private var weekTasks: [TaskItem] {
    let open = workspace.tasks.filter { $0.status == .available || $0.status == .blocked }
    let parents = Set(open.compactMap(\.parentTaskID))
    let onHold = Set(workspace.projects.filter { $0.status == .onHold }.map(\.id))
    return open.filter { task in
      if parents.contains(task.id) { return false }
      if let project = task.projectID, onHold.contains(project) { return false }
      return task.status == .available || (task.effectiveDeferUntil.map { $0 > now } ?? false)
    }
  }

  public func week() -> WeekOverview {
    week(containing: now)
  }

  /// The week holding `date` (S5-1b). Tasks are placed as they stand now, and completions shown
  /// up to today, whatever the week.
  public func week(containing date: Date) -> WeekOverview {
    let week = ISOWeek(containing: date, calendar: calendar)
    let range = week.horizon(calendar: calendar) ?? day(containing: date)
    let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: range.start) }
      .map { day(containing: $0) }
    let activeLines = Set(workspace.lines.filter { $0.state == .active }.map(\.id))

    var open: [[WeekItem]] = Array(repeating: [], count: days.count)
    var done: [[WeekItem]] = Array(repeating: [], count: days.count)
    var noPlan: [WeekItem] = []
    for task in weekTasks {
      guard let anchor = Self.weekAnchor(task) else {
        if task.status == .available, case .line(let id) = task.line, activeLines.contains(id) {
          noPlan.append(
            WeekItem(task: task, trace: tracer.trace(task), hasDueBadge: false, isCompleted: false))
        }
        continue
      }
      guard let index = days.firstIndex(where: { $0.contains(anchor) }) else { continue }
      open[index].append(
        WeekItem(
          task: task, trace: tracer.trace(task),
          hasDueBadge: (task.effectiveDueAt.map(range.contains) ?? false) && isDeadline(task),
          isCompleted: false))
    }
    // A completion sits on its day, up to today, whatever its dates (owner, 2026-11-27).
    for task in workspace.tasks where task.status == .completed {
      guard let completed = task.completedAt,
        let index = days.firstIndex(where: { $0.contains(completed) }), days[index].start <= now
      else { continue }
      done[index].append(
        WeekItem(task: task, trace: tracer.trace(task), hasDueBadge: false, isCompleted: true))
    }

    var rhythmLines: Set<LineAssignment> = []
    var progressLines: Set<LineAssignment> = []
    for task in workspace.tasks where task.status == .completed && task.completedAt != nil {
      if task.isOccurrence {
        rhythmLines.insert(task.line)
      } else {
        progressLines.insert(task.line)
      }
    }
    // A future week has no count, and its average is the one before the current week, the same
    // for every future week (owner, 2026-11-28).
    let isFuture = week > stats.currentWeek
    let averageBefore = isFuture ? stats.currentWeek : week
    // Known from the start of the week holding `knownSince`, the week ‹ stops at: a window
    // starts on a Monday, and a kept completion's week is whole in the store (PR #77 round 2).
    let knownFrom = knownSince.flatMap {
      ISOWeek(containing: $0, calendar: calendar).horizon(calendar: calendar)?.start
    }
    let lastDone = lastCompletions
    let today = day(containing: now)
    let lines = Dictionary(
      workspace.lines.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    return WeekOverview(
      week: week,
      days: days.indices.map { index in
        WeekDay(
          day: days[index], items: open[index] + done[index],
          estimateMinutes: Self.estimateSum(open[index].map { $0.task.estimateMinutes }))
      },
      noPlan: noPlan,
      header: lineOrder.map { line in
        var vaultLine: Line?
        if case .line(let id) = line { vaultLine = lines[id] }
        let last = lastActivity(line, vaultLine, completed: lastDone[line], day: today)
        return LineWeekHeader(
          line: line, thisWeek: isFuture ? nil : stats.counts(line, in: week),
          previousAverage: stats.average(line, before: averageBefore, knownFrom: knownFrom),
          hasRhythm: rhythmLines.contains(line), hasProgress: progressLines.contains(line),
          last: last.last, lastEvent: last.event)
      })
  }

  // MARK: Lines

  public func lines() -> LinesOverview {
    let nextActions = Dictionary(grouping: nextActions, by: \.line)
    let lastDone = lastCompletions
    let estimates = estimatedThisWeek()
    let day = day(containing: now)
    func activity(_ assignment: LineAssignment, _ line: Line?) -> LineActivity {
      let last = lastActivity(assignment, line, completed: lastDone[assignment], day: day)
      return LineActivity(
        sparkline: stats.series(
          assignment, endingAt: stats.currentWeek, count: Self.sparklineWeeks),
        last: last.last, lastEvent: last.event,
        nextActions: nextActions[assignment]?.count ?? 0,
        estimatedThisWeekMinutes: estimates[assignment] ?? 0)
    }

    let rows = workspace.lines.map { LineRow(line: $0, activity: activity(.line($0.id), $0)) }
    let byKind = Dictionary(grouping: rows) { LineTier.Kind($0.line) }
    let tiers = LineTier.Kind.allCases.compactMap { kind -> LineTier? in
      guard let rows = byKind[kind] else { return nil }
      let budgets = rows.compactMap(\.line.budgetHoursPerWeek)
      let floors = rows.compactMap(\.line.floorHoursPerDay).filter { $0 > 0 }
      return LineTier(
        kind: kind, rows: rows, weeklyBudgetHours: budgets.isEmpty ? nil : budgets.reduce(0, +),
        dailyFloorHours: kind == .foundation && !floors.isEmpty ? floors.reduce(0, +) : nil)
    }
    let count = { (kind: LineTier.Kind) in byKind[kind]?.count ?? 0 }
    return LinesOverview(
      tiers: tiers,
      counts: LineCounts(
        lines: rows.count, foundation: count(.foundation), active: count(.active),
        maintenance: count(.maintenance), paused: count(.paused)),
      lifeOps: activity(.lifeOps, nil))
  }

  /// `line` is nil for Life ops, which is never quiet and never paused.
  private func lastActivity(
    _ assignment: LineAssignment, _ line: Line?, completed: TaskItem?, day: Horizon
  ) -> (last: LastActivity, event: ActivityEvent?) {
    let latest = latest(assignment, completed: completed, day: day)
    if line?.state == .paused { return (.paused(last: latest?.event.day), latest?.event) }
    guard let latest else { return (.noCompletions(since: workspace.completedSince), nil) }
    let days = latest.days
    // A completion after today's start (a clock set back) reads today, never a negative count.
    if days <= 0 { return (.today, latest.event) }
    if days == 1 { return (.yesterday, latest.event) }
    if let line, isQuiet(line, days: days) { return (.quiet(days: days), latest.event) }
    return (.daysAgo(days), latest.event)
  }

  /// Estimated this week (owner, 2026-11-12; `docs/specs/phase-1-see.md` → S4-2): the positive
  /// estimates of each line's tasks that Week places in the current week (`weekTasks`).
  /// Saturating.
  private func estimatedThisWeek() -> [LineAssignment: Int] {
    let week =
      ISOWeek(containing: now, calendar: calendar).horizon(calendar: calendar)
      ?? day(containing: now)
    var totals: [LineAssignment: Int] = [:]
    for task in weekTasks {
      guard
        let anchor = Self.weekAnchor(task),
        week.contains(anchor), let estimate = task.estimateMinutes, estimate > 0
      else { continue }
      let (total, overflow) = (totals[task.line] ?? 0).addingReportingOverflow(estimate)
      totals[task.line] = overflow ? .max : total
    }
    return totals
  }

  // MARK: Line detail

  public static let completionsShown = 10

  /// Nil for an id that is not a line of this workspace.
  public func lineDetail(_ id: LineID) -> LineDetail? {
    guard let line = workspace.lines.first(where: { $0.id == id }) else { return nil }
    let assignment = LineAssignment.line(id)
    let day = day(containing: now)
    let own = workspace.tasks.filter { $0.line == assignment }
    let next = Set(nextActions.map(\.id))
    let isOpen = { (task: TaskItem) in task.status == .available || task.status == .blocked }
    // A parent of an open task of any line is not a leaf.
    let parents = Set(workspace.tasks.filter(isOpen).compactMap(\.parentTaskID))
    let repeating = Set(
      workspace.tasks.filter { $0.status == .completed }.compactMap(\.occurrenceOf))

    let projects = workspace.projects.filter {
      $0.line == assignment && ($0.status == .active || $0.status == .onHold)
    }.map { project in
      let open = own.filter { $0.projectID == project.id && isOpen($0) }
      return LineProjectRow(
        project: project,
        kind: open.contains { repeating.contains($0.id) } ? .repeatingSessions : .oneOffTasks,
        nextActions: open.filter { next.contains($0.id) }.count,
        remainingMinutes: Self.estimateSum(
          open.filter { !parents.contains($0.id) }.map(\.estimateMinutes)))
    }

    let projectsByID = Dictionary(
      workspace.projects.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let items = own.filter { next.contains($0.id) }.map { task in
      let reasons = todayReasons(task, day).subtracting([.flagged])
      return LineDetailItem(
        task: task, project: task.projectID.flatMap { projectsByID[$0] },
        placement: task.effectivePlannedAt ?? task.effectiveDeferUntil ?? task.effectiveDueAt,
        isToday: !reasons.isEmpty, isUrgent: reasons.contains(.due) && isDeadline(task))
    }

    let target = tracer.target(of: id)
    let targetNote: NoteRef?
    switch target {
    case .artifact(let artifact):
      targetNote = artifact.noteID.flatMap { note in workspace.notes.first { $0.id == note } }
    case .note(let note): targetNote = note
    case nil: targetNote = nil
    }

    let last = lastActivity(assignment, line, completed: lastCompletions[assignment], day: day)
    let weeks = stats.series(assignment, endingAt: stats.currentWeek, count: Self.sparklineWeeks)
    return LineDetail(
      line: line, last: last.last, lastEvent: last.event, target: target, targetNote: targetNote,
      projects: projects,
      nextActions: items, completions: completions(own),
      weeks: weeks, average: stats.average(assignment, before: stats.currentWeek),
      hours: weeks.map { loggedTotal(id, in: $0.week) }, monthHours: monthHours(id),
      monthTimeLog: monthTotal(id, [.atimelogger]),
      monthTyped: monthTotal(id, TimeEntrySource.typed),
      budgetNote: workspace.budgetNoteID.flatMap { id in workspace.notes.first { $0.id == id } },
      binding: binding(line), ahead: ahead(assignment, day: day))
  }

  // MARK: Ahead (U-5)

  /// The line's milestones and next dated tasks (`design/screens/line-detail.md` § Ahead).
  /// Milestones and steps read their own due dates, and next tasks their own planned and due
  /// dates: an inherited date would make every task of a dated project one (U-5).
  private func ahead(_ line: LineAssignment, day: Horizon) -> LineAhead {
    let milestoneTags = Set(
      workspace.tags.filter { $0.matchesLeafName(milestoneRule.tag) }.map(\.id))
    let deadlineTags = Set(
      workspace.tags.filter { $0.matchesLeafName(deadlineRule.tag) }.map(\.id))
    let daysLeft = { (date: Date) in -self.calendarDays(from: date, to: day) }
    let order = Dictionary(
      workspace.tasks.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    let byID = Dictionary(
      workspace.tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let isOpen = { (task: TaskItem) in task.status == .available || task.status == .blocked }
    // A milestone of any line: open, with its own due date and the tag among its own tags.
    let isMilestone = { (task: TaskItem) in
      isOpen(task) && task.dueAt != nil && task.tagIDs.contains(where: milestoneTags.contains)
    }
    let milestoneProjects = workspace.projects.filter {
      ($0.status == .active || $0.status == .onHold) && $0.dueAt != nil
        && $0.tagIDs.contains(where: milestoneTags.contains)
    }
    let inMilestoneProject = Set(milestoneProjects.map(\.id))
    // The nearest milestone group above a task; the walk ends at a repeat or a missing parent.
    func enclosing(_ task: TaskItem) -> TaskItemID? {
      var seen: Set<TaskItemID> = [task.id]
      var next = task.parentTaskID.flatMap { byID[$0] }
      while let current = next, seen.insert(current.id).inserted {
        if isMilestone(current) { return current.id }
        next = current.parentTaskID.flatMap { byID[$0] }
      }
      return nil
    }

    let own = workspace.tasks.filter { $0.line == line }
    // A step: a task of this line with its own due date, that is no milestone itself.
    let steps = own.compactMap { task -> (step: MilestoneStep, group: TaskItemID?)? in
      guard let due = task.dueAt, !task.isOccurrence, task.status != .dropped,
        !isMilestone(task)
      else { return nil }
      let step = MilestoneStep(task: task, due: due, isDone: task.status == .completed)
      return (step, enclosing(task))
    }
    func sorted(_ steps: [MilestoneStep]) -> [MilestoneStep] {
      steps.sorted { ($0.due, order[$0.task.id] ?? 0) < ($1.due, order[$1.task.id] ?? 0) }
    }
    func milestone(
      _ source: MilestoneSource, _ title: String, due: Date, isDeadline: Bool,
      steps: [MilestoneStep]
    ) -> LineMilestone {
      let left = daysLeft(due)
      return LineMilestone(
        source: source, title: title, due: due, daysLeft: left,
        isUrgent: isDeadline && left <= Self.urgentDays, steps: sorted(steps))
    }
    // Ahead shows a milestone due within the window, past due included, or with an open step
    // inside it; a step counts only from today on.
    func isShown(_ milestone: LineMilestone) -> Bool {
      let inside = { (step: MilestoneStep) in (0...Self.aheadDays).contains(daysLeft(step.due)) }
      return milestone.daysLeft <= Self.aheadDays
        || milestone.steps.contains(where: { !$0.isDone && inside($0) })
    }

    // Every open milestone of the line, by due date; on a tie, projects first, then source order.
    var found: [(milestone: LineMilestone, rank: Int, index: Int)] = []
    for (index, project) in milestoneProjects.enumerated() where project.line == line {
      guard let due = project.dueAt else { continue }
      let deadline =
        deadlineRule.mode == .allDueDates || project.tagIDs.contains(where: deadlineTags.contains)
      let mine = steps.filter { $0.group == nil && $0.step.task.projectID == project.id }
      let row = milestone(
        .project(project.id), project.title, due: due, isDeadline: deadline,
        steps: mine.map(\.step))
      found.append((row, 0, index))
    }
    for task in own where isMilestone(task) {
      guard let due = task.dueAt else { continue }
      let mine = steps.filter { $0.group == task.id }
      let row = milestone(
        .task(task.id), task.title, due: due, isDeadline: isDeadline(task), steps: mine.map(\.step))
      found.append((row, 1, order[task.id] ?? 0))
    }
    let open = found.sorted {
      ($0.milestone.due, $0.rank, $0.index) < ($1.milestone.due, $1.rank, $1.index)
    }.map(\.milestone)

    // A task repeats when it or a parent task has a rule: a repeating action group's children
    // repeat with it (PR #94 round 1, decision 1). The walk ends at a missing parent or a loop.
    func repeats(_ task: TaskItem) -> Bool {
      var seen: Set<TaskItemID> = []
      var next: TaskItem? = task
      while let current = next, seen.insert(current.id).inserted {
        if current.repeats { return true }
        next = current.parentTaskID.flatMap { byID[$0] }
      }
      return false
    }

    // Next: open, not repeating, and part of no milestone, a hidden one included.
    let next = own.compactMap { task -> AheadTask? in
      guard isOpen(task), !repeats(task), !task.isOccurrence, !isMilestone(task),
        enclosing(task) == nil, task.projectID.map(inMilestoneProject.contains) != true
      else { return nil }
      let dates: [(Date, AheadTask.Kind)] = [(task.dueAt, .due), (task.plannedAt, .planned)]
        .compactMap { date, kind in date.map { ($0, kind) } }
        .filter { $0.0 >= day.start && daysLeft($0.0) <= Self.aheadDays }
      // The earliest; a due date wins a tie with a planned one.
      guard let first = dates.min(by: { $0.0 < $1.0 }) else { return nil }
      return AheadTask(task: task, date: first.0, kind: first.1)
    }.sorted {
      ($0.date, order[$0.task.id] ?? 0) < ($1.date, order[$1.task.id] ?? 0)
    }
    return LineAhead(
      milestones: open.filter(isShown), next: Array(next.prefix(Self.nextShown)),
      nearest: open.first)
  }

  /// A week's logged time: Monday's day plus 0…6 (never the next Monday, whose instant the
  /// week's horizon ends at), through today.
  private func loggedTotal(_ line: LineID, in week: ISOWeek) -> LoggedTotal {
    guard let today, let start = week.horizon(calendar: calendar)?.start,
      let monday = LocalDay(containing: start, timeZone: workspace.timeZone),
      let sunday = monday.adding(days: 6), monday <= today
    else { return .zero }
    return logged.total(line, in: monday...min(sunday, today))
  }

  /// The workbook's own minutes and days from the first of this month through today, as
  /// stored (owner, PR #92 round 1).
  private func monthHours(_ line: LineID) -> LoggedTotal? {
    guard let today, let first = LocalDay(year: today.year, month: today.month, day: 1) else {
      return nil
    }
    return logged.workbookTotal(line, in: first...today)
  }

  /// `sources`' own minutes and days from the first of this month through today, as stored (U-9).
  private func monthTotal(_ line: LineID, _ sources: Set<TimeEntrySource>) -> LoggedTotal? {
    guard let today, let first = LocalDay(year: today.year, month: today.month, day: 1) else {
      return nil
    }
    return logged.sourceTotal(line, sources, in: first...today)
  }

  /// The line's `omnifocus:` rules as `LineMapper` claims them (`tag violin`), each with the line
  /// a `ruleClaimedTwice` issue gave it to instead.
  private func binding(_ line: Line) -> [LineBindingRule] {
    var claimed: [String: LineKey] = [:]
    for issue in workspace.issues {
      if case .ruleClaimedTwice(let rule, let kept, let ignored) = issue, ignored == line.key {
        claimed[rule] = claimed[rule] ?? kept
      }
    }
    let own = workspace.projects.filter { $0.line == .line(line.id) }
    let isOpen = { (project: Project) in project.status == .active || project.status == .onHold }
    func rule(_ kind: LineBindingRule.Kind, _ name: String) -> LineBindingRule {
      var project: ProjectID?
      if kind == .project {
        let named = own.filter { $0.title == name }
        project = (named.first(where: isOpen) ?? named.first)?.id
      }
      return LineBindingRule(
        kind: kind, name: name, project: project, claimedBy: claimed["\(kind.rawValue) \(name)"])
    }
    let rules = line.taskRules
    return rules.folders.map { rule(.folder, $0) } + rules.projects.map { rule(.project, $0) }
      + rules.tags.map { rule(.tag, $0) }
  }

  /// One row per one-off and per completed repeating group, most recent first, ties in source
  /// order; the first `completionsShown`.
  private func completions(_ tasks: [TaskItem]) -> [LineCompletion] {
    let byID = Dictionary(
      workspace.tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    var rows: [LineCompletion] = []
    var sessions: [TaskItemID: Int] = [:]
    for task in tasks where task.status == .completed {
      guard let done = task.completedAt else { continue }
      guard task.isOccurrence else {
        rows.append(LineCompletion(task: task, completedAt: done, kind: .oneOff))
        continue
      }
      let root = Stats.sessionRoot(of: task, in: byID)
      let row = LineCompletion(task: byID[root] ?? task, completedAt: done, kind: .session)
      if let index = sessions[root] {
        if done < rows[index].completedAt { rows[index] = row }
      } else {
        sessions[root] = rows.count
        rows.append(row)
      }
    }
    let recent = rows.enumerated().sorted {
      let (a, b) = ($0.element.completedAt, $1.element.completedAt)
      return a != b ? a > b : $0.offset < $1.offset
    }
    return recent.prefix(Self.completionsShown).map(\.element)
  }
}
