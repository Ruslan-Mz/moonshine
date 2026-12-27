import Foundation
import Testing

@testable import MoonShineCore

/// L-1: the week's account above Lines (`lines-2.md` § 1 The week, PR #127; the owner's decisions
/// of 2026-12-25). Invented lines, entries and numbers only.
@Suite struct WeekAccountTests {
  typealias W = TestWorld

  static let zone = TimeZone(identifier: "Europe/Riga") ?? .gmt

  static func day(_ m: Int, _ d: Int, _ y: Int = 2027) throws -> LocalDay {
    try #require(LocalDay(year: y, month: m, day: d))
  }

  /// `day` at `hour:minute` in Riga; `hour` 24 is the day's end.
  static func at(_ day: LocalDay, _ hour: Int, _ minute: Int = 0) throws -> Date {
    let interval = try #require(day.interval(in: zone))
    if hour == 24 { return interval.end }
    let calendar = Calendar.iso8601(in: zone)
    return try #require(
      calendar.date(
        from: DateComponents(
          year: day.year, month: day.month, day: day.day, hour: hour, minute: minute)))
  }

  /// A workbook cell.
  func book(_ subject: TimeSubject, _ day: LocalDay, _ minutes: Int, item: String = "Item")
    throws -> TimeEntry
  {
    try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: item))
  }

  /// A timer's interval, `from` and `to` as (hour, minute); 24 is the day's end.
  func timer(_ subject: TimeSubject, _ day: LocalDay, _ from: (Int, Int), _ to: (Int, Int))
    throws -> TimeEntry
  {
    let start = try Self.at(day, from.0, from.1)
    let end = try Self.at(day, to.0, to.1)
    return try TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: end, timeZone: Self.zone),
      minutes: Int(end.timeIntervalSince(start) / 60), subject: subject, source: .timer)
  }

  /// Typed minutes without clock times.
  func typed(_ subject: TimeSubject, _ day: LocalDay, _ minutes: Int) throws -> TimeEntry {
    try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: .manual)
  }

  /// One week's window, 1–7 March 2027, seen on Wednesday 10 March at noon, unless given.
  func account(
    _ entries: [TimeEntry], lines: [Line], window: ClosedRange<LocalDay>? = nil,
    now: Date? = nil
  ) throws -> WeekAccount {
    let window = try window ?? (Self.day(3, 1)...Self.day(3, 7))
    let now = try now ?? Self.at(Self.day(3, 10), 12)
    let today = try #require(LocalDay(containing: now, timeZone: Self.zone))
    return WeekAccount(
      entries: entries, lines: lines, window: window, readDays: try Self.day(1, 1, 2026)...today,
      now: now, timeZone: Self.zone)
  }

  /// Σ parts − in parallel = the days' minutes, on raw minutes.
  func holds(_ account: WeekAccount) throws -> Bool {
    let raw = try #require(account.raw)
    return raw.sleep + raw.linesTotal + raw.everythingElse - raw.inParallel == account.capacity
  }

  func minutes(_ account: WeekAccount, _ line: Line?) -> Int? {
    account.raw?.lines.first { $0.line == line?.id }?.minutes
  }

  // MARK: - 168 hours

  @Test func thePartsLessInParallelMakeTheWeekOnMixedSources() throws {
    var world = W()
    let ai = world.line("ai")
    let core = world.line("core")
    let mon = try Self.day(3, 1)
    let tue = try Self.day(3, 2)
    let wed = try Self.day(3, 3)
    let thu = try Self.day(3, 4)
    let entries = [
      try book(.lifeOps(.sleep), mon, 480), try book(.line(ai.id), mon, 120),
      try book(.lifeOps("cooking"), mon, 60),
      try timer(.lifeOps(.sleep), tue, (0, 0), (7, 0)),
      try timer(.line(ai.id), tue, (9, 0), (11, 0)),
      try timer(.line(core.id), tue, (10, 0), (11, 30)),
      try typed(.line(ai.id), wed, 45), try typed(.lifeOps(.leaks), wed, 30),
      try book(.unmapped, thu, 20),
    ]
    let account = try account(entries, lines: world.workspace.lines)
    #expect(account.mode == .average(try Self.day(3, 1)...Self.day(3, 7)))
    #expect(account.capacity == 7 * 1440)
    #expect(try holds(account))
    let raw = try #require(account.raw)
    #expect(raw.sleep == 900)
    #expect(raw.inParallel == 60)
    // Occupied: 660 on Monday, 420 + 150 on Tuesday, 75 on Wednesday, 20 on Thursday.
    #expect(raw.notTracked == 7 * 1440 - 1325)
    #expect(account.week == raw)
  }

  /// One subject on one day is never added twice; two subjects from two sources both count.
  @Test func aDayWithBothSourcesIsCountedOncePerSubject() throws {
    var world = W()
    let ai = world.line("ai")
    let core = world.line("core")
    let mon = try Self.day(3, 1)
    let tue = try Self.day(3, 2)
    let entries = [
      try book(.line(ai.id), mon, 120), try timer(.line(ai.id), mon, (9, 0), (10, 30)),
      try book(.line(core.id), mon, 60),
      try book(.line(ai.id), tue, 60), try timer(.line(ai.id), tue, (9, 0), (10, 0)),
    ]
    let account = try account(entries, lines: world.workspace.lines)
    #expect(minutes(account, ai) == 150)
    #expect(minutes(account, core) == 60)
    // The workbook's 120 and 60 on the native side's units are not occupied time.
    #expect(account.raw?.notTracked == 7 * 1440 - 210)
    #expect(account.raw?.inParallel == 0)
    #expect(try holds(account))
  }

  @Test func theWeekTheClockChangesStillMakes168Hours() throws {
    // Spring: 28 March 2027 has 23 hours in Riga.
    var spring: [TimeEntry] = []
    for day in 22...27 { spring.append(try book(.lifeOps(.sleep), try Self.day(3, day), 1440)) }
    spring.append(try timer(.lifeOps(.sleep), try Self.day(3, 28), (0, 0), (24, 0)))
    let short = try account(
      spring, lines: [], window: try Self.day(3, 22)...Self.day(3, 28),
      now: try Self.at(Self.day(3, 31), 12))
    #expect(short.capacity == 7 * 1440)
    #expect(short.raw?.notTracked == 60)
    #expect(short.raw?.inParallel == 0)
    #expect(try holds(short))

    // Autumn: 31 October 2027 has 25 hours; a clock past the days' minutes is in parallel.
    var autumn: [TimeEntry] = []
    for day in 25...30 { autumn.append(try book(.lifeOps(.sleep), try Self.day(10, day), 1440)) }
    let last = try Self.day(10, 31)
    autumn.append(try timer(.lifeOps(.sleep), last, (0, 0), (12, 0)))
    autumn.append(try timer(.lifeOps(.leaks), last, (12, 0), (24, 0)))
    let long = try account(
      autumn, lines: [], window: try Self.day(10, 25)...last, now: try Self.at(Self.day(11, 3), 12))
    #expect(long.raw?.notTracked == 0)
    #expect(long.raw?.inParallel == 60)
    #expect(try holds(long))
  }

  @Test func inParallelIsWhatTheClockRanTwice() throws {
    var world = W()
    let ai = world.line("ai")
    let core = world.line("core")
    let mon = try Self.day(3, 1)
    let entries = [
      try timer(.line(ai.id), mon, (10, 0), (12, 0)),
      try timer(.line(core.id), mon, (11, 0), (13, 0)),
    ]
    let account = try account(entries, lines: world.workspace.lines)
    #expect(account.raw?.linesTotal == 240)
    #expect(account.raw?.inParallel == 60)
    #expect(account.raw?.notTracked == 7 * 1440 - 180)
    #expect(try holds(account))
  }

  @Test func notTrackedIsTheDayLessTheClockOrLessWhatWasLogged() throws {
    var world = W()
    let ai = world.line("ai")
    let core = world.line("core")
    let entries = [
      try timer(.line(ai.id), try Self.day(3, 1), (9, 0), (10, 0)),
      try typed(.line(ai.id), try Self.day(3, 2), 30),
      try book(.line(core.id), try Self.day(3, 2), 45),
    ]
    let account = try account(entries, lines: world.workspace.lines)
    #expect(account.raw?.notTracked == 7 * 1440 - 135)
    #expect(account.raw?.inParallel == 0)
    #expect(try holds(account))
  }

  // MARK: - The plan

  /// `parentLink` is not nesting: a line with one counts (owner, 2026-12-25, the correction).
  @Test func thePlanTakesTheWeeksBudgetAndSevenFloorsOnlyWithoutOne() throws {
    var world = W()
    let floorOnly = world.line("aa", floor: 0.5)
    let foundation = world.line("core", budget: 10, foundation: true, floor: 2)
    _ = world.line("rest", state: .paused, budget: 5)
    let linked = world.line("bb", budget: 3, parent: "[[Invented parent]]")
    let zero = world.line("cc", budget: 0)
    _ = world.line("dd", floor: 0)
    _ = world.line("ee")
    let account = try account([], lines: world.workspace.lines)
    #expect(account.plan.budgets.map(\.line) == [foundation.id, floorOnly.id, linked.id, zero.id])
    #expect(account.plan.budgets.map(\.minutes) == [600, 210, 180, 0])
    #expect(account.plan.budgets.map(\.tier) == [.foundation, .active, .active, .active])
    #expect(account.plan.total == 990)
    #expect(account.plan.left == 10_080 - 990)
  }

  @Test func aPlanOverTheWeekLeavesANegativeRest() throws {
    var world = W()
    _ = world.line("aa", budget: 100)
    _ = world.line("bb", budget: 80)
    let account = try account([], lines: world.workspace.lines)
    #expect(account.plan.total == 10_800)
    #expect(account.plan.left == -720)
  }

  @Test func sleepInThePlanIsAsSleptAndNoneWithoutSleep() throws {
    var world = W()
    let ai = world.line("ai", budget: 10)
    var entries: [TimeEntry] = []
    for day in 1...7 { entries.append(try book(.lifeOps(.sleep), try Self.day(3, day), 480)) }
    let slept = try account(entries, lines: world.workspace.lines)
    #expect(slept.plan.sleep == .asSlept(3360))
    #expect(slept.plan.left == 10_080 - 3360 - 600)

    let awake = try account(
      [try book(.line(ai.id), try Self.day(3, 1), 60)], lines: world.workspace.lines)
    #expect(awake.mode == .average(try Self.day(3, 1)...Self.day(3, 7)))
    #expect(awake.plan.sleep == nil)
    #expect(awake.plan.left == 10_080 - 600)
  }

  // MARK: - The window

  @Test func theAverageStandsOnTheSevenWholeWeeksBeforeTheRunningOne() throws {
    let now = try Self.at(Self.day(3, 10), 12)
    let window = try #require(WeekAccount.window(before: now, timeZone: Self.zone))
    #expect(window == (try Self.day(1, 18)...Self.day(3, 7)))

    var world = W()
    let ai = world.line("ai", budget: 2)
    var entries: [TimeEntry] = []
    for day in 1...7 { entries.append(try book(.line(ai.id), try Self.day(3, day), 60)) }
    let before = try account(entries, lines: world.workspace.lines, window: window, now: now)
    let running = try account(
      entries + [try typed(.line(ai.id), try Self.day(3, 9), 90)], lines: world.workspace.lines,
      window: window, now: now)
    #expect(before == running)
  }

  @Test func fromSevenDaysOfDataTheAverageStandsOnThoseDaysAndFewerIsSoFar() throws {
    let now = try Self.at(Self.day(3, 10), 12)
    let window = try #require(WeekAccount.window(before: now, timeZone: Self.zone))
    var world = W()
    let ai = world.line("ai")
    var week: [TimeEntry] = []
    for day in 1...7 { week.append(try book(.line(ai.id), try Self.day(3, day), 60)) }
    let average = try account(week, lines: world.workspace.lines, window: window, now: now)
    #expect(average.mode == .average(try Self.day(3, 1)...Self.day(3, 7)))
    #expect(average.week?.lines.first?.minutes == 420)
    #expect(average.raw?.notTracked == 7 * 1440 - 420)

    var days: [TimeEntry] = [try book(.lifeOps(.sleep), try Self.day(3, 4), 480)]
    for day in 4...7 { days.append(try book(.line(ai.id), try Self.day(3, day), 60)) }
    days.append(try typed(.line(ai.id), try Self.day(3, 9), 90))
    let soFar = try account(days, lines: world.workspace.lines, window: window, now: now)
    // So far ends at the last data day, Tuesday 9 March (owner, 2026-12-27, PR #129 round 2).
    #expect(soFar.mode == .soFar(try Self.day(3, 4)...Self.day(3, 9)))
    #expect(soFar.plan.sleep == nil)
    // Six whole days: today has no hours, so it is not in the range.
    #expect(soFar.capacity == 6 * 1440)
    #expect(soFar.raw?.notTracked == 6 * 1440 - 810)
    #expect(soFar.week == soFar.raw)
    #expect(try holds(soFar))
  }

  @Test func noHoursLeavesThePlan() throws {
    var world = W()
    _ = world.line("ai", budget: 4)
    let account = try account([], lines: world.workspace.lines)
    #expect(account.mode == .none)
    #expect(account.week == nil)
    #expect(account.plan.total == 240)
    #expect(account.plan.left == 10_080 - 240)
  }

  @Test func leaksAndPausedAndRemovedLinesHaveTheirPlaces() throws {
    var world = W()
    let paused = world.line("rest", state: .paused)
    let ai = world.line("ai")
    let gone = world.line("gone")
    let lines = world.workspace.lines.filter { $0.id != gone.id }
    let mon = try Self.day(3, 1)
    let entries = [
      try book(.line(paused.id), mon, 30), try book(.line(gone.id), mon, 40),
      try book(.line(ai.id), mon, 50), try book(.lifeOps("cooking"), mon, 20),
      try book(.lifeOps(nil), mon, 10), try book(.lifeOps(.leaks), mon, 15),
      try book(.unmapped, mon, 5),
    ]
    let account = try account(entries, lines: lines)
    #expect(
      account.raw?.lines == [
        WeekAccount.Piece(line: ai.id, tier: .active, minutes: 50),
        WeekAccount.Piece(line: paused.id, tier: .paused, minutes: 30),
        WeekAccount.Piece(line: nil, tier: nil, minutes: 40),
      ])
    #expect(account.raw?.lifeOps == 30)
    #expect(account.raw?.leaks == 15)
    #expect(account.raw?.notMapped == 5)
    #expect(try holds(account))
  }

  // MARK: - PR #129 round 1

  /// Per day, then added: the autumn day's extra hour is in parallel, not taken from the gaps
  /// of other days.
  @Test func theAutumnHourIsInParallelInAWeekWithGaps() throws {
    let mon = try Self.day(10, 25)
    let sun = try Self.day(10, 31)
    let entries = [
      try book(.lifeOps(.sleep), mon, 60),
      try timer(.lifeOps(.sleep), sun, (0, 0), (12, 0)),
      try timer(.lifeOps(.leaks), sun, (12, 0), (24, 0)),
    ]
    let account = try account(
      entries, lines: [], window: mon...sun, now: Self.at(Self.day(11, 3), 12))
    let raw = try #require(account.raw)
    #expect(raw.sleep == 60 + 780)
    #expect(raw.notTracked == 1380 + 5 * 1440)
    #expect(raw.inParallel == 60)
    #expect(try holds(account))
  }

  /// An ordinary day over-full from two subjects: its excess is in parallel.
  @Test func anOverFullDayIsInParallel() throws {
    var world = W()
    let ai = world.line("ai")
    let core = world.line("core")
    let mon = try Self.day(3, 1)
    let entries = [
      try book(.line(ai.id), mon, 1000), try timer(.line(core.id), mon, (0, 0), (16, 0)),
    ]
    let account = try account(entries, lines: world.workspace.lines)
    let raw = try #require(account.raw)
    #expect(raw.inParallel == 520)
    #expect(raw.notTracked == 6 * 1440)
    #expect(try holds(account))
  }

  /// Two weeks: every part is minutes × 7 ÷ days, sleep in the plan too; the averaged parts less
  /// in parallel make 168 hours, and Lines is rounded from the lines' minutes.
  @Test func anAverageOverTwoWeeksIsPerWeekAndStillMakes168Hours() throws {
    var world = W()
    let lines = (0..<10).map { world.line(LineKey("line\($0)")) }
    let first = try Self.day(2, 22)
    let last = try Self.day(3, 7)
    var entries: [TimeEntry] = []
    var day: LocalDay? = first
    while let current = day, current <= last {
      entries.append(try book(.lifeOps(.sleep), current, 480))
      day = current.adding(days: 1)
    }
    entries += try lines.map { try book(.line($0.id), first, 3) }
    let account = try account(entries, lines: world.workspace.lines, window: first...last)
    #expect(account.mode == .average(first...last))
    let week = try #require(account.week)
    #expect(week.sleep == 3360)
    #expect(account.plan.sleep == .asSlept(3360))
    #expect(week.linesTotal == 15)
    #expect(
      week.sleep + week.linesTotal + week.everythingElse - week.inParallel
        == WeekAccount.weekMinutes)
  }

  /// Hours every day from Tuesday 2 March: 8 h of sleep and 4 h on a line.
  func everyDayFromTheSecond(_ world: inout W, through last: Int) throws -> [TimeEntry] {
    let ai = world.line("ai")
    var entries: [TimeEntry] = []
    for day in 2...last {
      entries.append(try book(.lifeOps(.sleep), try Self.day(3, day), 480))
      entries.append(try book(.line(ai.id), try Self.day(3, day), 240))
    }
    return entries
  }

  func soFar(_ entries: [TimeEntry], lines: [Line], now: Date) throws -> WeekAccount {
    let window = try #require(WeekAccount.window(before: now, timeZone: Self.zone))
    return try account(entries, lines: lines, window: window, now: now)
  }

  /// So far holds at most the last seven days up to now (owner, 2026-12-27, PR #129 round 1):
  /// seen seven days after the first data day, it holds all seven.
  @Test func soFarSevenDaysAfterTheFirstDataDayHoldsThemAll() throws {
    var world = W()
    let entries = try everyDayFromTheSecond(&world, through: 8)
    let account = try soFar(entries, lines: world.workspace.lines, now: Self.at(Self.day(3, 8), 12))
    #expect(account.mode == .soFar(try Self.day(3, 2)...Self.day(3, 8)))
    #expect(account.capacity == 6 * 1440 + 720)
    #expect(try holds(account))
  }

  /// Seen thirteen days after it, So far is the last seven, and the week stays within the wall.
  @Test func soFarLaterIsCappedAtTheLastSevenDays() throws {
    var world = W()
    let entries = try everyDayFromTheSecond(&world, through: 14)
    let account = try soFar(
      entries, lines: world.workspace.lines, now: Self.at(Self.day(3, 14), 22))
    #expect(account.mode == .soFar(try Self.day(3, 8)...Self.day(3, 14)))
    #expect(account.capacity == 6 * 1440 + 22 * 60)
    let week = try #require(account.week)
    #expect(week.sleep == 7 * 480)
    #expect(week.sleep + week.linesTotal + week.everythingElse - week.inParallel <= 10_080)
    #expect(try holds(account))
  }

  /// The same hours a day apart: Sunday's So far becomes Monday's average, once the window holds
  /// seven data days.
  @Test func soFarTurnsIntoAnAverageTheNextDay() throws {
    var world = W()
    let entries = try everyDayFromTheSecond(&world, through: 15)
    let sunday = try soFar(entries, lines: world.workspace.lines, now: Self.at(Self.day(3, 14), 22))
    #expect(sunday.mode == .soFar(try Self.day(3, 8)...Self.day(3, 14)))
    let monday = try soFar(entries, lines: world.workspace.lines, now: Self.at(Self.day(3, 15), 9))
    #expect(monday.mode == .average(try Self.day(3, 2)...Self.day(3, 14)))
    #expect(monday.plan.sleep == .asSlept(3360))
  }

  /// Six data days in the window are so far; seven are an average.
  @Test func sixDataDaysAreSoFarAndSevenAreAnAverage() throws {
    let entries = [try book(.lifeOps(.sleep), Self.day(3, 2), 480)]
    let six = try account(entries, lines: [])
    // Its only day with hours is 2 March, so So far is that day (PR #129 round 2).
    #expect(six.mode == .soFar(try Self.day(3, 2)...Self.day(3, 2)))
    #expect(six.week?.sleep == 480)
    let seven = try account([try book(.lifeOps(.sleep), Self.day(3, 1), 480)], lines: [])
    #expect(seven.mode == .average(try Self.day(3, 1)...Self.day(3, 7)))
  }

  // MARK: - PR #129 round 2

  /// So far ends at the last day with hours (owner, 2026-12-27): hours that ended a week ago,
  /// and none since, still show, in whole days.
  @Test func soFarEndsAtTheLastDayWithHours() throws {
    var world = W()
    let entries = try everyDayFromTheSecond(&world, through: 7)
    let account = try soFar(
      entries, lines: world.workspace.lines, now: Self.at(Self.day(3, 14), 22))
    #expect(account.mode == .soFar(try Self.day(3, 2)...Self.day(3, 7)))
    #expect(account.capacity == 6 * 1440)
    #expect(account.week?.sleep == 6 * 480)
    #expect(account.week?.linesTotal == 6 * 240)
    #expect(try holds(account))
  }

  /// Hours yesterday and none today: So far ends yesterday, in whole days.
  @Test func soFarWithHoursYesterdayEndsYesterday() throws {
    var world = W()
    let ai = world.line("ai")
    let entries = [
      try book(.line(ai.id), Self.day(3, 8), 60), try book(.line(ai.id), Self.day(3, 9), 60),
    ]
    let account = try account(entries, lines: world.workspace.lines)
    #expect(account.mode == .soFar(try Self.day(3, 8)...Self.day(3, 9)))
    #expect(account.capacity == 2 * 1440)
    #expect(try holds(account))
  }

  /// Hours today: So far ends today, counted up to now; an entry dated tomorrow moves nothing.
  @Test func soFarWithHoursTodayCountsUpToNowAndTomorrowMovesNothing() throws {
    var world = W()
    let ai = world.line("ai")
    let entries = [
      try book(.line(ai.id), Self.day(3, 8), 60), try book(.line(ai.id), Self.day(3, 10), 60),
    ]
    let account = try account(entries, lines: world.workspace.lines)
    #expect(account.mode == .soFar(try Self.day(3, 8)...Self.day(3, 10)))
    #expect(account.capacity == 2 * 1440 + 720)
    let withTomorrow = try self.account(
      entries + [try book(.line(ai.id), Self.day(3, 11), 300)], lines: world.workspace.lines)
    #expect(withTomorrow.mode == account.mode)
    #expect(withTomorrow.week == account.week)
  }

  /// The average's total is shared out over the three shown sums first: Everything else keeps
  /// its own average, a whole minute here, and the larger remainder (sleep's) takes the minute
  /// left over, not Lines.
  @Test func everythingElseKeepsItsOwnAverage() throws {
    var world = W()
    let ai = world.line("ai")
    let first = try Self.day(1, 18)
    let entries = [
      try book(.lifeOps(.sleep), first, 5), try book(.line(ai.id), first, 2),
      try book(.lifeOps("cooking"), first, 2), try book(.lifeOps(.leaks), first, 2),
      try book(.unmapped, first, 2),
    ]
    let account = try account(
      entries, lines: world.workspace.lines, window: first...Self.day(3, 7))
    #expect(account.mode == .average(try first...Self.day(3, 7)))
    let week = try #require(account.week)
    // (2 + 2 + 2 + 49 × 1 440 − 13) × 7 ÷ 49 = 10 079.
    #expect(week.everythingElse == 10_079)
    #expect(week.sleep == 1)
    #expect(week.linesTotal == 0)
    #expect(
      week.sleep + week.linesTotal + week.everythingElse - week.inParallel
        == WeekAccount.weekMinutes)
  }

  /// Equal remainders go to the parts in their order: of ten pieces of 1.5 min, the first five
  /// get 2 and the rest 1.
  @Test func equalRemaindersGoInOrder() throws {
    var world = W()
    let lines = (0..<10).map { world.line(LineKey("line\($0)")) }
    let first = try Self.day(2, 22)
    let entries = try lines.map { try book(.line($0.id), first, 3) }
    let account = try account(entries, lines: world.workspace.lines, window: first...Self.day(3, 7))
    let week = try #require(account.week)
    #expect(week.lines.map(\.minutes) == [2, 2, 2, 2, 2, 1, 1, 1, 1, 1])
  }
}
