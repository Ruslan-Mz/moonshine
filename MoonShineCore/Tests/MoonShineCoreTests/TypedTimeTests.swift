import Foundation
import Testing

@testable import MoonShineCore

/// The Time field of an add-time row (`design/screens/add-time.md` § Fields; LT2c). Invented
/// values only.
@Suite struct TypedTimeTests {
  static func t(_ h: Int, _ m: Int) -> ClockTime { ClockTime(hour: h, minute: m)! }
  static let ghost = t(21, 34)

  static func parse(
    _ text: String, ghost: ClockTime? = nil, nextDayEnd: Int = TypedTime.latestNextDayEnd
  ) -> Result<TypedTime, TypedTime.Refusal> {
    TypedTime.parse(text, ghost: ghost, nextDayEnd: nextDayEnd)
  }

  /// LT2c-3: with the sleep bound an end before the start may fall up to 12:00 the next day.
  @Test func theSleepBoundReachesNoon() {
    let night = TypedTime.range(start: Self.t(23, 20), end: Self.t(7, 5), chained: false)
    #expect(Self.parse("23:20–07:05", nextDayEnd: TypedTime.latestSleepEnd) == .success(night))
    #expect(
      Self.parse("23:20–07:05")
        == .failure(.endBeforeStart(start: Self.t(23, 20), end: Self.t(7, 5))))
    #expect(
      Self.parse("23:20–12:30", nextDayEnd: TypedTime.latestSleepEnd)
        == .failure(.endBeforeStart(start: Self.t(23, 20), end: Self.t(12, 30))))
  }

  @Test func aClockTimeIsAMinuteOfTheDay() {
    #expect(ClockTime(hour: 24, minute: 0) == nil)
    #expect(ClockTime(hour: 23, minute: 60) == nil)
    #expect(ClockTime(hour: -1, minute: 0) == nil)
    #expect(Self.t(21, 34).minuteOfDay == 1294)
    #expect(Self.t(0, 0) < Self.t(0, 1))
  }

  @Test(arguments: [
    ("40", 40), ("1:20", 80), ("1h20", 80), ("1h", 60), ("90m", 90), ("90min", 90), (" 25 ", 25),
    ("1 h 20 m", 80), ("2h05m", 125), ("1ч20", 80), ("45мин", 45), ("45м", 45), ("1440", 1440),
  ])
  func minutesHaveNoClockTimes(_ text: String, _ minutes: Int) {
    #expect(Self.parse(text) == .success(.minutes(minutes)))
    #expect(Self.parse(text, ghost: Self.ghost) == .success(.minutes(minutes)))
  }

  @Test(arguments: ["21:40–22:20", "21:40-22:20", "21:40 — 22:20", "2140 2220", "21.40-22.20"])
  func aRangeIsFromAndTo(_ text: String) {
    let range = TypedTime.range(start: Self.t(21, 40), end: Self.t(22, 20), chained: false)
    #expect(Self.parse(text) == .success(range))
    #expect(range.minutes == 40)
    #expect(!range.crossesMidnight)
  }

  @Test func aShortHourReads() {
    #expect(
      Self.parse("9:05-9:35")
        == .success(.range(start: Self.t(9, 5), end: Self.t(9, 35), chained: false)))
    #expect(
      Self.parse("905 935")
        == .success(.range(start: Self.t(9, 5), end: Self.t(9, 35), chained: false)))
  }

  @Test func aChainStartsAtTheGhost() {
    let to2214 = TypedTime.range(start: Self.ghost, end: Self.t(22, 14), chained: true)
    #expect(Self.parse("-22:14", ghost: Self.ghost) == .success(to2214))
    #expect(Self.parse("–22:14", ghost: Self.ghost) == .success(to2214))
  }

  /// PR #115 round 1: `+40` is elapsed minutes from the ghost, which the draft resolves from its
  /// instant, so a clock change between them does not change the length.
  @Test func plusIsMinutesAfterTheGhost() {
    #expect(Self.parse("+40", ghost: Self.ghost) == .success(.after(minutes: 40)))
    #expect(Self.parse("+ 40", ghost: Self.ghost) == .success(.after(minutes: 40)))
    #expect(Self.parse("+1h", ghost: Self.ghost) == .success(.after(minutes: 60)))
    #expect(Self.parse("+8h", ghost: Self.t(22, 0)) == .success(.after(minutes: 480)))
    #expect(TypedTime.after(minutes: 40).minutes == 40)
  }

  @Test func aChainWithoutAGhostDoesNotRead() {
    #expect(Self.parse("+40") == .failure(.unreadable))
    #expect(Self.parse("-22:14") == .failure(.unreadable))
  }

  @Test func anEndUpToFourInTheMorningIsAfterMidnight() {
    let late = TypedTime.range(start: Self.t(23, 40), end: Self.t(0, 20), chained: false)
    #expect(Self.parse("23:40–00:20") == .success(late))
    #expect(late.crossesMidnight)
    #expect(late.minutes == 40)
    #expect(
      Self.parse("23:00-04:00")
        == .success(.range(start: Self.t(23, 0), end: Self.t(4, 0), chained: false)))
    #expect(
      Self.parse("23:40-00:00")
        == .success(.range(start: Self.t(23, 40), end: Self.t(0, 0), chained: false)))
    #expect(
      Self.parse("23:00-04:01")
        == .failure(.endBeforeStart(start: Self.t(23, 0), end: Self.t(4, 1))))
    #expect(
      Self.parse("22:30-21:40")
        == .failure(.endBeforeStart(start: Self.t(22, 30), end: Self.t(21, 40))))
  }

  @Test func nothingTypedIsEmpty() {
    #expect(Self.parse("") == .success(.empty))
    #expect(Self.parse("   ") == .success(.empty))
    #expect(TypedTime.empty.minutes == nil)
  }

  @Test(arguments: ["0", "0m", "0h", "21:40-21:40", "0:00"])
  func zeroMinutesAreRefused(_ text: String) {
    #expect(Self.parse(text) == .failure(.zero))
  }

  @Test func zeroAfterTheGhostIsRefused() {
    #expect(Self.parse("+0", ghost: Self.ghost) == .failure(.zero))
    #expect(Self.parse("-21:34", ghost: Self.ghost) == .failure(.zero))
  }

  @Test(arguments: [
    "22:7", "abc", "25:00-26:00", "1:75", "1h75", "h20", "21:40-22:20-23:00",
    "99999999999999999999",
    "21:4o-22:20", "40x", "-", "+",
  ])
  func otherTextDoesNotRead(_ text: String) {
    #expect(Self.parse(text, ghost: Self.ghost) == .failure(.unreadable))
  }

  @Test func aStartWithNoEndIsIncomplete() {
    #expect(Self.parse("22:14–") == .failure(.incomplete))
    #expect(Self.parse("22:14 -") == .failure(.incomplete))
  }

  @Test func moreThanADayIsRefused() {
    #expect(Self.parse("1441") == .failure(.overADay))
    #expect(Self.parse("25h") == .failure(.overADay))
    #expect(Self.parse("+1441", ghost: Self.ghost) == .failure(.overADay))
    // PR #115 round 1: a whole day from the ghost read as 0 minutes on the clock.
    #expect(Self.parse("+1440", ghost: Self.ghost) == .failure(.overADay))
    #expect(Self.parse("+24h", ghost: Self.ghost) == .failure(.overADay))
    #expect(Self.parse("+1439", ghost: Self.ghost) == .success(.after(minutes: 1439)))
  }

  @Test func printedFormsHoldNoTime() {
    let values: [Any] = [
      TypedTime.range(start: Self.t(21, 34), end: Self.t(22, 14), chained: true), Self.t(21, 34),
      TypedTime.minutes(47),
    ]
    for value in values {
      var dumped = ""
      dump(value, to: &dumped)
      for text in [String(describing: value), String(reflecting: value), dumped] {
        #expect(!text.contains("21") && !text.contains("34") && !text.contains("47"))
      }
    }
  }
}
