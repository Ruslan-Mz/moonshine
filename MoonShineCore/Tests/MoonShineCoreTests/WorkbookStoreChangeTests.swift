import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// The retention rule for `excel` entries (spec X4): replaced by key per month; only a clean
/// month removes what it no longer has; a month not read, without a mapping version or absent
/// keeps everything; a month with a stored row that does not read is left alone. Invented data.
@Suite struct WorkbookStoreChangeTests {
  static let june = CalendarMonth(year: 2031, month: 6)!
  static let july = CalendarMonth(year: 2031, month: 7)!
  static let august = CalendarMonth(year: 2031, month: 8)!
  static let violin = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)
  static let recorded = Date(timeIntervalSince1970: 1_950_000_000)

  func entry(_ month: CalendarMonth, _ day: Int, _ minutes: Int, item: String = "Scales") throws
    -> TimeEntry
  {
    let local = LocalDay(year: month.year, month: month.month, day: day)!
    return try TimeEntry.validated(
      day: local, clock: nil, minutes: minutes, subject: .line(Self.violin), source: .excel,
      sourceKey: SourceKey.workbook(day: local, section: nil, group: "🎻 Music", item: item))
  }

  func rows(_ entries: [TimeEntry], problems: [WorkbookRowProblem: Int] = [:]) -> WorkbookMonthRows
  {
    WorkbookMonthRows(
      entries: entries, problems: problems, ignored: [:], sectionHeaders: 0, groupHeaders: 1,
      derivedCellsInItemRows: 0)
  }

  func read(_ months: [(CalendarMonth, WorkbookMonthImport.Outcome)]) -> WorkbookImport {
    .read(
      months: months.map { WorkbookMonthImport(month: $0.0, outcome: $0.1) }, unmappedLabels: 0)
  }

  func stored(_ entries: [TimeEntry], unreadable: [UnreadableRow<TimeEntry>] = []) -> (
    TimeRows<TimeEntry>, [TimeEntryID]
  ) {
    let rows = entries.map {
      StoredRow(id: TimeEntryID.generate(), value: $0, recordedAt: Self.recorded)
    }
    return (TimeRows(rows: rows, problems: unreadable), rows.map(\.id))
  }

  @Test func aKeyReadAndNotStoredIsInserted() throws {
    let june1 = try entry(Self.june, 1, 30)
    let (change, counts) = WorkbookStoreChange.change(
      read([(Self.june, .read(rows([june1])))]), stored: TimeRows(rows: []))
    #expect(change.insertedEntries.map(\.value) == [june1])
    #expect(change.removedEntries.isEmpty)
    #expect(counts.inserted == 1)
    #expect(counts.replaced == 0 && counts.removed == 0 && counts.unchanged == 0)
  }

  @Test func aKeyStoredWithTheSameValueChangesNothing() throws {
    let june1 = try entry(Self.june, 1, 30)
    let (stored, _) = stored([june1])
    let (change, counts) = WorkbookStoreChange.change(
      read([(Self.june, .read(rows([june1])))]), stored: stored)
    #expect(change.isEmpty)
    #expect(counts.unchanged == 1)
    #expect(counts.inserted == 0)
  }

  @Test func aKeyStoredWithAnotherValueIsReplacedUnderANewID() throws {
    let before = try entry(Self.june, 1, 30)
    let after = try entry(Self.june, 1, 45)
    let (stored, ids) = stored([before])
    let (change, counts) = WorkbookStoreChange.change(
      read([(Self.june, .read(rows([after])))]), stored: stored)
    #expect(change.removedEntries == ids)
    #expect(change.insertedEntries.map(\.value) == [after])
    #expect(change.insertedEntries.map(\.id) != ids)
    #expect(counts.replaced == 1)
    #expect(counts.inserted == 0 && counts.removed == 0)
  }

  @Test func aCleanMonthRemovesAKeyItNoLongerHas() throws {
    let kept = try entry(Self.june, 1, 30)
    let gone = try entry(Self.june, 2, 20)
    let (stored, ids) = stored([kept, gone])
    let (change, counts) = WorkbookStoreChange.change(
      read([(Self.june, .read(rows([kept])))]), stored: stored)
    #expect(change.removedEntries == [ids[1]])
    #expect(change.insertedEntries.isEmpty)
    #expect(counts.removed == 1)
    #expect(counts.unchanged == 1)
  }

  @Test func aMonthThatIsNotCleanAddsAndUpdatesAndRemovesNothing() throws {
    let kept = try entry(Self.june, 1, 30)
    let notRead = try entry(Self.june, 2, 20)
    let changed = try entry(Self.june, 3, 10)
    let changedNow = try entry(Self.june, 3, 15)
    let added = try entry(Self.june, 4, 5)
    let (stored, ids) = stored([kept, notRead, changed])
    let (change, counts) = WorkbookStoreChange.change(
      read([
        (Self.june, .read(rows([kept, changedNow, added], problems: [.notWholeNumber: 1])))
      ]),
      stored: stored)
    #expect(change.removedEntries == [ids[2]])
    #expect(Set(change.insertedEntries.map(\.value)) == [changedNow, added])
    #expect(counts.removed == 0)
    #expect(counts.replaced == 1 && counts.inserted == 1 && counts.unchanged == 1)
  }

  @Test func monthsNotReadWithoutAVersionOrAbsentKeepEverything() throws {
    let june1 = try entry(Self.june, 1, 30)
    let july1 = try entry(Self.july, 1, 30)
    let august1 = try entry(Self.august, 1, 30)
    let (stored, _) = stored([june1, july1, august1])
    let (change, counts) = WorkbookStoreChange.change(
      read([(Self.june, .notRead(.layoutNotFound)), (Self.july, .noMappingVersion)]),
      stored: stored)
    #expect(change.isEmpty)
    #expect(counts == WorkbookStoreCounts())
  }

  @Test func otherSourcesAreNeverTouched() throws {
    let day = LocalDay(year: 2031, month: 6, day: 1)!
    let timer = try TimeEntry.validated(
      day: day, clock: nil, minutes: 25, subject: .line(Self.violin), source: .timer)
    let (stored, _) = stored([timer])
    let (change, _) = WorkbookStoreChange.change(
      read([(Self.june, .read(rows([])))]), stored: stored)
    #expect(change.isEmpty)
  }

  @Test func aMonthWithAStoredRowThatDoesNotReadIsLeftAlone() throws {
    let june1 = try entry(Self.june, 1, 30)
    let juneGone = try entry(Self.june, 2, 20)
    let july1 = try entry(Self.july, 1, 30)
    let broken = UnreadableRow<TimeEntry>(
      id: .generate(), day: LocalDay(year: 2031, month: 6, day: 9),
      problem: .unreadable(column: "time_entry.minutes"))
    let (stored, _) = stored([juneGone], unreadable: [broken])
    let (change, counts) = WorkbookStoreChange.change(
      read([(Self.june, .read(rows([june1]))), (Self.july, .read(rows([july1])))]),
      stored: stored)
    #expect(change.removedEntries.isEmpty)
    #expect(change.insertedEntries.map(\.value) == [july1])
    #expect(counts.leftAlone == [Self.june])
  }

  @Test func aStoredRowWithNoDayLeavesNothingAlone() throws {
    let june1 = try entry(Self.june, 1, 30)
    let broken = UnreadableRow<TimeEntry>(
      id: .generate(), day: nil, problem: .unreadable(column: "time_entry.day"))
    let (stored, _) = stored([], unreadable: [broken])
    let (change, counts) = WorkbookStoreChange.change(
      read([(Self.june, .read(rows([june1])))]), stored: stored)
    #expect(change.insertedEntries.map(\.value) == [june1])
    #expect(counts.leftAlone.isEmpty)
  }

  @Test func aWorkbookNotReadChangesNothing() throws {
    let (stored, _) = stored([try entry(Self.june, 1, 30)])
    let (change, counts) = WorkbookStoreChange.change(.notRead(.fileMissing), stored: stored)
    #expect(change.isEmpty)
    #expect(counts == WorkbookStoreCounts())
  }

  @Test func aSecondImportOfTheSameReadChangesNothing() async throws {
    let imported = read([
      (Self.june, .read(rows([try entry(Self.june, 1, 30), try entry(Self.june, 2, 20)]))),
      (Self.july, .read(rows([try entry(Self.july, 31, 15)]))),
    ])
    let store = InMemoryStore()
    let days = try #require(WorkbookStoreChange.days(of: imported))
    let first = WorkbookStoreChange.change(imported, stored: await store.timeEntries(in: days))
    try await store.apply(first.change, at: Self.recorded)
    let second = WorkbookStoreChange.change(imported, stored: await store.timeEntries(in: days))
    #expect(first.counts.inserted == 3)
    #expect(second.change.isEmpty)
    #expect(second.counts.unchanged == 3)
  }

  @Test func theDaysAreTheReadMonthsWhole() {
    let imported = read([
      (Self.july, .read(rows([]))), (Self.june, .notRead(.monthMismatch)),
      (Self.august, .read(rows([]))),
    ])
    #expect(
      WorkbookStoreChange.days(of: imported)
        == LocalDay(year: 2031, month: 7, day: 1)!...LocalDay(year: 2031, month: 8, day: 31)!)
    #expect(WorkbookStoreChange.days(of: read([(Self.june, .noMappingVersion)])) == nil)
    #expect(WorkbookStoreChange.days(of: .notRead(.fileMissing)) == nil)
  }

  /// Plan test 15: a stored row after `until` goes with the next read of its month, clean or not.
  @Test func aStoredRowAfterTheWorkbooksLastDayGoesFromAnyReadMonth() throws {
    let (kept, late) = (try entry(Self.june, 10, 30), try entry(Self.june, 20, 40))
    // PR #113 round 1: the last day itself is the workbook's.
    let last = try entry(Self.june, 15, 25, item: "Etudes")
    let (stored, ids) = stored([kept, late, last])
    let until = LocalDay(year: 2031, month: 6, day: 15)!
    let (change, counts) = WorkbookStoreChange.change(
      read([(Self.june, .read(rows([kept, last], problems: [.otherValue: 1])))]), stored: stored,
      until: until)
    #expect(change.removedEntries == [ids[1]])
    #expect(change.insertedEntries.isEmpty)
    #expect(counts.removed == 1 && counts.unchanged == 2)
  }

  @Test func aMonthNotReadKeepsItsRowsAfterTheWorkbooksLastDay() throws {
    let (stored, _) = stored([try entry(Self.july, 20, 40)])
    let (change, _) = WorkbookStoreChange.change(
      read([(Self.june, .read(rows([])))]), stored: stored,
      until: LocalDay(year: 2031, month: 6, day: 15)!)
    #expect(change.isEmpty)
  }
}
