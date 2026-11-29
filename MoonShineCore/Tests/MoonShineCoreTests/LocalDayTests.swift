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
