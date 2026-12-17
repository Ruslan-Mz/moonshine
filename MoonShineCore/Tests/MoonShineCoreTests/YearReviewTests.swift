import Foundation
import Testing

@testable import MoonShineCore

/// R1-Y (`design/screens/year-review.md` § Mode and period, § 1): the reviewed year, its default
/// and week count, and each year artifact with the quarter steps that serve it. Moscow time;
/// invented data.
@Suite struct YearReviewTests {
  let calendar = TestWorld.calendar

  func quarter(_ q: Int, _ year: Int = 2026) -> ReviewPeriod { .quarter(year: year, quarter: q) }

  func quarterNote(_ world: inout TestWorld, _ q: Int, path: String? = nil) -> NoteRef {
    world.note(
      path ?? "Years/2026-Q\(q)_focus.md", type: "quarter_focus", scale: .quarter,
      period: quarter(q).horizon(calendar))
  }

  @discardableResult
  func artifact(
    _ world: inout TestWorld, _ key: String, title: String? = nil, line: Line? = nil,
    status: ArtifactStatus = .inProgress, in note: NoteRef, carriedTo: String? = nil,
    serves: String? = nil
  ) -> Artifact {
    let artifact = Artifact(
      id: .generate(), refs: [], key: key, title: title ?? key,
      lineIDs: line.map { [$0.id] } ?? [], status: status, priority: false, noteID: note.id,
      done: nil, carriedTo: carriedTo, serves: serves)
    world.workspace.artifacts.append(artifact)
    return artifact
  }

  // MARK: The year

  /// December and every month but January review the current year; January the previous one.
  @Test func theDefaultYearIsLastYearOnlyInJanuary() {
    let cases: [(Date, Int)] = [
      (TestWorld.date(2026, 12, 31, 23, 59), 2026), (TestWorld.date(2027, 1, 1, 0, 1), 2026),
      (TestWorld.date(2027, 1, 31), 2026), (TestWorld.date(2027, 2, 1), 2027),
      (TestWorld.date(2026, 6, 15), 2026),
    ]
    for (now, expected) in cases {
      #expect(ReviewPeriod.defaultYear(now: now, calendar: calendar) == expected, "\(now)")
    }
  }

  /// ISO weeks of the ISO year, not the weeks that meet the calendar year (53 for 2027 too).
  @Test func aYearHasFiftyTwoOrFiftyThreeISOWeeks() {
    #expect(ReviewPeriod.isoWeekCount(year: 2020, calendar: calendar) == 53)
    #expect(ReviewPeriod.isoWeekCount(year: 2026, calendar: calendar) == 53)
    #expect(ReviewPeriod.isoWeekCount(year: 2027, calendar: calendar) == 52)
    #expect(ReviewPeriod.year(2027).weeks(calendar).count == 53)
  }

  /// From the earliest year note or `knownSince`, to the current year, and never without the
  /// default year (January reviews last year even with nothing stored for it).
  @Test func theReviewableYearsHoldTheDefault() {
    var world = TestWorld()
    world.yearNote(2025)
    #expect(
      Overview(workspace: world.workspace, now: TestWorld.date(2026, 10, 2)).reviewableYears
        == 2025...2026)
    let empty = TestWorld().workspace
    let october = Overview(workspace: empty, now: TestWorld.date(2026, 10, 2))
    #expect(october.reviewableYears == 2026...2026)
    let january = Overview(workspace: empty, now: TestWorld.date(2027, 1, 5))
    #expect(january.reviewableYears == 2026...2027)
    // `knownSince` reaches further back than any year note (round 1).
    var known = TestWorld()
    known.workspace.completedSince = TestWorld.date(2024, 3, 17)
    #expect(
      Overview(workspace: known.workspace, now: TestWorld.date(2026, 10, 2)).reviewableYears
        == 2024...2026)
  }

  // MARK: Steps

  /// Steps are the four quarter notes' artifacts whose `serves` names the year artifact; a key in
  /// two quarters is one carry, drawn once with the last appearance's title and outcome (O3).
  @Test func eachYearArtifactHasItsQuarterSteps() throws {
    var world = TestWorld()
    let violin = world.line("violin")
    let year = world.yearNote(2026)
    let q3 = quarterNote(&world, 3)
    let q4 = quarterNote(&world, 4)
    artifact(&world, "eval", in: year)
    artifact(&world, "recital", line: violin, in: year)
    artifact(&world, "drift", in: year)
    artifact(&world, "pullups", status: .planned, in: year)
    artifact(&world, "harness", status: .done, in: q3, serves: "eval")
    artifact(
      &world, "programme", title: "Programme chosen", in: q3, carriedTo: "2026-Q4",
      serves: "recital")
    artifact(&world, "related", status: .dropped, in: q3, serves: "drift")
    artifact(&world, "outline", in: q3, serves: "drift")
    artifact(&world, "elsewhere", in: q3, serves: "a25-old")
    artifact(&world, "lonely", in: q3, carriedTo: "2026-Q4", serves: "drift")
    artifact(&world, "publish", in: q4, serves: "eval")
    artifact(
      &world, "programme", title: "Spring programme chosen", status: .done, in: q4,
      serves: "recital")

    let review = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 27))
      .yearReview(of: 2026)
    #expect(review.note?.id == year.id)
    #expect(review.artifacts.map(\.artifact.key) == ["eval", "recital", "drift", "pullups"])
    let byKey = Dictionary(uniqueKeysWithValues: review.artifacts.map { ($0.artifact.key, $0) })
    let eval = try #require(byKey["eval"]?.steps)
    #expect(eval.map(\.artifact.key) == ["harness", "publish"])
    #expect(eval.map(\.outcome) == [.done, .inFocus])
    #expect(eval.map(\.first) == [3, 4])
    let recital = try #require(byKey["recital"])
    #expect(recital.line == violin)
    #expect(recital.steps.count == 1)
    #expect(recital.steps.first?.first == 3)
    #expect(recital.steps.first?.last == 4)
    #expect(recital.steps.first?.artifact.title == "Spring programme chosen")
    #expect(recital.steps.first?.outcome == .done)
    // Q3 has ended: dropped and to decide; a carry with no later appearance stays carried.
    let drift = try #require(byKey["drift"]?.steps)
    #expect(drift.map(\.outcome) == [.dropped, .toDecide, .carried(to: "2026-Q4")])
    #expect(drift.last?.last == 3)
    #expect(byKey["pullups"]?.steps.isEmpty == true)
  }

  /// Q10: on 28 Dec the same Q4 artifact is to decide on the quarterly review and in focus here;
  /// a quarter not yet begun is in focus too (C4).
  @Test func anUnfinishedStepIsInFocusUntilItsQuarterEnds() {
    var world = TestWorld()
    let year = world.yearNote(2026)
    artifact(&world, "eval", in: year)
    artifact(&world, "publish", in: quarterNote(&world, 4), serves: "eval")
    artifact(&world, "plan", in: quarterNote(&world, 3), serves: "eval")
    let december = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 28))
    #expect(december.review(of: quarter(4)).outcomes.map(\.outcome) == [.toDecide])
    let steps = december.yearReview(of: 2026).artifacts.first?.steps
    #expect(steps?.map(\.outcome) == [.toDecide, .inFocus])
    let june = Overview(workspace: world.workspace, now: TestWorld.date(2026, 6, 15))
    let juneSteps = june.yearReview(of: 2026).artifacts.first?.steps
    #expect(juneSteps?.map(\.outcome) == [.inFocus, .inFocus])
    // The boundary: Q3's last day is still in focus, the next day it is to decide (round 1).
    let lastDay = Overview(workspace: world.workspace, now: TestWorld.date(2026, 9, 30, 23, 59))
    #expect(lastDay.yearReview(of: 2026).artifacts.first?.steps.first?.outcome == .inFocus)
    let nextDay = Overview(workspace: world.workspace, now: TestWorld.date(2026, 10, 1, 0, 1))
    #expect(nextDay.yearReview(of: 2026).artifacts.first?.steps.first?.outcome == .toDecide)
  }

  /// A key used again in a later quarter without `carried_to` is a step of its own: ids are
  /// unique only within a period, and a carry is written (PR #102 round 1).
  @Test func aReusedKeyWithoutACarryIsAStepOfItsOwn() {
    var world = TestWorld()
    let year = world.yearNote(2026)
    artifact(&world, "goal", in: year)
    let q1 = quarterNote(&world, 1)
    let q3 = quarterNote(&world, 3)
    artifact(&world, "step", title: "First part", status: .done, in: q1, serves: "goal")
    artifact(&world, "step", title: "Second part", in: q3, serves: "goal")
    let overview = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 14))
    let steps = overview.yearReview(of: 2026).artifacts.first?.steps ?? []
    #expect(steps.map(\.artifact.title) == ["First part", "Second part"])
    #expect(steps.map(\.first) == [1, 3])
    #expect(steps.map(\.last) == [1, 3])
    #expect(steps.map(\.outcome) == [.done, .toDecide])
  }

  /// A `carried_to` naming another quarter than the one the key comes back in does not join
  /// them: Q1 carries to Q2, the key returns in Q3, so Q1 reads carried and Q3 is a step of its
  /// own (PR #102 round 2, deferred to R1-Yb).
  @Test func aCarryToAnotherQuarterDoesNotJoinALaterReuse() {
    var world = TestWorld()
    let year = world.yearNote(2026)
    artifact(&world, "goal", in: year)
    let q1 = quarterNote(&world, 1)
    let q3 = quarterNote(&world, 3)
    artifact(&world, "step", title: "First part", in: q1, carriedTo: "2026-Q2", serves: "goal")
    artifact(&world, "step", title: "Later part", status: .done, in: q3, serves: "goal")
    let overview = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 14))
    let steps = overview.yearReview(of: 2026).artifacts.first?.steps ?? []
    #expect(steps.map(\.artifact.title) == ["First part", "Later part"])
    #expect(steps.map(\.first) == [1, 3])
    #expect(steps.map(\.last) == [1, 3])
    #expect(steps.map(\.outcome) == [.carried(to: "2026-Q2"), .done])
  }

  /// The one note rule of the quarterly review: a stored copy without artifacts gives way.
  @Test func theYearNoteFollowsTheOneRule() {
    var world = TestWorld()
    let copy = world.note(
      "Years/Artifacts_2026 (a copy).md", type: "year_artifacts", scale: .year,
      period: ReviewPeriod.year(2026).horizon(calendar))
    let original = world.yearNote(2026)
    artifact(&world, "eval", in: original)
    let review = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 27))
      .yearReview(of: 2026)
    #expect(review.note?.id == original.id)
    #expect(review.note?.id != copy.id)
    #expect(review.artifacts.map(\.artifact.key) == ["eval"])
  }

  @Test func noYearNoteGivesNoArtifacts() {
    var world = TestWorld()
    let next = world.yearNote(2027)
    let review = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 27))
      .yearReview(of: 2026)
    #expect(review.note == nil)
    #expect(review.artifacts.isEmpty)
    #expect(review.nextNote?.id == next.id)
  }
}
