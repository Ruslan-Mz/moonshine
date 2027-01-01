import Foundation
import GRDB
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import SQLiteStore

/// The aTimeLogger step on the SQLite store (spec AT): a second import writes no `changes` row,
/// and it leaves the workbook's rows as they are, as the workbook's step leaves its rows. Invented
/// data, in temporary files only.
@Suite struct TimeLogImportSQLiteTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  static let day = LocalDay(year: 2031, month: 3, day: 4)!
  static let now = Date(timeIntervalSince1970: 1_950_000_000)

  static let mapping = try! TimeLogMapping.validated(
    from: LocalDay(year: 2031, month: 2, day: 1)!, timeZone: riga,
    rules: [TimeLogRule(activity: "Dishes", target: .lifeOps("house"), also: [], background: false)]
  )

  static func record(_ hour: Int, _ minutes: Int) -> TimeLogRecord {
    TimeLogRecord(
      activity: "Dishes", duration: minutes, from: WallMinute(day: day, hour: hour, minute: 0)!,
      to: WallMinute(day: day, hour: hour, minute: minutes)!)
  }

  struct Folder: TimeLogSource {
    let stamp: Int64
    let records: [TimeLogRecord]

    func stamps() async -> TimeLogStamps? {
      TimeLogStamps(
        exports: [FileStamp(modifiedNanoseconds: stamp, size: 10, inode: 1)],
        mapping: FileStamp(modifiedNanoseconds: 1, size: 10, inode: 2))
    }

    func read() async -> TimeLogInput {
      .read(
        mapping: mapping,
        snapshot: TimeLogSnapshot(
          exports: [TimeLogFile(modified: Date(timeIntervalSince1970: 1e9), records: records)]))
    }
  }

  func changesRows(_ store: SQLiteStore) async throws -> Int {
    try await store.writer.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM changes") ?? 0 }
  }

  func step(_ source: Folder, _ store: SQLiteStore) async -> TimeLogStatus? {
    await TimeLogStep.run(source, store: store, lines: [:], recorded: nil, now: { Self.now })?
      .status
  }

  /// Plan tests 9 and 10.
  @Test func aSecondImportWritesNoChangesRowAndTheWorkbookStays() async throws {
    let store = try SQLiteStore(path: temporaryDatabasePath())
    let workbook = try TimeEntry.validated(
      day: Self.day, clock: nil, minutes: 45, subject: .lifeOps("house"), source: .excel,
      sourceKey: SourceKey.workbook(day: Self.day, section: nil, group: "Chores", item: "Dishes"))
    try await store.apply(TimeChange(insertedEntries: [Identified(workbook)]), at: Self.now)
    _ = await step(Folder(stamp: 1, records: [Self.record(8, 15), Self.record(20, 20)]), store)
    let after = try await changesRows(store)
    let status = await step(
      Folder(stamp: 2, records: [Self.record(8, 15), Self.record(20, 20)]), store)
    var unchanged = TimeLogStoreCounts()
    unchanged.unchanged = 2
    unchanged.exports = 1
    #expect(status == .stored(unchanged))
    #expect(try await changesRows(store) == after)
    // A re-export without the evening's entry removes it, and only it.
    _ = await step(Folder(stamp: 3, records: [Self.record(8, 15)]), store)
    let stored = try await store.timeEntries(in: Self.day...Self.day).rows.map(\.value)
    #expect(stored.map(\.source).sorted { $0.rawValue < $1.rawValue } == [.atimelogger, .excel])
    #expect(stored.contains(workbook))
  }
}
