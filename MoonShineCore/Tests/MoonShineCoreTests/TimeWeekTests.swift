import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// X5 (`design/screens/time.md` § Week): the week of hours over the hours ledger. Invented
/// entries only.
@Suite struct TimeWeekTests {
  typealias W = TestWorld
  static let zone = W.timeZone

  static func day(_ m: Int, _ d: Int) throws -> LocalDay {
    try #require(LocalDay(year: 2026, month: m, day: d))
  }

  /// ISO week 40 of 2026: Mon 28 Sep … Sun 4 Oct, across two months.
  static func week40() -> [LocalDay] {
    TimeWeek.days(of: ISOWeek(year: 2026, week: 40), calendar: W.calendar)
  }

  func workbook(
    _ subject: TimeSubject, _ m: Int, _ d: Int, _ minutes: Int, section: String? = nil,
    group: String? = nil, item: String = "Practice"
  ) throws -> TimeEntry {
    let day = try Self.day(m, d)
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: section, group: group, item: item))
  }

  /// A timer entry from `h:min` for `minutes`.
  func timer(_ subject: TimeSubject, _ m: Int, _ d: Int, _ h: Int, _ min: Int, _ minutes: Int)
    throws -> TimeEntry
  {
    let start = W.date(2026, m, d, h, min)
    return try TimeEntry.validated(
      day: try Self.day(m, d),
      clock: ClockSpan(
        start: start, end: start.addingTimeInterval(Double(minutes) * 60), timeZone: Self.zone),
      minutes: minutes, subject: subject, source: .timer)
  }

  func estimate(_ line: Line, _ m: Int, _ d: Int, _ minutes: Int) throws -> TimeEntry {
    try TimeEntry.validated(
      day: try Self.day(m, d), clock: nil, minutes: minutes, subject: .line(line.id),
      source: .omnifocusEstimate)
  }

  func row(_ week: TimeWeek, _ line: Line) -> TimeWeek.Row? {
    week.lineGroups.flatMap(\.rows).first { $0.kind == .line(line) }
  }

  // MARK: Days

  @Test func aWeekAcrossTwoMonthsHasSevenDaysFromMonday() throws {
    let days = Self.week40()
    #expect(days.count == 7)
    #expect(days.first == (try Self.day(9, 28)))
    #expect(days.last == (try Self.day(10, 4)))
  }

  @Test func theFirstWholeWeekStartsOnTheReadsFirstMondayOrOnIt() throws {
    let wednesday = try Self.day(9, 30)
    let monday = try Self.day(9, 28)
    let end = try Self.day(12, 1)
    #expect(
      TimeWeek.firstWholeWeek(readDays: wednesday...end, calendar: W.calendar)
        == ISOWeek(year: 2026, week: 41))
    #expect(
      TimeWeek.firstWholeWeek(readDays: monday...end, calendar: W.calendar)
        == ISOWeek(year: 2026, week: 40))
  }

  // MARK: Cells

  @Test func aCellShowsTheWorkbooksMinutesAndTheWeekTheirSum() throws {
    var world = W()
    let violin = world.line("violin")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(violin.id), 9, 28, 35), try workbook(.line(violin.id), 10, 1, 80),
      ], lines: world.workspace.lines)
    let shown = try #require(row(week, violin))
    #expect(shown.days == [35, nil, nil, 80, nil, nil, nil])
    #expect(shown.week == 115)
    #expect(shown.twoSources == Array(repeating: false, count: 7))
  }

  @Test func twoSourcesBeyondTheToleranceMarkTheCellAndShowNativeNeverTheSum() throws {
    var world = W()
    let ai = world.line("ai")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(ai.id), 9, 28, 360), try timer(.line(ai.id), 9, 28, 9, 0, 340),
        try workbook(.line(ai.id), 9, 29, 60), try timer(.line(ai.id), 9, 29, 9, 0, 55),
      ], lines: world.workspace.lines)
    let shown = try #require(row(week, ai))
    #expect(shown.days[0] == 340)
    #expect(shown.twoSources[0])
    // 5 minutes apart: inside the 10-minute tolerance.
    #expect(shown.days[1] == 55)
    #expect(!shown.twoSources[1])
  }

  @Test func anEstimateIsNeverShown() throws {
    var world = W()
    let math = world.line("math")
    let week = TimeWeek(
      days: Self.week40(), entries: [try estimate(math, 9, 29, 45)],
      lines: world.workspace.lines)
    #expect(row(week, math)?.days == Array(repeating: nil, count: 7))
    #expect(week.tracked == Array(repeating: nil, count: 7))
    #expect(week.trackedWeek == nil)
    #expect(!week.hasEntries)
  }

  @Test func entriesOutsideTheWeekAreLeftOut() throws {
    var world = W()
    let violin = world.line("violin")
    let week = TimeWeek(
      days: Self.week40(), entries: [try workbook(.line(violin.id), 9, 27, 30)],
      lines: world.workspace.lines)
    #expect(row(week, violin)?.week == nil)
    #expect(!week.hasEntries)
  }

  // MARK: Rows

  @Test func linesGroupByTierAndPausedOnlyWithTime() throws {
    var world = W()
    let core = world.line("core", foundation: true)
    let violin = world.line("violin")
    let piano = world.line("piano", state: .maintenance)
    let quiet = world.line("calligraphy", state: .paused)
    let resting = world.line("italian", state: .paused)
    let week = TimeWeek(
      days: Self.week40(), entries: [try workbook(.line(resting.id), 9, 29, 20)],
      lines: world.workspace.lines)
    #expect(week.lineGroups.map(\.kind) == [.foundation, .active, .maintenance, .paused])
    let kinds: [[TimeWeek.Row.Kind]] = [
      [.line(core)], [.line(violin)], [.line(piano)], [.line(resting)],
    ]
    #expect(week.lineGroups.map { $0.rows.map(\.kind) } == kinds)
    #expect(row(week, quiet) == nil)
  }

  @Test func aRemovedLinesMinutesGoToTheirOwnRowSoTrackedAddsUp() throws {
    var world = W()
    let violin = world.line("violin")
    let gone = LineID.generate()
    let week = TimeWeek(
      days: Self.week40(),
      entries: [try workbook(.line(gone), 9, 28, 25), try workbook(.line(violin.id), 9, 28, 10)],
      lines: world.workspace.lines)
    #expect(week.removedLines?.days.first == 25)
    #expect(week.tracked.first == 35)
  }

  @Test func lifeOpsRowsComeInTheDefaultOrderThenOtherKeysThenUncategorised() throws {
    let world = W()
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.lifeOps(nil), 9, 28, 10, item: "Misc"),
        try workbook(.lifeOps("garden"), 9, 28, 15, item: "Garden"),
        try workbook(.lifeOps(.transport), 9, 28, 50, item: "Transport"),
        try workbook(.lifeOps(.sleep), 9, 28, 420, item: "Sleep"),
        try workbook(.lifeOps(.leaks), 9, 28, 5, item: "Leaks"),
      ], lines: world.workspace.lines)
    // Leaks is a default, the last one, so before the other keys (LT2c-5).
    #expect(
      week.lifeOps.map(\.kind) == [
        .lifeOps(.sleep), .lifeOps(.transport), .lifeOps(.leaks), .lifeOps("garden"),
        .lifeOps(nil),
      ])
    #expect(week.tracked.first == 500)
  }

  @Test func notMappedAddsBothSidesAndCountsInTracked() throws {
    let world = W()
    let health = try TimeEntry.validated(
      day: try Self.day(9, 29), clock: nil, minutes: 30, subject: .unmapped, source: .health)
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.unmapped, 9, 29, 45, section: "Life", group: "Hobby", item: "Woodwork"),
        health,
      ], lines: world.workspace.lines)
    #expect(week.notMapped?.days[1] == 75)
    #expect(week.notMapped?.week == 75)
    #expect(week.tracked[1] == 75)
    #expect(week.lifeOps.isEmpty)
  }

  @Test func noNotMappedRowWithoutUnmappedMinutes() throws {
    var world = W()
    let violin = world.line("violin")
    let week = TimeWeek(
      days: Self.week40(), entries: [try workbook(.line(violin.id), 9, 28, 10)],
      lines: world.workspace.lines)
    #expect(week.notMapped == nil)
    #expect(week.removedLines == nil)
    #expect(week.hasEntries)
  }

  // MARK: Clock totals

  @Test func workbookOnlyWeeksHaveNoClockTotals() throws {
    var world = W()
    let violin = world.line("violin")
    let week = TimeWeek(
      days: Self.week40(), entries: [try workbook(.line(violin.id), 9, 28, 10)],
      lines: world.workspace.lines)
    #expect(week.clock == Array(repeating: nil, count: 7))
    #expect(week.clockWeek == nil)
  }

  @Test func byTheClockCountsOverlapsOnceAndInParallelIsTheRest() throws {
    var world = W()
    let math = world.line("math")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        // 08:10–08:35 and 08:15–08:30 alongside: 25 by the clock, 15 in parallel.
        try timer(.lifeOps(.transport), 10, 1, 8, 10, 25),
        try timer(.line(math.id), 10, 1, 8, 15, 15),
        try timer(.lifeOps(.food), 10, 1, 13, 0, 30),
        try timer(.lifeOps(.food), 9, 28, 13, 0, 20),
        // A workbook entry counts in Tracked, never in the clock totals.
        try workbook(.line(math.id), 9, 29, 40),
      ], lines: world.workspace.lines)
    let thursday = try #require(week.clock[3])
    #expect(thursday == TimeWeek.ClockTotals(byTheClock: 55, inParallel: 15, intervals: 3))
    #expect(week.clock[0] == TimeWeek.ClockTotals(byTheClock: 20, inParallel: 0, intervals: 1))
    #expect(week.clock[1] == nil)
    #expect(week.clockWeek == TimeWeek.ClockTotals(byTheClock: 75, inParallel: 15, intervals: 4))
    #expect(week.tracked[3] == 70)
    #expect(week.trackedWeek == 130)
  }

  /// PR #97 round 1 (owner; ADR-0016's note of 2026-12-12): on a day with workbook hours and
  /// overlapping timer entries, in parallel is the timed entries in full less their union, not
  /// tracked less by the clock.
  @Test func aMixedDaysInParallelCountsOnlyTimedEntries() throws {
    var world = W()
    let math = world.line("math")
    let violin = world.line("violin")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        // 08:00–09:00 and 08:30–09:00: 90 timed, 60 by the clock, 30 in parallel.
        try timer(.lifeOps(.transport), 9, 29, 8, 0, 60),
        try timer(.line(math.id), 9, 29, 8, 30, 30),
        try workbook(.line(violin.id), 9, 29, 60),
      ], lines: world.workspace.lines)
    #expect(week.tracked[1] == 150)
    #expect(week.clock[1] == TimeWeek.ClockTotals(byTheClock: 60, inParallel: 30, intervals: 2))
    #expect(week.clockWeek?.inParallel == 30)
  }

  @Test func touchingIntervalsAreNotParallel() throws {
    let world = W()
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try timer(.lifeOps(.food), 9, 30, 8, 0, 30),
        try timer(.lifeOps(.transport), 9, 30, 8, 30, 30),
      ], lines: world.workspace.lines)
    #expect(week.clock[2] == TimeWeek.ClockTotals(byTheClock: 60, inParallel: 0, intervals: 2))
  }

  // MARK: Detail

  @Test func aWorkbookCellsDetailGroupsItemsByGroupMostMinutesFirst() throws {
    var world = W()
    let ai = world.line("ai")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(ai.id), 9, 28, 90, section: "Lines", group: "AI", item: "Reading"),
        try workbook(.line(ai.id), 9, 28, 250, section: "Lines", group: "AI", item: "Toolkit"),
        try workbook(.line(ai.id), 9, 28, 20, section: "Lines", group: nil, item: "Talks"),
        try workbook(.line(ai.id), 9, 29, 60, section: "Lines", group: "AI", item: "Reading"),
      ], lines: world.workspace.lines)
    let day = try #require(week.detail(.line(ai), day: try Self.day(9, 28)))
    #expect(day.workbook == 360)
    #expect(day.native == nil)
    #expect(!day.twoSources)
    #expect(day.groups.map(\.group) == ["AI", nil])
    let items: [TimeWeek.Item] = [
      .init(name: "Toolkit", minutes: 250), .init(name: "Reading", minutes: 90),
    ]
    #expect(day.groups.first?.items == items)
    #expect(day.groups.first?.minutes == 340)
    #expect(!day.manySections)
    let whole = try #require(week.detail(.line(ai), day: nil))
    #expect(whole.workbook == 420)
    #expect(whole.groups.first?.items.first == .init(name: "Toolkit", minutes: 250))
    #expect(whole.groups.first?.items.last == .init(name: "Reading", minutes: 150))
  }

  @Test func aTwoSourcesCellsDetailNamesBothTotals() throws {
    var world = W()
    let ai = world.line("ai")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(ai.id), 9, 28, 360), try timer(.line(ai.id), 9, 28, 9, 0, 340),
      ], lines: world.workspace.lines)
    let detail = try #require(week.detail(.line(ai), day: try Self.day(9, 28)))
    #expect(detail.native == 340)
    #expect(detail.workbook == 360)
    #expect(detail.twoSources)
    #expect(detail.difference == 20)
    #expect(week.tolerance == 10)
  }

  /// Plan AT test 16: aTimeLogger's activities and a typed name are the native side's items,
  /// and each side's items add up to its own total.
  @Test func eachSidesItemsAddUpToItsOwnTotal() throws {
    let day = try Self.day(9, 28)
    func logged(_ activity: String, _ h: Int, _ minutes: Int) throws -> TimeEntry {
      let start = W.date(2026, 9, 28, h, 0)
      return try TimeEntry.validated(
        day: day,
        clock: ClockSpan(
          start: start, end: start.addingTimeInterval(Double(minutes) * 60), timeZone: Self.zone),
        minutes: minutes, subject: .unmapped, source: .atimelogger,
        sourceKey: SourceKey.atimelogger(
          day: day, start: TimeLogClock.start(start, in: Self.zone), activity: activity))
    }
    let typed = try TimeEntry.validated(
      day: day, clock: nil, minutes: 15, subject: .unmapped, source: .manual, activity: "Lute")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try logged("Bus", 8, 20), try logged("Bus", 18, 25), try logged("Dance", 20, 40), typed,
        try workbook(.unmapped, 9, 28, 30, group: "Misc", item: "Errand"),
      ], lines: [])
    let detail = try #require(week.detail(.notMapped, day: day))
    #expect(detail.nativeItems.map(\.name) == ["Bus", "Dance", "Lute"])
    #expect(detail.nativeItems.map(\.minutes).reduce(0, +) == detail.native)
    #expect(detail.groups.map(\.minutes).reduce(0, +) == detail.workbook)
    #expect(detail.hasTimeLogItems)
    // PR #113 round 1: a typed name alone is no aTimeLogger activity.
    let typedOnly = TimeWeek(days: Self.week40(), entries: [typed], lines: [])
    #expect(try #require(typedOnly.detail(.notMapped, day: day)).hasTimeLogItems == false)
  }

  /// PR #97 round 1: the week's sums mix one-sided days with pairs, so no sentence for them.
  @Test func theWeeksDetailNeverCarriesTwoSources() throws {
    var world = W()
    let ai = world.line("ai")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(ai.id), 9, 28, 360), try timer(.line(ai.id), 9, 28, 9, 0, 340),
        try timer(.line(ai.id), 9, 29, 9, 0, 60),
      ], lines: world.workspace.lines)
    let whole = try #require(week.detail(.line(ai), day: nil))
    #expect(!whole.twoSources)
    #expect(try #require(week.detail(.line(ai), day: try Self.day(9, 28))).twoSources)
  }

  /// PR #97 round 1: every row's mark and its detail agree, Life ops and removed lines too.
  @Test func lifeOpsAndRemovedLinesPairsMarkTheCellAndItsDetail() throws {
    let world = W()
    let gone = LineID.generate()
    let monday = try Self.day(9, 28)
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.lifeOps(.food), 9, 28, 60, item: "Food"),
        try timer(.lifeOps(.food), 9, 28, 13, 0, 30),
        try workbook(.line(gone), 9, 28, 100, item: "Old"),
        try timer(.line(gone), 9, 28, 15, 0, 60),
      ], lines: world.workspace.lines)
    #expect(week.lifeOps.first?.twoSources.first == true)
    #expect(try #require(week.detail(.lifeOps(.food), day: monday)).twoSources)
    #expect(week.removedLines?.twoSources.first == true)
    #expect(try #require(week.detail(.removedLines, day: monday)).twoSources)
  }

  @Test func aReadWithNoWholeWeekHasNoFirstWeek() throws {
    let wednesday = try Self.day(9, 30)
    let sunday = try Self.day(10, 4)
    let nextSaturday = try Self.day(10, 10)
    #expect(TimeWeek.firstWholeWeek(readDays: wednesday...sunday, calendar: W.calendar) == nil)
    let short = wednesday...nextSaturday
    #expect(TimeWeek.firstWholeWeek(readDays: short, calendar: W.calendar) == nil)
  }

  @Test func theWeeksUnmappedListNamesSectionsWhenThereAreSeveral() throws {
    let world = W()
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.unmapped, 9, 28, 15, section: "Life", group: "Hobby", item: "Woodwork"),
        try workbook(.unmapped, 9, 30, 30, section: "Work", group: nil, item: "Meetups"),
      ], lines: world.workspace.lines)
    let list = try #require(week.detail(.notMapped, day: nil))
    #expect(list.manySections)
    #expect(list.groups.map(\.minutes) == [30, 15])
    #expect(list.groups.first?.section == "Work")
  }

  @Test func aCellWithNothingHasNoDetail() throws {
    var world = W()
    let violin = world.line("violin")
    let week = TimeWeek(days: Self.week40(), entries: [], lines: world.workspace.lines)
    #expect(week.detail(.line(violin), day: try Self.day(9, 28)) == nil)
  }

  /// Spec LT2c: the Not mapped list shows typed names too, summed by name, beside the workbook's.
  @Test func typedNamesAreListedOnMoonShinesSide() throws {
    let world = W()
    func typed(_ name: String, _ d: Int, _ minutes: Int) throws -> TimeEntry {
      try TimeEntry.validated(
        day: try Self.day(9, d), clock: nil, minutes: minutes, subject: .unmapped,
        source: .manual, activity: name)
    }
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try typed("Woodwork", 28, 25), try typed("Woodwork", 28, 20), try typed("Dishes", 28, 45),
        try typed("Woodwork", 29, 10), try typed("Archive", 28, 5),
        try workbook(.unmapped, 9, 28, 30, group: "Other", item: "Errand"),
      ], lines: world.workspace.lines)
    let day = try #require(week.detail(.notMapped, day: try Self.day(9, 28)))
    let items: [TimeWeek.Item] = [
      .init(name: "Woodwork", minutes: 45), .init(name: "Dishes", minutes: 45),
      .init(name: "Archive", minutes: 5),
    ]
    // AT-b's native items (PR #113) hold the typed names: LT2c-1's own list went at the merge.
    #expect(day.nativeItems.sorted { $0.name < $1.name } == items.sorted { $0.name < $1.name })
    // Most minutes first, then by name.
    #expect(day.nativeItems.map(\.name) == ["Dishes", "Woodwork", "Archive"])
    #expect(!day.hasTimeLogItems)
    #expect(day.native == 95)
    #expect(day.groups.first?.items.map(\.name) == ["Errand"])
    let whole = try #require(week.detail(.notMapped, day: nil))
    #expect(whole.nativeItems.first == .init(name: "Woodwork", minutes: 55))
  }

  // MARK: Parts (U-10)

  /// An aTimeLogger piece named `activity`, from `h:00`, on `subject`.
  func logged(
    _ subject: TimeSubject, _ m: Int, _ d: Int, _ h: Int, _ minutes: Int, _ activity: String
  )
    throws -> TimeEntry
  {
    let day = try Self.day(m, d)
    let start = W.date(2026, m, d, h, 0)
    return try TimeEntry.validated(
      day: day,
      clock: ClockSpan(
        start: start, end: start.addingTimeInterval(Double(minutes) * 60), timeZone: Self.zone),
      minutes: minutes, subject: subject, source: .atimelogger,
      sourceKey: SourceKey.atimelogger(
        day: day, start: TimeLogClock.start(start, in: Self.zone), activity: activity))
  }

  /// Per day, the parts add up to the row, and their weeks to its week.
  func expectPartsAddUp(_ week: TimeWeek, _ row: TimeWeek.Row) {
    let parts = week.parts(row.kind)
    let days = row.days.indices.map { index in TimeWeek.sum(parts.map { $0.days[index] }) }
    #expect(days == row.days)
    #expect(TimeWeek.sum(parts.map(\.week)) == row.week)
  }

  /// Plan test 1.
  @Test func aWorkbookLinesPartsComeMostMinutesFirstThenByName() throws {
    var world = W()
    let ai = world.line("ai")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(ai.id), 9, 28, 60, item: "Notes"),
        try workbook(.line(ai.id), 9, 29, 30, item: "Notes"),
        try workbook(.line(ai.id), 9, 29, 60, item: "Drills"),
        try workbook(.line(ai.id), 9, 30, 60, item: "Atlas"),
      ], lines: world.workspace.lines)
    let parts = week.parts(.line(ai))
    #expect(parts.map(\.name) == [.named("Notes"), .named("Atlas"), .named("Drills")])
    #expect(parts.first?.days == [60, 30, nil, nil, nil, nil, nil])
    #expect(parts.map(\.week) == [90, 60, 60])
    expectPartsAddUp(week, try #require(row(week, ai)))
  }

  /// Plan test 2: a day with both sides counts only MoonShine's side, as the row does.
  @Test func aDayWithBothSidesCountsOnlyTheNativeActivities() throws {
    var world = W()
    let violin = world.line("violin")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(violin.id), 9, 28, 120, item: "Drills"),
        try logged(.line(violin.id), 9, 28, 9, 100, "Scales"),
        try workbook(.line(violin.id), 9, 29, 45, item: "Drills"),
      ], lines: world.workspace.lines)
    let parts = week.parts(.line(violin))
    #expect(parts.map(\.name) == [.named("Scales"), .named("Drills")])
    #expect(
      parts.map(\.days) == [
        [100, nil, nil, nil, nil, nil, nil], [nil, 45, nil, nil, nil, nil, nil],
      ])
    expectPartsAddUp(week, try #require(row(week, violin)))
  }

  /// Plan test 3: one name from either source, or with a trailing space, is one part.
  @Test func oneNameFromEitherSideOrWithATrailingSpaceIsOnePart() throws {
    var world = W()
    let violin = world.line("violin")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try logged(.line(violin.id), 9, 28, 9, 30, "Scales"),
        try workbook(.line(violin.id), 9, 29, 40, item: "Scales"),
        try logged(.line(violin.id), 9, 30, 9, 20, "Scales "),
        try TimeEntry.validated(
          day: try Self.day(10, 1), clock: nil, minutes: 10, subject: .line(violin.id),
          source: .manual, activity: "Scales"),
      ], lines: world.workspace.lines)
    let parts = week.parts(.line(violin))
    #expect(parts.map(\.name) == [.named("Scales")])
    #expect(parts.first?.days == [30, 40, 20, 10, nil, nil, nil])
  }

  /// Plan test 4: no name, or a blank one, is one unnamed part, last even with the most minutes.
  @Test func entriesWithoutANameAreOneUnnamedPartAlwaysLast() throws {
    var world = W()
    let core = world.line("core")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try timer(.line(core.id), 9, 28, 7, 0, 200),
        try logged(.line(core.id), 9, 29, 7, 50, " "),
        try workbook(.line(core.id), 9, 30, 30, item: "Mobility"),
      ], lines: world.workspace.lines)
    let parts = week.parts(.line(core))
    #expect(parts.map(\.name) == [.named("Mobility"), .unnamed])
    #expect(parts.last?.week == 250)
    expectPartsAddUp(week, try #require(row(week, core)))
  }

  /// Plan test 5: Not mapped adds both sides, as its row does.
  @Test func notMappedPartsAddBothSidesOfADay() throws {
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.unmapped, 9, 28, 30, group: "Hobby", item: "Kiln"),
        try logged(.unmapped, 9, 28, 18, 20, "Bus"),
      ], lines: [])
    let parts = week.parts(.notMapped)
    #expect(parts.map(\.name) == [.named("Kiln"), .named("Bus")])
    expectPartsAddUp(week, try #require(week.notMapped))
  }

  /// Plan test 6.
  @Test func aLifeOpsCategoryHasParts() throws {
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.lifeOps(.food), 9, 28, 45, item: "Dinner"),
        try workbook(.lifeOps(.food), 9, 28, 60, item: "Lunch"),
      ], lines: [])
    #expect(week.parts(.lifeOps(.food)).map(\.name) == [.named("Lunch"), .named("Dinner")])
    expectPartsAddUp(week, try #require(week.lifeOps.first))
  }

  /// Plan test 7: the view, not Core, hides a single part.
  @Test func aRowWithOneActivityHasOnePart() throws {
    var world = W()
    let math = world.line("math")
    let week = TimeWeek(
      days: Self.week40(), entries: [try workbook(.line(math.id), 9, 28, 30, item: "Proofs")],
      lines: world.workspace.lines)
    #expect(week.parts(.line(math)).map(\.name) == [.named("Proofs")])
  }

  /// Plan test 9 (guard): a part and its name print their type only (CLAUDE.md rule 5).
  @Test func aPartPrintsNoName() throws {
    var world = W()
    let violin = world.line("violin")
    let week = TimeWeek(
      days: Self.week40(), entries: [try logged(.line(violin.id), 9, 28, 9, 30, "Scales")],
      lines: world.workspace.lines)
    let part = week.parts(.line(violin)).first ?? .init(name: .named("Scales"), days: [], week: nil)
    var dumped = ""
    dump(part, to: &dumped)
    var dumpedName = ""
    dump(part.name, to: &dumpedName)
    for text in [
      String(describing: part), String(reflecting: part), dumped,
      String(describing: part.name), String(reflecting: part.name), dumpedName,
    ] {
      #expect(!text.contains("Scales"))
    }
  }

  /// Plan test 11 (guard): removed lines mix lines, so they have no parts.
  @Test func removedLinesHaveNoParts() throws {
    let gone = LineID.generate()
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(gone), 9, 28, 60, item: "Old"),
        try workbook(.line(gone), 9, 29, 30, item: "Older"),
      ], lines: [])
    #expect(week.removedLines != nil)
    #expect(week.parts(.removedLines).isEmpty)
  }

  /// Plan test 12: a name with minutes only where the other side counts draws no part.
  @Test func aNameOnlyOnTheUncountedSideIsLeftOut() throws {
    var world = W()
    let violin = world.line("violin")
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(violin.id), 9, 28, 60, item: "Drills"),
        try logged(.line(violin.id), 9, 28, 9, 30, "Scales"),
      ], lines: world.workspace.lines)
    #expect(week.parts(.line(violin)).map(\.name) == [.named("Scales")])
  }

  /// Plan test 10, decision 2 (a): a part's detail is its name's entries on the counted side, so
  /// it equals the cell; one item for a name with and without a trailing space; no pair.
  @Test func aPartsDetailHoldsItsNamesCountedEntriesOnly() throws {
    var world = W()
    let violin = world.line("violin")
    let monday = try Self.day(9, 28)
    let week = TimeWeek(
      days: Self.week40(),
      entries: [
        try workbook(.line(violin.id), 9, 28, 200, item: "Drills"),
        try workbook(.line(violin.id), 9, 28, 30, item: "Scales"),
        try logged(.line(violin.id), 9, 28, 9, 100, "Scales"),
        try logged(.line(violin.id), 9, 28, 11, 20, "Scales "),
        try logged(.line(violin.id), 9, 28, 12, 15, "Bowing"),
        try workbook(.line(violin.id), 9, 29, 45, item: "Drills"),
      ], lines: world.workspace.lines)
    #expect(try #require(week.detail(.line(violin), day: monday)).twoSources)
    let scales = try #require(week.detail(.line(violin), day: monday, part: .named("Scales")))
    #expect(scales.native == 120)
    #expect(scales.workbook == nil)
    #expect(scales.groups.isEmpty)
    #expect(!scales.twoSources)
    #expect(scales.nativeItems == [.init(name: "Scales", minutes: 120)])
    // Drills has no counted minute on Monday: the native side holds it.
    #expect(week.detail(.line(violin), day: monday, part: .named("Drills")) == nil)
    let drills = try #require(week.detail(.line(violin), day: nil, part: .named("Drills")))
    #expect(drills.native == nil)
    #expect(drills.workbook == 45)
    #expect(drills.groups.flatMap(\.items) == [.init(name: "Drills", minutes: 45)])
    let cell = try #require(week.parts(.line(violin)).first { $0.name == .named("Scales") })
    #expect(cell.days.first == scales.native)
  }

  /// Every row of Demo's workbook, in every week it holds, adds up from its parts.
  @Test func demosWorkbookRowsAddUpFromTheirParts() throws {
    var world = W()
    let keys = [
      "core", "calisthenics", "ai", "research", "violin", "italian", "japanese", "math",
      "family", "piano", "calligraphy",
    ]
    var ids: [LineKey: LineID] = [:]
    for key in keys {
      ids[LineKey(stringLiteral: key)] = world.line(LineKey(stringLiteral: key)).id
    }
    let mapping = try #require(DemoWorkbook.mapping)
    guard
      case .read(let months, _) = WorkbookRows.read(
        DemoWorkbook.snapshot, mapping: mapping, lines: ids)
    else {
      Issue.record("the Demo workbook was not read")
      return
    }
    let entries = months.flatMap { month -> [TimeEntry] in
      if case .read(let rows) = month.outcome { rows.entries } else { [] }
    }
    var opened = 0
    for number in 19...52 {
      let week = TimeWeek(
        days: TimeWeek.days(of: ISOWeek(year: 2026, week: number), calendar: W.calendar),
        entries: entries, lines: world.workspace.lines)
      let rows = week.lineGroups.flatMap(\.rows) + week.lifeOps + [week.notMapped].compactMap { $0 }
      for row in rows {
        expectPartsAddUp(week, row)
        if week.parts(row.kind).count > 1 { opened += 1 }
      }
    }
    // 🤖 AI/ML has Eval toolkit and Paper reading every week (`design/demo-data.md`).
    #expect(opened >= 34)
  }

  // MARK: LoggedTime

  @Test func loggedTimeKeepsItsEntriesButEstimates() throws {
    var world = W()
    let math = world.line("math")
    let kept = try workbook(.line(math.id), 9, 28, 30)
    let logged = LoggedTime(entries: [kept, try estimate(math, 9, 28, 45)])
    #expect(logged.entries == [kept])
  }
}
