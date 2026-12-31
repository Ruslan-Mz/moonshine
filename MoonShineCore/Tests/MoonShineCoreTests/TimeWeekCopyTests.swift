import Foundation
import Testing

@testable import MoonShineCore

/// U-15: the figures the copied week needs that Time does not show: Life ops without Sleep and
/// Leaks, the nights, and how far the hours go. Invented entries only.
@Suite struct TimeWeekCopyTests {
  typealias W = TestWorld
  static let moscow = W.timeZone
  static let berlin = TimeZone(identifier: "Europe/Berlin")!
  static let london = TimeZone(identifier: "Europe/London")!

  static func day(_ m: Int, _ d: Int) throws -> LocalDay {
    try #require(LocalDay(year: 2026, month: m, day: d))
  }

  /// `h:min` of the day in `zone`; `24:00` is the day's end.
  static func at(_ day: LocalDay, _ h: Int, _ min: Int, _ zone: TimeZone) throws -> Date {
    let interval = try #require(day.interval(in: zone))
    if h == 24 { return interval.end }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    return try #require(calendar.date(bySettingHour: h, minute: min, second: 0, of: interval.start))
  }

  static func point(_ m: Int, _ d: Int, _ h: Int, _ min: Int, _ zone: TimeZone = moscow) throws
    -> TimeWeek.ClockPoint
  {
    let day = try day(m, d)
    return TimeWeek.ClockPoint(
      day: day, date: try at(day, h, min, zone), timeZone: zone, isDayEnd: h == 24)
  }

  static func night(_ start: TimeWeek.ClockPoint, _ end: TimeWeek.ClockPoint) -> TimeWeek.Night {
    TimeWeek.Night(start: start, end: end)
  }

  /// A timer entry from `from` to `to` on the day, in `zone`.
  func timed(
    _ subject: TimeSubject, _ m: Int, _ d: Int, _ from: (Int, Int), _ to: (Int, Int),
    _ zone: TimeZone = moscow
  ) throws -> TimeEntry {
    let day = try Self.day(m, d)
    let start = try Self.at(day, from.0, from.1, zone)
    let end = try Self.at(day, to.0, to.1, zone)
    return try TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: end, timeZone: zone),
      minutes: Int(end.timeIntervalSince(start) / 60), subject: subject, source: .timer)
  }

  func sleep(
    _ m: Int, _ d: Int, _ from: (Int, Int), _ to: (Int, Int), _ zone: TimeZone = moscow
  ) throws -> TimeEntry {
    try timed(.lifeOps(.sleep), m, d, from, to, zone)
  }

  func workbook(_ subject: TimeSubject, _ m: Int, _ d: Int, _ minutes: Int) throws -> TimeEntry {
    let day = try Self.day(m, d)
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Item"))
  }

  /// ISO week `week` of 2026; 40 is Mon 28 Sep … Sun 4 Oct, 43 holds the clocks' change.
  func table(_ entries: [TimeEntry], week: Int = 40, lines: [Line] = []) -> TimeWeek {
    TimeWeek(
      days: TimeWeek.days(of: ISOWeek(year: 2026, week: week), calendar: W.calendar),
      entries: entries, lines: lines)
  }

  // MARK: Life ops without Sleep and Leaks

  @Test func lifeOpsTotalAddsEveryCategoryButTheExcludedPerDay() throws {
    let week = table([
      try workbook(.lifeOps(.food), 9, 28, 30), try workbook(.lifeOps(.sleep), 9, 28, 420),
      try workbook(.lifeOps(.leaks), 9, 28, 20), try workbook(.lifeOps(nil), 9, 29, 15),
      try workbook(.lifeOps("garden"), 10, 4, 45),
    ])
    let total = try #require(week.lifeOpsTotal(excluding: [.sleep, .leaks]))
    #expect(total.days == [30, 15, nil, nil, nil, nil, 45])
    #expect(total.week == 90)
    // The categories one by one are Time's own rows, and they add up to it.
    let excluded: [TimeWeek.Row.Kind] = [.lifeOps(.sleep), .lifeOps(.leaks)]
    let rows = week.lifeOps.filter { !excluded.contains($0.kind) }
    #expect(rows.count == 3)
    #expect(TimeWeek.sum(rows.map(\.week)) == total.week)
  }

  @Test func lifeOpsTotalIsNilWhenOnlyExcludedCategoriesHaveMinutes() throws {
    let week = table([
      try workbook(.lifeOps(.sleep), 9, 28, 420), try workbook(.lifeOps(.leaks), 9, 30, 20),
    ])
    #expect(week.lifeOpsTotal(excluding: [.sleep, .leaks]) == nil)
    #expect(week.lifeOpsTotal(excluding: [.sleep])?.week == 20)
  }

  // MARK: Nights (decision 6)

  @Test func aNightOverMidnightIsOneItemUnderItsFirstDay() throws {
    let week = table([try sleep(9, 29, (22, 40), (24, 0)), try sleep(9, 30, (0, 0), (6, 5))])
    #expect(
      week.nights.items == [Self.night(try Self.point(9, 29, 22, 40), try Self.point(9, 30, 6, 5))])
    #expect(week.nights.daysWithoutClock == 0)
  }

  @Test func aWakingInTheNightStaysVisible() throws {
    let week = table([
      try sleep(10, 1, (22, 40), (24, 0)), try sleep(10, 2, (0, 0), (3, 10)),
      try sleep(10, 2, (3, 30), (6, 5)),
    ])
    #expect(
      week.nights.items == [
        Self.night(try Self.point(10, 1, 22, 40), try Self.point(10, 2, 3, 10)),
        Self.night(try Self.point(10, 2, 3, 30), try Self.point(10, 2, 6, 5)),
      ])
  }

  /// PR #137 round 1: pieces that touch inside a day stay two; only a day's end joins.
  @Test func piecesTouchingInsideADayStayTwo() throws {
    let week = table([try sleep(10, 1, (1, 0), (3, 0)), try sleep(10, 1, (3, 0), (6, 0))])
    #expect(
      week.nights.items == [
        Self.night(try Self.point(10, 1, 1, 0), try Self.point(10, 1, 3, 0)),
        Self.night(try Self.point(10, 1, 3, 0), try Self.point(10, 1, 6, 0)),
      ])
  }

  /// PR #137 round 1: an entry that overlaps the evening's piece leaves the night joined.
  @Test func anEntryInsideTheEveningLeavesTheNightJoined() throws {
    let week = table([
      try sleep(9, 29, (22, 40), (24, 0)), try sleep(9, 29, (23, 0), (23, 20)),
      try sleep(9, 30, (0, 0), (6, 5)),
    ])
    #expect(
      week.nights.items == [
        Self.night(try Self.point(9, 29, 22, 40), try Self.point(9, 30, 6, 5)),
        Self.night(try Self.point(9, 29, 23, 0), try Self.point(9, 29, 23, 20)),
      ])
  }

  /// PR #137 round 1: two overlapping nights join outer with outer, whatever the entries' order.
  @Test(arguments: [false, true])
  func twoOverlappingNightsJoinTheSameWayInEitherOrder(reversed: Bool) throws {
    let entries = [
      try sleep(9, 29, (22, 40), (24, 0)), try sleep(9, 29, (23, 0), (24, 0)),
      try sleep(9, 30, (0, 0), (5, 30)), try sleep(9, 30, (0, 0), (6, 5)),
    ]
    let week = table(reversed ? entries.reversed() : entries)
    #expect(
      week.nights.items == [
        Self.night(try Self.point(9, 29, 22, 40), try Self.point(9, 30, 6, 5)),
        Self.night(try Self.point(9, 29, 23, 0), try Self.point(9, 30, 5, 30)),
      ])
  }

  /// PR #137 round 1: days are counted, not entries.
  @Test func twoUnclockedEntriesOnOneDayAreOneDay() throws {
    func typed(_ m: Int, _ d: Int, _ minutes: Int) throws -> TimeEntry {
      try TimeEntry.validated(
        day: try Self.day(m, d), clock: nil, minutes: minutes, subject: .lifeOps(.sleep),
        source: .manual)
    }
    let week = table([try typed(10, 1, 300), try typed(10, 1, 90), try typed(10, 2, 420)])
    #expect(week.nights.daysWithoutClock == 2)
  }

  @Test func aNapEndingBeforeTheEveningsSleepIsItsOwnItem() throws {
    let week = table([
      try sleep(9, 29, (22, 40), (24, 0)), try sleep(9, 30, (0, 0), (6, 5)),
      try sleep(9, 29, (14, 0), (14, 40)),
    ])
    #expect(
      week.nights.items == [
        Self.night(try Self.point(9, 29, 14, 0), try Self.point(9, 29, 14, 40)),
        Self.night(try Self.point(9, 29, 22, 40), try Self.point(9, 30, 6, 5)),
      ])
  }

  @Test func aPieceAtTheWeeksEdgeStandsAlone() throws {
    let week = table([
      try sleep(9, 27, (23, 0), (24, 0)), try sleep(9, 28, (0, 0), (6, 5)),
      try sleep(10, 4, (22, 50), (24, 0)), try sleep(10, 5, (0, 0), (7, 0)),
    ])
    #expect(
      week.nights.items == [
        Self.night(try Self.point(9, 28, 0, 0), try Self.point(9, 28, 6, 5)),
        Self.night(try Self.point(10, 4, 22, 50), try Self.point(10, 4, 24, 0)),
      ])
    #expect(week.nights.items.first?.start.isDayEnd == false)
    #expect(week.nights.items.last?.end.isDayEnd == true)
  }

  @Test func aNightOverTheClocksChangeIsJoined() throws {
    // Berlin's clocks go back in the night of Sat 24 to Sun 25 Oct 2026: Sunday has 25 hours.
    let entries = [
      try sleep(10, 24, (22, 40), (24, 0), Self.berlin),
      try sleep(10, 25, (0, 0), (6, 5), Self.berlin),
    ]
    #expect(entries.last?.minutes == 425)
    let week = table(entries, week: 43)
    #expect(
      week.nights.items == [
        Self.night(
          try Self.point(10, 24, 22, 40, Self.berlin), try Self.point(10, 25, 6, 5, Self.berlin))
      ])
  }

  @Test func piecesCapturedInTwoZonesJoinAtTheFirstOnesDayEnd() throws {
    // Berlin's midnight is London's 23:00: the night goes on in London's zone.
    let week = table([
      try sleep(10, 3, (22, 40), (24, 0), Self.berlin),
      try sleep(10, 3, (23, 0), (24, 0), Self.london),
      try sleep(10, 4, (0, 0), (6, 5), Self.london),
    ])
    #expect(
      week.nights.items == [
        Self.night(
          try Self.point(10, 3, 22, 40, Self.berlin), try Self.point(10, 4, 6, 5, Self.london))
      ])
  }

  @Test func anUnclockedNightBesideAClockedNapCountsAsADayWithoutClockTimes() throws {
    let day = try Self.day(10, 1)
    let typed = try TimeEntry.validated(
      day: day, clock: nil, minutes: 420, subject: .lifeOps(.sleep), source: .manual)
    let week = table([typed, try sleep(10, 1, (14, 0), (14, 40))])
    #expect(
      week.nights.items == [Self.night(try Self.point(10, 1, 14, 0), try Self.point(10, 1, 14, 40))]
    )
    #expect(week.nights.daysWithoutClock == 1)
  }

  @Test func aWorkbookSleepDayHasNoItemAndCountsOnlyWhereItIsCounted() throws {
    // Wednesday has the workbook's Sleep only; Tuesday's is not counted beside a clocked night.
    let week = table([
      try workbook(.lifeOps(.sleep), 9, 30, 450), try workbook(.lifeOps(.sleep), 9, 29, 400),
      try sleep(9, 29, (0, 0), (6, 40)),
    ])
    #expect(
      week.nights.items == [Self.night(try Self.point(9, 29, 0, 0), try Self.point(9, 29, 6, 40))])
    #expect(week.nights.daysWithoutClock == 1)
  }

  @Test func aWeekWithoutSleepHasNoNightsAndOtherSubjectsAreIgnored() throws {
    var world = W()
    let ai = world.line("ai")
    let week = table(
      [
        try timed(.line(ai.id), 9, 29, (22, 0), (24, 0)),
        try timed(.line(ai.id), 9, 30, (0, 0), (1, 0)),
        try timed(.lifeOps(.food), 9, 30, (8, 0), (8, 30)),
        try workbook(.lifeOps(.food), 10, 1, 30),
      ], lines: [ai])
    #expect(week.nights == TimeWeek.Nights(items: [], daysWithoutClock: 0))
  }

  // MARK: How far the hours go (decision C)

  @Test func theHoursGoUpToTheLatestEndOfAnEntryWithClockTimes() throws {
    let week = table([
      try timed(.lifeOps(.food), 10, 4, (17, 0), (18, 55)),
      try sleep(9, 28, (0, 0), (6, 0)),
      try workbook(.lifeOps(.food), 10, 4, 600),
    ])
    #expect(week.clockedUntil == (try Self.point(10, 4, 18, 55)))
  }

  @Test func anEndAtTheDaysEndIsTheDaysEnd() throws {
    let week = table([try sleep(10, 3, (22, 50), (24, 0)), try sleep(10, 3, (9, 0), (10, 0))])
    let until = try #require(week.clockedUntil)
    #expect(until == (try Self.point(10, 3, 24, 0)))
    #expect(until.isDayEnd)
  }

  @Test func theLatestEndIsTheLatestInstantInItsOwnZone() throws {
    // London's Sat 24:00 (23:00 UTC) is later than Moscow's Sun 01:00 (22:00 UTC).
    let week = table([
      try timed(.lifeOps(.food), 10, 3, (23, 0), (24, 0), Self.london),
      try timed(.lifeOps(.food), 10, 4, (0, 30), (1, 0)),
    ])
    #expect(week.clockedUntil == (try Self.point(10, 3, 24, 0, Self.london)))
  }

  @Test func noEntryWithClockTimesGoesNowhere() throws {
    let week = table([
      try workbook(.lifeOps(.food), 10, 4, 600), try workbook(.lifeOps(.sleep), 10, 3, 400),
    ])
    #expect(week.clockedUntil == nil)
    #expect(table([]).clockedUntil == nil)
  }
}
