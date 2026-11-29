import Foundation
import Testing

@testable import MoonShineCore

@Suite struct LocalDayTests {
  let riga = TimeZone(identifier: "Europe/Riga")!
  let tokyo = TimeZone(identifier: "Asia/Tokyo")!

  @Test(arguments: [
    [2026, 2, 30], [2027, 2, 29], [2026, 4, 31], [2026, 13, 1], [2026, 0, 1], [2026, 1, 0],
    [0, 1, 1], [10_000, 1, 1],
  ])
  func aDateTheCalendarDoesNotHaveIsNoDay(_ date: [Int]) {
    #expect(LocalDay(year: date[0], month: date[1], day: date[2]) == nil)
  }

  @Test func aLeapDayIsADay() {
    #expect(LocalDay(year: 2028, month: 2, day: 29)?.description == "2028-02-29")
  }

  @Test func theSameInstantIsADifferentDayInTwoZones() throws {
    let instant = try #require(
      Calendar.iso8601(in: riga).date(
        from: DateComponents(year: 2026, month: 11, day: 29, hour: 23, minute: 30)))
    #expect(
      LocalDay(containing: instant, timeZone: riga) == LocalDay(year: 2026, month: 11, day: 29))
    #expect(
      LocalDay(containing: instant, timeZone: tokyo) == LocalDay(year: 2026, month: 11, day: 30))
  }

  @Test func anInstantPastYear9999HasNoDay() {
    // About the year 11,476.
    #expect(
      LocalDay(containing: Date(timeIntervalSince1970: 300_000_000_000), timeZone: riga) == nil)
  }

  @Test func daylightSavingDaysHave23And25Hours() throws {
    // Riga moves to summer time on 2026-03-29 and back on 2026-10-25.
    let spring = try #require(LocalDay(year: 2026, month: 3, day: 29)?.interval(in: riga))
    let autumn = try #require(LocalDay(year: 2026, month: 10, day: 25)?.interval(in: riga))
    let plain = try #require(LocalDay(year: 2026, month: 11, day: 29)?.interval(in: riga))
    #expect(spring.duration == 23 * 3_600)
    #expect(autumn.duration == 25 * 3_600)
    #expect(plain.duration == 24 * 3_600)
    #expect(
      LocalDay(containing: plain.start, timeZone: riga) == LocalDay(year: 2026, month: 11, day: 29))
  }

  /// Samoa (2011-12-30), Kwajalein (1993-08-21) and Kiritimati (1994-12-31) skipped a day when
  /// they crossed the date line; the days around it keep theirs.
  @Test(arguments: [
    ("Pacific/Apia", [2011, 12, 30]), ("Pacific/Kwajalein", [1993, 8, 21]),
    ("Pacific/Kiritimati", [1994, 12, 31]),
  ])
  func aDayTheZoneSkippedHasNoInterval(_ zone: String, _ date: [Int]) throws {
    let timeZone = try #require(TimeZone(identifier: zone))
    let day = try #require(LocalDay(year: date[0], month: date[1], day: date[2]))
    #expect(day.interval(in: timeZone) == nil)
    let calendar = Calendar.iso8601(in: .gmt)
    let noon = try #require(
      calendar.date(from: DateComponents(year: date[0], month: date[1], day: date[2], hour: 12)))
    for offset in [-1, 1] {
      let other = try #require(calendar.date(byAdding: .day, value: offset, to: noon))
      let parts = calendar.dateComponents([.year, .month, .day], from: other)
      let neighbour = try #require(
        LocalDay(year: parts.year!, month: parts.month!, day: parts.day!))
      #expect(neighbour.interval(in: timeZone) != nil, "\(neighbour)")
    }
  }

  @Test(arguments: [
    ([2028, 3, 1], [2028, 2, 29]), ([2027, 3, 1], [2027, 2, 28]), ([2031, 1, 1], [2030, 12, 31]),
    ([2031, 5, 1], [2031, 4, 30]), ([2031, 3, 4], [2031, 3, 3]),
  ])
  func theDayBeforeCrossesMonthsYearsAndLeapDays(_ day: [Int], _ before: [Int]) throws {
    let local = try #require(LocalDay(year: day[0], month: day[1], day: day[2]))
    #expect(local.previous == LocalDay(year: before[0], month: before[1], day: before[2]))
  }

  @Test func theFirstDayHasNoDayBefore() throws {
    #expect(try #require(LocalDay(year: 1, month: 1, day: 1)).previous == nil)
  }

  @Test func aMonthListsItsDays() {
    #expect(CalendarMonth(year: 2028, month: 2)?.days.count == 29)
    #expect(
      CalendarMonth(year: 2027, month: 2)?.days.last == LocalDay(year: 2027, month: 2, day: 28))
    #expect(
      CalendarMonth(year: 2026, month: 11)?.days.first == LocalDay(year: 2026, month: 11, day: 1))
    #expect(CalendarMonth(year: 2027, month: 13) == nil)
    #expect(CalendarMonth(year: 0, month: 1) == nil)
  }

  @Test func daysOrderAndPrint() throws {
    let last = try #require(LocalDay(year: 2026, month: 12, day: 31))
    let first = try #require(LocalDay(year: 2027, month: 1, day: 1))
    #expect(last < first)
    #expect(last.description == "2026-12-31")
    #expect(first.calendarMonth.description == "2027-01")
    #expect(last.calendarMonth < first.calendarMonth)
  }
}
