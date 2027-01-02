import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// U-4 (owner, 2026-12-09 and 2026-12-10): Line detail's Sources block and the progress card's
/// hours, as values. Every label, path and name is invented.
@Suite struct LineSourcesScreenTests {
  static let zone = TimeZone(identifier: "Europe/Moscow")!
  static let calendar = Calendar.iso8601(in: zone)
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")
  /// Wednesday of ISO week 40, 2026.
  static let now = calendar.date(from: DateComponents(year: 2026, month: 9, day: 30, hour: 12))!

  static func line(
    _ key: LineKey, emoji: String? = nil, budget: Double? = nil,
    rules: LineTaskRules = LineTaskRules()
  ) -> Line {
    Line(
      id: .generate(), refs: [], key: key, name: key.rawValue.capitalized, emoji: emoji,
      block: "Creative", state: .active, budgetHoursPerWeek: budget, parentLink: nil,
      taskRules: rules)
  }

  static func entry(_ line: Line, _ m: Int, _ d: Int, minutes: Int) throws -> TimeEntry {
    let day = try #require(LocalDay(year: 2026, month: m, day: d))
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: .line(line.id), source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Practice"))
  }

  static func screen(
    _ line: Line, _ workspace: Workspace, entries: [TimeEntry] = [],
    workbook: LineDetailScreen.WorkbookSource = .none
  ) throws -> LineDetailScreen {
    let overview = Overview(workspace: workspace, now: now, logged: LoggedTime(entries: entries))
    return try #require(LineDetailScreen(overview, line: line.id, workbook: workbook))
  }

  static func mapping(groups: [WorkbookGroupRule], items: [WorkbookItemRule] = []) throws
    -> WorkbookMapping
  {
    try WorkbookMapping.validated(
      markers: WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: ["SIGNALS"]),
      versions: [
        WorkbookMappingVersion(
          from: try #require(CalendarMonth(year: 2026, month: 1)), groups: groups, items: items)
      ])
  }

  // MARK: Obsidian

  @Test func theBudgetNoteIsNamedWithItsTitleAndPath() throws {
    let violin = Self.line("violin")
    let note = NoteRef(
      id: .generate(), refs: [], path: "Strategy/Budget.md", title: "Budget", type: "strategic",
      scale: nil, period: nil, parentLink: nil, lineKey: nil, status: nil)
    let known = Workspace(
      timeZone: Self.zone, lines: [violin], notes: [note], budgetNoteID: note.id)
    #expect(
      try Self.screen(violin, known).sources.budgetNote
        == .init(id: note.id, title: "Budget", path: "Strategy/Budget.md"))
    let unknown = Workspace(timeZone: Self.zone, lines: [violin], notes: [note])
    #expect(try Self.screen(violin, unknown).sources.budgetNote == nil)
  }

  // MARK: OmniFocus

  @Test func aClaimedRuleNamesTheLineThatTookIt() throws {
    let violin = Self.line("violin", rules: LineTaskRules(tags: ["strings"], folders: ["Music"]))
    let cello = Self.line("cello", emoji: "🎻")
    let workspace = Workspace(
      timeZone: Self.zone, lines: [violin, cello],
      issues: [.ruleClaimedTwice(rule: "tag strings", kept: "cello", ignored: "violin")])
    #expect(
      try Self.screen(violin, workspace).sources.binding == [
        .init(kind: .folder, name: "Music", project: nil, claimedBy: nil),
        .init(kind: .tag, name: "strings", project: nil, claimedBy: "🎻 Cello"),
      ])
  }

  // MARK: Hours workbook

  @Test func theRulesAreTheMonthsForThisLine() throws {
    let violin = Self.line("violin")
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let mapping = try Self.mapping(
      groups: [
        WorkbookGroupRule(group: "Music", target: .line("violin")),
        WorkbookGroupRule(group: "Home", target: .lifeOps(nil)),
      ],
      items: [WorkbookItemRule(item: "Bowing", group: "Drills", target: .line("violin"))])
    let screen = try Self.screen(
      violin, workspace, workbook: .init(mapping: .success(mapping), workbookChosen: true))
    #expect(
      screen.sources.rules
        == .rules([
          .init(kind: .group, label: "Music", within: nil),
          .init(kind: .item, label: "Bowing", within: "Drills"),
        ]))
  }

  @Test func noRuleNoMappingAndAnUnreadableMappingEachSayWhy() throws {
    let violin = Self.line("violin")
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let other = try Self.mapping(groups: [WorkbookGroupRule(group: "Home", target: .ignore)])
    func rules(_ source: LineDetailScreen.WorkbookSource) throws -> LineDetailScreen.Sources.Rules {
      try Self.screen(violin, workspace, workbook: source).sources.rules
    }
    #expect(try rules(.none) == .notBound)
    #expect(try rules(.init(mapping: .success(other), workbookChosen: true)) == .notBound)
    #expect(
      try rules(.init(mapping: .failure(.mappingMissing), workbookChosen: true))
        == .unavailable(.mappingMissing))
    #expect(
      try rules(.init(mapping: .failure(.mappingInvalid), workbookChosen: true))
        == .unavailable(.mappingInvalid))
  }

  /// The month's hours are stored facts: they stay whatever the mapping file says (owner 4).
  @Test func theMonthStaysWhenTheMappingCannotBeRead() throws {
    let violin = Self.line("violin")
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let entries = [
      try Self.entry(violin, 9, 1, minutes: 40), try Self.entry(violin, 9, 29, minutes: 50),
    ]
    let screen = try Self.screen(
      violin, workspace, entries: entries,
      workbook: .init(mapping: .failure(.mappingInvalid), workbookChosen: false))
    #expect(screen.sources.month == LoggedTotal(minutes: 90, days: 2))
    #expect(screen.sources.workbookNotChosen)
    #expect(try Self.screen(violin, workspace).sources.workbookNotChosen == false)
  }

  @Test func theMonthReadsInWords() {
    #expect(
      LineDetailFormat.logged(LoggedTotal(minutes: 890, days: 18), locale: Self.en)
        == "14 h 50 min · 18 days")
    #expect(
      LineDetailFormat.logged(LoggedTotal(minutes: 60, days: 1), locale: Self.en) == "1 h · 1 day")
    #expect(LineDetailFormat.logged(.zero, locale: Self.en) == "no logged time")
    #expect(
      LineDetailFormat.logged(LoggedTotal(minutes: 890, days: 18), locale: Self.ru)
        == "14 ч 50 мин · 18 дней")
  }

  // MARK: aTimeLogger and typed entries (U-9)

  static func timeLogMapping(from: LocalDay, _ rules: [TimeLogRule]) throws -> TimeLogMapping {
    try TimeLogMapping.validated(from: from, timeZone: zone, rules: rules)
  }

  static func day(_ y: Int, _ m: Int, _ d: Int) throws -> LocalDay {
    try #require(LocalDay(year: y, month: m, day: d))
  }

  static func logged(_ line: Line, _ m: Int, _ d: Int, minutes: Int) throws -> TimeEntry {
    let day = try day(2026, m, d)
    let start = calendar.date(from: DateComponents(year: 2026, month: m, day: d, hour: 9))!
    return try TimeEntry.validated(
      day: day,
      clock: ClockSpan(
        start: start, end: start.addingTimeInterval(Double(minutes) * 60), timeZone: zone),
      minutes: minutes, subject: .line(line.id), source: .atimelogger,
      sourceKey: SourceKey.atimelogger(
        day: day, start: SourceKey.Start(hour: 9, minute: 0), activity: "Activity A"))
  }

  static func typed(
    _ line: Line, _ m: Int, _ d: Int, minutes: Int, source: TimeEntrySource = .manual
  ) throws -> TimeEntry {
    try TimeEntry.validated(
      day: day(2026, m, d), clock: nil, minutes: minutes, subject: .line(line.id), source: source,
      activity: "Activity B")
  }

  static func source(
    _ mapping: Result<TimeLogMapping, TimeLogUnavailable>?, chosen: Bool = true
  ) -> LineDetailScreen.WorkbookSource {
    .init(
      mapping: nil, workbookChosen: true, timeLog: .init(mapping: mapping, folderChosen: chosen))
  }

  @Test func theLinesActivitiesAreListedInTheFilesOrder() throws {
    let violin = Self.line("violin")
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let mapping = try Self.timeLogMapping(
      from: Self.day(2026, 1, 1),
      [
        TimeLogRule(activity: "Activity C", target: .line("violin"), also: [], background: false),
        TimeLogRule(activity: "Activity D", target: .line("cello"), also: [], background: false),
        TimeLogRule(activity: "Activity A", target: .line("violin"), also: [], background: false),
      ])
    let sources = try Self.screen(violin, workspace, workbook: Self.source(.success(mapping)))
      .sources
    #expect(sources.timeLog == .activities(["Activity C", "Activity A"]))
    #expect(sources.timeLogFrom == nil)
    #expect(!sources.timeLogNotChosen)
  }

  /// Demo has no aTimeLogger section; Live says why its section lists nothing (critic finding 5).
  @Test func noSectionInDemoAndEveryLiveCaseSaysWhy() throws {
    let violin = Self.line("violin")
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let other = try Self.timeLogMapping(
      from: Self.day(2026, 1, 1),
      [TimeLogRule(activity: "Activity D", target: .line("cello"), also: [], background: false)])
    func sources(_ source: LineDetailScreen.WorkbookSource) throws -> LineDetailScreen.Sources {
      try Self.screen(violin, workspace, workbook: source).sources
    }
    let demo = try sources(.none)
    #expect(demo.timeLog == nil)
    #expect(!demo.timeLogNotChosen)
    #expect(try sources(Self.source(nil)).timeLog == .notBound)
    #expect(try sources(Self.source(.success(other))).timeLog == .notBound)
    #expect(
      try sources(Self.source(.failure(.mappingMissing))).timeLog
        == .unavailable(.mappingMissing))
    #expect(
      try sources(Self.source(.failure(.mappingInvalid))).timeLog
        == .unavailable(.mappingInvalid))
    #expect(try sources(Self.source(nil, chosen: false)).timeLogNotChosen)
  }

  @Test func eachSourcesMonthIsItsOwnAndTypedShowsOnlyWithMinutes() throws {
    let violin = Self.line("violin")
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let entries = [
      try Self.entry(violin, 9, 29, minutes: 50),
      try Self.logged(violin, 9, 29, minutes: 30),
      try Self.logged(violin, 9, 30, minutes: 20),
      try Self.typed(violin, 9, 2, minutes: 15),
      try Self.typed(violin, 9, 3, minutes: 5, source: .dictation),
    ]
    let sources = try Self.screen(
      violin, workspace, entries: entries, workbook: Self.source(nil)
    ).sources
    #expect(sources.month == LoggedTotal(minutes: 50, days: 1))
    #expect(sources.timeLogMonth == LoggedTotal(minutes: 50, days: 2))
    #expect(sources.typedMonth == LoggedTotal(minutes: 20, days: 2))
    let none = try Self.screen(
      violin, workspace, entries: [try Self.logged(violin, 9, 29, minutes: 30)],
      workbook: Self.source(nil)
    ).sources
    #expect(none.typedMonth == nil)
  }

  /// Owner, 2026-12-22, decision 2: each source's dates as one line, read from its mapping file.
  @Test func theWorkbooksLastDayAndATimeLoggersCutoverComeFromTheFiles() throws {
    let violin = Self.line("violin")
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let until = try Self.day(2031, 12, 31)
    let workbook = try WorkbookMapping.validated(
      markers: WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: ["SIGNALS"]),
      versions: [
        WorkbookMappingVersion(
          from: try #require(CalendarMonth(year: 2026, month: 1)),
          groups: [WorkbookGroupRule(group: "Music", target: .line("violin"))], items: [])
      ], until: until)
    func sources(from: LocalDay, workbook: WorkbookMapping) throws -> LineDetailScreen.Sources {
      let timeLog = try Self.timeLogMapping(from: from, [])
      return try Self.screen(
        violin, workspace,
        workbook: .init(
          mapping: .success(workbook), workbookChosen: true,
          timeLog: .init(mapping: .success(timeLog), folderChosen: true))
      ).sources
    }
    // Today is 30 September 2026.
    let later = try sources(from: Self.day(2032, 1, 1), workbook: workbook)
    #expect(later.workbookUntil == until)
    #expect(later.timeLogFrom == (try Self.day(2032, 1, 1)))
    #expect(try sources(from: Self.day(2026, 9, 15), workbook: workbook).timeLogFrom != nil)
    // The month's first day, or earlier: the line adds nothing.
    #expect(try sources(from: Self.day(2026, 9, 1), workbook: workbook).timeLogFrom == nil)
    let open = try Self.mapping(
      groups: [WorkbookGroupRule(group: "Music", target: .line("violin"))])
    #expect(try sources(from: Self.day(2026, 1, 1), workbook: open).workbookUntil == nil)
  }

  @Test func theDatesReadInEachLanguage() throws {
    let until = try Self.day(2031, 12, 31)
    let from = try Self.day(2032, 1, 1)
    #expect(LineDetailFormat.lastDay(until, locale: Self.en) == "last day 31 Dec 2031")
    #expect(LineDetailFormat.cutover(from, locale: Self.en) == "from 1 Jan 2032")
    #expect(LineDetailFormat.lastDay(until, locale: Self.ru) == "последний день — 31 дек. 2031")
    #expect(LineDetailFormat.cutover(from, locale: Self.ru) == "с 1 янв. 2032")
    // The locale's order, and its own punctuation; a year word after the year is left out
    // (PR #118 round 1).
    let day = { (id: String) in LineDetailFormat.mappingDay(until, locale: Locale(identifier: id)) }
    #expect(day("en_US") == "Dec 31, 2031")
    #expect(day("ja_JP") == "2031年12月31日")
    #expect(day("uk_UA").hasSuffix("2031"))
  }

  // MARK: Hours in the progress card

  @Test func theHoursStripShowsOnlyWithLoggedTimeInTheEightWeeks() throws {
    let violin = Self.line("violin", budget: 6)
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    #expect(try Self.screen(violin, workspace).hours == nil)
    let entries = [
      try Self.entry(violin, 9, 21, minutes: 30), try Self.entry(violin, 9, 29, minutes: 400),
    ]
    let hours = try #require(try Self.screen(violin, workspace, entries: entries).hours)
    #expect(hours.minutes == [0, 0, 0, 0, 0, 0, 30, 400])
    #expect(hours.days == [0, 0, 0, 0, 0, 0, 1, 1])
    #expect(hours.budgetMinutes == 360)
    #expect(hours.top == 400)
  }

  /// A budget of 0 is no budget, and the scale's top is never 0 (critic finding 3).
  @Test func aZeroBudgetIsNoBudgetAndTheTopIsAtLeastOne() throws {
    let violin = Self.line("violin", budget: 0)
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let hours = try #require(
      try Self.screen(violin, workspace, entries: [try Self.entry(violin, 9, 29, minutes: 20)])
        .hours)
    #expect(hours.budgetMinutes == nil)
    #expect(hours.top == 20)
    #expect(
      LineDetailScreen.Hours(minutes: [0, 0], days: [0, 0], budgetMinutes: nil).top == 1)
    #expect(
      LineDetailScreen.Hours(minutes: [20, 0], days: [1, 0], budgetMinutes: 360).top == 360)
  }

  // MARK: PR #92 round 1

  /// The Sources row's own key: a section is not a group in RU (Medium).
  @Test func aRulesGroupOrSectionReadsInEachLanguage() {
    #expect(LineDetailFormat.within("Drills", locale: Self.en) == "in Drills")
    #expect(LineDetailFormat.within("Drills", locale: Self.ru) == "в Drills")
  }

  /// VoiceOver's week is the label's own word, `Н40` in RU (Medium).
  @Test func theChartsVoiceOverValueNamesTheWeeksAsTheLabelsDo() {
    let hours = LineDetailScreen.Hours(minutes: [30, 400], days: [1, 5], budgetMinutes: nil)
    #expect(
      LineDetailFormat.chartValue(hours, tasks: [0, 1], weeks: [39, 40], locale: Self.en)
        == "W39: 30 min · 1 day; W40: 6 h 40 min · 5 days · 1 task")
    #expect(
      LineDetailFormat.chartValue(hours, tasks: [0, 1], weeks: [39, 40], locale: Self.ru)
        == "Н39: 30 мин · 1 день; Н40: 6 ч 40 мин · 5 дней · 1 задача")
  }

  /// A budget that rounds to no minute is no budget (Low).
  @Test func aBudgetUnderHalfAMinuteIsNoBudget() throws {
    let violin = Self.line("violin", budget: 0.005)
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let hours = try #require(
      try Self.screen(violin, workspace, entries: [try Self.entry(violin, 9, 29, minutes: 20)])
        .hours)
    #expect(hours.budgetMinutes == nil)
  }

  /// The month's version is the one in force at now, in the workspace's zone (Low).
  @Test func theRulesAreThoseOfTheVersionInForceThisMonth() throws {
    let violin = Self.line("violin")
    let workspace = Workspace(timeZone: Self.zone, lines: [violin])
    let mapping = try WorkbookMapping.validated(
      markers: WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: ["SIGNALS"]),
      versions: [
        WorkbookMappingVersion(
          from: try #require(CalendarMonth(year: 2026, month: 1)),
          groups: [WorkbookGroupRule(group: "Music", target: .line("violin"))], items: []),
        WorkbookMappingVersion(
          from: try #require(CalendarMonth(year: 2026, month: 10)),
          groups: [WorkbookGroupRule(group: "Music", target: .line("piano"))], items: []),
      ])
    let screen = try Self.screen(
      violin, workspace, workbook: .init(mapping: .success(mapping), workbookChosen: true))
    #expect(screen.sources.rules == .rules([.init(kind: .group, label: "Music", within: nil)]))
  }

  @Test func aWeekReadsItsHoursDaysAndTasks() {
    func hint(_ minutes: Int, _ days: Int, _ tasks: Int, _ locale: Locale = Self.en) -> String {
      LineDetailFormat.weekHint(minutes: minutes, days: days, tasks: tasks, locale: locale)
    }
    #expect(hint(400, 5, 1) == "6 h 40 min · 5 days · 1 task")
    #expect(hint(45, 1, 0) == "45 min · 1 day")
    #expect(hint(0, 0, 3) == "3 tasks")
    #expect(hint(0, 0, 0) == "0 tasks")
    #expect(hint(400, 5, 1, Self.ru) == "6 ч 40 мин · 5 дней · 1 задача")
    #expect(hint(120, 2, 3, Self.ru) == "2 ч · 2 дня · 3 задачи")
  }
}
