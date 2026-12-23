import Foundation
import MoonShineCore

/// What Line detail shows, as values (`design/screens/line-detail.md`). Dates are formatted in
/// `timeZone`, the workspace's zone.
struct LineDetailScreen: Equatable {
  struct ProjectRow: Identifiable, Hashable {
    let id: ProjectID
    let title: String
    let kind: LineProjectRow.Kind
    let nextActions: Int
    let remainingMinutes: Int
  }

  struct ItemRow: Identifiable, Hashable {
    let id: TaskItemID
    let title: String
    let project: String?
    let estimateMinutes: Int?
    let when: LineDetailFormat.When
  }

  struct CompletionRow: Identifiable, Hashable {
    let id: TaskItemID
    let title: String
    let completedAt: Date
    let kind: LineCompletion.Kind
  }

  /// One card: this week's count, the 8 weeks and the mean of the 4 before this one.
  struct Metric: Hashable {
    let values: [Int]
    let average: Double
    var thisWeek: Int { values.last ?? 0 }
  }

  /// The inspector's card: the artifact the line's thread ends at, or its parent note. No
  /// status row: `line-detail.md` has none.
  struct Parent: Hashable {
    let isArtifact: Bool
    let title: String
    let horizon: LineDetailFormat.HorizonLabel?
    let path: String?
    /// The note "Open in Obsidian" opens: the artifact's year note, or the parent note (S4-5).
    let note: NoteID?
  }

  /// What the Hours workbook row reads besides the overview (U-4).
  struct WorkbookSource: Equatable {
    /// Demo's, and a test's that is not about the workbook.
    static let none = WorkbookSource(mapping: nil, workbookChosen: true)
    /// The mapping file as last read; nil in Demo and before the first read.
    let mapping: Result<WorkbookMapping, WorkbookUnavailable>?
    /// False only on Live with no workbook chosen (Settings → Data).
    let workbookChosen: Bool
    /// aTimeLogger's side (U-9); nil in Demo, which has no exports: no section.
    var timeLog: TimeLogSource? = nil
  }

  /// What Line detail's aTimeLogger section reads besides the overview (U-9).
  struct TimeLogSource: Equatable {
    /// The mapping file as last read; nil before the first read, which reads as not bound, as
    /// the workbook's.
    let mapping: Result<TimeLogMapping, TimeLogUnavailable>?
    /// False with no exports folder chosen (Settings → Data).
    let folderChosen: Bool
  }

  /// The inspector's Sources block (U-4): what each system binds to the line.
  struct Sources: Equatable {
    struct Note: Hashable {
      let id: NoteID
      let title: String
      let path: String
    }

    struct Binding: Hashable {
      let kind: LineBindingRule.Kind
      let name: String
      /// Opens in OmniFocus; nil for a folder, a tag, or a project not stored on this line.
      let project: ProjectID?
      /// The line that took the rule instead: `also claimed by 🎻 Violin — not used here`.
      let claimedBy: String?
    }

    struct MappingRule: Hashable {
      enum Kind: Hashable { case group, item }
      let kind: Kind
      let label: String
      /// An item's group, else its section; a group's section.
      let within: String?
    }

    enum Rules: Equatable {
      /// No rule names the line this month, or there is no mapping to read (Demo).
      case notBound
      case rules([MappingRule])
      /// `.mappingMissing` or `.mappingInvalid`, in the workbook's own words.
      case unavailable(WorkbookReason)
    }

    enum TimeLogRules: Equatable {
      /// No rule maps an activity to the line, or the mapping file is not read yet.
      case notBound
      case activities([String])
      /// `.mappingMissing` or `.mappingInvalid`, in aTimeLogger's own words.
      case unavailable(TimeLogReason)
    }

    /// Nil while the budget note is not known.
    let budgetNote: Note?
    let binding: [Binding]
    let rules: Rules
    /// The workbook's minutes this month; nil when today has no day.
    let month: LoggedTotal?
    let workbookNotChosen: Bool
    /// The workbook's last day, from its mapping file's `until` (U-9; owner, 2026-12-22,
    /// decision 2): `last day 31 Dec 2026`. Nil without one.
    let workbookUntil: LocalDay?
    /// Nil: no aTimeLogger section (Demo).
    let timeLog: TimeLogRules?
    /// aTimeLogger's own minutes this month; nil when today has no day.
    let timeLogMonth: LoggedTotal?
    let timeLogNotChosen: Bool
    /// The cutover, while it is later than the first day of this month: `from 1 Jan 2027`.
    let timeLogFrom: LocalDay?
    /// The typed and dictated entries' minutes this month; nil without any: no section.
    let typedMonth: LoggedTotal?
  }

  /// The progress card's hours strip (U-4); nil when the 8 weeks hold no logged minute.
  struct Hours: Equatable {
    /// One per week of `weeks`.
    let minutes: [Int]
    let days: [Int]
    /// `budget_h_week` in minutes; nil without one, and for 0 (owner, 2026-12-10).
    let budgetMinutes: Int?

    /// The scale's top: the highest week or the budget, at least 1, as the tasks chart's.
    var top: Int { max(minutes.max() ?? 0, budgetMinutes ?? 0, 1) }
  }

  /// Ahead (U-5): the line's milestones with their steps, then its next dated tasks.
  struct Ahead: Equatable {
    struct Step: Identifiable, Hashable {
      let id: TaskItemID
      let title: String
      let due: Date
      let isDone: Bool
    }

    struct Milestone: Identifiable, Hashable {
      let id: MilestoneSource
      let title: String
      let due: Date
      /// Calendar days to its day; negative once past.
      let daysLeft: Int
      /// Amber (rule 8's exception for deadlines): a hard date 6 days or fewer from its day.
      let isUrgent: Bool
      let steps: [Step]
      var done: Int { steps.filter(\.isDone).count }
    }

    struct Next: Identifiable, Hashable {
      let id: TaskItemID
      let title: String
      let date: Date
      let kind: AheadTask.Kind
    }

    let milestones: [Milestone]
    let next: [Next]
    /// The header's: the line's first open milestone, past due included (owner, 2026-12-10),
    /// even one `milestones` leaves out (PR #94 round 1).
    let nearest: Milestone?
    var isEmpty: Bool { milestones.isEmpty && next.isEmpty }
  }

  /// One count of the subtitle; zero counts are left out, as on Lines.
  enum Count: Hashable {
    case projects(Int)
    case nextActions(Int)
  }

  let id: LineID
  let emoji: String?
  let name: String
  let block: String
  let state: LineState
  let isFoundation: Bool
  let budget: LinesFormat.Budget
  let last: LastActivity
  let lastEvent: ActivityEvent?
  let counts: [Count]
  /// The weeks of the cards, oldest first; the last one is the current, partial week.
  let weeks: [Int]
  let rhythm: Metric
  let progress: Metric
  let projects: [ProjectRow]
  let nextActions: [ItemRow]
  let completions: [CompletionRow]
  /// Nil when the thread ends at the line.
  let parent: Parent?
  let sources: Sources
  let hours: Hours?
  let ahead: Ahead
  /// The first day of the current week, for the cards' `Mon–Thu`.
  let weekStart: Date?
  let today: Date
  let timeZone: TimeZone

  /// Nil for a line that is not in the overview. `workbook` has no default: Live passes the
  /// mapping file it read (U-4).
  init?(_ overview: Overview, line id: LineID, workbook: WorkbookSource) {
    guard let detail = overview.lineDetail(id) else { return nil }
    let line = detail.line
    self.id = id
    emoji = line.emoji
    name = line.name
    block = line.block
    state = line.state
    isFoundation = line.foundation
    budget = LinesFormat.budget(line)
    last = detail.last
    lastEvent = detail.lastEvent
    projects = detail.projects.map {
      ProjectRow(
        id: $0.project.id, title: $0.project.title, kind: $0.kind, nextActions: $0.nextActions,
        remainingMinutes: $0.remainingMinutes)
    }
    let week = ISOWeek(containing: overview.now, calendar: overview.calendar)
      .horizon(calendar: overview.calendar)
    nextActions = detail.nextActions.map { item in
      ItemRow(
        id: item.task.id, title: item.task.title, project: item.project?.title,
        estimateMinutes: item.task.estimateMinutes,
        when: LineDetailFormat.when(
          item, now: overview.now, week: week, calendar: overview.calendar,
          defaultTimes: overview.workspace.defaultTimes))
    }
    completions = detail.completions.map {
      CompletionRow(
        id: $0.task.id, title: $0.task.title, completedAt: $0.completedAt, kind: $0.kind)
    }
    counts = [.projects(projects.count), .nextActions(nextActions.count)].filter {
      $0.value > 0
    }
    weeks = detail.weeks.map(\.week.week)
    rhythm = Metric(values: detail.weeks.map(\.counts.rhythm), average: detail.average.rhythm)
    progress = Metric(
      values: detail.weeks.map(\.counts.progress), average: detail.average.progress)
    let horizon = detail.targetNote.flatMap {
      LineDetailFormat.horizon($0.period, timeZone: overview.workspace.timeZone)
    }
    switch detail.target {
    case .artifact(let artifact):
      parent = Parent(
        isArtifact: true, title: artifact.title, horizon: horizon, path: detail.targetNote?.path,
        note: detail.targetNote?.id)
    case .note(let note):
      parent = Parent(
        isArtifact: false, title: note.title, horizon: horizon, path: note.path, note: note.id)
    case nil:
      parent = nil
    }
    weekStart = week?.start
    today = overview.now
    timeZone = overview.workspace.timeZone
    sources = Sources(detail, overview: overview, workbook: workbook)
    hours = Hours(detail)
    ahead = Ahead(detail.ahead)
  }
}

extension LineDetailScreen.Ahead {
  init(_ ahead: LineAhead) {
    let row = { (milestone: LineMilestone) in
      Milestone(
        id: milestone.source, title: milestone.title, due: milestone.due,
        daysLeft: milestone.daysLeft, isUrgent: milestone.isUrgent,
        steps: milestone.steps.map {
          Step(id: $0.task.id, title: $0.task.title, due: $0.due, isDone: $0.isDone)
        })
    }
    milestones = ahead.milestones.map(row)
    nearest = ahead.nearest.map(row)
    next = ahead.next.map {
      Next(id: $0.task.id, title: $0.task.title, date: $0.date, kind: $0.kind)
    }
  }
}

extension MilestoneSource {
  /// Where a double-click opens the milestone.
  var openTarget: OpenTarget {
    switch self {
    case .task(let id): .task(id)
    case .project(let id): .project(id)
    }
  }
}

extension LineDetailScreen.Sources {
  init(_ detail: LineDetail, overview: Overview, workbook: LineDetailScreen.WorkbookSource) {
    budgetNote = detail.budgetNote.map { Note(id: $0.id, title: $0.title, path: $0.path) }
    let lines = overview.workspace.lines
    binding = detail.binding.map { rule in
      Binding(
        kind: rule.kind, name: rule.name, project: rule.project,
        claimedBy: rule.claimedBy.map { key in
          // `🎻 Violin`, as the header names a line; the key when the line is not stored.
          lines.first { $0.key == key }.map {
            [$0.emoji, $0.name].compactMap { $0 }.joined(separator: " ")
          } ?? key.rawValue
        })
    }
    month = detail.monthHours
    workbookNotChosen = !workbook.workbookChosen
    let day = LocalDay(containing: overview.now, timeZone: overview.workspace.timeZone)
    if case .success(let mapping) = workbook.mapping {
      workbookUntil = mapping.until
    } else {
      workbookUntil = nil
    }
    typedMonth = detail.monthTyped.flatMap { $0.minutes > 0 ? $0 : nil }
    timeLogMonth = detail.monthTimeLog
    timeLogNotChosen = workbook.timeLog?.folderChosen == false
    switch workbook.timeLog?.mapping {
    case nil:
      timeLog = workbook.timeLog == nil ? nil : .notBound
      timeLogFrom = nil
    case .failure(.mappingMissing)?:
      timeLog = .unavailable(.mappingMissing)
      timeLogFrom = nil
    case .failure?:
      timeLog = .unavailable(.mappingInvalid)
      timeLogFrom = nil
    case .success(let mapping)?:
      let activities = mapping.activities(for: detail.line.key)
      timeLog = activities.isEmpty ? .notBound : .activities(activities)
      let first = day.flatMap { LocalDay(year: $0.year, month: $0.month, day: 1) }
      timeLogFrom = first.flatMap { mapping.from > $0 ? mapping.from : nil }
    }
    switch workbook.mapping {
    case nil: rules = .notBound
    case .failure(.mappingMissing): rules = .unavailable(.mappingMissing)
    case .failure: rules = .unavailable(.mappingInvalid)
    case .success(let mapping):
      let found = day.flatMap { CalendarMonth(year: $0.year, month: $0.month) }.flatMap {
        mapping.rules(for: detail.line.key, in: $0)
      }
      let rows =
        (found?.groups ?? []).map { MappingRule(kind: .group, label: $0.group, within: $0.section) }
        + (found?.items ?? []).map {
          MappingRule(kind: .item, label: $0.item, within: $0.group ?? $0.section)
        }
      rules = rows.isEmpty ? .notBound : .rules(rows)
    }
  }
}

extension LineDetailScreen.Hours {
  /// Nil without a logged minute in the weeks.
  init?(_ detail: LineDetail) {
    guard detail.hours.contains(where: { $0.minutes > 0 }) else { return nil }
    minutes = detail.hours.map(\.minutes)
    days = detail.hours.map(\.days)
    // Rounded first: a budget under half a minute is no budget (PR #92 round 1).
    budgetMinutes = detail.line.budgetHoursPerWeek.flatMap { hours in
      let minutes = Int((hours * 60).rounded())
      return minutes > 0 ? minutes : nil
    }
  }
}

extension LineDetailScreen.Count {
  var value: Int {
    switch self {
    case .projects(let n), .nextActions(let n): n
    }
  }
}

/// Line detail's When column and the card's horizon, as values.
enum LineDetailFormat {
  enum When: Hashable {
    /// The due badge, amber only when urgent (CLAUDE.md rule 8); its time instead of the date
    /// for a due time today, as Today shows it (owner, 2026-11-16).
    case due(Date, urgent: Bool, showsTime: Bool)
    /// On Today's list by a date (`LineDetailItem.isToday`).
    case today
    /// Later this week: `Fri`.
    case weekday(Date)
    /// Any other placement: `12 Oct`.
    case date(Date)
    case none
  }

  /// A due date first, as Today shows it; then Today's rule; then the placement.
  static func when(
    _ item: LineDetailItem, now: Date, week: Horizon?, calendar: Calendar,
    defaultTimes: DefaultTimes
  ) -> When {
    if let due = item.task.effectiveDueAt {
      return .due(
        due, urgent: item.isUrgent,
        showsTime: TodayFormat.showsDueTime(
          dueHasTime: !defaultTimes.isDateOnly(due, kind: .due),
          dueIsToday: calendar.isDate(due, inSameDayAs: now)))
    }
    if item.isToday { return .today }
    guard let placement = item.placement else { return .none }
    if let week, week.contains(placement), placement > now { return .weekday(placement) }
    return .date(placement)
  }

  enum HorizonLabel: Hashable {
    case year(Int)
    case quarter(Int, year: Int)
  }

  /// A year or a quarter note's period; nil for the other scales.
  static func horizon(_ period: Horizon?, timeZone: TimeZone) -> HorizonLabel? {
    guard let period else { return nil }
    let calendar = TodayFormat.calendar(timeZone)
    let year = calendar.component(.year, from: period.start)
    switch period.scale {
    case .year: return .year(year)
    case .quarter:
      return .quarter((calendar.component(.month, from: period.start) - 1) / 3 + 1, year: year)
    default: return nil
    }
  }

  /// A week of the progress card (U-4): `6 h 40 min · 5 days · 1 task`. Hours and days only for
  /// a week with logged minutes; tasks when there are any, and always when nothing else is said.
  static func weekHint(minutes: Int, days: Int, tasks: Int, locale: Locale) -> String {
    var parts: [String] = []
    if minutes > 0 { parts += [ActivityWords.length(minutes, locale), Self.days(days, locale)] }
    if tasks > 0 || parts.isEmpty { parts.append(TodayFormat.localized("\(tasks) tasks", locale)) }
    return parts.joined(separator: " · ")
  }

  /// The Hours workbook row's month: `14 h 50 min · 18 days`, or `no logged time`.
  static func logged(_ total: LoggedTotal, locale: Locale) -> String {
    guard total.minutes > 0 else { return TodayFormat.localized("no logged time", locale) }
    return [ActivityWords.length(total.minutes, locale), days(total.days, locale)]
      .joined(separator: " · ")
  }

  /// A mapping file's day, in no zone, in the locale's order: `31 Dec 2026`, `Dec 31, 2026`,
  /// `31 дек. 2026` (U-9; owner, 2026-12-22, decision 2). The year is a number: a quoted year word
  /// the locale puts after it (`г.`) is left out.
  static func mappingDay(_ day: LocalDay, locale: Locale) -> String {
    let parts = DateComponents(year: day.year, month: day.month, day: day.day, hour: 12)
    guard let noon = TodayFormat.calendar(.gmt).date(from: parts),
      let pattern = DateFormatter.dateFormat(fromTemplate: "dMMMy", options: 0, locale: locale)
    else { return day.description }
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.calendar = TodayFormat.calendar(.gmt)
    formatter.timeZone = .gmt
    formatter.dateFormat = pattern.replacing(/(y+)\s*'[^']*'\.?/) { $0.output.1 }
    return formatter.string(from: noon)
  }

  /// `last day 31 Dec 2026`: the workbook's `until`.
  static func lastDay(_ day: LocalDay, locale: Locale) -> String {
    TodayFormat.localized("workbook last day \(mappingDay(day, locale: locale))", locale)
  }

  /// `from 1 Jan 2027`: aTimeLogger's cutover.
  static func cutover(_ day: LocalDay, locale: Locale) -> String {
    TodayFormat.localized("aTimeLogger from \(mappingDay(day, locale: locale))", locale)
  }

  /// A mapping rule's group or section: `in Drills` (`в Drills`). Its own key: Today's `in %@`
  /// reads `в группе %@` (PR #92 round 1).
  static func within(_ label: String, locale: Locale) -> String {
    TodayFormat.localized("mapping rule in \(label)", locale)
  }

  /// The hours chart's VoiceOver value, week by week: `W40: 6 h 40 min · 5 days · 1 task`, the
  /// week in the label's own key (`Н40`; PR #92 round 1).
  static func chartValue(
    _ hours: LineDetailScreen.Hours, tasks: [Int], weeks: [Int], locale: Locale
  ) -> String {
    hours.minutes.indices.map { index in
      let hint = weekHint(
        minutes: hours.minutes[index], days: hours.days[index],
        tasks: tasks.indices.contains(index) ? tasks[index] : 0, locale: locale)
      guard weeks.indices.contains(index) else { return hint }
      return TodayFormat.localized("W\(weeks[index])", locale) + ": " + hint
    }.joined(separator: "; ")
  }

  private static func days(_ count: Int, _ locale: Locale) -> String {
    TodayFormat.localized("\(count) days", locale)
  }

  /// `Fri`.
  static func weekday(_ date: Date, timeZone: TimeZone, locale: Locale) -> String {
    date.formatted(style(timeZone, locale).weekday(.abbreviated))
  }

  /// `Mon–Thu`, the days of the current week so far; `Mon` on a Monday.
  static func daysSoFar(from start: Date, to today: Date, timeZone: TimeZone, locale: Locale)
    -> String
  {
    let first = weekday(start, timeZone: timeZone, locale: locale)
    if TodayFormat.calendar(timeZone).isDate(start, inSameDayAs: today) { return first }
    return "\(first)–\(weekday(today, timeZone: timeZone, locale: locale))"
  }

  /// A milestone's distance in neutral words (U-5; CLAUDE.md rule 8): `today`, `tomorrow`,
  /// `in 9 days`, `was due yesterday`, `was due 3 days ago`; never "missed" or "overdue".
  static func aheadWords(_ daysLeft: Int, locale: Locale) -> String {
    switch daysLeft {
    case 0: TodayFormat.localized("today", locale)
    case 1: TodayFormat.localized("tomorrow", locale)
    case -1: TodayFormat.localized("was due yesterday", locale)
    case ..<0: TodayFormat.localized("was due \(-daysLeft) days ago", locale)
    default: TodayFormat.localized("in \(daysLeft) days", locale)
    }
  }

  /// `Fri 12 Dec`, with the year when it is not today's: `Tue 5 Jan 2027`.
  static func aheadDay(_ date: Date, today: Date, timeZone: TimeZone, locale: Locale) -> String {
    let calendar = TodayFormat.calendar(timeZone)
    let style = style(timeZone, locale).weekday(.abbreviated).day().month(.abbreviated)
    let sameYear =
      calendar.component(.year, from: date) == calendar.component(.year, from: today)
    return date.formatted(sameYear ? style : style.year())
  }

  /// `Wed 30 Sep`: a completion's day.
  static func completionDay(_ date: Date, timeZone: TimeZone, locale: Locale) -> String {
    date.formatted(style(timeZone, locale).weekday(.abbreviated).day().month(.abbreviated))
  }

  private static func style(_ timeZone: TimeZone, _ locale: Locale) -> Date.FormatStyle {
    Date.FormatStyle(locale: locale, calendar: TodayFormat.calendar(timeZone), timeZone: timeZone)
  }
}
