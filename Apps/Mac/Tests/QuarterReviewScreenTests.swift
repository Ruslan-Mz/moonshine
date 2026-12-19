import Foundation
import MoonShineCore
import SwiftUI
import Testing

@testable import MoonShineMac

/// R1a (`design/screens/quarterly-review.md`): the reviewed quarter and section 1 as the app
/// shows them. Demo's invented Q3 note (`design/demo-data.md` § Quarterly review) only.
@Suite(.serialized) struct QuarterReviewScreenTests {
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")
  let q3 = ReviewPeriod.quarter(year: 2026, quarter: 3)
  let q4 = ReviewPeriod.quarter(year: 2026, quarter: 4)

  @MainActor @Test func demoReviewsQ3WithItsSevenArtifacts() async throws {
    let overview = try await demoOverview()
    var shown: ReviewPeriod?
    let stepper = QuarterStepper(overview, shown: Binding(get: { shown }, set: { shown = $0 }))
    #expect(stepper.current == q3)
    #expect(!stepper.canStep(by: -1))
    #expect(stepper.canStep(by: 1))
    stepper.step(by: 1)
    #expect(shown == q4)

    let screen = QuarterReviewScreen(overview, period: q3, locale: Self.en)
    #expect(screen.title == "Q3 2026 review")
    #expect(
      screen.subtitle
        == "July – September · 14 ISO weeks · read-only — decisions go into the quarter note")
    // Gregorian months whatever the locale's calendar (round 1).
    for identifier in ["en_GB@calendar=hebrew", "en_GB@calendar=islamic"] {
      let other = QuarterReviewScreen(overview, period: q3, locale: Locale(identifier: identifier))
      #expect(other.subtitle.hasPrefix("July – September · "), "\(identifier)")
    }
    #expect(screen.sectionTitle == "Q3 focus — what happened")
    #expect(screen.nextNoteButton == "Open Q4 2026 focus")
    #expect(screen.empty == nil)
    #expect(screen.rows.count == 7)
    let first = try #require(screen.rows.first)
    #expect(first.title == "Allemande — notes learned")
    #expect(first.outcomeText == "done")
    #expect(first.evidence == "done 18 Sep")
    // Only the year view's steps serve a year artifact since R1-Yd's reshape.
    #expect(first.serves == nil)
    let carried = try #require(screen.rows.first { $0.title == "Recital programme chosen" })
    #expect(carried.serves == "Spring recital programme")
    #expect(carried.outcomeText == "carried to Q4")
    #expect(carried.evidence == "continues as “Spring recital programme chosen”")
    let open = try #require(screen.rows.first { $0.title == "Italian A2 exam" })
    #expect(open.outcomeText == "to decide")
  }

  @MainActor @Test func theWordsReadInRussian() async throws {
    let overview = try await demoOverview()
    let screen = QuarterReviewScreen(overview, period: q3, locale: Self.ru)
    #expect(screen.title == "Обзор Q3 2026")
    let subtitle = [
      "Июль – сентябрь", "14 ISO-недель", "только чтение — решения записываются в заметку квартала",
    ]
    #expect(screen.subtitle == subtitle.joined(separator: " · "))
    #expect(screen.sectionTitle == "Фокус Q3 — что получилось")
    #expect(screen.rows.first?.outcomeText == "сделан")
    let carried = screen.rows.first { $0.title == "Recital programme chosen" }
    #expect(carried?.outcomeText == "перенесён в Q4")
    #expect(screen.rows.first { $0.title == "Italian A2 exam" }?.outcomeText == "решить")
  }

  @Test func eachFactHasItsWords() throws {
    let day = try #require(LocalDay(year: 2026, month: 9, day: 2))
    let cases: [(ArtifactOutcome.Evidence, String)] = [
      (.inNote(period: "2026-Q4"), "in the Q4 note"),
      (.notInNote(period: "2026-Q4"), "not in the Q4 note yet"),
      (.noNote(period: "2027-Q1"), "no Q1 2027 note yet"),
      (.lastActivity(day), "last activity 2 Sep"), (.quietSince(day), "line quiet since 2 Sep"),
      (.paused, "line paused on purpose"),
      (.doneOn(try #require(LocalDay(year: 2025, month: 12, day: 30))), "done 30 Dec 2025"),
    ]
    for (evidence, text) in cases {
      #expect(QuarterReviewScreen.evidence(evidence, year: 2026, Self.en) == text)
    }
    #expect(QuarterReviewScreen.outcome(.dropped, year: 2026, Self.en) == "dropped on purpose")
    #expect(
      QuarterReviewScreen.outcome(.carried(to: "2027"), year: 2026, Self.en) == "carried to 2027")
  }

  /// R1b, section 3 on Demo's 1 Oct: today's tiers, Q4's artifacts, the questions. Since R1-Yd's
  /// workbook from 4 May the data days start before 1 Jul, so (e) asks for 🇯🇵 Japanese alone:
  /// every other line with a budget has Q3 hours (owner, 2026-12-14, R1b decisions 1 (b)).
  @MainActor @Test func demoSetsUpQ4() async throws {
    let overview = try await demoOverview()
    let screen = QuarterReviewScreen(overview, period: q3, locale: Self.en)
    #expect(screen.setupTitle == "Q4 setup")
    #expect(screen.tiers.map(\.name).first == "Foundation")
    #expect(screen.tiers.first?.chips.first?.text == "🧘 Core practice · floor 3 h/day")
    #expect(screen.tiers.last?.name == "Not in focus — on purpose")
    #expect(
      screen.activeText
        == "7 active lines — the plan says 3–5. Move 2 to maintenance or not in focus?")
    #expect(screen.budgetNoteNowText == nil)
    #expect(screen.noNextNoteText == nil)
    let programme = try #require(
      screen.nextRows.first { $0.detail?.hasPrefix("carried from") == true })
    #expect(programme.detail?.hasPrefix("carried from Q3") == true)
    let texts = screen.questions.map(\.text)
    #expect(texts.contains("Italian A2 exam — carry, reshape or drop?"))
    #expect(texts.contains(screen.activeText ?? "-"))
    #expect(texts.contains("Weekly budgets for Q4 — still right?"))
    let noHours = texts.filter { $0.contains("no hours in") }
    #expect(noHours == ["🇯🇵 Japanese — budget 1 h / week, no hours in Q3"])
    #expect(screen.questions.allSatisfy { $0.note != nil })
    // The inspector: the note's keys as written.
    #expect(screen.inspectorFields.first == "period: 2026-Q3")
    #expect(screen.inspectorArtifacts.first?.fields.contains("done: 2026-09-18") == true)
    // An older quarter's tiers are today's.
    let older = QuarterReviewScreen(overview, period: q3.previous, locale: Self.en)
    #expect(older.budgetNoteNowText == "as the budget note says now")
  }

  /// (e) is not asked while the stored hours can't be read, as in the year review (A2; PR #106
  /// round 1, owner); the other questions stay.
  @MainActor @Test func noHoursIsNotAskedWhileTheHoursCantBeRead() async throws {
    let overview = try await demoOverview()
    let read = QuarterReviewScreen(overview, period: q4, locale: Self.en)
    let noHours = read.questions.filter { $0.text.hasSuffix(", no hours in Q4") }
    #expect(!noHours.isEmpty)
    let unreadable = QuarterReviewScreen(overview, period: q4, unreadable: true, locale: Self.en)
    #expect(!unreadable.questions.contains { $0.text.hasSuffix(", no hours in Q4") })
    #expect(unreadable.questions.count == read.questions.count - noHours.count)
    #expect(unreadable.questions.map(\.id) == Array(0..<unreadable.questions.count))
  }

  @MainActor @Test func theSetupReadsInRussian() async throws {
    let overview = try await demoOverview()
    let screen = QuarterReviewScreen(overview, period: q3, locale: Self.ru)
    #expect(screen.setupTitle == "Настройка Q4")
    #expect(
      screen.activeText
        == "7 активных линий — по плану 3–5. Перевести 2 линии на поддержание или из фокуса?")
    let texts = screen.questions.map(\.text)
    #expect(texts.contains("Italian A2 exam — перенести, переформулировать или снять?"))
    #expect(texts.contains("Недельные бюджеты на Q4 — всё ещё верны?"))
    #expect(screen.noQuestionsText == "Вопросов к этому обзору нет")
  }

  /// Each question's words, the no-hours row with Time's budget words.
  @Test func eachQuestionHasItsWords() throws {
    let japanese = Line(
      id: .generate(), refs: [], key: "japanese", name: "Japanese", emoji: "🇯🇵",
      block: "Languages", state: .active, budgetHoursPerWeek: 1, parentLink: nil,
      taskRules: LineTaskRules())
    let step = Artifact(
      id: .generate(), refs: [], key: "a27-01", title: "Spring recital", lineIDs: [],
      status: .planned, priority: true, noteID: nil)
    let q1 = ReviewPeriod.quarter(year: 2027, quarter: 1)
    #expect(
      QuarterReviewScreen.question(.noHours(japanese), reviewed: q3, Self.en)
        == "🇯🇵 Japanese — budget 1 h / week, no hours in Q3")
    #expect(
      QuarterReviewScreen.question(.yearStep(step, next: q1), reviewed: q4, Self.en)
        == "Spring recital — what must happen in Q1 2027?")
    #expect(
      QuarterReviewScreen.question(.budgets(next: q1), reviewed: q4, Self.en)
        == "Weekly budgets for Q1 2027 — still right?")
  }

  /// As many to move as are above the plan's max (owner, 2026-12-14, PR #103 round 1, fix
  /// (b)), with the RU plural forms: 1 линию, 4 линии, 5 линий.
  @Test func theActiveRowNamesHowManyAreAboveMax() throws {
    let plan = try #require(ActiveLines(min: 3, max: 5))
    let cases: [(Int, String, String)] = [
      (
        6, "6 active lines — the plan says 3–5. Move 1 to maintenance or not in focus?",
        "6 активных линий — по плану 3–5. Перевести 1 линию на поддержание или из фокуса?"
      ),
      (
        9, "9 active lines — the plan says 3–5. Move 4 to maintenance or not in focus?",
        "9 активных линий — по плану 3–5. Перевести 4 линии на поддержание или из фокуса?"
      ),
      (
        10, "10 active lines — the plan says 3–5. Move 5 to maintenance or not in focus?",
        "10 активных линий — по плану 3–5. Перевести 5 линий на поддержание или из фокуса?"
      ),
    ]
    for (count, en, ru) in cases {
      let above = ActiveAbove(count: count, rule: plan)
      #expect(QuarterReviewScreen.active(above, Self.en) == en)
      #expect(QuarterReviewScreen.active(above, Self.ru) == ru)
    }
  }

  /// Not "no note": with the vault not read nothing can be said about the note.
  @Test func aVaultNotReadIsSaidSo() {
    let zone = TimeZone(identifier: "Europe/Moscow")!
    let now = Date(timeIntervalSince1970: 1_790_000_000)
    let unread = Workspace(timeZone: zone, issues: [.vaultWide(VaultProblem(.vaultNotChosen))])
    let screen = QuarterReviewScreen(
      Overview(workspace: unread, now: now), period: q3, locale: Self.en)
    #expect(screen.empty == .vaultNotRead)
    #expect(screen.emptyText == "The vault was not read — the status bar says why")
    let read = QuarterReviewScreen(
      Overview(workspace: Workspace(timeZone: zone), now: now), period: q3, locale: Self.en)
    #expect(read.empty == .noNote)
    #expect(read.emptyText == "No quarter note for Q3 2026")
    #expect(read.nextNoteButton == nil)
    // Section 3 says "no note yet" only when the vault was read (R1b).
    #expect(screen.noNextNoteText == nil)
    #expect(read.noNextNoteText == "No Q4 note yet")
    #expect(read.questions.isEmpty)
    #expect(read.noQuestionsText == "No questions for this review")
  }
}
