import AppKit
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
        == "5 year artifacts from Artifacts 2026 · status as written in the note · under each, the quarter steps that serve it"
    )
    // `Год_2026` as `design/demo-data.md` § Year review has it (R1-Yd).
    #expect(
      screen.rows.map(\.key) == [
        "a26-eval-toolkit", "a26-recital-programme", "a26-drift-paper", "a26-pullups",
        "a26-linear-algebra",
      ])
    let recital = try #require(screen.rows.first { $0.key == "a26-recital-programme" })
    #expect(recital.statusText == "in progress")
    #expect(recital.steps.map(\.quarters) == ["Q3 → Q4"])
    #expect(recital.steps.map(\.title) == ["Spring recital programme chosen"])
    #expect(recital.steps.map(\.outcomeText) == ["done"])
    let eval = try #require(screen.rows.first { $0.key == "a26-eval-toolkit" })
    #expect(eval.steps.map(\.outcomeText) == ["done", "in focus"])
    let drift = try #require(screen.rows.first { $0.key == "a26-drift-paper" })
    #expect(drift.steps.map(\.outcomeText) == ["in focus"])
    let pullups = try #require(screen.rows.first { $0.key == "a26-pullups" })
    #expect(pullups.statusText == "planned")
    #expect(pullups.steps.isEmpty)
    // Demo's Q4 title, not the artboard's `ch. 5–8` (`design/demo-data.md` § Year review).
    let algebra = try #require(screen.rows.first { $0.key == "a26-linear-algebra" })
    #expect(algebra.statusText == "done")
    #expect(algebra.steps.map(\.title) == ["Linear algebra ch. 1–4"])
    #expect(algebra.steps.map(\.outcomeText) == ["done"])
    #expect(screen.noQuarterStep == "no quarter step")

    let russian = try self.screen(overview, 2026, Self.ru)
    #expect(russian.artifactsTitle == "Артефакты 2026 — что получилось")
    #expect(russian.artifactsCaption?.hasPrefix("5 артефактов года из Artifacts 2026 · ") == true)
    #expect(
      russian.rows.first { $0.key == "a26-eval-toolkit" }?.steps.map(\.outcomeText) == [
        "сделан", "в фокусе",
      ])
    #expect(russian.noQuarterStep == "нет шага в квартале")
  }

  /// Section 2 on Demo's workbook from Mon 4 May (R1-Yd): months before the first day with hours
  /// are one `no data` band, October runs, November and December are empty (O2).
  @MainActor @Test func theLinesOverTheYearStartAtTheFirstDayWithHours() async throws {
    let overview = try await demoOverview()
    let screen = try screen(overview, 2026, Self.en)
    #expect(screen.hours.firstDataDay == LocalDay(year: 2026, month: 5, day: 4))
    #expect(screen.bands.map(\.months) == [1...4])
    #expect(screen.bands.first.map(screen.bandHeader) == "Jan–Apr")
    #expect(screen.bands.first.map(screen.bandText) == "no data")
    #expect(screen.hours.states[9] == .running)
    #expect(screen.hours.states[10...] == [.future, .future])
    // 4 May – 1 Oct: 28 + 30 + 31 + 31 + 30 + 1.
    #expect(screen.dataDays == 151)
    #expect(screen.linesTitle == "Lines over the year")
    #expect(
      screen.linesCaption
        == "hours from the workbook · from 4 May · October so far, to Thu 1 Oct")
    // Q3 has ended and holds all its 92 days: its column and footnote part (R1-Yb).
    #expect(
      screen.footnote
        == "Avg / week = the hours ÷ the weeks with data (since 4 May: 21.6; Q3: 92 days = 13.1). Cells are h:mm; empty means no hours."
    )
    let ai = try #require(
      screen.hours.lineGroups.flatMap(\.rows).first {
        if case .line(let line) = $0.kind { line.key == "ai" } else { false }
      })
    // `demo-data.md` § Year review: Eval toolkit and Paper reading, May to September, and
    // § Week 40's 1 Oct (225 + 60).
    #expect(ai.columns[8] == 7_785)
    #expect(ai.columns[9] == 285)
    #expect(ai.total == 34_860)
    #expect(screen.perWeek(ai.total) == "26 h 56 min")

    let russian = try self.screen(overview, 2026, Self.ru)
    #expect(
      russian.linesCaption
        == "часы из таблицы учёта · с 4 мая · октябрь пока, до чт 1 окт")
    #expect(russian.bands.first.map(russian.bandHeader) == "янв–апр")
    #expect(russian.bands.first.map(russian.bandText) == "нет данных")
    // `design/copy.md` § Year review's headers, never ICU's `сент`, `нояб` (round 1).
    let headers = (1...12).map { YearReviewScreen.monthName($0, short: true, Self.ru) }
    #expect(
      headers == [
        "янв", "фев", "мар", "апр", "май", "июн", "июл", "авг", "сен", "окт", "ноя", "дек",
      ])
    #expect(YearReviewScreen.monthName(9, short: true, Self.en) == "Sep")
    #expect(YearReviewScreen.monthName(11, short: false, Self.ru) == "ноябрь")
    #expect(screen.averageSince == "from 4 May")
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

  /// The hours are built once per year and read, and again when the year, the entries, the
  /// lines or the read change (A9; round 1; the build counter, PR #102 round 2).
  @MainActor @Test func theHoursCacheRebuildsOnlyForAnotherYearOrRead() async throws {
    let overview = try await demoOverview()
    let cache = YearHoursCache()
    let first = try #require(cache.hours(overview, year: 2026))
    #expect(first.tracked == cache.hours(overview, year: 2026)?.tracked)
    #expect(cache.builds == 1)
    let other = try #require(cache.hours(overview, year: 2025))
    #expect(cache.builds == 2)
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
    #expect(cache.builds == 4)
    _ = cache.hours(more, year: 2026)
    #expect(cache.builds == 4)

    // The lines change (one renamed): built again.
    var renamed = more.workspace
    renamed.lines[0] = Line(
      id: renamed.lines[0].id, refs: renamed.lines[0].refs, key: renamed.lines[0].key,
      name: "Renamed", emoji: renamed.lines[0].emoji, block: renamed.lines[0].block,
      state: renamed.lines[0].state, budgetHoursPerWeek: renamed.lines[0].budgetHoursPerWeek,
      parentLink: renamed.lines[0].parentLink, taskRules: renamed.lines[0].taskRules,
      foundation: renamed.lines[0].foundation,
      floorHoursPerDay: renamed.lines[0].floorHoursPerDay)
    _ = cache.hours(Overview(workspace: renamed, now: more.now, logged: more.logged), year: 2026)
    #expect(cache.builds == 5)

    // A later day moves the read (today and its window): built again.
    let later = Overview(
      workspace: renamed, now: more.now.addingTimeInterval(86_400), logged: more.logged)
    _ = cache.hours(later, year: 2026)
    #expect(cache.builds == 6)
  }

  /// Avg / week · Q3 on Demo: Q3 ended on 30 Sep and holds all its 92 days (R1-Yd); a year with
  /// no ended quarter, or whose ended quarter has no data day, has no column (A2, A3).
  @MainActor @Test func theQuarterColumnShowsOnlyWithAnEndedQuarterWithData() async throws {
    let overview = try await demoOverview()
    let screen = try screen(overview, 2026, Self.en)
    #expect(screen.quarter == .quarter(year: 2026, quarter: 3))
    #expect(screen.quarterHeader == "Q3")
    let ai = try #require(screen.row(YearCell(row: screen.selectableRows[2], column: 8)))
    // AI/ML, Q3: 340:20 × 7 ÷ 92 days = 25:54 (`design/demo-data.md:308`).
    #expect(ai.columns[8] == 7_785)
    #expect(screen.quarterPerWeek(ai.columns) == "25 h 54 min")
    #expect(screen.selectableColumns.last == YearCell.quarter)

    let zone = TimeZone(identifier: "Europe/Moscow")!
    let now = Date(timeIntervalSince1970: 1_790_000_000)
    let empty = try self.screen(
      Overview(workspace: Workspace(timeZone: zone), now: now), 2026, Self.en)
    #expect(empty.quarter == nil)
    #expect(empty.quarterHeader == nil)
  }

  /// ↑↓←→ on Demo (workbook from 4 May, R1-Yd): the first arrow chooses the first row's May,
  /// never January in the band; → walks June to October, Year, Budget, Avg / week, Q3 and stops;
  /// ← stops at May (A1, A5).
  @MainActor @Test func theArrowsMoveOverTheCellsWithHours() async throws {
    let overview = try await demoOverview()
    let screen = try screen(overview, 2026, Self.en)
    let rows = screen.selectableRows
    let first = try #require(screen.moved(nil, columns: 1))
    #expect(first == YearCell(row: rows[0], column: 4))
    #expect(screen.moved(nil, rows: -1)?.row == rows.last)
    var cell: YearCell? = first
    var columns: [Int] = []
    for _ in 0..<11 {
      cell = screen.moved(cell, columns: 1)
      columns.append(cell?.column ?? -1)
    }
    #expect(columns == [5, 6, 7, 8, 9, 12, 13, 14, 15, 15, 15])
    #expect(screen.moved(first, columns: -1) == first)
    #expect(screen.moved(first, rows: -1) == first)
    #expect(screen.moved(first, rows: 1) == YearCell(row: rows[1], column: 4))
    // A choice on a row the table no longer has starts again.
    let gone = YearCell(row: .removedLines, column: 4)
    #expect(screen.moved(gone, rows: 1) == first)
  }

  /// U-7: a click on the chosen cell gives the inspector back to the year note and its
  /// artifacts; a click on another cell, or with nothing chosen, chooses it.
  @MainActor @Test func aClickOnTheChosenCellShowsTheYearNoteAgain() {
    let september = YearCell(row: .notMapped, column: 8)
    let october = YearCell(row: .notMapped, column: 9)
    #expect(YearReviewScreen.toggled(september, by: september) == nil)
    #expect(YearReviewScreen.toggled(september, by: october) == october)
    #expect(YearReviewScreen.toggled(nil, by: september) == september)
  }

  /// The inspector on Demo: a month cell's title, its sides with the month's data days and its
  /// items; a Year cell's twelve months as the bands say (A1, A4, A7), in English and Russian.
  /// Demo's workbook from 4 May (R1-Yd): September is Eval toolkit 99:45 + Paper reading 30:00.
  @MainActor @Test func theInspectorNamesTheChosenCell() async throws {
    let overview = try await demoOverview()
    for (locale, september, workbook, notRead, year) in [
      (Self.en, "September 2026", "129:45 · workbook · 30 days", "no data", "2026"),
      (Self.ru, "сентябрь 2026", "129:45 · таблица часов · 30 дней", "нет данных", "2026"),
    ] {
      let screen = try screen(overview, 2026, locale)
      let ai = try #require(
        screen.selectableRows.first {
          if case .line(let line) = $0 { line.key == "ai" } else { false }
        })
      let cell = YearCell(row: ai, column: 8)
      #expect(screen.detailTitle(cell).hasSuffix(" · \(september)"))
      let detail = try #require(screen.hours.detail(ai, column: 8))
      #expect(screen.sources(detail, column: 8) == [workbook])
      #expect(detail.groups.first?.items.map(\.name) == ["Eval toolkit", "Paper reading"])
      #expect(detail.groups.first?.items.map(\.minutes) == [5_985, 1_800])
      #expect(screen.detailTitle(YearCell(row: ai, column: YearCell.year)).hasSuffix(" · \(year)"))
      let row = try #require(screen.row(cell))
      let months = screen.months(row).map(\.value)
      #expect(months[0..<4].allSatisfy { $0 == notRead })
      #expect(months[4...] == ["112:25", "123:30", "130:00", "80:35", "129:45", "4:45", "", ""])
    }
  }

  /// A month with both sides (R1-Yb's deferred Low, taken in R1-Yd): MoonShine's minutes get their
  /// own line before the workbook's, which names the month's data days, in English and Russian.
  /// Demo has no MoonShine entries until TM1, so one invented entry is added on 10 Sep.
  @MainActor @Test func aMonthWithBothSidesNamesMoonShineFirst() async throws {
    let demo = try await demoOverview()
    let ai = try #require(demo.workspace.lines.first { $0.key == "ai" })
    let day = try #require(LocalDay(year: 2026, month: 9, day: 10))
    let native = try TimeEntry.validated(
      day: day, clock: nil, minutes: 60, subject: .line(ai.id), source: .manual)
    let overview = Overview(
      workspace: demo.workspace, now: demo.now,
      logged: LoggedTime(entries: demo.logged.entries + [native]))
    for (locale, expected) in [
      (Self.en, ["1:00 · MoonShine", "129:45 · workbook · 30 days"]),
      (Self.ru, ["1:00 · MoonShine", "129:45 · таблица часов · 30 дней"]),
    ] {
      let screen = try screen(overview, 2026, locale)
      let detail = try #require(screen.hours.detail(.line(ai), column: 8))
      #expect(screen.sources(detail, column: 8) == expected)
    }
  }

  /// Nothing chosen: the year note as MoonShine read it, no body (owner, 2026-12-16, Q2).
  @MainActor @Test func nothingChosenShowsWhatWasReadFromTheYearNote() async throws {
    let overview = try await demoOverview()
    let screen = try screen(overview, 2026, Self.en)
    #expect(screen.inspectorNote?.title == "Artifacts 2026")
    #expect(screen.inspectorFields.first == "year: 2026")
    #expect(screen.inspectorArtifacts.count == 5)
    #expect(screen.inspectorArtifacts.first?.title == "Eval toolkit v1 published")
    #expect(screen.inspectorArtifacts.first?.fields.first?.hasPrefix("status: ") == true)
    // A paused line's row is drawn paused; others are not.
    let paused = overview.workspace.lines.first { $0.state == .paused }
    #expect(paused.map { YearReviewScreen.isPaused(.line($0)) } == true)
    #expect(YearReviewScreen.isPaused(.notMapped) == false)

    let zone = TimeZone(identifier: "Europe/Moscow")!
    let unread = Workspace(timeZone: zone, issues: [.vaultWide(VaultProblem(.vaultNotChosen))])
    let notRead = try self.screen(
      Overview(workspace: unread, now: Date(timeIntervalSince1970: 1_790_000_000)), 2026, Self.en)
    #expect(notRead.inspectorNote == nil)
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
    // `Год_2026` since R1-Yd: four of its five are neither done nor carried.
    #expect(
      left.map(\.text) == [
        "Eval toolkit v1 published — in progress, not carried to 2027: carry, reshape or drop?",
        "Spring recital programme — in progress, not carried to 2027: carry, reshape or drop?",
        "Practice-drift paper — in progress, not carried to 2027: carry, reshape or drop?",
        "10 strict pull-ups — planned, not carried to 2027: carry, reshape or drop?",
      ])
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
        "No 2027 year note read — a note or folder could not be read: Years/Год_2027.md"
      ])
    let ru = try screen(Overview(workspace: workspace, now: now), 2026, Self.ru)
    #expect(
      ru.noNextNoteTexts == [
        "Заметка года 2027 не прочитана — заметку или папку не удалось прочитать: Years/Год_2027.md"
      ])

    // A problem row through the screen, linked to its note by title (round 1).
    let note = NoteRef(
      id: .generate(), refs: [], path: "Years/Год_2027.md", title: "Год_2027",
      type: "year_artifacts", scale: .year,
      period: ReviewPeriod.year(2027).horizon(Calendar.iso8601(in: zone)), parentLink: nil,
      lineKey: nil, status: nil)
    workspace.notes = [note]
    workspace.issues = [
      .vault(
        path: note.path, line: 4, problem: VaultProblem(.duplicateArtifactId, key: "artifacts.id"))
    ]
    let problems = try screen(Overview(workspace: workspace, now: now), 2026, Self.en)
    #expect(problems.noNextNoteTexts.isEmpty)
    let row = try #require(problems.questions.first)
    #expect(row.text == "Год_2027: an artifact id appears more than once (line 4)")
    #expect(row.link == "Open Год_2027")
    #expect(row.note == note.id)

    // The stored note the last read rejected whole: said first, opening it (PR #106 round 1).
    #expect(
      problem(.notRead, Self.en)
        == "Год_2027: could not be read on the last import — showing what was read before")
    #expect(
      problem(.notRead, Self.ru)
        == "Год_2027: не прочитана при последнем импорте — показано прочитанное раньше")
    workspace.issues.append(
      .vault(path: note.path, line: nil, problem: VaultProblem(.malformedYAML)))
    let notRead = try screen(Overview(workspace: workspace, now: now), 2026, Self.en)
    #expect(notRead.noNextNoteTexts.isEmpty)
    let first = try #require(notRead.questions.first)
    #expect(first.text == problem(.notRead, Self.en))
    #expect(first.link == "Open Год_2027")
    #expect(first.note == note.id)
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
    #expect(empty.linesCaption == "no hours yet")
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

  /// U-9 (owner, 2026-12-22): the caption names the sources the year's figures hold. Invented
  /// entries and activity names; today is Tue 5 Jan 2027.
  @MainActor @Test func theCaptionNamesTheSourcesItCounts() throws {
    let zone = TimeZone(identifier: "Europe/Moscow")!
    let calendar = Calendar.iso8601(in: zone)
    let now = calendar.date(from: DateComponents(year: 2027, month: 1, day: 5, hour: 12))!
    let ai = Line(
      id: .generate(), refs: [], key: "ai", name: "AI", emoji: nil, block: "Creative",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
    let workspace = Workspace(timeZone: zone, lines: [ai])
    func day(_ y: Int, _ m: Int, _ d: Int) throws -> LocalDay {
      try #require(LocalDay(year: y, month: m, day: d))
    }
    func workbook(_ m: Int, _ d: Int) throws -> TimeEntry {
      let day = try day(2026, m, d)
      return try TimeEntry.validated(
        day: day, clock: nil, minutes: 60, subject: .line(ai.id), source: .excel,
        sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Item"))
    }
    func other(_ y: Int, _ m: Int, _ d: Int, _ source: TimeEntrySource) throws -> TimeEntry {
      try TimeEntry.validated(
        day: day(y, m, d), clock: nil, minutes: 30, subject: .line(ai.id), source: source,
        activity: TimeEntrySource.typed.contains(source) ? "Activity B" : nil)
    }
    func logged(_ m: Int, _ d: Int) throws -> TimeEntry {
      let day = try day(2027, m, d)
      let start = calendar.date(from: DateComponents(year: 2027, month: m, day: d, hour: 9))!
      return try TimeEntry.validated(
        day: day,
        clock: ClockSpan(start: start, end: start.addingTimeInterval(1_800), timeZone: zone),
        minutes: 30, subject: .line(ai.id), source: .atimelogger,
        sourceKey: SourceKey.atimelogger(
          day: day, start: SourceKey.Start(hour: 9, minute: 0), activity: "Activity A"))
    }
    func caption(_ entries: [TimeEntry], _ year: Int, _ locale: Locale) throws -> String {
      let overview = Overview(workspace: workspace, now: now, logged: LoggedTime(entries: entries))
      return try screen(overview, year, locale).linesCaption
    }

    let past = [
      try workbook(5, 5), try other(2026, 6, 1, .manual), try other(2026, 6, 2, .dictation),
      try other(2026, 6, 3, .timer),
    ]
    #expect(
      try caption(past, 2026, Self.en)
        == "hours from the workbook, typed entries and MoonShine · from 5 May")
    #expect(
      try caption(past, 2026, Self.ru)
        == "часы из таблицы учёта, ручных записей и MoonShine · с 5 мая")
    // 2027 has data days from 2026's first day with hours, but no entry of its own yet: no
    // source holds a figure, so none is named (critic finding 1).
    #expect(try caption(past, 2027, Self.en) == "no hours yet")
    #expect(try caption(past, 2027, Self.ru) == "часов пока нет")
    #expect(
      try caption(past + [try logged(1, 2)], 2027, Self.en)
        == "hours from aTimeLogger · January so far, to Tue 5 Jan")
    #expect(
      try caption([try workbook(5, 5), try logged(1, 2)], 2026, Self.en)
        == "hours from the workbook · from 5 May")
  }

  /// The names' fixed order, each once; Health and calendar are MoonShine's, an estimate is never
  /// named (PR #118 round 1).
  @MainActor @Test func theSourcesAreNamedInOneOrder() {
    let names = { (sources: Set<TimeEntrySource>, locale: Locale) in
      YearReviewScreen.sourceNames(sources, locale)
    }
    let every = Set<TimeEntrySource>([
      .omnifocusEstimate, .calendar, .health, .timer, .dictation, .manual, .atimelogger, .excel,
    ])
    #expect(names(every, Self.en) == ["the workbook", "aTimeLogger", "typed entries", "MoonShine"])
    #expect(
      names(every, Self.ru) == ["таблицы учёта", "aTimeLogger", "ручных записей", "MoonShine"])
    #expect(names([.health], Self.en) == ["MoonShine"])
    #expect(names([.calendar], Self.en) == ["MoonShine"])
    #expect(names([.omnifocusEstimate], Self.en).isEmpty)
    let both = names([.atimelogger, .excel], Self.en).formatted(.list(type: .and).locale(Self.en))
    #expect(
      TodayFormat.localized("hours from \(both)", Self.en)
        == "hours from the workbook and aTimeLogger")
  }
}

/// ⌃⌘1 / ⌃⌘2 from any screen (U-8): the request opens the review in its mode and is cleared;
/// with none pending, nothing changes.
@MainActor @Suite struct ReviewShortcutTests {
  @Test func aRequestOpensTheReviewInItsModeOnce() {
    let model = AppModel()
    model.selection = .lines
    var mode = ReviewMode.quarter
    #expect(!RootView.applyReviewRequest(model, to: &mode))
    #expect(model.selection == .lines && mode == .quarter)
    model.reviewModeRequest = .year
    #expect(RootView.applyReviewRequest(model, to: &mode))
    #expect(model.selection == .quarterReview && mode == .year)
    #expect(model.reviewModeRequest == nil)
    model.reviewModeRequest = .quarter
    #expect(RootView.applyReviewRequest(model, to: &mode))
    #expect(mode == .quarter && model.reviewModeRequest == nil)
  }

  /// With no main window open, a closed one included, there is no target, so the command opens
  /// a window instead of leaving the request for a later one (owner, 2026-12-22, PR #116 round
  /// 1). Which open window wins is the owner's live check: windows on screen are not a test's.
  @Test func withNoMainWindowOpenThereIsNoTarget() {
    #expect(RootView.reviewTarget(among: [], ordered: []) == nil)
    let closed = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled],
      backing: .buffered, defer: true)
    closed.isReleasedWhenClosed = false
    #expect(!closed.isVisible)
    #expect(RootView.reviewTarget(among: [closed], ordered: [closed]) == nil)
  }
}
