import AppKit
import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// X5 (`design/screens/time.md` § Week): the Time view's week as the app shows it. Demo's
/// invented workbook (`design/demo-data.md` § Draft-5) and invented entries only.
@Suite(.serialized) struct TimeWeekScreenTests {
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")
  typealias Screen = TimeWeekScreen

  static func line(budget: Double? = nil, floor: Double? = nil) -> Line {
    Line(
      id: .generate(), refs: [], key: "math", name: "Math", emoji: "📐", block: "Science",
      state: .active, budgetHoursPerWeek: budget, parentLink: nil, taskRules: LineTaskRules(),
      floorHoursPerDay: floor)
  }

  // MARK: Demo

  @MainActor @Test func demosWeekFortyReadsDemoDatasNumbers() async throws {
    let overview = try await demoOverview()
    let screen = Screen(overview, week: nil, unreadable: false)
    #expect(screen.week == ISOWeek(year: 2026, week: 40))
    #expect(screen.isCurrent)
    #expect(screen.table.tracked == [1385, 1415, 1390, 1285, nil, nil, nil])
    #expect(
      screen.subtitle(Self.en) == "Week 40 · 28 Sep – 4 Oct · so far · Tracked 91 h 15 min")
    #expect(screen.columns.map(\.isToday) == [false, false, false, true, false, false, false])
    #expect(screen.notes == [.noClockTimes])
    // PR #100 round 1 (owner): today's header is `Thu 1`; `so far` is in its tooltip and
    // VoiceOver label only.
    #expect(screen.header(screen.columns[3], Self.en) == "Thu 1")
    #expect(screen.header(screen.columns[2], Self.en) == "Wed 30")
    #expect(screen.help(screen.columns[3], Self.en) == "Thu 1 · so far")
    #expect(screen.help(screen.columns[2], Self.en) == "Wed 30")
    let ai = try #require(
      screen.table.lineGroups.flatMap(\.rows).first {
        if case .line(let line) = $0.kind { line.key == "ai" } else { false }
      })
    #expect(Screen.length(ai.week, Self.en) == "21 h 40 min")
    #expect(screen.table.notMapped?.week == 30)
  }

  /// U-6: the columns at both widths, with the inspector hidden and shown (`time.md` § Narrow
  /// windows), from the window's width less the sidebar and the inspector.
  @MainActor @Test func theColumnsNarrowWhenTheInspectorLeavesTooLittle() {
    let sidebar = RootView.sidebarWidth
    func day(_ window: CGFloat, inspector: CGFloat = 0) -> CGFloat {
      TimeColumns.fitting(window - sidebar - inspector).day
    }
    #expect(day(1440) == TimeColumns.full.day)
    #expect(day(1100) == TimeColumns.full.day)
    // 1440 − 200 − 300 leaves 940, 908 inside the padding: the full 864 fit.
    #expect(day(1440, inspector: TimeColumns.inspectorIdeal) == TimeColumns.full.day)
    #expect(day(1100, inspector: TimeColumns.inspectorIdeal) == TimeColumns.narrow.day)
    #expect(day(1080, inspector: TimeColumns.inspectorIdeal) == TimeColumns.narrow.day)
    #expect(day(1080, inspector: TimeColumns.inspectorMinimum) == TimeColumns.narrow.day)
    // `fitting` takes the view's width: the table's 864 need the padding on both sides too.
    let full = TimeColumns.full.table
    #expect(TimeColumns.fitting(full).day == TimeColumns.narrow.day)
    #expect(TimeColumns.fitting(full + 2 * TimeColumns.padding - 1).day == TimeColumns.narrow.day)
    #expect(TimeColumns.fitting(full + 2 * TimeColumns.padding).day == TimeColumns.full.day)
  }

  /// PR #100 round 1 (owner): with today on each weekday of week 40, two-digit dates among them
  /// (Mon 28 – Wed 30), today's header is the short form and fits the narrow column, measured
  /// in the header's font (caption, tabular digits, as the row's `.monospacedDigit()` draws it);
  /// `so far` is in its tooltip and VoiceOver label.
  @Test(arguments: [
    (28, 9, "Mon 28"), (29, 9, "Tue 29"), (30, 9, "Wed 30"), (1, 10, "Thu 1"),
    (2, 10, "Fri 2"), (3, 10, "Sat 3"), (4, 10, "Sun 4"),
  ])
  func todaysHeaderIsTheShortFormOnEveryWeekday(day: Int, month: Int, header: String) throws {
    let workspace = Workspace(timeZone: TimeZone(identifier: "Europe/Moscow")!)
    let calendar = Calendar.iso8601(in: workspace.timeZone)
    let now = try #require(
      calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12)))
    let screen = Screen(Overview(workspace: workspace, now: now), week: nil, unreadable: false)
    let today = try #require(screen.columns.first { $0.isToday })
    #expect(screen.header(today, Self.en) == header)
    #expect(screen.help(today, Self.en) == "\(header) · so far")
    let size = NSFont.preferredFont(forTextStyle: .caption1).pointSize
    let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .regular)
    let width = (header as NSString).size(withAttributes: [.font: font]).width
    #expect(width <= TimeColumns.narrow.day)
  }

  @MainActor @Test func demosInspectorListsTheWorkbooksItems() async throws {
    let overview = try await demoOverview()
    let screen = Screen(overview, week: nil, unreadable: false)
    let ai = try #require(overview.workspace.lines.first { $0.key == "ai" })
    let monday = try #require(screen.columns.first)
    let detail = try #require(screen.table.detail(.line(ai), day: monday.day))
    #expect(Screen.sources(detail, Self.en) == ["5 h 40 min · workbook"])
    #expect(detail.groups.first?.items.map(\.name) == ["Eval toolkit", "Paper reading"])
    #expect(Screen.groupTitle(try #require(detail.groups.first), manySections: false) == "AI/ML")
    #expect(screen.detailTitle(.line(ai), monday, Self.en) == "🤖 AI/ML · Mon 28 Sep")
    #expect(screen.detailTitle(.line(ai), nil, Self.en) == "🤖 AI/ML · Week 40")
    let unmapped = try #require(screen.table.detail(.notMapped, day: nil))
    #expect(Screen.groupTitle(try #require(unmapped.groups.first), manySections: false) == "Hobby")
  }

  @MainActor @Test func backStopsAtTheFirstWholeReadWeekAndForwardAtThisWeek() async throws {
    let overview = try await demoOverview()
    let screen = Screen(overview, week: nil, unreadable: false)
    #expect(!screen.navigation.canStep(nil, by: 1))
    let readDays = try #require(
      LoggedTime.readDays(workspace: overview.workspace, now: overview.now))
    let first = try #require(
      TimeWeek.firstWholeWeek(readDays: readDays, calendar: overview.calendar))
    #expect(screen.navigation.earliest == first)
    let far = Screen(overview, week: ISOWeek(year: 2020, week: 1), unreadable: false)
    #expect(far.week == first)
    let monday = try #require(TimeWeek.days(of: first, calendar: overview.calendar).first)
    #expect(readDays.contains(monday))
  }

  @MainActor @Test func anEmptyWeekSaysNoHoursOrThatTheyCannotBeRead() async throws {
    let overview = try await demoOverview()
    // Before Demo's workbook starts on Mon 4 May (R1-Yd).
    let earlier = ISOWeek(year: 2026, week: 17)
    let screen = Screen(overview, week: earlier, unreadable: false)
    #expect(!screen.table.hasEntries)
    #expect(screen.notes == [.noHours])
    #expect(screen.subtitle(Self.en) == "Week 17 · 20 Apr – 26 Apr")
    #expect(Screen(overview, week: earlier, unreadable: true).notes == [.unreadable])
    #expect(Screen(overview, week: nil, unreadable: true).notes == [.noClockTimes, .unreadable])
  }

  // MARK: Words

  @Test func cellsAreHoursAndMinutesAndEmptyForNothing() {
    #expect(Screen.cell(nil) == "")
    #expect(Screen.cell(0) == "")
    #expect(Screen.cell(5) == "0:05")
    #expect(Screen.cell(340) == "5:40")
    #expect(Screen.cell(1300) == "21:40")
    #expect(Screen.total(0) == "0:00")
    #expect(Screen.length(nil, Self.en) == "")
    #expect(Screen.amount(0, Self.en) == "0 min")
  }

  @Test func theBudgetShowsOnlyTheOwnersNumbersRoundedToMinutesFirst() {
    #expect(Screen.budget(Self.line(budget: 6), Self.en) == "6 h / week")
    #expect(Screen.budget(Self.line(floor: 3), Self.en) == "floor 3 h/day")
    #expect(
      Screen.budget(Self.line(budget: 4, floor: 0.33), Self.en) == "4 h / week · floor 20 min/day")
    #expect(Screen.budget(Self.line(), Self.en) == "")
    #expect(Screen.budget(Self.line(budget: 0), Self.en) == "")
    #expect(Screen.budget(Self.line(budget: 0.9999), Self.en) == "1 h / week")
    #expect(Screen.budget(Self.line(budget: 59.6 / 60), Self.en) == "1 h / week")
    #expect(Screen.budget(Self.line(budget: -2), Self.en) == "")
    #expect(Screen.budget(Self.line(budget: .infinity), Self.en) == "")
  }

  @Test func russianWords() {
    #expect(
      Screen.budget(Self.line(budget: 4, floor: 0.33), Self.ru) == "4 ч / нед · пол 20 мин/день")
    #expect(Screen.name(.notMapped, Self.ru) == "Без сопоставления")
    #expect(Screen.name(.lifeOps(nil), Self.ru) == "Без категории")
    #expect(Screen.name(.lifeOps(.transport), Self.ru) == "Дорога")
    #expect(Screen.name(.lifeOps("garden"), Self.ru) == "garden")
    #expect(Screen.name(.removedLines, Self.ru) == "Линии, которых больше нет")
  }

  // MARK: Clock totals

  @Test func withClockTimesTheSubtitleNamesTheClockTotalsAndNotTrackedWaits() throws {
    var workspace = Workspace(timeZone: TimeZone(identifier: "Europe/Moscow")!)
    let math = Self.line()
    workspace.lines = [math]
    let calendar = Calendar.iso8601(in: workspace.timeZone)
    let start = try #require(
      calendar.date(from: DateComponents(year: 2026, month: 10, day: 1, hour: 8, minute: 15)))
    let day = try #require(LocalDay(year: 2026, month: 10, day: 1))
    func timer(_ subject: TimeSubject, _ from: Date, _ minutes: Int) throws -> TimeEntry {
      try TimeEntry.validated(
        day: day,
        clock: ClockSpan(
          start: from, end: from.addingTimeInterval(Double(minutes) * 60),
          timeZone: workspace.timeZone),
        minutes: minutes, subject: subject, source: .timer)
    }
    let entries = [
      try timer(.line(math.id), start, 15),
      try timer(.lifeOps(.transport), start.addingTimeInterval(-300), 25),
    ]
    let overview = Overview(
      workspace: workspace, now: start.addingTimeInterval(3600),
      logged: LoggedTime(entries: entries))
    let screen = Screen(overview, week: nil, unreadable: false)
    #expect(
      screen.subtitle(Self.en)
        == "Week 40 · 28 Sep – 4 Oct · so far · Tracked 40 min · by the clock 25 min · in parallel 15 min"
    )
    #expect(screen.notes == [.notTrackedNeedsWake])
    let rows = TimeTableRow.rows(screen.table, Self.en)
    let totals = rows.compactMap { row -> String? in
      if case .total(let name, _, _) = row.kind { name } else { nil }
    }
    #expect(totals == ["Tracked", "By the clock", "In parallel", "Intervals"])
  }

  // MARK: Activities (U-10)

  /// Week 40 with 📐 Math's two workbook items (Proofs 1:30, Drills 0:45 on Monday) and 🎻's one;
  /// Demo's clock day, Thu 1 Oct.
  static func activitiesScreen() throws -> (Screen, math: Line, violin: Line) {
    var workspace = Workspace(timeZone: TimeZone(identifier: "Europe/Moscow")!)
    let math = Self.line()
    let violin = Line(
      id: .generate(), refs: [], key: "violin", name: "Violin", emoji: "🎻", block: "Music",
      state: .active, budgetHoursPerWeek: 3, parentLink: nil, taskRules: LineTaskRules())
    workspace.lines = [math, violin]
    let monday = try #require(LocalDay(year: 2026, month: 9, day: 28))
    func item(_ line: Line, _ name: String, _ minutes: Int) throws -> TimeEntry {
      try TimeEntry.validated(
        day: monday, clock: nil, minutes: minutes, subject: .line(line.id), source: .excel,
        sourceKey: SourceKey.workbook(day: monday, section: nil, group: "Study", item: name))
    }
    let entries = [
      try item(math, "Proofs", 90), try item(math, "Drills", 45), try item(violin, "Scales", 30),
    ]
    let now = try #require(
      Calendar.iso8601(in: workspace.timeZone).date(
        from: DateComponents(year: 2026, month: 10, day: 1, hour: 12)))
    let overview = Overview(workspace: workspace, now: now, logged: LoggedTime(entries: entries))
    return (Screen(overview, week: nil, unreadable: false), math, violin)
  }

  @Test func openRowsKeepInternalKeysOnePerLineSorted() throws {
    let (_, math, _) = try Self.activitiesScreen()
    let open = OpenTimeRows(text: "").setting(.notMapped, open: true)
      .setting(.lifeOps(.food), open: true).setting(.lifeOps(nil), open: true)
      .setting(.line(math), open: true).setting(.removedLines, open: true)
    #expect(
      open.text
        == ["line:\(math.id.uuid.uuidString)", "lifeOps:", "lifeOps:food", "notMapped"].sorted()
        .joined(separator: "\n"))
    #expect(OpenTimeRows(text: open.text) == open)
    #expect(OpenTimeRows.key(.removedLines) == nil)
    #expect(!open.setting(.lifeOps(.food), open: false).contains(.lifeOps(.food)))
  }

  /// Decision 1 and plan finding 1: a key of a line the workspace lacks, or of a row with one
  /// activity this week, stays when another row opens.
  @Test func aKeyStaysWhenItsLineIsMissingOrHasOneActivity() throws {
    let (screen, math, violin) = try Self.activitiesScreen()
    let gone = "line:\(LineID.generate().uuid.uuidString)"
    let stored = OpenTimeRows(text: gone).setting(.line(violin), open: true)
    let rows = TimeTableRow.rows(screen.table, Self.en, open: stored)
    #expect(rows.allSatisfy { if case .part = $0.kind { false } else { true } })
    let after = stored.setting(.line(math), open: true)
    #expect(after.keys.contains(gone))
    #expect(after.contains(.line(violin)))
  }

  @Test func anOpenRowShowsItsActivitiesAndAOneActivityRowNone() throws {
    let (screen, math, violin) = try Self.activitiesScreen()
    let closed = TimeTableRow.rows(screen.table, Self.en)
    let mathRow = try #require(closed.first { $0.rowID == TimeRowID(kind: .line(math)) })
    #expect(mathRow.expandable && !mathRow.isOpen)
    #expect(closed.first { $0.rowID == TimeRowID(kind: .line(violin)) }?.expandable == false)
    let open = OpenTimeRows(text: "").setting(.line(math), open: true)
      .setting(.line(violin), open: true)
    let rows = TimeTableRow.rows(screen.table, Self.en, open: open)
    let ids = rows.compactMap(\.rowID)
    let index = try #require(ids.firstIndex(of: TimeRowID(kind: .line(math))))
    #expect(
      Array(ids[index...].prefix(3)) == [
        TimeRowID(kind: .line(math)), TimeRowID(kind: .line(math), part: .named("Proofs")),
        TimeRowID(kind: .line(math), part: .named("Drills")),
      ])
    #expect(!ids.contains(TimeRowID(kind: .line(violin), part: .named("Scales"))))
    #expect(rows.first { $0.rowID == TimeRowID(kind: .line(math)) }?.isOpen == true)
  }

  @Test func theArrowsMoveOverActivitiesAndOptionLeftChoosesTheRow() throws {
    let (screen, math, violin) = try Self.activitiesScreen()
    let stored = OpenTimeRows(text: "").setting(.line(math), open: true)
    let rows = TimeTableRow.rows(screen.table, Self.en, open: stored)
    let row = TimeCell(row: TimeRowID(kind: .line(math)), column: 2)
    let proofs = TimeCell(row: TimeRowID(kind: .line(math), part: .named("Proofs")), column: 2)
    #expect(TimeTableRow.moved(row, rows: 1, in: rows) == proofs)
    #expect(TimeTableRow.moved(proofs, rows: -1, in: rows) == row)
    // ⌥← on an activity closes its row and chooses it, in the same column.
    let closing = try #require(
      TimeTableRow.disclosing(proofs, open: false, rows: rows, stored: stored))
    #expect(closing.chosen == row)
    #expect(!closing.open.contains(.line(math)))
    // PR #124 round 1: ⌥← on the open row itself closes it and keeps the choice.
    let onRow = try #require(TimeTableRow.disclosing(row, open: false, rows: rows, stored: stored))
    #expect(!onRow.open.contains(.line(math)))
    #expect(onRow.chosen == row)
    // ⌥→ on an activity, or on a row with one activity, does nothing.
    #expect(TimeTableRow.disclosing(proofs, open: true, rows: rows, stored: stored) == nil)
    let scales = TimeCell(row: TimeRowID(kind: .line(violin)), column: 0)
    #expect(TimeTableRow.disclosing(scales, open: true, rows: rows, stored: stored) == nil)
    // ⌥→ on the closed row opens it and keeps the choice.
    let closedRows = TimeTableRow.rows(screen.table, Self.en)
    let opening = try #require(
      TimeTableRow.disclosing(row, open: true, rows: closedRows, stored: OpenTimeRows(text: "")))
    #expect(opening.open.contains(.line(math)))
    #expect(opening.chosen == row)
  }

  /// Plan finding 5: a chosen activity whose row closed falls back to the row; a row keeps its
  /// choice as before.
  @Test func aChosenActivityThatLeavesFallsBackToItsRow() throws {
    let (screen, math, _) = try Self.activitiesScreen()
    let closed = TimeTableRow.rows(screen.table, Self.en)
    let drills = TimeCell(row: TimeRowID(kind: .line(math), part: .named("Drills")), column: 7)
    #expect(
      TimeTableRow.fallback(drills, in: closed)
        == TimeCell(row: TimeRowID(kind: .line(math)), column: 7))
    let gone = TimeCell(row: TimeRowID(kind: .lifeOps(.sleep)), column: 1)
    #expect(TimeTableRow.fallback(gone, in: closed) == gone)
    // PR #124 round 1: an activity still shown keeps its choice, so the inspector can show it.
    let open = TimeTableRow.rows(
      screen.table, Self.en, open: OpenTimeRows(text: "").setting(.line(math), open: true))
    #expect(TimeTableRow.fallback(drills, in: open) == drills)
  }

  @Test func anActivitysInspectorNamesItAndListsOnlyItsItems() throws {
    let (screen, math, _) = try Self.activitiesScreen()
    let monday = try #require(screen.columns.first)
    let id = TimeRowID(kind: .line(math), part: .named("Drills"))
    #expect(
      screen.detailTitle(.line(math), monday, Self.en, part: id.part)
        == "📐 Math › Drills · Mon 28 Sep")
    #expect(
      screen.detailTitle(.line(math), nil, Self.ru, part: .unnamed)
        == "📐 Math › Без названия · Неделя 40")
    let detail = try #require(screen.detail(id, monday))
    #expect(detail.groups.flatMap(\.items).map(\.name) == ["Drills"])
    #expect(Screen.sources(detail, Self.en) == ["45 min · workbook"])
    let whole = try #require(screen.detail(TimeRowID(kind: .line(math)), monday))
    #expect(whole.groups.flatMap(\.items).map(\.name) == ["Proofs", "Drills"])
    #expect(Screen.partLabel(.named("Drills"), of: .line(math), Self.en) == "Drills, in 📐 Math")
    #expect(Screen.partLabel(.named("Drills"), of: .line(math), Self.ru) == "Drills, 📐 Math")
  }

  @Test func aTwoSourcesCellsSentenceHasNoChoice() throws {
    var workspace = Workspace(timeZone: TimeZone(identifier: "Europe/Moscow")!)
    let ai = Self.line()
    workspace.lines = [ai]
    let day = try #require(LocalDay(year: 2026, month: 9, day: 28))
    let start = try #require(
      Calendar.iso8601(in: workspace.timeZone).date(
        from: DateComponents(year: 2026, month: 9, day: 28, hour: 9)))
    let entries = [
      try TimeEntry.validated(
        day: day, clock: nil, minutes: 360, subject: .line(ai.id), source: .excel,
        sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "AI")),
      try TimeEntry.validated(
        day: day,
        clock: ClockSpan(
          start: start, end: start.addingTimeInterval(340 * 60), timeZone: workspace.timeZone),
        minutes: 340, subject: .line(ai.id), source: .timer),
    ]
    let calendar = Calendar.iso8601(in: workspace.timeZone)
    let table = TimeWeek(
      days: TimeWeek.days(of: ISOWeek(year: 2026, week: 40), calendar: calendar),
      entries: entries, lines: workspace.lines)
    let detail = try #require(table.detail(.line(ai), day: day))
    #expect(Screen.sources(detail, Self.en) == ["5 h 40 min · MoonShine", "6 h · workbook"])
    #expect(
      Screen.twoSources(detail, tolerance: table.tolerance, Self.en)
        == "They differ by 20 min, more than the 10-min tolerance. MoonShine’s 5 h 40 min is counted until you choose; the two are never added."
    )
  }
}
