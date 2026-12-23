import Foundation
import Testing

@testable import MoonShineCore

/// U-9 (owner, 2026-12-22, decision 4): the sources the year review's caption names are the ones
/// its figures hold, by the ledger's rule. Invented entries and activity names only.
@Suite struct PeriodHoursSourcesTests {
  typealias W = TestWorld

  static func day(_ m: Int, _ d: Int) throws -> LocalDay {
    try #require(LocalDay(year: 2026, month: m, day: d))
  }

  func workbook(_ subject: TimeSubject, _ m: Int, _ d: Int, _ minutes: Int) throws -> TimeEntry {
    let day = try Self.day(m, d)
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Item"))
  }

  func logged(_ subject: TimeSubject, _ m: Int, _ d: Int, _ minutes: Int) throws -> TimeEntry {
    let day = try Self.day(m, d)
    let start = W.date(2026, m, d, 9, 0)
    return try TimeEntry.validated(
      day: day,
      clock: ClockSpan(
        start: start, end: start.addingTimeInterval(Double(minutes) * 60), timeZone: W.timeZone),
      minutes: minutes, subject: subject, source: .atimelogger,
      sourceKey: SourceKey.atimelogger(
        day: day, start: TimeLogClock.start(start, in: W.timeZone), activity: "Activity A"))
  }

  func other(
    _ subject: TimeSubject, _ m: Int, _ d: Int, _ minutes: Int, source: TimeEntrySource
  ) throws -> TimeEntry {
    try TimeEntry.validated(
      day: Self.day(m, d), clock: nil, minutes: minutes, subject: subject, source: source,
      activity: TimeEntrySource.typed.contains(source) ? "Activity B" : nil)
  }

  func sources(_ entries: [TimeEntry], lines: [Line], in range: ClosedRange<LocalDay>) throws
    -> Set<TimeEntrySource>
  {
    let today = try Self.day(12, 27)
    let hours = PeriodHours(
      columns: [try Self.day(1, 1)...Self.day(12, 31)], entries: entries, lines: lines,
      readDays: try Self.day(1, 1)...today, today: today)
    return hours.sources(in: range)
  }

  var year: ClosedRange<LocalDay> { get throws { try Self.day(1, 1)...Self.day(12, 27) } }

  @Test func theWorkbookAloneIsNamedAlone() throws {
    var world = W()
    let ai = world.line("ai")
    let found = try sources(
      [try workbook(.line(ai.id), 5, 4, 60), try workbook(.lifeOps("sleep"), 5, 5, 400)],
      lines: world.workspace.lines, in: year)
    #expect(found == [.excel])
  }

  @Test func aTimeLoggerAloneIsNamedAlone() throws {
    var world = W()
    let ai = world.line("ai")
    let found = try sources(
      [try logged(.line(ai.id), 12, 1, 30)], lines: world.workspace.lines, in: year)
    #expect(found == [.atimelogger])
  }

  /// Native over the workbook (ADR-0016): on a day both sides hold for one line, the figure is
  /// aTimeLogger's, so the workbook is not named for it.
  @Test func onADayWithBothSidesOnlyTheShownSideIsNamed() throws {
    var world = W()
    let ai = world.line("ai")
    let found = try sources(
      [try workbook(.line(ai.id), 12, 1, 60), try logged(.line(ai.id), 12, 1, 30)],
      lines: world.workspace.lines, in: year)
    #expect(found == [.atimelogger])
  }

  @Test func eachSideOfAnotherUnitIsNamedOnItsOwn() throws {
    var world = W()
    let ai = world.line("ai")
    let core = world.line("core")
    let found = try sources(
      [try workbook(.line(ai.id), 12, 1, 60), try logged(.line(core.id), 12, 1, 30)],
      lines: world.workspace.lines, in: year)
    #expect(found == [.excel, .atimelogger])
  }

  /// Not mapped minutes are never reconciled: each side is its own unit (owner, 2026-11-29).
  @Test func notMappedMinutesNameTheirSourceToo() throws {
    let alone = try sources([try logged(.unmapped, 12, 2, 25)], lines: [], in: year)
    #expect(alone == [.atimelogger])
    let both = try sources(
      [try workbook(.unmapped, 12, 2, 40), try logged(.unmapped, 12, 2, 25)], lines: [], in: year)
    #expect(both == [.excel, .atimelogger])
  }

  @Test func typedAndDictatedEntriesAreNamedByTheirSource() throws {
    var world = W()
    let ai = world.line("ai")
    let found = try sources(
      [
        try other(.line(ai.id), 12, 3, 15, source: .manual),
        try other(.line(ai.id), 12, 4, 10, source: .dictation),
      ], lines: world.workspace.lines, in: year)
    #expect(found == [.manual, .dictation])
  }

  /// An estimate is never shown (rule 8), so it is never named.
  @Test func anEstimateIsNeverNamed() throws {
    var world = W()
    let ai = world.line("ai")
    let found = try sources(
      [try other(.line(ai.id), 12, 3, 45, source: .omnifocusEstimate)],
      lines: world.workspace.lines, in: year)
    #expect(found.isEmpty)
  }

  @Test func aDayOutsideTheRangeIsNotNamed() throws {
    var world = W()
    let ai = world.line("ai")
    let found = try sources(
      [try workbook(.line(ai.id), 5, 4, 60), try logged(.line(ai.id), 12, 1, 30)],
      lines: world.workspace.lines, in: try Self.day(12, 1)...Self.day(12, 27))
    #expect(found == [.atimelogger])
    let none = try sources(
      [try workbook(.line(ai.id), 5, 4, 60)], lines: world.workspace.lines,
      in: try Self.day(12, 1)...Self.day(12, 27))
    #expect(none.isEmpty)
  }
}
