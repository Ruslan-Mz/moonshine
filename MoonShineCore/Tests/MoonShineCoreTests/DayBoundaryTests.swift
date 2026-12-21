import Foundation
import Testing

@testable import MoonShineCore

@Suite struct DayBoundaryTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  let day = LocalDay(year: 2031, month: 3, day: 4)!
  let dayBefore = LocalDay(year: 2031, month: 3, day: 3)!

  private func at(_ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
    Calendar.iso8601(in: Self.riga).date(
      from: DateComponents(
        year: day.year, month: day.month, day: day.day, hour: hour, minute: minute, second: second))!
  }

  /// The problem `validated` refuses with, or nil when it accepts.
  private func problem(
    _ kind: DayBoundary.Kind, at instant: Date, day: LocalDay? = nil,
    timeZone: TimeZone = riga, sourceKey: SourceKey? = nil
  ) -> DayBoundaryProblem? {
    do {
      _ = try DayBoundary.validated(
        kind: kind, at: instant, timeZone: timeZone, day: day ?? self.day, source: .dictation,
        sourceKey: sourceKey)
      return nil
    } catch {
      return error
    }
  }

  @Test func aBoundaryKeepsItsFields() throws {
    let bed = try DayBoundary.validated(
      kind: .bed, at: at(0, 40), timeZone: Self.riga, day: dayBefore, source: .health)
    #expect(bed.kind == .bed)
    #expect(bed.at == at(0, 40))
    #expect(bed.timeZone == Self.riga)
    #expect(bed.day == dayBefore)
    #expect(bed.source == .health)
    #expect(bed.sourceKey == nil)
  }

  @Test func aWakeIsOnItsInstantsDay() {
    #expect(problem(.wake, at: at(7, 15)) == nil)
    #expect(problem(.wake, at: at(7, 15), day: dayBefore) == .dayFarFromInstant)
  }

  /// Which of the two a bed gets is the boundary-day function's; the store allows both.
  @Test func aBedIsOnItsInstantsDayOrTheDayBefore() {
    #expect(problem(.bed, at: at(23, 10)) == nil)
    #expect(problem(.bed, at: at(0, 40), day: dayBefore) == nil)
    #expect(
      problem(.bed, at: at(0, 40), day: LocalDay(year: 2031, month: 3, day: 2))
        == .dayFarFromInstant)
    #expect(
      problem(.bed, at: at(23, 10), day: LocalDay(year: 2031, month: 3, day: 5))
        == .dayFarFromInstant)
  }

  @Test func aBedAfterMidnightOnTheFirstBelongsToTheMonthBefore() throws {
    let first = try #require(LocalDay(year: 2031, month: 3, day: 1))
    let last = try #require(LocalDay(year: 2031, month: 2, day: 28))
    let instant = try #require(
      Calendar.iso8601(in: Self.riga).date(
        from: DateComponents(year: 2031, month: 3, day: 1, hour: 0, minute: 40)))
    #expect(problem(.bed, at: instant, day: last) == nil)
    #expect(problem(.bed, at: instant, day: first) == nil)
  }

  /// Samoa skipped 2011-12-30: the evening before a bed at 00:30 on 12-31 is 12-29.
  @Test func aBedAfterASkippedDayBelongsToTheDayBeforeIt() throws {
    let apia = try #require(TimeZone(identifier: "Pacific/Apia"))
    let instant = try #require(
      Calendar.iso8601(in: apia).date(
        from: DateComponents(year: 2011, month: 12, day: 31, hour: 0, minute: 30)))
    #expect(
      problem(.bed, at: instant, day: LocalDay(year: 2011, month: 12, day: 29), timeZone: apia)
        == nil)
  }

  @Test func theInstantIsAWholeMinute() {
    #expect(problem(.wake, at: at(7, 15, 30)) == .atNotWholeMinute)
    #expect(problem(.wake, at: at(7, 15).addingTimeInterval(0.25)) == .atNotWholeMinute)
  }

  @Test func aWorkbookKeyIsNoBoundarysKey() throws {
    let key = try #require(
      SourceKey.workbook(day: day, section: nil, group: "Sleep", item: "Wake"))
    #expect(problem(.wake, at: at(7, 15), sourceKey: key) == .workbookKeyOnBoundary)
    let start = SourceKey.Start(hour: 7, minute: 15)
    let timeLog = SourceKey.atimelogger(day: key.day, start: start, activity: "Nap")
    #expect(problem(.wake, at: at(7, 15), sourceKey: timeLog) == .timeLogKeyOnBoundary)
  }

  @Test func aDayTheZoneSkippedHoldsNoBoundary() throws {
    // Samoa skipped 2011-12-30; an instant on 2011-12-31 is refused for it.
    let apia = try #require(TimeZone(identifier: "Pacific/Apia"))
    let skipped = try #require(LocalDay(year: 2011, month: 12, day: 30))
    let next = try #require(LocalDay(year: 2011, month: 12, day: 31)?.interval(in: apia))
    #expect(
      problem(.wake, at: next.start.addingTimeInterval(7 * 3_600), day: skipped, timeZone: apia)
        == .dayNotInZone)
  }

  @Test func theCaptureZoneIsKeptByItsIdentifier() throws {
    let zone = TimeZone.autoupdatingCurrent
    let named = try #require(TimeZone(identifier: zone.identifier))
    let instant = try #require(
      Calendar.iso8601(in: named).date(
        from: DateComponents(year: 2031, month: 3, day: 4, hour: 7, minute: 15)))
    let wake = try DayBoundary.validated(
      kind: .wake, at: instant, timeZone: zone,
      day: try #require(LocalDay(containing: instant, timeZone: named)), source: .dictation)
    #expect(wake.timeZone == named)
  }
}
