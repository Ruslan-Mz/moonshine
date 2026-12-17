import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// R1c (`design/screens/quarterly-review.md` § Layout 2): section 2's words. Demo's Q3 and
/// invented values only.
@Suite(.serialized) struct QuarterLinesSectionTests {
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")
  static let zone = TimeZone(identifier: "Europe/Moscow")!
  let q3 = ReviewPeriod.quarter(year: 2026, quarter: 3)

  /// Demo on 1 Oct: today's lines by tier; hours only on 28–30 Sep until R1-Yd's workbook, so a
  /// line with no hours there reads `—`, never `0`.
  @MainActor @Test func demoShowsQ3sLinesByTier() async throws {
    let overview = try await demoOverview()
    let screen = QuarterReviewScreen(overview, period: q3, locale: Self.en)
    let section = screen.lines
    #expect(screen.linesTitle == "Lines over the quarter")
    #expect(screen.weeksLabel == "Q3 weeks")
    #expect(section.hoursState == .data)
    #expect(section.groups.first?.name == "Foundation")
    #expect(section.groups.last?.name == "Not in focus — on purpose")
    let rows = section.groups.flatMap(\.rows)
    #expect(rows.count == overview.workspace.lines.count)
    #expect(rows.allSatisfy { $0.weeks.count == 14 })
    #expect(rows.contains { $0.hours == "—" })
    #expect(!rows.contains { $0.hours == "0" || $0.hours.isEmpty })
    #expect(rows.first { $0.name.hasSuffix("Math") }?.budget.count == 2)
    #expect(rows.filter(\.isPaused).map(\.name) == ["✒️ Calligraphy"])
    #expect(!section.unreadable)
    let unreadable = QuarterReviewScreen(overview, period: q3, unreadable: true, locale: Self.en)
    #expect(unreadable.lines.unreadable)
  }

  /// A quarter wholly before the days the app reads is `not read`, never `no data`.
  @Test func aQuarterBeforeTheReadIsNotRead() {
    let now = Calendar.iso8601(in: Self.zone).date(
      from: DateComponents(year: 2028, month: 3, day: 10, hour: 12))!
    let screen = QuarterReviewScreen(
      Overview(workspace: Workspace(timeZone: Self.zone), now: now), period: q3,
      locale: Self.en)
    #expect(screen.lines.hoursState == .notRead)
    #expect(QuarterLinesSection.hours(nil, state: .notRead, Self.en) == "not read")
    #expect(QuarterLinesSection.hours(90, state: .noData, Self.ru) == "нет данных")
    #expect(QuarterLinesSection.hours(nil, state: .data, Self.en) == "—")
    #expect(QuarterLinesSection.hours(1300, state: .data, Self.en) == "21 h 40 min")
  }

  /// Each fact's words, EN and RU (owner, 2026-12-17, R1c decision 3: "fewer sessions").
  @Test func eachFactHasItsWords() throws {
    let day = try #require(LocalDay(year: 2026, month: 9, day: 2))
    let w = { ISOWeek(year: 2026, week: $0) }
    let since = Calendar.iso8601(in: Self.zone).date(
      from: DateComponents(year: 2026, month: 7, day: 6, hour: 0))!
    let cases: [(QuarterLine.Fact, String, String)] = [
      (
        .fewerSessions(from: w(35), to: w(36), back: w(37)),
        "fewer sessions in W35–W36, back to usual since W37",
        "меньше сессий в Н35–Н36, как обычно с Н37"
      ),
      (
        .fewerSessions(from: w(38), to: w(39), back: nil), "fewer sessions since W38",
        "меньше сессий с Н38"
      ),
      (.quietSince(day), "quiet since 2 Sep", "тихая с 2 сент."),
      (
        .paused(last: day), "paused on purpose · last activity 2 Sep",
        "на паузе намеренно · последняя активность 2 сент."
      ),
      (.paused(last: nil), "paused on purpose", "на паузе намеренно"),
      (.noActivity(since: nil), "no activity yet", "пока без активности"),
      (.noActivity(since: since), "no completions since 6 Jul", "нет выполненных задач с 6 июля"),
    ]
    for (fact, en, ru) in cases {
      #expect(QuarterLinesSection.fact(fact, year: 2026, zone: Self.zone, Self.en) == en)
      #expect(QuarterLinesSection.fact(fact, year: 2026, zone: Self.zone, Self.ru) == ru)
    }
  }
}
