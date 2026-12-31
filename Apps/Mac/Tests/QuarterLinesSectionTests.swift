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

  /// Demo on 1 Oct: today's lines by tier. Since R1-Yd's workbook Q3 has all 92 data days, and
  /// 🤖's hours are `design/demo-data.md`'s Q3 hours (340:20); 🇯🇵 has none in Q3 (its last Kana
  /// hours are 30 Jun), so it reads `—`, never `0`.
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
    #expect(rows.first { $0.name.hasSuffix("AI/ML") }?.hours == "340 h 20 min")
    #expect(rows.filter { $0.hours == "—" }.map(\.name) == ["🇯🇵 Japanese"])
    #expect(!rows.contains { $0.hours == "0" || $0.hours.isEmpty })
    #expect(rows.first { $0.name.hasSuffix("Math") }?.budget.count == 2)
    #expect(rows.filter(\.isPaused).map(\.name) == ["✒️ Calligraphy"])
    #expect(!section.unreadable)
    let unreadable = QuarterReviewScreen(overview, period: q3, unreadable: true, locale: Self.en)
    #expect(unreadable.lines.unreadable)
  }

  /// Invented Q3, reviewed on 10 Dec: three sessions and 3 h of workbook hours (PR #105 round 1).
  /// Hours from the ledger; Avg / week = minutes × 7 ÷ data days (3 Aug–30 Sep, 59 days); sessions
  /// over their own days (1 Jul–30 Sep, 92), or the count alone with none; `—` for a line with no
  /// hours; `no data` in both columns when the read quarter has no data day.
  @Test func theNumbersComeFromTheLedgerAndTheirOwnDays() throws {
    let calendar = Calendar.iso8601(in: Self.zone)
    let date = { (m: Int, d: Int) in
      calendar.date(from: DateComponents(year: 2026, month: m, day: d, hour: 12))!
    }
    func line(_ key: LineKey, budget: Double?) -> Line {
      Line(
        id: .generate(), refs: [], key: key, name: key.rawValue.capitalized, emoji: nil,
        block: "Creative", state: .active, budgetHoursPerWeek: budget, parentLink: nil,
        taskRules: LineTaskRules())
    }
    let violin = line("violin", budget: 2)
    let piano = line("piano", budget: 1)
    func task(_ title: String, completed: Date?, occurrenceOf: TaskItemID?) -> TaskItem {
      TaskItem(
        id: .generate(), refs: [], title: title, projectID: nil, parentTaskID: nil, tagIDs: [],
        status: completed == nil ? .available : .completed, flagged: false, plannedAt: nil,
        deferUntil: nil, dueAt: nil, effectivePlannedAt: nil, effectiveDeferUntil: nil,
        effectiveDueAt: nil, estimateMinutes: nil, completedAt: completed, modifiedAt: nil,
        occurrenceOf: occurrenceOf, line: .line(violin.id))
    }
    let live = task("Scales", completed: nil, occurrenceOf: nil)
    let sessions = [date(7, 8), date(8, 12), date(9, 16)].map {
      task("Scales", completed: $0, occurrenceOf: live.id)
    }
    func entry(_ d: Int) throws -> TimeEntry {
      let day = try #require(LocalDay(year: 2026, month: 8, day: d))
      return try TimeEntry.validated(
        day: day, clock: nil, minutes: 90, subject: .line(violin.id), source: .excel,
        sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Violin"))
    }
    func section(
      _ since: Date, _ entries: [TimeEntry], tasks: [TaskItem]? = nil
    ) -> [String: QuarterLinesSection.Row] {
      let workspace = Workspace(
        timeZone: Self.zone, lines: [violin, piano], tasks: tasks ?? [live] + sessions,
        completedSince: since)
      let overview = Overview(
        workspace: workspace, now: date(12, 10), logged: LoggedTime(entries: entries))
      let rows = QuarterReviewScreen(overview, period: q3, locale: Self.en).lines.groups
        .flatMap(\.rows)
      return Dictionary(uniqueKeysWithValues: rows.map { ($0.name, $0) })
    }
    let rows = section(date(7, 1), [try entry(3), try entry(4)])
    #expect(rows["Violin"]?.hours == "3 h")
    // 180 × 7 ÷ 59 = 21.4 min.
    #expect(rows["Violin"]?.perWeek == "21 min")
    // 3 × 7 ÷ 92 = 0.23.
    #expect(rows["Violin"]?.sessions == "3 · 0.2 / week")
    #expect(rows["Piano"]?.hours == "—")
    #expect(rows["Piano"]?.sessions == "0 · 0.0 / week")
    // Known only from Mon 5 Oct, with no earlier completion: no known day in Q3, the count alone.
    let unknown = section(date(10, 7), [], tasks: [live])
    #expect(unknown["Violin"]?.sessions == "0")
    // No day of Q3 known: no fact (PR #105 round 2).
    #expect(unknown["Violin"]?.fact == nil)
    // First active on 1 Oct, reviewed in Q3: said of the quarter (PR #105 round 1).
    let october = [live, task("Scales", completed: date(10, 1), occurrenceOf: live.id)]
    #expect(section(date(7, 1), [], tasks: october)["Violin"]?.fact == "no activity in Q3")
    let empty = section(date(7, 1), [])
    #expect(empty["Violin"]?.hours == "no data")
    #expect(empty["Violin"]?.perWeek == "no data")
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
      (.noActivity, "no activity in Q3", "нет активности в Q3"),
    ]
    for (fact, en, ru) in cases {
      #expect(
        QuarterLinesSection.fact(fact, year: 2026, quarter: "Q3", underWay: false, Self.en) == en)
      #expect(
        QuarterLinesSection.fact(fact, year: 2026, quarter: "Q3", underWay: false, Self.ru) == ru)
    }
  }
}
