import Foundation
import Testing

@testable import MoonShineCore

/// U-3 (owner, 2026-12-07): a line is quiet only when, for the same 14 days, it has neither a
/// completion nor a logged minute; its last activity is the later of the two. Invented entries.
@Suite struct LoggedTimeTests {
  typealias W = TestWorld
  /// Wednesday of ISO week 40.
  let now = W.date(2026, 9, 30)

  static func day(_ y: Int, _ m: Int, _ d: Int) throws -> LocalDay {
    try #require(LocalDay(year: y, month: m, day: d))
  }

  func workbook(
    _ subject: TimeSubject, _ y: Int, _ m: Int, _ d: Int, minutes: Int = 45,
    item: String = "Practice"
  ) throws -> TimeEntry {
    let day = try Self.day(y, m, d)
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: item))
  }

  func entry(
    _ subject: TimeSubject, _ y: Int, _ m: Int, _ d: Int, minutes: Int, source: TimeEntrySource
  ) throws -> TimeEntry {
    try TimeEntry.validated(
      day: try Self.day(y, m, d), clock: nil, minutes: minutes, subject: subject, source: source)
  }

  func overview(_ world: W, _ entries: [TimeEntry], at now: Date? = nil) -> Overview {
    Overview(
      workspace: world.workspace, now: now ?? self.now, logged: LoggedTime(entries: entries))
  }

  func row(_ key: LineKey, _ overview: Overview) throws -> LineActivity {
    let rows = overview.lines().tiers.flatMap(\.rows)
    return try #require(rows.first { $0.line.key == key }).activity
  }

  func quiet(_ line: Line, _ overview: Overview) -> QuietLine? {
    overview.today().quietLines.first { $0.line.id == line.id }
  }

  // MARK: The rule

  @Test func aLineWithLoggedTimeAndNoCompletionIsNeitherQuietNorWithoutActivity() throws {
    var world = W()
    let violin = world.line("violin")
    let shown = overview(world, [try workbook(.line(violin.id), 2026, 9, 27)])
    #expect(quiet(violin, shown) == nil)
    let activity = try row("violin", shown)
    #expect(activity.last == .daysAgo(3))
    let logged = LoggedDay(day: try Self.day(2026, 9, 27), minutes: 45, side: .workbook)
    #expect(activity.lastEvent == .logged(logged))
  }

  @Test func theLaterOfTheLastCompletionAndTheLastLoggedDayCounts() throws {
    var world = W()
    let italian = world.line("italian")
    world.task("Lesson", line: .line(italian.id), completed: W.date(2026, 8, 21))
    let older = overview(world, [try workbook(.line(italian.id), 2026, 9, 10, minutes: 90)])
    let logged = LoggedDay(day: try Self.day(2026, 9, 10), minutes: 90, side: .workbook)
    #expect(quiet(italian, older)?.reason == .quiet(days: 20, last: .logged(logged)))
    #expect(try row("italian", older).last == .quiet(days: 20))

    let recent = overview(world, [try workbook(.line(italian.id), 2026, 9, 20)])
    #expect(quiet(italian, recent) == nil)
    #expect(try row("italian", recent).last == .daysAgo(10))
  }

  @Test func aCompletionLaterThanTheLoggedDayIsTheLastActivity() throws {
    var world = W()
    let violin = world.line("violin")
    let etude = world.task("Etude", line: .line(violin.id), completed: W.date(2026, 9, 28))
    let shown = overview(world, [try workbook(.line(violin.id), 2026, 9, 1)])
    #expect(try row("violin", shown).last == .daysAgo(2))
    #expect(
      try row("violin", shown).lastEvent == .completed(etude, on: try Self.day(2026, 9, 28)))
  }

  @Test func onTheSameDayTheCompletionIsNamed() throws {
    var world = W()
    let violin = world.line("violin")
    let etude = world.task("Etude", line: .line(violin.id), completed: W.date(2026, 9, 27, 9))
    let shown = overview(world, [try workbook(.line(violin.id), 2026, 9, 27)])
    #expect(
      try row("violin", shown).lastEvent == .completed(etude, on: try Self.day(2026, 9, 27)))
    #expect(try row("violin", shown).last == .daysAgo(3))
  }

  @Test func aDayAfterTodayIsNoActivityYet() throws {
    var world = W()
    let violin = world.line("violin")
    let shown = overview(world, [try workbook(.line(violin.id), 2026, 10, 1)])
    #expect(quiet(violin, shown)?.reason == .noActivity(since: nil))
    #expect(try row("violin", shown).last == .noCompletions(since: nil))
    #expect(try row("violin", shown).lastEvent == nil)
    // From that day on it counts; in the app the day change reads the entries again (PR #90
    // round 1: the last read ended at the old day).
    let next = overview(
      world, [try workbook(.line(violin.id), 2026, 10, 1)], at: W.date(2026, 10, 1))
    #expect(try row("violin", next).last == .today)
  }

  @Test func lifeOpsAndUnmappedMinutesAreNoLinesActivity() throws {
    var world = W()
    let violin = world.line("violin")
    let shown = overview(
      world,
      [
        try workbook(.lifeOps("house"), 2026, 9, 29),
        try workbook(.lifeOps(nil), 2026, 9, 29, item: "Other"),
        try workbook(.unmapped, 2026, 9, 29, item: "Unmapped"),
      ])
    #expect(quiet(violin, shown)?.reason == .noActivity(since: nil))
    #expect(try row("violin", shown).last == .noCompletions(since: nil))
    // Life ops' own row reads its completions only.
    #expect(shown.lines().lifeOps.last == .noCompletions(since: nil))
    #expect(shown.lines().lifeOps.lastEvent == nil)
  }

  @Test func anEstimateIsNoLoggedTime() throws {
    var world = W()
    let violin = world.line("violin")
    let estimate = try entry(
      .line(violin.id), 2026, 9, 29, minutes: 30, source: .omnifocusEstimate)
    let shown = overview(world, [estimate])
    #expect(try row("violin", shown).last == .noCompletions(since: nil))
  }

  @Test func aFoundationLineWithLoggedTimeHasNoNoActivityCard() throws {
    var world = W()
    let core = world.line("core", foundation: true)
    let shown = overview(world, [try workbook(.line(core.id), 2026, 9, 1)])
    #expect(quiet(core, shown) == nil)
    #expect(try row("core", shown).last == .daysAgo(29))
  }

  @Test func aPausedLineShowsTheLaterDay() throws {
    var world = W()
    let calligraphy = world.line("calligraphy", state: .paused)
    world.task("Strokes", line: .line(calligraphy.id), completed: W.date(2026, 7, 14))
    let shown = overview(world, [try workbook(.line(calligraphy.id), 2026, 8, 2)])
    #expect(try row("calligraphy", shown).last == .paused(last: try Self.day(2026, 8, 2)))
    #expect(shown.today().pausedLines.map(\.id) == [calligraphy.id])
  }

  @Test func theLedgersShownSideNamesADayWithBothSides() throws {
    var world = W()
    let violin = world.line("violin")
    let shown = overview(
      world,
      [
        try workbook(.line(violin.id), 2026, 9, 27, minutes: 90),
        try entry(.line(violin.id), 2026, 9, 27, minutes: 30, source: .timer),
      ])
    let logged = LoggedDay(day: try Self.day(2026, 9, 27), minutes: 30, side: .native)
    #expect(try row("violin", shown).lastEvent == .logged(logged))
  }

  /// Owner, 2026-12-07 (finding 5): a day is a label in the workbook, not an instant. Samoa
  /// skipped 2011-12-30; a row on it counts as that calendar day.
  @Test func aDayTheZoneSkippedCountsAsItsCalendarDay() throws {
    let apia = try #require(TimeZone(identifier: "Pacific/Apia"))
    var world = W()
    world.workspace.timeZone = apia
    let violin = world.line("violin")
    var calendar = Calendar.iso8601(in: apia)
    calendar.timeZone = apia
    let now = try #require(
      calendar.date(from: DateComponents(year: 2012, month: 1, day: 5, hour: 12)))
    let skipped = try Self.day(2011, 12, 30)
    #expect(skipped.interval(in: apia) == nil)
    let shown = overview(world, [try workbook(.line(violin.id), 2011, 12, 30)], at: now)
    #expect(try row("violin", shown).last == .daysAgo(6))
    #expect(
      try row("violin", shown).lastEvent
        == .logged(LoggedDay(day: skipped, minutes: 45, side: .workbook)))
  }

  /// Today, Lines, Line detail and Week read one rule.
  @Test func lineDetailAndWeekReadTheValueLinesShows() throws {
    var world = W()
    let violin = world.line("violin")
    let japanese = world.line("japanese")
    world.workspace.completedSince = W.date(2026, 7, 6, 0)
    let shown = overview(world, [try workbook(.line(violin.id), 2026, 9, 27)])
    let detail = try #require(shown.lineDetail(violin.id))
    #expect(detail.last == .daysAgo(3))
    #expect(detail.lastEvent == (try row("violin", shown)).lastEvent)
    let header = shown.week().header
    let cell = try #require(header.first { $0.line == .line(violin.id) })
    #expect(!cell.hasRhythm && !cell.hasProgress)
    #expect(cell.last == .daysAgo(3))
    #expect(cell.lastEvent == detail.lastEvent)
    let none = try #require(header.first { $0.line == .line(japanese.id) })
    #expect(none.last == .noCompletions(since: W.date(2026, 7, 6, 0)))
    // Another week shows the same last activity: it is the store's, as of now.
    let next = shown.week(containing: W.date(2026, 10, 7))
    #expect(next.header.first { $0.line == .line(violin.id) }?.last == .daysAgo(3))
  }

  // MARK: LoggedTime

  @Test func lastIsTheLatestDayOnOrBefore() throws {
    var world = W()
    let violin = world.line("violin")
    let logged = LoggedTime(entries: [
      try workbook(.line(violin.id), 2026, 9, 20),
      try workbook(.line(violin.id), 2026, 9, 5),
      try workbook(.line(violin.id), 2026, 9, 25, minutes: 15),
      try workbook(.line(violin.id), 2026, 9, 25, minutes: 20, item: "Scales"),
    ])
    #expect(
      logged.last(violin.id, onOrBefore: try Self.day(2026, 9, 30))
        == LoggedDay(day: try Self.day(2026, 9, 25), minutes: 35, side: .workbook))
    #expect(
      logged.last(violin.id, onOrBefore: try Self.day(2026, 9, 24))?.day
        == (try Self.day(2026, 9, 20)))
    #expect(logged.last(violin.id, onOrBefore: try Self.day(2026, 9, 4)) == nil)
    #expect(LoggedTime.none.last(violin.id, onOrBefore: try Self.day(2026, 9, 30)) == nil)
  }

  /// Finding 4: a bounded read that holds every day the no-activity text names; from R1-Y (C1)
  /// it starts no later than 1 January of last year, so January's year review is whole.
  @Test func theReadRunsFromTheKnownStartOrLastYearsFirstDayThroughToday() throws {
    var world = W()
    let today = try Self.day(2026, 9, 30)
    let yearBack = try Self.day(2025, 1, 1)
    #expect(LoggedTime.readDays(workspace: world.workspace, now: now) == yearBack...today)
    #expect(
      LoggedTime.readDays(workspace: world.workspace, now: W.date(2027, 1, 10))?.lowerBound
        == (try Self.day(2026, 1, 1)))
    world.workspace.completedSince = W.date(2026, 7, 6, 0)
    #expect(LoggedTime.readDays(workspace: world.workspace, now: now) == yearBack...today)
    world.workspace.completedSince = W.date(2024, 3, 4, 0)
    #expect(
      LoggedTime.readDays(workspace: world.workspace, now: now)
        == (try Self.day(2024, 3, 4))...today)
    // A kept completion before the window moves the start too (`Overview.knownSince`).
    let violin = world.line("violin")
    world.task("Old", line: .line(violin.id), completed: W.date(2023, 11, 2))
    #expect(
      LoggedTime.readDays(workspace: world.workspace, now: now)
        == (try Self.day(2023, 11, 2))...today)
    // Today is the workspace zone's: just after midnight in Moscow.
    #expect(
      LoggedTime.readDays(workspace: W().workspace, now: W.date(2026, 10, 1, 0, 10))?.upperBound
        == (try Self.day(2026, 10, 1)))
  }

  @Test func localDayArithmeticIsOnTheLabels() throws {
    let day = try Self.day(2026, 12, 30)
    #expect(day.adding(days: 3) == (try Self.day(2027, 1, 2)))
    #expect(day.adding(days: -365) == (try Self.day(2025, 12, 30)))
    #expect(day.days(to: try Self.day(2027, 1, 2)) == 3)
    #expect((try Self.day(2027, 1, 2)).days(to: day) == -3)
    #expect((try Self.day(9999, 12, 31)).adding(days: 1) == nil)
    #expect((try Self.day(1, 1, 1)).adding(days: -1) == nil)
  }
}
