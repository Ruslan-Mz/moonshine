import Foundation
import MoonShineCore
import SwiftUI
import Testing

@testable import MoonShineMac

/// R1-Ya (`design/screens/year-review.md`): the reviewed year, section 1 and section 2 as the
/// app shows them. Demo's invented notes and workbook (Thu 1 Oct 2026, W40) and invented
/// workspaces only.
@Suite(.serialized) struct YearReviewScreenTests {
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")

  @MainActor func screen(_ overview: Overview, _ year: Int, _ locale: Locale) throws
    -> YearReviewScreen
  {
    let hours = try #require(YearReviewScreen.hours(overview, year: year))
    return YearReviewScreen(overview, year: year, hours: hours, unreadable: false, locale: locale)
  }

  /// October is not January: Demo reviews 2026, and its store speaks of no other year.
  @MainActor @Test func demoReviewsTwentyTwentySix() async throws {
    let overview = try await demoOverview()
    var shown: Int?
    let stepper = YearStepper(overview, shown: Binding(get: { shown }, set: { shown = $0 }))
    #expect(stepper.current == 2026)
    #expect(!stepper.canStep(by: 1))
    stepper.step(by: 1)
    #expect(stepper.current == 2026)
    stepper.goToDefault()
    #expect(shown == nil)

    #expect(YearReviewScreen.title(2026, Self.en) == "2026 review")
    #expect(
      YearReviewScreen.subtitle(2026, calendar: overview.calendar, Self.en)
        == "2026 · 53 ISO weeks · read-only — decisions go into the year note")
    #expect(YearReviewScreen.title(2026, Self.ru) == "Обзор 2026")
    #expect(
      YearReviewScreen.subtitle(2026, calendar: overview.calendar, Self.ru)
        == "2026 · 53 ISO-недели · только чтение — решения записываются в заметку года")
    #expect(
      YearReviewScreen.subtitle(2027, calendar: overview.calendar, Self.en).hasPrefix(
        "2027 · 52 ISO weeks · "))
  }

  /// Section 1: each year artifact with its steps; a carry drawn once with its last appearance
  /// (O3); the running quarter's unfinished step in focus; no step said so.
  @MainActor @Test func theArtifactsShowTheirQuarterSteps() async throws {
    let overview = try await demoOverview()
    let screen = try screen(overview, 2026, Self.en)
    #expect(screen.empty == nil)
    #expect(screen.artifactsTitle == "2026 artifacts — what happened")
    #expect(
      screen.artifactsCaption
        == "10 year artifacts from Artifacts 2026 · status as written in the note · under each, the quarter steps that serve it"
    )
    let recital = try #require(screen.rows.first { $0.key == "a26-05" })
    #expect(recital.statusText == "in progress")
    #expect(recital.steps.map(\.quarters) == ["Q3", "Q3 → Q4"])
    #expect(
      recital.steps.map(\.title) == [
        "Allemande — notes learned", "Spring recital programme chosen",
      ])
    #expect(recital.steps.map(\.outcomeText) == ["done", "done"])
    let eval = try #require(screen.rows.first { $0.key == "a26-03" })
    #expect(eval.steps.map(\.outcomeText) == ["done", "in focus"])
    let italian = try #require(screen.rows.first { $0.key == "a26-07" })
    #expect(italian.statusText == "planned")
    #expect(italian.steps.map(\.outcome) == [.toDecide])
    #expect(screen.rows.first { $0.key == "a26-01" }?.steps.isEmpty == true)
    #expect(screen.noQuarterStep == "no quarter step")

    let russian = try self.screen(overview, 2026, Self.ru)
    #expect(russian.artifactsTitle == "Артефакты 2026 — что получилось")
    #expect(russian.artifactsCaption?.hasPrefix("10 артефактов года из Artifacts 2026 · ") == true)
    #expect(
      russian.rows.first { $0.key == "a26-03" }?.steps.map(\.outcomeText) == ["сделан", "в фокусе"])
    #expect(russian.noQuarterStep == "нет шага в квартале")
  }

  /// Section 2 on Demo's W40 workbook: months before the first day with hours are one `no
  /// data` band, October runs, November and December are empty (O2).
  @MainActor @Test func theLinesOverTheYearStartAtTheFirstDayWithHours() async throws {
    let overview = try await demoOverview()
    let screen = try screen(overview, 2026, Self.en)
    #expect(screen.hours.firstDataDay == LocalDay(year: 2026, month: 9, day: 28))
    #expect(screen.bands.map(\.months) == [1...8])
    #expect(screen.bands.first.map(screen.bandHeader) == "Jan–Aug")
    #expect(screen.bands.first.map(screen.bandText) == "no data")
    #expect(screen.hours.states[9] == .running)
    #expect(screen.hours.states[10...] == [.future, .future])
    #expect(screen.dataDays == 4)
    #expect(screen.linesTitle == "Lines over the year")
    #expect(
      screen.linesCaption
        == "hours from the workbook · from 28 September · October so far, to Thu 1 Oct")
    #expect(
      screen.footnote
        == "Avg / week = the hours ÷ the weeks with data (since 28 September: 0.6). Cells are h:mm; empty means no hours."
    )
    let ai = try #require(
      screen.hours.lineGroups.flatMap(\.rows).first {
        if case .line(let line) = $0.kind { line.key == "ai" } else { false }
      })
    // `demo-data.md` § Week 40: Eval toolkit and Paper reading, 28–30 Sep and 1 Oct.
    #expect(ai.columns[8] == 1_015)
    #expect(ai.columns[9] == 285)
    #expect(ai.total == 1_300)
    #expect(screen.perWeek(ai.total) == "37 h 55 min")

    let russian = try self.screen(overview, 2026, Self.ru)
    #expect(
      russian.linesCaption
        == "часы из таблицы учёта · с 28 сентября · октябрь пока, до чт 1 окт")
    #expect(russian.bands.first.map(russian.bandHeader) == "янв–авг")
    #expect(russian.bands.first.map(russian.bandText) == "нет данных")
    // `design/copy.md` § Year review's headers, never ICU's `сент`, `нояб` (round 1).
    let headers = (1...12).map { YearReviewScreen.monthName($0, short: true, Self.ru) }
    #expect(
      headers == [
        "янв", "фев", "мар", "апр", "май", "июн", "июл", "авг", "сен", "окт", "ноя", "дек",
      ])
    #expect(YearReviewScreen.monthName(9, short: true, Self.en) == "Sep")
    #expect(YearReviewScreen.monthName(11, short: false, Self.ru) == "ноябрь")
    #expect(screen.averageSince == "from 28 September")
  }

  /// ‹ › step years inside the reviewable years: ‹ stops at the first, › at this year (round 1).
  @MainActor @Test func theStepperStepsYearsInsideTheBounds() {
    let zone = TimeZone(identifier: "Europe/Moscow")!
    let calendar = Calendar.iso8601(in: zone)
    var workspace = Workspace(timeZone: zone)
    workspace.notes.append(
      NoteRef(
        id: .generate(), refs: [], path: "Years/Artifacts_2025.md", title: "Artifacts 2025",
        type: "year_artifacts", scale: .year, period: ReviewPeriod.year(2025).horizon(calendar),
        parentLink: nil, lineKey: nil, status: nil))
    let overview = Overview(workspace: workspace, now: Date(timeIntervalSince1970: 1_790_000_000))
    var shown: Int?
    let stepper = YearStepper(overview, shown: Binding(get: { shown }, set: { shown = $0 }))
    #expect(stepper.bounds == 2025...2026)
    #expect(stepper.current == 2026)
    #expect(!stepper.canStep(by: 1))
    #expect(stepper.canStep(by: -1))
    stepper.step(by: -1)
    #expect(shown == 2025)
    #expect(stepper.current == 2025)
    #expect(!stepper.canStep(by: -1))
    stepper.step(by: -1)
    #expect(shown == 2025)
    stepper.step(by: 1)
    #expect(shown == 2026)
  }

  /// The hours are built once per year and read, and again when the year, the entries or the
  /// lines change (A9; round 1).
  @MainActor @Test func theHoursCacheRebuildsOnlyForAnotherYearOrRead() async throws {
    let overview = try await demoOverview()
    let cache = YearHoursCache()
    let first = try #require(cache.hours(overview, year: 2026))
    #expect(first.tracked == cache.hours(overview, year: 2026)?.tracked)
    let other = try #require(cache.hours(overview, year: 2025))
    #expect(other.columns.first?.lowerBound == LocalDay(year: 2025, month: 1, day: 1))
    #expect(other.tracked == nil)
    let again = try #require(cache.hours(overview, year: 2026))
    #expect(again.columns.first?.lowerBound == LocalDay(year: 2026, month: 1, day: 1))
    #expect(again.tracked == first.tracked)

    // One more entry on 1 Oct, on a line the workbook has no minutes for that day (so nothing
    // replaces a workbook figure): the same year is built again with it.
    let piano = try #require(overview.workspace.lines.first { $0.key == "piano" })
    let day = try #require(LocalDay(year: 2026, month: 10, day: 1))
    let extra = try TimeEntry.validated(
      day: day, clock: nil, minutes: 30, subject: .line(piano.id), source: .manual)
    let more = Overview(
      workspace: overview.workspace, now: overview.now,
      logged: LoggedTime(entries: overview.logged.entries + [extra]))
    let rebuilt = try #require(cache.hours(more, year: 2026))
    #expect(rebuilt.tracked?.total == first.tracked?.total.map { $0 + 30 })
  }

  /// Section 3 (R1-Yc): Demo's clean 2027 notes, so no problem row (O5); the questions linked
  /// to their notes; no hours in Q4 not asked while the stored hours can't be read (A2).
  @MainActor @Test func demoSetsUpTheNextYear() async throws {
    let overview = try await demoOverview()
    let screen = try screen(overview, 2026, Self.en)
    #expect(screen.setupTitle == "2027 setup")
    #expect(screen.setupCaption == "what next year is about · decided in Artifacts 2027")
    #expect(screen.tiersCaption == "Lines by tier · budget note")
    #expect(screen.nextCaption == "2027 artifacts · 4 · from Artifacts 2027")
    #expect(
      screen.nextRows.map(\.title) == [
        "Spring recital performed", "Eval toolkit v2", "Practice-drift paper submitted",
        "Italian B1 exam",
      ])
    #expect(screen.nextRows.map(\.emoji) == ["🎻", "🤖", "🔬", "🇮🇹"])
    #expect(screen.noNextNoteTexts.isEmpty)
    #expect(!screen.setup.questions.contains { if case .problem = $0.kind { true } else { false } })
    let left = screen.questions.filter {
      $0.text.hasSuffix(", not carried to 2027: carry, reshape or drop?")
    }
    #expect(!left.isEmpty)
    #expect(left.allSatisfy { $0.link == "Open Artifacts 2026" })
    #expect(
      screen.questions.contains {
        $0.text == "7 active lines — the plan says 3–5. Move 2 to maintenance or not in focus?"
          && $0.link == "Open budget note"
      })
    let noHours = screen.questions.filter { $0.text.hasSuffix(", no hours in Q4") }
    #expect(!noHours.isEmpty)
    #expect(noHours.allSatisfy { $0.link == "Open budget note" })

    let hours = try #require(YearReviewScreen.hours(overview, year: 2026))
    let unreadable = YearReviewScreen(
      overview, year: 2026, hours: hours, unreadable: true, locale: Self.en)
    #expect(!unreadable.questions.contains { $0.text.hasSuffix(", no hours in Q4") })
    #expect(unreadable.questions.count == screen.questions.count - noHours.count)

    let ru = try self.screen(overview, 2026, Self.ru)
    #expect(ru.setupTitle == "Настройка 2027")
    #expect(ru.setupCaption == "о чём следующий год · решается в Artifacts 2027")
    #expect(ru.nextCaption == "Артефакты 2027 · 4 · из Artifacts 2027")
    #expect(
      ru.questions.contains {
        $0.text.hasSuffix(", не перенесён в 2027: перенести, переформулировать или снять?")
          && $0.link == "Открыть Artifacts 2026"
      })
  }

  /// The new notes' problems in their notes' words (owner, 2026-12-17: duplicates by line, a
  /// focus link by line); no 2027 note, or a rejected note that may be it (C3).
  @MainActor @Test func theNextYearsProblemsAndMissingNoteAreSaid() throws {
    let problem = { (problem: NoteProblem, locale: Locale) in
      YearReviewScreen.problem(problem, "Год_2027", locale)
    }
    #expect(
      problem(.duplicateID(lines: [14, 22]), Self.en)
        == "Год_2027: an artifact id appears more than once (lines 14, 22)")
    #expect(
      problem(.duplicateID(lines: [14]), Self.en)
        == "Год_2027: an artifact id appears more than once (line 14)")
    #expect(
      problem(.duplicateID(lines: []), Self.en)
        == "Год_2027: an artifact id appears more than once")
    #expect(
      problem(.unresolvedServes("a27-recital"), Self.en)
        == "Год_2027: serves a27-recital names no year artifact")
    #expect(
      problem(.unresolvedFocus(line: 8), Self.en)
        == "Год_2027: a focus link on line 8 names no year artifact")
    #expect(
      problem(.unknownLine("guitar"), Self.en) == "Год_2027: line guitar is not in the budget note")
    #expect(
      problem(.unknownLine("guitar"), Self.ru) == "Год_2027: линии guitar нет в заметке бюджета")
    #expect(
      problem(.duplicateID(lines: [14, 22]), Self.ru)
        == "Год_2027: id артефакта встречается больше одного раза (строки 14, 22)")

    let zone = TimeZone(identifier: "Europe/Moscow")!
    let now = Date(timeIntervalSince1970: 1_790_000_000)
    var workspace = Workspace(timeZone: zone)
    let none = try screen(Overview(workspace: workspace, now: now), 2026, Self.en)
    #expect(none.noNextNoteTexts == ["No 2027 year note yet"])
    #expect(none.setupCaption == "what next year is about")
    #expect(none.nextCaption == nil)
    workspace.issues = [
      .vault(path: "Years/Год_2027.md", line: nil, problem: VaultProblem(.malformedYAML))
    ]
    let rejected = try screen(Overview(workspace: workspace, now: now), 2026, Self.en)
    #expect(
      rejected.noNextNoteTexts == [
        "No 2027 year note read — a note could not be read: Years/Год_2027.md"
      ])
    let ru = try screen(Overview(workspace: workspace, now: now), 2026, Self.ru)
    #expect(
      ru.noNextNoteTexts == [
        "Заметка года 2027 не прочитана — не удалось прочитать заметку: Years/Год_2027.md"
      ])
  }

  /// Not "no note": with the vault not read nothing can be said; no year note, or one without
  /// artifacts, says so (A7); no hours at all, and years before the read, say so (C1).
  @MainActor @Test func theEmptyStatesAreSaid() throws {
    let zone = TimeZone(identifier: "Europe/Moscow")!
    let now = Date(timeIntervalSince1970: 1_790_000_000)
    let unread = Workspace(timeZone: zone, issues: [.vaultWide(VaultProblem(.vaultNotChosen))])
    let notRead = try screen(Overview(workspace: unread, now: now), 2026, Self.en)
    #expect(notRead.empty == .vaultNotRead)
    #expect(notRead.emptyText == "The vault was not read — the status bar says why")

    let empty = try screen(Overview(workspace: Workspace(timeZone: zone), now: now), 2026, Self.en)
    #expect(empty.empty == .noNote)
    #expect(empty.emptyText == "No year note for 2026")
    #expect(empty.artifactsCaption == nil)
    #expect(empty.linesCaption == "no hours from the workbook yet")
    #expect(empty.footnote == nil)

    var workspace = Workspace(timeZone: zone)
    let calendar = Calendar.iso8601(in: zone)
    workspace.notes.append(
      NoteRef(
        id: .generate(), refs: [], path: "Years/Artifacts_2026.md", title: "Artifacts 2026",
        type: "year_artifacts", scale: .year,
        period: ReviewPeriod.year(2026).horizon(calendar), parentLink: nil, lineKey: nil,
        status: nil))
    let bare = try screen(Overview(workspace: workspace, now: now), 2026, Self.en)
    #expect(bare.empty == .noArtifacts)
    #expect(bare.emptyText == "The year note lists no artifacts")

    // 2023 lies before the read (from 1 January of last year): every month is not read.
    let old = try screen(Overview(workspace: Workspace(timeZone: zone), now: now), 2023, Self.en)
    #expect(old.bands.map(\.months) == [1...12])
    #expect(old.bands.first.map(old.bandText) == "not read")
    // Not read is never reported as none (round 1).
    #expect(old.linesCaption == "this year's hours were not read")
  }
}
