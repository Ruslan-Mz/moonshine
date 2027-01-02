import Foundation
import Testing

@testable import MoonShineCore

/// U-4 (owner, 2026-12-07, 2026-12-09 and 2026-12-10): where a line comes from, and its hours.
/// Every label, path and name here is invented.
@Suite struct LineSourcesTests {
  typealias W = TestWorld
  /// Wednesday of ISO week 40; the week runs Monday 28 September to Sunday 4 October.
  let now = W.date(2026, 9, 30)

  static func day(_ y: Int, _ m: Int, _ d: Int) throws -> LocalDay {
    try #require(LocalDay(year: y, month: m, day: d))
  }

  func entry(
    _ line: Line, _ y: Int, _ m: Int, _ d: Int, minutes: Int, source: TimeEntrySource = .excel,
    item: String = "Practice"
  ) throws -> TimeEntry {
    let day = try Self.day(y, m, d)
    let key =
      source == .excel
      ? SourceKey.workbook(day: day, section: nil, group: nil, item: item) : nil
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: .line(line.id), source: source,
      sourceKey: key)
  }

  func detail(_ line: Line, _ world: W, _ entries: [TimeEntry] = []) throws -> LineDetail {
    try #require(
      Overview(workspace: world.workspace, now: now, logged: LoggedTime(entries: entries))
        .lineDetail(line.id))
  }

  // MARK: LoggedTime.total

  @Test func aTotalSumsTheMinutesAndCountsTheDaysWithMinutes() throws {
    var world = W()
    let violin = world.line("violin")
    let logged = LoggedTime(entries: [
      try entry(violin, 2026, 9, 28, minutes: 40),
      try entry(violin, 2026, 9, 30, minutes: 60),
      try entry(violin, 2026, 10, 1, minutes: 30),
    ])
    let total = logged.total(
      violin.id, in: try Self.day(2026, 9, 28)...Self.day(2026, 9, 30))
    #expect(total == LoggedTotal(minutes: 100, days: 2))
  }

  @Test func theWorkbooksTotalLeavesOtherSourcesOut() throws {
    var world = W()
    let violin = world.line("violin")
    let logged = LoggedTime(entries: [
      try entry(violin, 2026, 9, 28, minutes: 40),
      try entry(violin, 2026, 9, 29, minutes: 25, source: .timer),
    ])
    let days = try Self.day(2026, 9, 28)...Self.day(2026, 9, 30)
    #expect(logged.workbookTotal(violin.id, in: days) == LoggedTotal(minutes: 40, days: 1))
    #expect(logged.total(violin.id, in: days) == LoggedTotal(minutes: 65, days: 2))
  }

  // MARK: Hours per week

  @Test func eachWeekCountsMondayToSundayAndTheNextMondayIsTheNextWeek() throws {
    var world = W()
    let violin = world.line("violin")
    let detail = try detail(
      violin, world,
      [
        // Week 39: Monday 21 and Sunday 27 September.
        try entry(violin, 2026, 9, 21, minutes: 30),
        try entry(violin, 2026, 9, 27, minutes: 50),
        // Week 40: Monday 28 September, the next week's Monday.
        try entry(violin, 2026, 9, 28, minutes: 20),
      ])
    #expect(detail.hours.count == detail.weeks.count)
    #expect(detail.hours[6] == LoggedTotal(minutes: 80, days: 2))
    #expect(detail.hours[7] == LoggedTotal(minutes: 20, days: 1))
    #expect(detail.hours[0...5].allSatisfy { $0 == .zero })
  }

  @Test func theCurrentWeekRunsThroughTodayOnly() throws {
    var world = W()
    let violin = world.line("violin")
    // A day stored ahead of today (U-3, PR #90 round 1) is not this week's yet.
    let detail = try detail(
      violin, world,
      [try entry(violin, 2026, 9, 30, minutes: 45), try entry(violin, 2026, 10, 2, minutes: 60)])
    #expect(detail.hours.last == LoggedTotal(minutes: 45, days: 1))
  }

  @Test func anotherLinesMinutesAreNotThisLines() throws {
    var world = W()
    let violin = world.line("violin")
    let italian = world.line("italian")
    let detail = try detail(violin, world, [try entry(italian, 2026, 9, 29, minutes: 45)])
    #expect(detail.hours.allSatisfy { $0 == .zero })
  }

  // MARK: This month, workbook

  @Test func theMonthIsTheWorkbooksMinutesFromTheFirstThroughToday() throws {
    var world = W()
    let violin = world.line("violin")
    let detail = try detail(
      violin, world,
      [
        try entry(violin, 2026, 8, 31, minutes: 90),
        try entry(violin, 2026, 9, 1, minutes: 40),
        try entry(violin, 2026, 9, 30, minutes: 20),
        try entry(violin, 2026, 9, 15, minutes: 15, source: .timer),
      ])
    #expect(detail.monthHours == LoggedTotal(minutes: 60, days: 2))
  }

  /// PR #92 round 1, the owner's decision (a): on a day that holds a native entry and a
  /// workbook entry, the row counts the workbook's minutes and the day; the card counts the
  /// ledger's figure (native over the workbook, ADR-0016).
  @Test func theMonthIsTheWorkbooksOwnMinutesAndTheCardTheLedgers() throws {
    var world = W()
    let violin = world.line("violin")
    let detail = try detail(
      violin, world,
      [
        try entry(violin, 2026, 9, 29, minutes: 60),
        try entry(violin, 2026, 9, 29, minutes: 30, source: .timer),
      ])
    #expect(detail.monthHours == LoggedTotal(minutes: 60, days: 1))
    #expect(detail.hours.last == LoggedTotal(minutes: 30, days: 1))
  }

  // MARK: This month, aTimeLogger and typed entries (U-9)

  /// An aTimeLogger entry at 09:00 of the day; the activity's name is invented.
  func logged(_ line: Line, _ y: Int, _ m: Int, _ d: Int, minutes: Int) throws -> TimeEntry {
    let day = try Self.day(y, m, d)
    let start = W.date(y, m, d, 9, 0)
    return try TimeEntry.validated(
      day: day,
      clock: ClockSpan(
        start: start, end: start.addingTimeInterval(Double(minutes) * 60), timeZone: W.timeZone),
      minutes: minutes, subject: .line(line.id), source: .atimelogger,
      sourceKey: SourceKey.atimelogger(
        day: day, start: TimeLogClock.start(start, in: W.timeZone), activity: "Activity A"))
  }

  func typed(
    _ line: Line, _ y: Int, _ m: Int, _ d: Int, minutes: Int, source: TimeEntrySource = .manual
  ) throws -> TimeEntry {
    try TimeEntry.validated(
      day: Self.day(y, m, d), clock: nil, minutes: minutes, subject: .line(line.id),
      source: source, activity: "Activity B")
  }

  @Test func aSourcesTotalCountsOnlyThoseSourcesStoredMinutes() throws {
    var world = W()
    let violin = world.line("violin")
    let italian = world.line("italian")
    let logged = LoggedTime(entries: [
      try entry(violin, 2026, 9, 28, minutes: 40),
      try logged(violin, 2026, 9, 28, minutes: 30),
      try logged(violin, 2026, 9, 29, minutes: 20),
      try typed(violin, 2026, 9, 29, minutes: 15),
      try typed(violin, 2026, 9, 30, minutes: 10, source: .dictation),
      try logged(italian, 2026, 9, 29, minutes: 50),
      try logged(violin, 2026, 10, 1, minutes: 45),
    ])
    let days = try Self.day(2026, 9, 28)...Self.day(2026, 9, 30)
    #expect(
      logged.sourceTotal(violin.id, [.atimelogger], in: days) == LoggedTotal(minutes: 50, days: 2))
    #expect(
      logged.sourceTotal(violin.id, TimeEntrySource.typed, in: days)
        == LoggedTotal(minutes: 25, days: 2))
    let workbook = logged.workbookTotal(violin.id, in: days)
    #expect(logged.sourceTotal(violin.id, [.excel], in: days) == workbook)
    #expect(logged.sourceTotal(violin.id, [.timer], in: days) == .zero)
  }

  @Test func theMonthsOfATimeLoggerAndTypedEntriesRunFromTheFirstThroughToday() throws {
    var world = W()
    let violin = world.line("violin")
    let detail = try detail(
      violin, world,
      [
        try logged(violin, 2026, 8, 31, minutes: 90),
        try logged(violin, 2026, 9, 1, minutes: 40),
        try logged(violin, 2026, 9, 30, minutes: 20),
        try typed(violin, 2026, 9, 2, minutes: 15),
        try typed(violin, 2026, 9, 3, minutes: 5, source: .dictation),
        try typed(violin, 2026, 10, 1, minutes: 60),
        try entry(violin, 2026, 9, 30, minutes: 25),
      ])
    #expect(detail.monthTimeLog == LoggedTotal(minutes: 60, days: 2))
    #expect(detail.monthTyped == LoggedTotal(minutes: 20, days: 2))
    // The workbook's row counts its own day, the ledger's native figure notwithstanding.
    #expect(detail.monthHours == LoggedTotal(minutes: 25, days: 1))
  }

  @Test func aMonthWithNoEntryOfTheSourceIsZero() throws {
    var world = W()
    let violin = world.line("violin")
    let detail = try detail(violin, world, [try entry(violin, 2026, 9, 30, minutes: 25)])
    #expect(detail.monthTimeLog == .zero)
    #expect(detail.monthTyped == .zero)
  }

  // MARK: Budget note

  @Test func theBudgetNoteIsTheNoteTheWorkspaceNames() throws {
    var world = W()
    let violin = world.line("violin")
    let budget = world.note("Strategy/Budget.md", type: "strategic")
    world.workspace.budgetNoteID = budget.id
    #expect(try detail(violin, world).budgetNote == budget)
  }

  @Test func anUnknownOrRemovedBudgetNoteIsNone() throws {
    var world = W()
    let violin = world.line("violin")
    world.note("Strategy/Budget.md")
    #expect(try detail(violin, world).budgetNote == nil)
    world.workspace.budgetNoteID = NoteID.generate()
    #expect(try detail(violin, world).budgetNote == nil)
  }

  // MARK: OmniFocus binding

  @Test func theBindingListsFoldersThenProjectsThenTags() throws {
    var world = W()
    let violin = world.line(
      "violin", rules: LineTaskRules(tags: ["bow"], folders: ["Music"], projects: ["Etudes"]))
    let binding = try detail(violin, world).binding
    #expect(binding.map(\.kind) == [.folder, .project, .tag])
    #expect(binding.map(\.name) == ["Music", "Etudes", "bow"])
    #expect(binding.allSatisfy { $0.project == nil && $0.claimedBy == nil })
  }

  @Test func aProjectRuleOpensTheLinesOpenProjectOfThatTitleFirst() throws {
    var world = W()
    let violin = world.line("violin", rules: LineTaskRules(projects: ["Etudes", "Scales"]))
    let italian = world.line("italian")
    world.project("Etudes", line: .line(violin.id), status: .done)
    let open = world.project("Etudes", line: .line(violin.id), status: .onHold)
    world.project("Etudes", line: .line(violin.id))
    let done = world.project("Scales", line: .line(violin.id), status: .dropped)
    world.project("Scales", line: .line(italian.id))
    let binding = try detail(violin, world).binding
    #expect(binding.map(\.project) == [open.id, done.id])
  }

  @Test func aProjectRuleWithNoProjectOfThisLineHasNone() throws {
    var world = W()
    let violin = world.line("violin", rules: LineTaskRules(projects: ["Etudes"]))
    let italian = world.line("italian")
    world.project("Etudes", line: .line(italian.id))
    #expect(try detail(violin, world).binding.map(\.project) == [nil])
  }

  @Test func aRuleAnotherLineClaimedNamesThatLine() throws {
    var world = W()
    let violin = world.line("violin", rules: LineTaskRules(tags: ["bow", "strings"]))
    world.line("cello", rules: LineTaskRules(tags: ["strings"]))
    world.workspace.issues = [
      .ruleClaimedTwice(rule: "tag strings", kept: "cello", ignored: "violin"),
      .ruleClaimedTwice(rule: "tag bow", kept: "violin", ignored: "viola"),
    ]
    let binding = try detail(violin, world).binding
    #expect(binding.map(\.claimedBy) == [nil, LineKey("cello")])
  }

  /// Every kind of rule, with the issues `LineMapper` itself raises, so the rule names cannot
  /// drift apart (PR #92 round 1).
  @Test func aClaimedRuleOfEveryKindNamesTheLineThatKeptIt() throws {
    var world = W()
    let rules = LineTaskRules(tags: ["bow"], folders: ["Music"], projects: ["Etudes"])
    world.line("cello", rules: rules)
    let violin = world.line("violin", rules: rules)
    world.workspace.issues = LineMapper(lines: world.workspace.lines).issues
    let binding = try detail(violin, world).binding
    #expect(binding.map(\.kind) == [.folder, .project, .tag])
    #expect(binding.allSatisfy { $0.claimedBy == "cello" })
  }
}

/// `TimeLogMapping.activities(for:)` (U-9): what the line's aTimeLogger section lists. The
/// activities' names are invented.
@Suite struct TimeLogActivitiesTests {
  @Test func theLinesActivitiesComeInTheFilesOrder() throws {
    let from = try #require(LocalDay(year: 2031, month: 1, day: 1))
    let mapping = try TimeLogMapping.validated(
      from: from, timeZone: TestWorld.timeZone,
      rules: [
        TimeLogRule(activity: "Activity D", target: .line("violin"), also: [], background: false),
        TimeLogRule(activity: "Activity B", target: .line("violin"), also: [], background: false),
        TimeLogRule(activity: "Activity E", target: .line("cello"), also: [], background: false),
        TimeLogRule(activity: "Activity A", target: .lifeOps("sleep"), also: [], background: false),
        TimeLogRule(activity: "Activity C", target: .line("violin"), also: [], background: false),
        TimeLogRule(activity: "Activity F", target: .ignore, also: [], background: false),
        TimeLogRule(activity: "Activity G", target: .line("violin"), also: [], background: false),
      ])
    #expect(
      mapping.activities(for: "violin") == ["Activity D", "Activity B", "Activity C", "Activity G"])
    #expect(mapping.activities(for: "cello") == ["Activity E"])
    #expect(mapping.activities(for: "italian").isEmpty)
  }
}

/// `WorkbookMapping.rules(for:in:)` (U-4): what the line's Hours workbook row lists.
@Suite struct LineMappingRulesTests {
  let markers = WorkbookMarkers(
    context: "📝", totals: "TOTAL", indicators: ["SIGNALS"], sections: ["🌳 CRAFT"])
  let may = CalendarMonth(year: 2031, month: 5)!
  let june = CalendarMonth(year: 2031, month: 6)!
  let july = CalendarMonth(year: 2031, month: 7)!
  let august = CalendarMonth(year: 2031, month: 8)!

  func mapping(_ versions: [WorkbookMappingVersion]) throws -> WorkbookMapping {
    try WorkbookMapping.validated(markers: markers, versions: versions)
  }

  @Test func noVersionForTheMonthGivesNone() throws {
    let mapping = try mapping([
      WorkbookMappingVersion(
        from: june, groups: [WorkbookGroupRule(group: "Music", target: .line("violin"))], items: [])
    ])
    #expect(mapping.rules(for: "violin", in: may) == nil)
  }

  @Test func theMonthsVersionInheritsTheRulesBeforeIt() throws {
    let music = WorkbookGroupRule(group: "Music", target: .line("violin"))
    let bowing = WorkbookItemRule(item: "Bowing", group: "Drills", target: .line("violin"))
    let mapping = try mapping([
      WorkbookMappingVersion(from: june, groups: [music], items: []),
      WorkbookMappingVersion(from: july, groups: [], items: [bowing]),
    ])
    #expect(
      mapping.rules(for: "violin", in: august)
        == LineMappingRules(from: july, groups: [music], items: [bowing]))
    #expect(
      mapping.rules(for: "violin", in: june)
        == LineMappingRules(from: june, groups: [music], items: []))
  }

  @Test func aLaterRuleOfTheSameScopeReplacesTheEarlierOne() throws {
    let mapping = try mapping([
      WorkbookMappingVersion(
        from: june,
        groups: [
          WorkbookGroupRule(group: "Music", target: .line("violin")),
          WorkbookGroupRule(group: "Strings", target: .line("violin")),
        ], items: []),
      // Matched as the file is: whitespace and the variation selector do not make a new scope.
      WorkbookMappingVersion(
        from: july, groups: [WorkbookGroupRule(group: " Music ", target: .line("piano"))],
        items: []),
    ])
    let rules = try #require(mapping.rules(for: "violin", in: july))
    #expect(rules.groups.map(\.group) == ["Strings"])
    #expect(mapping.rules(for: "piano", in: july)?.groups.map(\.group) == [" Music "])
  }

  @Test func otherTargetsAreLeftOut() throws {
    let section = WorkbookGroupRule(group: "Etudes", section: "🌳 CRAFT", target: .line("violin"))
    let mapping = try mapping([
      WorkbookMappingVersion(
        from: june,
        groups: [
          section, WorkbookGroupRule(group: "Home", target: .lifeOps(nil)),
          WorkbookGroupRule(group: "Misc", target: .ignore),
        ],
        items: [WorkbookItemRule(item: "Tuning", target: .line("cello"))])
    ])
    #expect(
      mapping.rules(for: "violin", in: june)
        == LineMappingRules(from: june, groups: [section], items: []))
  }

  @Test func aLineWithNoRuleInTheMonthGetsAnEmptyList() throws {
    let mapping = try mapping([
      WorkbookMappingVersion(
        from: june, groups: [WorkbookGroupRule(group: "Music", target: .line("violin"))], items: [])
    ])
    #expect(
      mapping.rules(for: "italian", in: june)
        == LineMappingRules(from: june, groups: [], items: []))
  }
}
