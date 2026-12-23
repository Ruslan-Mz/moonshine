import Foundation
import Testing

@testable import MoonShineCore

/// A spoken clock time on the zone's wall clock (plan LT1 revision 2, § 3.4, A2).
@Suite struct WallTimeTests {
  static let moscow = TestWorld.timeZone
  static let berlin = TimeZone(identifier: "Europe/Berlin")!
  static let d = LocalDay(year: 2027, month: 2, day: 3)!

  static func t(_ h: Int, _ m: Int) -> ClockTime { ClockTime(hour: h, minute: m)! }

  static func at(_ day: Int, _ h: Int, _ m: Int, month: Int = 2, zone: TimeZone = moscow) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    return calendar.date(
      from: DateComponents(year: 2027, month: month, day: day, hour: h, minute: m))!
  }

  @Test func aTimeOnADay() {
    #expect(WallTime.on(Self.t(20, 40), day: Self.d, in: Self.moscow) == Self.at(3, 20, 40))
    #expect(WallTime.on(Self.t(0, 0), day: Self.d, in: Self.moscow) == Self.at(3, 0, 0))
  }

  @Test func anHourTheClockSkipsHasNoTime() {
    let spring = LocalDay(year: 2027, month: 3, day: 28)!
    #expect(WallTime.on(Self.t(2, 30), day: spring, in: Self.berlin) == nil)
  }

  @Test func anHourTheClockRepeatsTakesTheFirst() {
    let autumn = LocalDay(year: 2027, month: 10, day: 31)!
    let first = WallTime.on(Self.t(2, 30), day: autumn, in: Self.berlin)
    #expect(first == Self.at(31, 2, 30, month: 10, zone: TimeZone(secondsFromGMT: 7200)!))
  }

  /// A2: `с 21:25` right after a row that ends at 21:25 is the same evening.
  @Test func theNearestIsInclusive() {
    let end = Self.at(3, 21, 25)
    #expect(WallTime.nearest([Self.t(21, 25)], to: end, in: Self.moscow) == end)
    #expect(WallTime.nearest([Self.t(21, 25)], to: end, forwardOnly: true, in: Self.moscow) == end)
  }

  /// A2: `а до этого с 19:00` lands before the chain end, on the same day.
  @Test func theNearestMayBeEarlier() {
    #expect(
      WallTime.nearest([Self.t(19, 0)], to: Self.at(3, 21, 25), in: Self.moscow)
        == Self.at(3, 19, 0))
  }

  /// A2: `потом с 0:10` after 23:50 is the next day.
  @Test func theNearestCrossesMidnight() {
    #expect(
      WallTime.nearest([Self.t(0, 10)], to: Self.at(3, 23, 50), in: Self.moscow)
        == Self.at(4, 0, 10))
  }

  @Test func aWakeOnlyGoesForward() {
    let evening = Self.at(3, 21, 58)
    #expect(
      WallTime.nearest([Self.t(6, 30)], to: evening, forwardOnly: true, in: Self.moscow)
        == Self.at(4, 6, 30))
    #expect(
      WallTime.nearest([Self.t(21, 0)], to: evening, forwardOnly: true, in: Self.moscow)
        == Self.at(4, 21, 0))
    #expect(WallTime.nearest([Self.t(21, 0)], to: evening, in: Self.moscow) == Self.at(3, 21, 0))
  }

  @Test func anOpenHalfTakesTheNearer() {
    let halves = SpokenClock(Self.t(9, 0), twelveHour: true).halves
    #expect(WallTime.nearest(halves, to: Self.at(3, 21, 58), in: Self.moscow) == Self.at(3, 21, 0))
    let morning = SpokenClock(Self.t(6, 30), twelveHour: true).halves
    #expect(
      WallTime.nearest(morning, to: Self.at(3, 21, 58), forwardOnly: true, in: Self.moscow)
        == Self.at(4, 6, 30))
  }

  @Test func aTieGoesForward() {
    #expect(
      WallTime.nearest([Self.t(9, 0)], to: Self.at(3, 21, 0), in: Self.moscow) == Self.at(4, 9, 0))
  }

  @Test func nothingFurtherThanTwelveHoursOrADay() {
    let spring = Self.at(28, 1, 50, month: 3, zone: Self.berlin)
    #expect(WallTime.nearest([Self.t(2, 30)], to: spring, in: Self.berlin) == nil)
  }

  /// PR #117 round 1: forward, a skipped time is not the same time a day later.
  @Test func aSkippedTimeForwardIsNone() {
    let spring = Self.at(28, 1, 50, month: 3, zone: Self.berlin)
    #expect(
      WallTime.nearest([Self.t(2, 30)], to: spring, forwardOnly: true, in: Self.berlin) == nil)
    #expect(
      WallTime.nearest([Self.t(3, 30)], to: spring, forwardOnly: true, in: Self.berlin)
        == Self.at(28, 3, 30, month: 3, zone: Self.berlin))
  }

  /// PR #117 round 1: in the second pass of a repeated hour, the next time is in the same pass.
  @Test func aRepeatedHourKeepsItsPass() {
    let winter = TimeZone(secondsFromGMT: 3_600)!
    let end = Self.at(31, 2, 50, month: 10, zone: winter)
    #expect(
      WallTime.nearest([Self.t(2, 55)], to: end, in: Self.berlin)
        == Self.at(31, 2, 55, month: 10, zone: winter))
    #expect(
      WallTime.nearest([Self.t(2, 55)], to: end, forwardOnly: true, in: Self.berlin)
        == Self.at(31, 2, 55, month: 10, zone: winter))
  }
}
