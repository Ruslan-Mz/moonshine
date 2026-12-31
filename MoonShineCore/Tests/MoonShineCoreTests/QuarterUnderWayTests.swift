import Foundation
import Testing

@testable import MoonShineCore

/// U-16: a running quarter is under way until its last 21 days, and in review from then on and
/// once it has ended. Invented notes and artifacts only.
@Suite struct QuarterUnderWayTests {
  static func day(_ y: Int, _ m: Int, _ d: Int) throws -> LocalDay {
    try #require(LocalDay(year: y, month: m, day: d))
  }

  /// Quarters of 90 (Q1 2027), 91 (Q2 2027) and 92 days (Q3 2027, Q4 2026): the last day under
  /// way and the first in review, which is 21 days before the next quarter starts.
  @Test(arguments: [
    (2027, 1, (3, 10), (3, 11)), (2027, 2, (6, 9), (6, 10)), (2027, 3, (9, 9), (9, 10)),
    (2026, 4, (12, 10), (12, 11)),
  ])
  func theLastDayUnderWayAndTheFirstInReview(
    year: Int, quarter: Int, underWay: (Int, Int), inReview: (Int, Int)
  ) throws {
    let period = ReviewPeriod.quarter(year: year, quarter: quarter)
    let last = try Self.day(year, underWay.0, underWay.1)
    let first = try Self.day(year, inReview.0, inReview.1)
    #expect(period.reviewFrom == first)
    #expect(period.isUnderWay(today: last))
    #expect(!period.isUnderWay(today: first))
    let days = try #require(period.days)
    #expect(period.isUnderWay(today: days.lowerBound))
    #expect(!period.isUnderWay(today: days.upperBound))
  }

  @Test func anEndedQuarterThePreviousOneAndAYearAreInReview() throws {
    let q3 = ReviewPeriod.quarter(year: 2026, quarter: 3)
    let q4 = ReviewPeriod.quarter(year: 2026, quarter: 4)
    // Ended.
    #expect(!q3.isUnderWay(today: try Self.day(2026, 10, 1)))
    // The previous one in the next quarter's first 14 days.
    #expect(!q4.isUnderWay(today: try Self.day(2027, 1, 5)))
    // Not begun: the stepper never shows it, and it is not under way either.
    #expect(!q4.isUnderWay(today: try Self.day(2026, 9, 30)))
    #expect(!ReviewPeriod.year(2027).isUnderWay(today: try Self.day(2027, 2, 1)))
    #expect(ReviewPeriod.year(2027).reviewFrom == nil)
  }

  // MARK: The review

  static func review(on date: Date) -> PeriodReview {
    var world = TestWorld()
    let calendar = TestWorld.calendar
    let q1 = ReviewPeriod.quarter(year: 2027, quarter: 1)
    let note = world.note(
      "Years/2027-Q1_focus.md", type: "quarter_focus", scale: .quarter,
      period: q1.horizon(calendar))
    // Open, then done, carried and dropped: only the open one depends on the day (PR #139).
    let kinds: [(String, ArtifactStatus, LocalDay?, String?)] = [
      ("open", .inProgress, nil, nil), ("done", .done, LocalDay(year: 2027, month: 2, day: 1), nil),
      ("carried", .inProgress, nil, "2027-Q2"), ("dropped", .dropped, nil, nil),
    ]
    for (key, status, done, carried) in kinds {
      world.workspace.artifacts.append(
        Artifact(
          id: .generate(), refs: [], key: key, title: key, lineIDs: [], status: status,
          priority: false, noteID: note.id, done: done, carriedTo: carried, serves: nil))
    }
    return Overview(workspace: world.workspace, now: date).review(of: q1)
  }

  @Test func underWayAnUnfinishedArtifactIsInFocusAndNotAskedAbout() {
    let review = Self.review(on: TestWorld.date(2027, 3, 10, 23, 59))
    #expect(review.underWay)
    #expect(review.outcomes.map(\.outcome) == [.inFocus, .done, .carried(to: "2027-Q2"), .dropped])
    #expect(!review.questions.contains { if case .decide = $0.kind { true } else { false } })
  }

  @Test func inReviewAnUnfinishedArtifactIsToDecideAndAskedAbout() {
    let review = Self.review(on: TestWorld.date(2027, 3, 11, 0, 1))
    #expect(!review.underWay)
    #expect(
      review.outcomes.map(\.outcome) == [.toDecide, .done, .carried(to: "2027-Q2"), .dropped])
    #expect(review.questions.contains { if case .decide = $0.kind { true } else { false } })
  }
}
