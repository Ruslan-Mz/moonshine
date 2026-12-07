import Foundation
import GRDB
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import SQLiteStore

/// The workbook step on the SQLite store (spec X4): a second import writes no `changes` row, a
/// month that fails keeps its entries, and the live check's copy of a store leaves the store as
/// it was. Invented data, in temporary files only.
@Suite struct WorkbookImportSQLiteTests {
  static let june = CalendarMonth(year: 2031, month: 6)!
  static let now = Date(timeIntervalSince1970: 1_950_000_000)

  static let mapping = try! WorkbookMapping.validated(
    markers: WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: ["SIGNALS"]),
    versions: [
      WorkbookMappingVersion(
        from: CalendarMonth(year: 2031, month: 1)!,
        groups: [WorkbookGroupRule(group: "🧹 Chores", target: .lifeOps("house"))], items: [])
    ])

  static func snapshot(_ june: Result<[WorkbookRow], WorkbookSheetUnread>) -> WorkbookSnapshot {
    .read([WorkbookMonth(month: Self.june, read: june)])
  }

  static let rows: [WorkbookRow] = [
    WorkbookRow(number: 1, label: "🧹 Chores", days: [:]),
    WorkbookRow(number: 2, label: "  Dishes", days: [1: .minutes(15), 2: .minutes(20)]),
  ]

  var juneDays: ClosedRange<LocalDay> { Self.june.days.first!...Self.june.days.last! }

  func changesRows(_ store: SQLiteStore) async throws -> Int {
    try await store.writer.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM changes") ?? 0 }
  }

  func service(_ source: StaticWorkbook, _ store: SQLiteStore) -> ImportService {
    ImportService(
      tasks: FixedTaskProvider(source: try! fixtureSnapshot()), notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: []), vaultTimeZone: { DemoVault.calendar.timeZone },
      workbook: source, clock: .frozen(at: Self.now))
  }

  @Test func aSecondImportWritesNoChangesRow() async throws {
    let store = try SQLiteStore(path: temporaryDatabasePath())
    let first = StaticWorkbook(stamp: 1, snapshot: Self.snapshot(.success(Self.rows)))
    await service(first, store).importWorkbook(lines: [:])
    let after = try await changesRows(store)
    #expect(try await store.timeEntries(in: juneDays).rows.map(\.value.minutes) == [15, 20])
    // A fresh service: nothing recorded, so it reads the same file again.
    let second = service(
      StaticWorkbook(stamp: 1, snapshot: Self.snapshot(.success(Self.rows))), store)
    await second.importWorkbook(lines: [:])
    var unchanged = WorkbookStoreCounts()
    unchanged.unchanged = 2
    #expect(await second.workbookStatus == .stored(unchanged))
    #expect(try await changesRows(store) == after)
  }

  @Test func aMonthThatFailsKeepsItsEntries() async throws {
    let store = try SQLiteStore(path: temporaryDatabasePath())
    await service(StaticWorkbook(stamp: 1, snapshot: Self.snapshot(.success(Self.rows))), store)
      .importWorkbook(lines: [:])
    await service(
      StaticWorkbook(stamp: 2, snapshot: Self.snapshot(.failure(.layoutNotFound))), store
    ).importWorkbook(lines: [:])
    #expect(try await store.timeEntries(in: juneDays).rows.count == 2)
  }

  @Test func aCopyReadsBackAndLeavesTheStoreAsItWas() async throws {
    let path = temporaryDatabasePath()
    let store = try SQLiteStore(path: path)
    await service(StaticWorkbook(stamp: 1, snapshot: Self.snapshot(.success(Self.rows))), store)
      .importWorkbook(lines: [:])
    // The data: the file and its log. `-shm` is SQLite's shared index, where every reader, a
    // read-only one included, marks what it reads; it holds no data.
    let files = ["", "-wal"].map { path + $0 }
    let before = files.map { FileManager.default.contents(atPath: $0) }
    let copy = temporaryDatabasePath()
    try SQLiteStore.copy(readOnlyFrom: path, to: copy)
    #expect(files.map { FileManager.default.contents(atPath: $0) } == before)
    let copied = try SQLiteStore(path: copy)
    #expect(
      try await copied.timeEntries(in: juneDays).rows.map(\.value)
        == store.timeEntries(in: juneDays).rows.map(\.value))
  }

  @Test func aCopyOfNoStoreThrowsAndCreatesNothing() throws {
    let copy = temporaryDatabasePath()
    #expect(throws: SQLiteStoreError.cannotOpenReadOnly) {
      try SQLiteStore.copy(readOnlyFrom: temporaryDatabasePath(), to: copy)
    }
    #expect(!FileManager.default.fileExists(atPath: copy))
  }
}

/// A workbook whose two files have one fixed stamp, read as `snapshot` under the test mapping.
struct StaticWorkbook: TimeSource {
  let stamp: Int64
  let snapshot: WorkbookSnapshot

  func stamps() async -> WorkbookStamps {
    let file = FileStamp(modifiedNanoseconds: stamp, size: 1, inode: 1)
    return WorkbookStamps(workbook: file, mapping: file)
  }

  func read() async -> WorkbookInput {
    .read(mapping: WorkbookImportSQLiteTests.mapping, snapshot: snapshot)
  }
}
