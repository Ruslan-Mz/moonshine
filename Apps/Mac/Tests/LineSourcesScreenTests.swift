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
