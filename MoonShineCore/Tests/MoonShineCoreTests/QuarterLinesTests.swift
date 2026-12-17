import Foundation
import Testing

@testable import MoonShineCore

/// Section 2 of the quarterly review (R1c): each line's weeks, sessions and tasks inside the
/// quarter, the days its sessions are known on, and its one fact. Moscow time; invented data.
@Suite struct QuarterLinesTests {
  let calendar = TestWorld.calendar
  let q3 = ReviewPeriod.quarter(year: 2026, quarter: 3)

  func day(_ m: Int, _ d: Int) -> LocalDay { LocalDay(year: 2026, month: m, day: d)! }

  /// Noon on the Wednesday of ISO week `week` of 2026 (W28 starts Mon 6 Jul).
  func midweek(_ week: Int) -> Date {
    calendar.date(byAdding: .day, value: 7 * (week - 28) + 2, to: TestWorld.date(2026, 7, 6))!
  }

  func lines(
    _ world: TestWorld, now: Date, period: ReviewPeriod? = nil
  ) -> [LineKey: QuarterLine] {
    let lines = Overview(workspace: world.workspace, now: now).review(of: period ?? q3).lines
    return Dictionary(uniqueKeysWithValues: lines.map { ($0.line.key, $0) })
  }

  // MARK: Counts

  /// Inside the quarter in the workspace's zone: 23:30 Moscow on 30 Sep is Q3 (20:30 UTC), 00:30
  /// on 1 Oct is Q4 (21:30 UTC on 30 Sep). A session counts on its first completion.
  @Test func countsAreTheQuartersInTheWorkspaceZone() {
    var world = TestWorld()
    let violin = world.line("violin")
    world.session("Scales", line: .line(violin.id), at: TestWorld.date(2026, 9, 30, 23, 30))
    world.session("Scales", line: .line(violin.id), at: TestWorld.date(2026, 10, 1, 0, 30))
    world.task("Book", line: .line(violin.id), completed: TestWorld.date(2026, 6, 30, 23, 30))
    world.task("Read", line: .line(violin.id), completed: TestWorld.date(2026, 7, 1, 0, 30))
    // One session whose two occurrences straddle 1 Jul counts on 30 Jun, in Q2.
    let first = world.session("Etude", line: .line(violin.id), at: TestWorld.date(2026, 6, 30))
    world.session(
      "Etude, part 2", line: .line(violin.id), at: TestWorld.date(2026, 7, 1), parent: first.id)
    let row = lines(world, now: TestWorld.date(2026, 12, 10))["violin"]
    #expect(row?.sessions == 1)
    #expect(row?.tasks == 1)
    #expect(row?.weeks.last?.counts == WeekCounts(rhythm: 1, progress: 0))
  }

  /// One week per ISO week meeting the quarter: the boundary weeks partial, the weeks after
  /// today future, the weeks before `knownSince`'s Monday unknown.
  @Test func theWeeksArePartialFutureAndKnown() {
    var world = TestWorld()
    world.line("violin")
    // 22 Jul is a Wednesday: known from Mon 20 Jul, W30.
    world.workspace.completedSince = TestWorld.date(2026, 7, 22)
    let row = lines(world, now: TestWorld.date(2026, 9, 15))["violin"]
    let weeks = row?.weeks ?? []
    #expect(weeks.count == 14)
    #expect(weeks.map(\.isPartial) == [true] + Array(repeating: false, count: 12) + [true])
    #expect(weeks.filter(\.isKnown).first?.week == ISOWeek(year: 2026, week: 30))
    #expect(weeks.filter { !$0.isKnown }.count == 3)
    // 15 Sep is in W38: W39 and W40 start after it.
    #expect(weeks.filter(\.isFuture).map(\.week.week) == [39, 40])
    // From Mon 20 Jul to Tue 15 Sep: 58 days.
    #expect(row?.sessionDays == 58)
  }

  /// With no window start known the whole quarter is known, to its end or today.
  @Test func theSessionDaysRunToTheEarlierOfTheEndAndToday() {
    var world = TestWorld()
    world.line("violin")
    #expect(lines(world, now: TestWorld.date(2026, 12, 10))["violin"]?.sessionDays == 92)
    #expect(lines(world, now: TestWorld.date(2026, 7, 3))["violin"]?.sessionDays == 3)
    world.workspace.completedSince = TestWorld.date(2026, 10, 5)
    #expect(lines(world, now: TestWorld.date(2026, 12, 10))["violin"]?.sessionDays == 0)
  }

  // MARK: Facts

  /// Paused first, with its last activity if any; then no activity in the quarter, whatever the
  /// provider's window start; then quiet, for active lines that are not foundation only.
  @Test func theFactsComeInOrder() {
    var world = TestWorld()
    let calligraphy = world.line("calligraphy", state: .paused)
    world.line("rest", state: .paused)
    world.line("japanese")
    let italian = world.line("italian")
    let piano = world.line("piano", state: .maintenance)
    let core = world.line("core", foundation: true)
    for line in [calligraphy, italian, piano, core] {
      world.task("Done", line: .line(line.id), completed: TestWorld.date(2026, 9, 2))
    }
    let now = TestWorld.date(2026, 10, 2)
    var rows = lines(world, now: now)
    #expect(rows["calligraphy"]?.fact == .paused(last: day(9, 2)))
    #expect(rows["rest"]?.fact == .paused(last: nil))
    #expect(rows["japanese"]?.fact == .noActivity)
    #expect(rows["italian"]?.fact == .quietSince(day(9, 2)))
    #expect(rows["piano"]?.fact == nil)
    #expect(rows["core"]?.fact == nil)
    world.workspace.completedSince = TestWorld.date(2026, 7, 6)
    rows = lines(world, now: now)
    #expect(rows["japanese"]?.fact == .noActivity)
  }

  /// No activity is bounded as quiet is: a line first active on 1 Oct has none in Q3, and some
  /// in Q4 (PR #105 round 1).
  @Test func noActivityIsCountedToTheQuartersEnd() {
    var world = TestWorld()
    let japanese = world.line("japanese")
    world.task("Kana", line: .line(japanese.id), completed: TestWorld.date(2026, 10, 1))
    let now = TestWorld.date(2026, 12, 10)
    #expect(lines(world, now: now)["japanese"]?.fact == .noActivity)
    let q4 = ReviewPeriod.quarter(year: 2026, quarter: 4)
    #expect(lines(world, now: now, period: q4)["japanese"]?.fact != .noActivity)
  }

  /// No activity needs a known day in the quarter: none when the store starts after it, and
  /// `no activity in Q3` from its last week on (PR #105 round 2).
  @Test func noActivityNeedsAKnownDay() {
    var world = TestWorld()
    world.line("japanese")
    let now = TestWorld.date(2026, 12, 10)
    world.workspace.completedSince = TestWorld.date(2026, 10, 5)
    #expect(lines(world, now: now)["japanese"]?.fact == nil)
    // Thu 1 Oct: its week starts on Mon 28 Sep, inside Q3.
    world.workspace.completedSince = TestWorld.date(2026, 10, 1)
    #expect(lines(world, now: now)["japanese"]?.fact == .noActivity)
  }

  /// Sessions per whole, known, past week; the latest run of two or more below half the median.
  func sessions(_ world: inout TestWorld, _ key: LineKey, _ perWeek: [Int: Int]) {
    let line = world.line(key)
    for (week, count) in perWeek {
      for index in 0..<count {
        world.session(
          "Practice", line: .line(line.id),
          at: midweek(week).addingTimeInterval(Double(index) * 3600))
      }
    }
  }

  @Test func fewerSessionsIsTheLatestRunBelowHalfTheMedian() {
    var world = TestWorld()
    var usual = Dictionary(uniqueKeysWithValues: (28...39).map { ($0, 4) })
    // Two runs: W30–W31 and W35–W36; the latest is shown, back in W37.
    var twice = usual
    (twice[30], twice[31], twice[35], twice[36]) = (1, 1, 1, 0)
    sessions(&world, "twice", twice)
    // To the end: W38–W39, no week back.
    var toTheEnd = usual
    (toTheEnd[38], toTheEnd[39]) = (1, 1)
    sessions(&world, "end", toTheEnd)
    // One low week is no run.
    usual[33] = 0
    sessions(&world, "once", usual)
    // Tasks only: no median of sessions, no fact.
    let tasks = world.line("tasks")
    for week in 28...39 {
      world.task("Proof", line: .line(tasks.id), completed: midweek(week))
    }
    let rows = lines(world, now: TestWorld.date(2026, 12, 10))
    let w = { ISOWeek(year: 2026, week: $0) }
    #expect(rows["twice"]?.fact == .fewerSessions(from: w(35), to: w(36), back: w(37)))
    #expect(rows["end"]?.fact == .fewerSessions(from: w(38), to: w(39), back: nil))
    #expect(rows["once"]?.fact == nil)
    #expect(rows["tasks"]?.fact == nil)
  }

  /// A week that is partial, unknown or still running breaks a run, and never counts as back.
  @Test func onlyWholeKnownPastWeeksMakeARun() {
    var world = TestWorld()
    // Known from Mon 3 Aug (W32): W31 is unknown, so W31–W32 is one known week.
    world.workspace.completedSince = TestWorld.date(2026, 8, 5)
    var unknown = Dictionary(uniqueKeysWithValues: (32...39).map { ($0, 4) })
    unknown[31] = 0
    unknown[32] = 0
    sessions(&world, "unknown", unknown)
    // W39 low and the partial W40 low: one whole week, no run.
    var partial = Dictionary(uniqueKeysWithValues: (32...39).map { ($0, 4) })
    partial[39] = 0
    sessions(&world, "partial", partial)
    // A task on 29 Sep keeps it from reading quiet.
    world.task(
      "Note", line: .line(world.workspace.lines[1].id), completed: TestWorld.date(2026, 9, 29))
    let rows = lines(world, now: TestWorld.date(2026, 12, 10))
    #expect(rows["unknown"]?.fact == nil)
    #expect(rows["partial"]?.fact == nil)
  }

  /// The running week is not past: on Thu 24 Sep (W39) a low W38 and W39 is one past week.
  @Test func theRunningWeekIsNotPast() {
    var world = TestWorld()
    var low = Dictionary(uniqueKeysWithValues: (28...37).map { ($0, 4) })
    low[38] = 0
    sessions(&world, "running", low)
    world.task(
      "Note", line: .line(world.workspace.lines[0].id), completed: TestWorld.date(2026, 9, 23))
    #expect(lines(world, now: TestWorld.date(2026, 9, 24))["running"]?.fact == nil)
  }
}
