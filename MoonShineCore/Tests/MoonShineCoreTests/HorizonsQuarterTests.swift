import Foundation
import Testing

@testable import MoonShineCore

/// Which quarter Horizons opens on, and the quarters its stepper goes through (`design/screens/
/// horizons.md` § Which quarter; owner, 2026-12-29). Moscow time; invented dates and notes.
@Suite struct HorizonsQuarterTests {
  /// Before the last 21 days the running quarter, whatever notes there are.
  @Test func beforeItsLastTwentyOneDaysTheRunningQuarter() {
    var world = TestWorld()
    world.quarterNote(1, 2035)
    world.yearNote(2035, essence: nil)
    let overview = world.overview(at: TestWorld.date(2034, 12, 10, 23, 59))
    #expect(overview.defaultHorizonsQuarter == TestWorld.quarter(4, 2034))
  }

  /// From the first of the 21 days, the next quarter once it has a note of its own.
  @Test func inItsLastDaysTheNextQuarterWithANoteOfItsOwn() {
    let first = TestWorld.date(2034, 12, 11, 0, 1)
    #expect(TestWorld().overview(at: first).defaultHorizonsQuarter == TestWorld.quarter(4, 2034))
    var withQuarter = TestWorld()
    withQuarter.quarterNote(1, 2035)
    #expect(withQuarter.overview(at: first).defaultHorizonsQuarter == TestWorld.quarter(1, 2035))
    var september = TestWorld()
    september.quarterNote(4, 2034)
    #expect(
      september.overview(at: TestWorld.date(2034, 9, 10)).defaultHorizonsQuarter
        == TestWorld.quarter(4, 2034))
  }

  /// The year's note alone turns the page only onto a new year's first quarter: in March, June
  /// and September this quarter's goals stay in sight.
  @Test func aYearsNoteAloneTurnsThePageOnlyIntoANewYear() {
    var nextYear = TestWorld()
    nextYear.yearNote(2035, essence: nil)
    #expect(
      nextYear.overview(at: TestWorld.date(2034, 12, 11)).defaultHorizonsQuarter
        == TestWorld.quarter(1, 2035))
    var sameYear = TestWorld()
    sameYear.yearNote(2034, essence: nil)
    for (month, quarter) in [(3, 1), (6, 2), (9, 3)] {
      let late = TestWorld.date(2034, month, month == 3 ? 11 : 10)
      #expect(
        sameYear.overview(at: late).defaultHorizonsQuarter == TestWorld.quarter(quarter, 2034),
        "\(month)")
    }
  }

  /// Every quarter with a quarter note, the running one, and a year with a note and no quarter
  /// yet for its first; sorted, each once.
  @Test func theStepperGoesThroughTheQuartersWithANoteAndTheRunningOne() {
    var world = TestWorld()
    world.quarterNote(2, 2034)
    world.quarterNote(2, 2034, path: "Copy/Q2.md")
    world.quarterNote(4, 2034)
    world.yearNote(2034, essence: nil)
    world.yearNote(2036, essence: nil)
    // A quarter note of a year's period and a year note of a quarter's are no steps (round 1).
    world.horizonNote(
      "Q.md", type: "quarter_focus", scale: .year,
      period: ReviewPeriod.year(2037).horizon(TestWorld.calendar))
    world.horizonNote(
      "Y.md", type: "year_artifacts", scale: .quarter,
      period: TestWorld.quarter(3, 2038).horizon(TestWorld.calendar))
    let page = { (now: Date) in world.overview(at: now).horizons(of: TestWorld.quarter(2, 2034)) }
    #expect(
      page(TestWorld.date(2034, 5, 1)).steps == [
        TestWorld.quarter(2, 2034), TestWorld.quarter(4, 2034), TestWorld.quarter(1, 2036),
      ])
    #expect(
      page(TestWorld.date(2034, 8, 1)).steps == [
        TestWorld.quarter(2, 2034), TestWorld.quarter(3, 2034), TestWorld.quarter(4, 2034),
        TestWorld.quarter(1, 2036),
      ])
    let empty = TestWorld().overview(at: TestWorld.date(2034, 8, 1))
    #expect(empty.horizons(of: TestWorld.quarter(3, 2034)).steps == [TestWorld.quarter(3, 2034)])
  }

  /// The quarter it opens on is always a step: here a new year's first quarter, opened by the
  /// year's note while that year has only a later quarter note.
  @Test func theStepsAlwaysHoldTheDefaultQuarter() {
    var world = TestWorld()
    world.yearNote(2035, essence: nil)
    world.quarterNote(2, 2035)
    let overview = world.overview(at: TestWorld.date(2034, 12, 20))
    #expect(overview.defaultHorizonsQuarter == TestWorld.quarter(1, 2035))
    #expect(
      overview.horizons(of: overview.defaultHorizonsQuarter).steps == [
        TestWorld.quarter(4, 2034), TestWorld.quarter(1, 2035), TestWorld.quarter(2, 2035),
      ])
  }
}
