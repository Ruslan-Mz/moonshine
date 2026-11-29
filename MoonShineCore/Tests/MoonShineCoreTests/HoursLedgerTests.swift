import Foundation
import Testing

@testable import MoonShineCore

@Suite struct HoursLedgerTests {
  let violin = TimeSubject.line(
    LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!))
  let day = LocalDay(year: 2026, month: 11, day: 20)!
  let nextDay = LocalDay(year: 2026, month: 11, day: 21)!

  /// A minutes-only entry; a workbook entry gets its own cell's key.
  private func entry(
    _ minutes: Int, _ source: TimeEntrySource, _ subject: TimeSubject? = nil,
    on day: LocalDay? = nil,
    item: String = "Scales"
  ) throws -> TimeEntry {
    let day = day ?? self.day
    let key =
      source == .excel ? SourceKey.workbook(day: day, section: nil, group: nil, item: item) : nil
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject ?? violin, source: source,
      sourceKey: key)
  }

  @Test func withinTheToleranceNativeStandsUnmarked() throws {
    let ledger = HoursLedger(entries: [try entry(60, .dictation), try entry(70, .excel)])
    let cell = try #require(ledger.cell(day, violin))
    #expect(cell.native == 60)
    #expect(cell.workbook == 70)
    #expect(cell.countedSide == .native)
    #expect(cell.counted == 60)
    #expect(!cell.twoSources)
  }

  @Test func beyondTheToleranceNativeCountsMarkedNeverSummed() throws {
    let ledger = HoursLedger(entries: [try entry(60, .timer), try entry(71, .excel)])
    let cell = try #require(ledger.cell(day, violin))
    #expect(cell.counted == 60)
    #expect(cell.shown == 60)
    #expect(cell.twoSources)
  }

  @Test func theToleranceIsMoreThanNotAtLeast() throws {
    let ten = HoursLedger(entries: [try entry(60, .dictation), try entry(50, .excel)])
    let eleven = HoursLedger(entries: [try entry(61, .dictation), try entry(50, .excel)])
    #expect(ten.cell(day, violin)?.twoSources == false)
    #expect(eleven.cell(day, violin)?.twoSources == true)
  }

  @Test func theToleranceIsBounded() throws {
    let entries = [try entry(60, .dictation), try entry(61, .excel)]
    let negative = HoursLedger(entries: entries, tolerance: -1)
    #expect(negative.tolerance == 0)
    #expect(negative.cell(day, violin)?.twoSources == true)
    let equal = HoursLedger(
      entries: [try entry(60, .dictation), try entry(60, .excel)], tolerance: -1)
    #expect(equal.cell(day, violin)?.twoSources == false)
    #expect(HoursLedger(entries: entries, tolerance: .max).tolerance == 1_440)
  }

  @Test func theWorkbookAloneCounts() throws {
    let cell = try #require(HoursLedger(entries: [try entry(45, .excel)]).cell(day, violin))
    #expect(cell.native == nil)
    #expect(cell.countedSide == .workbook)
    #expect(cell.counted == 45)
    #expect(cell.shown == 45)
  }

  @Test func anEstimateIsNotCountedNextToAStatedOrAMeasuredEntry() throws {
    let stated = HoursLedger(entries: [try entry(30, .omnifocusEstimate), try entry(20, .excel)])
    let measured = HoursLedger(entries: [try entry(30, .omnifocusEstimate), try entry(25, .timer)])
    #expect(stated.cell(day, violin)?.counted == 20)
    #expect(measured.cell(day, violin)?.counted == 25)
    #expect(measured.cell(day, violin)?.derived == 30)
  }

  @Test func anEstimateAloneCountsButIsNeverShown() throws {
    let cell = try #require(
      HoursLedger(entries: [try entry(45, .omnifocusEstimate)]).cell(day, violin))
    #expect(cell.countedSide == .derived)
    #expect(cell.counted == 45)
    #expect(cell.shown == nil)
    #expect(cell.native == nil)
    #expect(cell.workbook == nil)
  }

  @Test func entriesOfOneUnitAddUp() throws {
    let ledger = HoursLedger(entries: [
      try entry(30, .timer), try entry(30, .dictation), try entry(40, .excel, item: "Scales"),
      try entry(20, .excel, item: "Etudes"),
    ])
    let cell = try #require(ledger.cell(day, violin))
    #expect(cell.native == 60)
    #expect(cell.workbook == 60)
    #expect(!cell.twoSources)
  }

  @Test func daysAreUnitsOfTheirOwn() throws {
    let ledger = HoursLedger(entries: [try entry(60, .timer), try entry(90, .excel, on: nextDay)])
    #expect(ledger.cell(day, violin)?.workbook == nil)
    #expect(ledger.cell(nextDay, violin)?.native == nil)
    #expect(ledger.cells.values.allSatisfy { !$0.twoSources })
  }

  @Test func lifeOpsCountsPerCategoryUncategorisedApart() throws {
    let ledger = HoursLedger(entries: [
      try entry(480, .dictation, .lifeOps(.sleep)), try entry(30, .excel, .lifeOps(.food)),
      try entry(20, .excel, .lifeOps(nil)), try entry(45, .timer, .lifeOps(.food)),
    ])
    #expect(ledger.cells.count == 3)
    #expect(ledger.cell(day, .lifeOps(.sleep))?.counted == 480)
    #expect(ledger.cell(day, .lifeOps(nil))?.counted == 20)
    #expect(ledger.cell(day, .lifeOps(.food))?.twoSources == true)
  }

  @Test func unmappedMinutesAreNeverReconciled() throws {
    // Owner, 2026-11-29: unrelated activities with no line cannot be the same session.
    let ledger = HoursLedger(entries: [
      try entry(90, .excel, .unmapped), try entry(30, .health, .unmapped),
    ])
    #expect(ledger.cell(day, .unmapped) == nil)
    let workbook = try #require(ledger.cell(day, .unmapped, side: .workbook))
    let health = try #require(ledger.cell(day, .unmapped, side: .native))
    #expect(workbook.counted == 90)
    #expect(health.counted == 30)
    #expect(!workbook.twoSources)
    #expect(!health.twoSources)
  }

  @Test func theOrderOfEntriesDoesNotMatter() throws {
    let entries = [
      try entry(30, .omnifocusEstimate), try entry(60, .timer), try entry(80, .excel),
      try entry(15, .dictation, .lifeOps(.inbox)),
    ]
    #expect(HoursLedger(entries: entries).cells == HoursLedger(entries: entries.reversed()).cells)
  }
}
