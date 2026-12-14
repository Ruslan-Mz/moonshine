import Foundation
import Testing

@testable import MoonShineCore

/// R1-Y (`design/screens/year-review.md` § 2): hours over columns of days, the months of a year
/// here, and the data days the averages divide by. Invented entries only.
@Suite struct PeriodHoursTests {
  typealias W = TestWorld

  static func day(_ m: Int, _ d: Int, _ y: Int = 2026) throws -> LocalDay {
    try #require(LocalDay(year: y, month: m, day: d))
  }

  static func months(_ year: Int = 2026) -> [ClosedRange<LocalDay>] {
    (1...12).compactMap { month in
      CalendarMonth(year: year, month: month).flatMap { month in
        month.days.first.flatMap { first in month.days.last.map { first...$0 } }
      }
    }
  }

  func entry(
    _ subject: TimeSubject, _ m: Int, _ d: Int, _ minutes: Int, source: TimeEntrySource = .excel,
    item: String = "Item"
  ) throws -> TimeEntry {
    let day = try Self.day(m, d)
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: source,
      sourceKey: source == .excel
        ? SourceKey.workbook(day: day, section: nil, group: nil, item: item) : nil)
  }

  func hours(
    _ entries: [TimeEntry], lines: [Line], read: ClosedRange<LocalDay>? = nil,
    today: LocalDay? = nil
  ) throws -> PeriodHours {
    let today = try today ?? Self.day(12, 27)
    let read = try read ?? (Self.day(1, 1, 2025)...today)
    return PeriodHours(
      columns: Self.months(), entries: entries, lines: lines, readDays: read, today: today)
  }

  func row(_ hours: PeriodHours, _ line: Line) -> PeriodHours.Row? {
    hours.lineGroups.flatMap(\.rows).first { $0.kind == .line(line) }
  }

  /// A month cell is the sum of its days; Year is the sum of the months; nil is empty, never 0.
  @Test func aMonthSumsItsDaysAndTheYearSumsTheMonths() throws {
    var world = W()
    let ai = world.line("ai")
    let core = world.line("core", foundation: true)
    let entries = [
      try entry(.line(ai.id), 5, 4, 60), try entry(.line(ai.id), 5, 20, 30),
      try entry(.line(ai.id), 6, 1, 45), try entry(.lifeOps("sleep"), 5, 5, 400),
      try entry(.unmapped, 6, 2, 20),
    ]
    let year = try hours(entries, lines: world.workspace.lines)
    let none = [Int?](repeating: nil, count: 4)
    #expect(row(year, ai)?.columns == none + [90, 45] + [Int?](repeating: nil, count: 6))
    #expect(row(year, ai)?.total == 135)
    // A line with no minutes keeps its row, all empty (as Time).
    #expect(row(year, core)?.total == nil)
    #expect(year.lineGroups.map(\.kind) == [.foundation, .active])
    #expect(year.lifeOps.map(\.kind) == [.lifeOps("sleep")])
    #expect(year.notMapped?.total == 20)
    #expect(year.lines?.total == 135)
    #expect(year.lifeOpsTotal?.total == 400)
    #expect(year.tracked?.columns[4] == 490)
    #expect(year.tracked?.total == 555)
    #expect(year.firstDataDay == (try Self.day(5, 4)))
  }

  /// Before the read: not read; read but before the first day with hours: no data; the month
  /// holding today runs; later months are empty, never no data (C1, O2).
  @Test func eachMonthHasAState() throws {
    var world = W()
    let ai = world.line("ai")
    let entries = [try entry(.line(ai.id), 5, 4, 60)]
    let year = try hours(
      entries, lines: world.workspace.lines, read: Self.day(3, 1)...Self.day(10, 1),
      today: Self.day(10, 1))
    #expect(
      year.states == [
        .notRead, .notRead, .noData, .noData, .data, .data, .data, .data, .data, .running,
        .future, .future,
      ])
    // A read that starts mid-month: that month is data, its cell what was read, and only the
    // months wholly before the read are not read (owner, PR #102 round 1, fix (a)).
    let midMonth = try hours(
      [try entry(.line(ai.id), 3, 20, 60), try entry(.line(ai.id), 5, 2, 30)],
      lines: world.workspace.lines, read: Self.day(3, 17)...Self.day(10, 1),
      today: Self.day(10, 1))
    #expect(Array(midMonth.states.prefix(5)) == [.notRead, .notRead, .data, .data, .data])
    #expect(row(midMonth, ai)?.columns[2] == 60)
    #expect(row(midMonth, ai)?.total == 90)
    #expect(midMonth.dataDays(in: try Self.day(1, 1)...Self.day(12, 31)) == 196)
    // No hours at all: every read month says no data.
    let empty = try hours([], lines: world.workspace.lines, today: Self.day(10, 1))
    #expect(empty.firstDataDay == nil)
    #expect(empty.states.prefix(9).allSatisfy { $0 == .noData })
  }

  /// Avg / week divides by the days with data: from the first day with hours to today, inside
  /// the read (r1-decisions Q6, O7). `demo-data.md` § Year review: 238 days since 4 May, Q3 92.
  @Test func dataDaysRunFromTheFirstDayWithHoursToToday() throws {
    var world = W()
    let core = world.line("core", foundation: true)
    let year = try hours([try entry(.line(core.id), 5, 4, 60)], lines: world.workspace.lines)
    #expect(year.dataDays(in: try Self.day(1, 1)...Self.day(12, 31)) == 238)
    #expect(year.dataDays(in: try Self.day(7, 1)...Self.day(9, 30)) == 92)
    #expect(year.dataDays(in: try Self.day(1, 1)...Self.day(4, 30)) == 0)
    // 441 h 15 min over 238 days = 12 h 59 min a week; Q3's 165 h 10 min over 92 = 12 h 34 min.
    #expect(PeriodHours.perWeek(26_475, days: 238) == 779)
    #expect(PeriodHours.perWeek(9_910, days: 92) == 754)
    #expect(PeriodHours.perWeek(nil, days: 92) == nil)
    #expect(PeriodHours.perWeek(60, days: 0) == nil)
    #expect(PeriodHours.perWeek(.max, days: 1) == .max)
    // The read's first day bounds them too.
    let late = try hours(
      [try entry(.line(core.id), 5, 4, 60)], lines: world.workspace.lines,
      read: Self.day(6, 1)...Self.day(12, 27))
    #expect(late.dataDays(in: try Self.day(5, 1)...Self.day(6, 30)) == 30)
  }

  /// The first data day comes from every hour read, not only the year's columns (O7): with
  /// hours from May 2026, 2027's January holds data from its first day (round 1).
  @Test func theFirstDataDayComesFromEveryHourRead() throws {
    var world = W()
    let ai = world.line("ai")
    let read = try Self.day(1, 1, 2026)...Self.day(1, 20, 2027)
    let today = try Self.day(1, 20, 2027)
    let year = PeriodHours(
      columns: Self.months(2027), entries: [try entry(.line(ai.id), 5, 4, 60)],
      lines: world.workspace.lines, readDays: read, today: today)
    #expect(year.firstDataDay == (try Self.day(5, 4)))
    #expect(year.states.first == .running)
    #expect(year.dataDays(in: try Self.day(1, 1, 2027)...Self.day(12, 31, 2027)) == 20)
    let past = PeriodHours(
      columns: Self.months(2026), entries: [try entry(.line(ai.id), 5, 4, 60)],
      lines: world.workspace.lines, readDays: read, today: today)
    #expect(past.states[11] == .data)
  }

  /// A month cell takes the shown figure, native over the workbook, never both (ADR-0016).
  @Test func aDayWithBothSidesCountsTheNativeMinutesOnly() throws {
    var world = W()
    let ai = world.line("ai")
    let entries = [
      try entry(.line(ai.id), 6, 3, 120), try entry(.line(ai.id), 6, 3, 90, source: .manual),
      try entry(.lifeOps("sleep"), 6, 3, 420),
      try entry(.lifeOps("sleep"), 6, 3, 400, source: .health),
    ]
    let year = try hours(entries, lines: world.workspace.lines)
    #expect(row(year, ai)?.columns[5] == 90)
    #expect(year.lifeOps.first?.total == 400)
    #expect(year.tracked?.total == 490)
  }

  /// Estimates never count; unmapped minutes of both sides add up; a paused line shows only with
  /// hours; a removed line's minutes keep Tracked whole.
  @Test func theRowsFollowTimesRules() throws {
    var world = W()
    let ai = world.line("ai")
    let paused = world.line("calligraphy", state: .paused)
    let quiet = world.line("piano", state: .paused)
    let gone = LineID.generate()
    let entries = [
      try entry(.line(ai.id), 7, 1, 1_440), try entry(.line(ai.id), 7, 2, 10),
      try entry(.line(ai.id), 7, 3, 50, source: .omnifocusEstimate),
      try entry(.line(paused.id), 7, 4, 15), try entry(.line(gone), 7, 5, 25),
      try entry(.unmapped, 7, 6, 20), try entry(.unmapped, 7, 6, 30, source: .health),
    ]
    let year = try hours(entries, lines: world.workspace.lines)
    #expect(row(year, ai)?.total == 1_450)
    #expect(row(year, paused)?.total == 15)
    #expect(row(year, quiet) == nil)
    #expect(year.removedLines?.total == 25)
    #expect(year.notMapped?.total == 50)
    #expect(year.tracked?.total == 1_540)
  }
}
