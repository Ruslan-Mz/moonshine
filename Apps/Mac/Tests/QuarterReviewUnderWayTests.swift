import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// U-16: the review of a quarter that is under way says where it goes and asks for nothing;
/// in its last 21 days and once it has ended, nothing changes. Demo's invented notes, on a test
/// clock.
@MainActor @Suite(.serialized) struct QuarterReviewUnderWayTests {
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")
  let q4 = ReviewPeriod.quarter(year: 2026, quarter: 4)
  let q1 = ReviewPeriod.quarter(year: 2027, quarter: 1)

  /// Demo's workspace on `y-m-d` at noon in its zone; one Demo load for two days, as Demo makes
  /// its ids anew on each.
  func overview(_ y: Int, _ m: Int, _ d: Int, of demo: Overview? = nil) async throws -> Overview {
    let base: Overview
    if let demo { base = demo } else { base = try await demoOverview() }
    let noon = try #require(
      base.calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12)))
    return Overview(workspace: base.workspace, now: noon, logged: base.logged)
  }

  @Test func underWayTheUnfinishedAreInFocusAndTheHeadingSaysSoFar() async throws {
    let demo = try await demoOverview()
    let tenth = try await overview(2026, 12, 10, of: demo)
    let underWay = QuarterReviewScreen(tenth, period: q4, locale: Self.en)
    let inReview = QuarterReviewScreen(
      try await overview(2026, 12, 11, of: demo), period: q4, locale: Self.en)
    #expect(underWay.review.underWay)
    #expect(!inReview.review.underWay)
    #expect(underWay.sectionTitle == "Q4 focus — so far")
    #expect(inReview.sectionTitle == "Q4 focus — what happened")
    let focused = underWay.rows.filter { $0.outcome == .inFocus }
    #expect(!focused.isEmpty)
    #expect(!underWay.rows.contains { $0.outcome == .toDecide })
    #expect(focused.allSatisfy { $0.outcomeText == "in focus" })
    // The same artifacts are to decide from the 11th, with the same facts.
    for row in focused {
      let later = try #require(inReview.rows.first { $0.id == row.id })
      #expect(later.outcome == .toDecide)
      #expect(later.outcomeText == "to decide")
      #expect(later.evidence == row.evidence)
    }
    let russian = QuarterReviewScreen(tenth, period: q4, locale: Self.ru)
    #expect(russian.sectionTitle == "Фокус Q4 — пока")
    let russianFocused = russian.rows.filter { $0.outcome == .inFocus }
    #expect(russianFocused.allSatisfy { $0.outcomeText == "в фокусе" })
  }

  @Test func underWaySectionThreeAndTheQuestionsWaitForTheirDay() async throws {
    let q4UnderWay = QuarterReviewScreen(
      try await overview(2026, 12, 10), period: q4, locale: Self.en)
    #expect(
      q4UnderWay.comesOnText == "Q1 2027 setup and the questions come on 11 December")
    #expect(
      QuarterReviewScreen(try await overview(2026, 12, 10), period: q4, locale: Self.ru)
        .comesOnText == "Настройка Q1 2027 и вопросы появятся 11 декабря")
    #expect(
      QuarterReviewScreen(try await overview(2026, 12, 11), period: q4, locale: Self.en)
        .comesOnText == nil)
    // The brief's own quarter: Q1 2027, 90 days, in review from 11 March.
    #expect(
      QuarterReviewScreen(try await overview(2027, 3, 10), period: q1, locale: Self.en)
        .comesOnText == "Q2 setup and the questions come on 11 March")
    #expect(
      QuarterReviewScreen(try await overview(2027, 3, 10), period: q1, locale: Self.ru)
        .comesOnText == "Настройка Q2 и вопросы появятся 11 марта")
    #expect(
      QuarterReviewScreen(try await overview(2027, 3, 11), period: q1, locale: Self.en)
        .comesOnText == nil)
  }

  @Test func underWayNoActivityIsSoFar() {
    #expect(
      QuarterLinesSection.fact(.noActivity, year: 2027, quarter: "Q1", underWay: true, Self.en)
        == "no activity in Q1 so far")
    #expect(
      QuarterLinesSection.fact(.noActivity, year: 2027, quarter: "Q1", underWay: true, Self.ru)
        == "в Q1 пока нет активности")
    #expect(
      QuarterLinesSection.fact(.noActivity, year: 2027, quarter: "Q1", underWay: false, Self.en)
        == "no activity in Q1")
  }

  /// PR #139 round 1: the page's own rows, so the wiring of `underWay` is held too. Demo's lines
  /// all have activity before Q4 (`quiet since`), so an invented line with none is added.
  @Test func theLinesSectionSaysSoFarOnThePage() async throws {
    let demo = try await demoOverview()
    var workspace = demo.workspace
    let fresh = Line(
      id: .generate(), refs: [], key: "fresh", name: "Fresh", emoji: nil, block: "Invented",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
    workspace.lines.append(fresh)
    func fact(_ d: Int) throws -> String? {
      let noon = try #require(
        demo.calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: 12)))
      let screen = QuarterReviewScreen(
        Overview(workspace: workspace, now: noon, logged: demo.logged), period: q4,
        locale: Self.en)
      return screen.lines.groups.flatMap(\.rows).first { $0.id == fresh.id }?.fact
    }
    #expect(try fact(10) == "no activity in Q4 so far")
    #expect(try fact(11) == "no activity in Q4")
  }
}
