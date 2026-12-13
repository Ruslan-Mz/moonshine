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
    #expect(first.serves == "Spring recital 2027")
    let carried = try #require(screen.rows.first { $0.title == "Recital programme chosen" })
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
  }
}
