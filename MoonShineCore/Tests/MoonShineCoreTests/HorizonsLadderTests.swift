import Foundation
import Testing

@testable import MoonShineCore

/// Horizons' ladder (`design/screens/horizons.md` § The ladder): which notes are rungs, their
/// order, and each place's parts. Moscow time; invented notes.
@Suite struct HorizonsLadderTests {
  let q4 = TestWorld.quarter(4, 2031)
  /// In Q4 2031, before its last 21 days.
  let now = TestWorld.date(2031, 11, 2)

  /// The quarter's note and the year's by the review's rule; every current corridor and lifetime
  /// with no line that ends after the shown quarter begins.
  @Test func theRungsAreTheNotesThatSpeakForTheShownQuarterAndBeyond() {
    var world = TestWorld()
    world.quarterNote(4, 2031)
    world.yearNote(2031, essence: nil)
    world.quarterNote(3, 2031)
    world.yearNote(2030, essence: nil)
    world.corridor("C/Running.md", from: (2030, 1), to: (2034, 12))
    world.horizonNote("C/Far.md", type: "horizon_corridor", targetYears: [2050])
    world.horizonNote("Life.md", type: "lifetime")
    world.corridor("C/Archived.md", from: (2030, 1), to: (2040, 12), status: " Superseded ")
    world.corridor("C/OneLine.md", from: (2030, 1), to: (2040, 12), line: "violin")
    world.horizonNote("Life/Line.md", type: "lifetime", line: "violin")
    // Ended the day the quarter began, and a corridor with no place at all.
    world.corridor("C/Ended.md", from: (2026, 1), to: (2031, 9))
    world.horizonNote("C/Nowhere.md", type: "horizon_corridor")
    world.horizonNote("Other.md", type: "month_plan")
    let page = world.overview(at: now).horizons(of: q4)
    #expect(
      Set(page.rungs.map(\.note.path)) == [
        "Years/Q4_2031.md", "Years/Y2031.md", "C/Running.md", "C/Far.md", "Life.md",
      ])
    #expect(page.quarter == q4)
  }

  /// A corridor that ends in the shown quarter, one day after it begins, is a rung.
  @Test func aCorridorEndingInsideTheQuarterIsARung() {
    var world = TestWorld()
    world.corridor("C/Short.md", from: (2028, 1), to: (2031, 10))
    // A last day that is the quarter's first day still counts (round 1).
    world.horizonNote(
      "C/OneDay.md", type: "horizon_corridor", scale: .years(4),
      period: Horizon(
        scale: .years(4), start: TestWorld.month(2028, 1),
        end: TestWorld.calendar.date(
          from: DateComponents(year: 2031, month: 10, day: 2))!))
    #expect(
      world.overview(at: now).horizons(of: q4).rungs.map(\.note.path) == [
        "C/Short.md", "C/OneDay.md",
      ])
  }

  /// The farthest end on top, a lifetime above all; of two that end together the longer, then
  /// the path. Target years alone are as long as nothing.
  @Test func theRungsStandByTheirEndThenTheirLengthThenTheirPath() {
    var world = TestWorld()
    world.quarterNote(4, 2031)
    world.yearNote(2031, essence: nil)
    world.corridor("C/B-long.md", from: (2030, 1), to: (2035, 12))
    world.corridor("C/A-short.md", from: (2033, 1), to: (2035, 12))
    world.horizonNote("C/A-years.md", type: "horizon_corridor", targetYears: [2035])
    world.corridor("C/C-same.md", from: (2033, 1), to: (2035, 12))
    world.horizonNote("C/Many.md", type: "horizon_corridor", targetYears: [2036, 2040, 2060])
    world.horizonNote("Z-Life.md", type: "lifetime")
    world.horizonNote("A-Life.md", type: "lifetime")
    let page = world.overview(at: now).horizons(of: q4)
    #expect(
      page.rungs.map(\.note.path) == [
        "A-Life.md", "Z-Life.md", "C/Many.md", "C/B-long.md", "C/A-short.md", "C/C-same.md",
        "C/A-years.md", "Years/Y2031.md", "Years/Q4_2031.md",
      ])
  }

  /// A quarter and a year say `this`, `next` or `last` from today's quarter and year, and
  /// nothing farther away.
  @Test func aQuarterAndAYearAreCountedFromToday() {
    var world = TestWorld()
    for (q, year) in [(2, 2030), (3, 2031), (4, 2031), (1, 2032), (2, 2032)] {
      world.quarterNote(q, year)
    }
    for year in 2029...2033 { world.yearNote(year, essence: nil) }
    let overview = world.overview(at: now)
    func places(_ q: Int, _ year: Int) -> [HorizonsRung.Place] {
      overview.horizons(of: TestWorld.quarter(q, year)).rungs.map(\.place)
    }
    #expect(places(4, 2031) == [.year(2031, .this), .quarter(TestWorld.quarter(4, 2031), .this)])
    #expect(places(1, 2032) == [.year(2032, .next), .quarter(TestWorld.quarter(1, 2032), .next)])
    #expect(places(3, 2031) == [.year(2031, .this), .quarter(TestWorld.quarter(3, 2031), .last)])
    #expect(places(2, 2032) == [.year(2032, .next), .quarter(TestWorld.quarter(2, 2032), nil)])
    #expect(places(2, 2030) == [.year(2030, .last), .quarter(TestWorld.quarter(2, 2030), nil)])
    #expect(
      overview.horizons(of: TestWorld.quarter(1, 2029)).rungs.map(\.place) == [.year(2029, nil)])
  }

  /// A range says its length while it holds the shown year, and nothing before it begins; its
  /// years are the calendar years its period touches.
  @Test func aRangeHasALengthOnlyWhileItHoldsTheShownYear() {
    var world = TestWorld()
    world.corridor("C/Now.md", from: (2029, 3), to: (2033, 6))
    world.corridor("C/Later.md", from: (2034, 1), to: (2036, 12))
    // The shown year as a range's first year and as its last (round 1).
    world.corridor("C/Begins.md", from: (2031, 1), to: (2032, 12))
    world.corridor("C/Ends.md", from: (2027, 1), to: (2031, 12))
    let places = world.overview(at: now).horizons(of: q4).rungs.map(\.place)
    #expect(
      places == [
        .range(first: 2034, last: 2036, length: nil), .range(first: 2029, last: 2033, length: 5),
        .range(first: 2031, last: 2032, length: 2), .range(first: 2027, last: 2031, length: 5),
      ])
  }

  /// A target year that is the shown year ends with the year, and is as long as it: in Q4 the
  /// quarter still stands at the foot. It has no distance (round 1).
  @Test func aTargetYearOfTheShownYearStandsAboveTheQuarter() {
    var world = TestWorld()
    world.quarterNote(4, 2031)
    world.yearNote(2031, essence: nil)
    world.horizonNote("C/This.md", type: "horizon_corridor", targetYears: [2031])
    let rungs = world.overview(at: now).horizons(of: q4).rungs
    #expect(rungs.map(\.note.path) == ["C/This.md", "Years/Y2031.md", "Years/Q4_2031.md"])
    #expect(rungs.first?.place == .targetYears([2031], distance: nil))
  }

  /// Notes kept from an import in another zone (the vault not read since) keep their years and
  /// quarters: they are read inside the period, not at its edges (round 1).
  @Test func notesStoredInAnotherZoneKeepTheirYearsAndQuarters() throws {
    for zone in ["Europe/Berlin", "Asia/Tokyo", "America/Los_Angeles"] {
      var world = TestWorld()
      world.quarterNote(4, 2031)
      world.yearNote(2031, essence: nil)
      world.yearNote(2032, essence: nil)
      world.corridor("C/Running.md", from: (2030, 1), to: (2034, 12))
      world.corridor("C/EndedWithQ3.md", from: (2028, 1), to: (2031, 9))
      world.workspace.timeZone = try #require(TimeZone(identifier: zone))
      let page = world.overview(at: now).horizons(of: q4)
      #expect(page.rungs.map(\.note.path).contains("C/EndedWithQ3.md") == false, "\(zone)")
      #expect(
        page.rungs.first { $0.note.path == "C/Running.md" }?.place
          == .range(first: 2030, last: 2034, length: 5), "\(zone)")
      #expect(page.steps == [q4, TestWorld.quarter(1, 2032)], "\(zone)")
    }
  }

  /// One target year is counted from the shown year, not from today; several are one rung with
  /// no distance. A corridor with a period stands by its period, its target years aside.
  @Test func targetYearsAreCountedFromTheShownYear() {
    var world = TestWorld()
    world.horizonNote("C/One.md", type: "horizon_corridor", targetYears: [2041])
    world.horizonNote("C/Several.md", type: "horizon_corridor", targetYears: [2045, 2055])
    world.corridor("C/Both.md", from: (2030, 1), to: (2032, 12), targetYears: [2070])
    let overview = world.overview(at: now)
    #expect(
      overview.horizons(of: q4).rungs.map(\.place) == [
        .targetYears([2045, 2055], distance: nil), .targetYears([2041], distance: 10),
        .range(first: 2030, last: 2032, length: 3),
      ])
    #expect(
      overview.horizons(of: TestWorld.quarter(2, 2033)).rungs.map(\.place) == [
        .targetYears([2045, 2055], distance: nil), .targetYears([2041], distance: 8),
      ])
  }

  /// A period inside one calendar year, months included, stands as that one target year, counted
  /// from the shown year and without words at it; its period still orders it (round 1, O1).
  @Test func aCorridorOfOneCalendarYearStandsAsThatTargetYear() {
    var world = TestWorld()
    world.corridor("C/Year.md", from: (2037, 1), to: (2037, 12))
    world.corridor("C/Months.md", from: (2038, 3), to: (2038, 6))
    world.corridor("C/Shown.md", from: (2031, 1), to: (2031, 12))
    world.horizonNote("C/Listed.md", type: "horizon_corridor", targetYears: [2038])
    #expect(
      world.overview(at: now).horizons(of: q4).rungs.map(\.place) == [
        .targetYears([2038], distance: 7), .targetYears([2038], distance: 7),
        .targetYears([2037], distance: 6), .targetYears([2031], distance: nil),
      ])
    #expect(
      world.overview(at: now).horizons(of: q4).rungs.map(\.note.path) == [
        "C/Listed.md", "C/Months.md", "C/Year.md", "C/Shown.md",
      ])
  }

  @Test func aLifetimeIsALifetime() {
    var world = TestWorld()
    world.horizonNote("Life.md", type: "lifetime", essence: "Gardens, and the people in them.")
    let rung = world.overview(at: now).horizons(of: q4).rungs.first
    #expect(rung?.place == .lifetime)
    #expect(rung?.note.essence == "Gardens, and the people in them.")
  }

  /// A year is shown as its first quarter, as the stepper takes a year without a quarter note.
  @Test func aYearIsShownAsItsFirstQuarter() {
    var world = TestWorld()
    world.yearNote(2032, essence: nil)
    let page = world.overview(at: now).horizons(of: .year(2032))
    #expect(page.quarter == TestWorld.quarter(1, 2032))
    #expect(page.rungs.map(\.place) == [.year(2032, .next)])
  }
}
