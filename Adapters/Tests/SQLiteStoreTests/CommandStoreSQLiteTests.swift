import Foundation
import GRDB
import MoonShineCore
import Testing

@testable import SQLiteStore

/// What only the SQLite store can hold: the migration, damaged rows of the activity log and the
/// `changes` rows (spec LT2b). Invented data only.
@Suite struct CommandStoreSQLiteTests {
  let day = LocalDay(year: 2031, month: 3, day: 4)!
  let now = Date(timeIntervalSince1970: 1_930_000_000)
  var later: Date { now.addingTimeInterval(60) }

  func typed(_ activity: String? = nil) throws -> Identified<TimeEntry> {
    Identified(
      try TimeEntry.validated(
        day: day, clock: nil, minutes: 30, subject: .lifeOps(.food), source: .manual,
        activity: activity))
  }

  func command(_ entries: [Identified<TimeEntry>]) -> CommandRun {
    CommandRun(
      id: .generate(), kind: .logEntries, origin: .owner, autonomy: .confirm, entries: entries,
      boundaries: [])
  }

  func execute(_ store: SQLiteStore, _ sql: String, _ arguments: StatementArguments = [])
    async throws
  {
    try await store.writer.write { try $0.execute(sql: sql, arguments: arguments) }
  }

  /// `v5` adds the log and the activity's name to a store at `v4` and leaves its rows as they were.
  @Test func aDatabaseAtVersionFourMigratesAndKeepsItsRows() async throws {
    let queue = try DatabaseQueue()
    try SQLiteStore.migrator.migrate(queue, upTo: "v4")
    let id = TimeEntryID.generate()
    try await queue.write { db in
      try db.execute(
        sql: """
          INSERT INTO time_entry
            (id, seq, day, minutes, subject, life_category, source, edited, recorded_at, attrs)
          VALUES (?, 1, '2031-03-04', 20, 'lifeOps', 'food', 'dictation', 0, 5, '{}')
          """, arguments: [id.uuid])
    }
    let store = try SQLiteStore(writer: queue, timeZone: .gmt)
    let read = try await store.timeEntries(in: day...day)
    #expect(read.problems.isEmpty)
    #expect(read.rows.map(\.id) == [id])
    #expect(read.rows.first?.value.activity == nil)
    #expect(try await store.commands(limit: 10).isEmpty)
    let run = command([try typed("Soup")])
    #expect(try await store.run(run, at: now) == .done)
    #expect(try await store.timeEntries(in: day...day).rows.map(\.id) == [id, run.entries[0].id])
  }

  /// A damaged newest row stays first, so an undo of "the last command" cannot take the one before.
  @Test func aDamagedCommandKeepsItsPlaceAndNamesOnlyItsColumn() async throws {
    let planted = "planted-secret-7f3a"
    let cases: [(set: String, column: String)] = [
      ("kind = '\(planted)'", "kind"), ("origin = '\(planted)'", "origin"),
      ("autonomy = '\(planted)'", "autonomy"), ("state = '\(planted)'", "state"),
      ("state = 'undone'", "state"), ("undone_at = 5", "state"),
      ("undo = '\(planted)'", "undo"), ("undo = '{\"entries\":[\"\(planted)\"]}'", "undo"),
      ("recorded_at = '\(planted)'", "recorded_at"), ("undone_at = 0.5", "undone_at"),
    ]
    for (set, column) in cases {
      let store = try SQLiteStore()
      let older = command([try typed()])
      let newest = command([try typed()])
      #expect(try await store.run(older, at: now) == .done)
      #expect(try await store.run(newest, at: now) == .done)
      try await execute(
        store, "UPDATE command SET \(set) WHERE id = ?", [newest.id.uuid])

      let log = try await store.commands(limit: 10)
      #expect(log.count == 2)
      #expect(log.first == .unreadable(newest.id, .unreadable(column: "command.\(column)")))
      #expect(!String(reflecting: log).contains(planted))
      await #expect(throws: CommandRefused.unreadable, "\(column)") {
        try await store.undo(newest.id, at: later)
      }
      await #expect(throws: CommandRefused.unreadable, "\(column)") {
        try await store.run(newest, at: later)
      }
      #expect(try await store.timeEntries(in: day...day).rows.count == 2)
    }
  }

  /// A row of the command that no longer reads: the same command is not answered as stored, and
  /// its undo still removes it by id.
  @Test func aCommandsDamagedTimeRowIsUnreadableAndCanBeUndone() async throws {
    let store = try SQLiteStore()
    let run = command([try typed("Soup")])
    #expect(try await store.run(run, at: now) == .done)
    try await execute(
      store, "UPDATE time_entry SET activity = ' ' WHERE id = ?", [run.entries[0].id.uuid])
    #expect(
      try await store.timeEntries(in: day...day).problems.map(\.problem)
        == [.entry(.activityInvalid)])
    await #expect(throws: CommandRefused.unreadable) { try await store.run(run, at: later) }
    #expect(try await store.undo(run.id, at: later) == .undone)
    #expect(try await store.timeEntries(in: day...day) == TimeRows(rows: []))
  }

  @Test func whatTheLogCouldNotReadIsNeverWritten() async throws {
    let store = try SQLiteStore()
    let run = command([try typed("Soup")])
    #expect(try await store.run(run, at: now) == .done)
    for set in [
      "id = 'text'", "id = x'01'", "seq = 0", "seq = 9223372036854775807", "seq = 'first'",
    ] {
      await #expect(throws: DatabaseError.self, "\(set)") {
        try await execute(store, "UPDATE command SET \(set)")
      }
    }
    await #expect(throws: DatabaseError.self) {
      try await execute(store, "UPDATE time_entry SET activity = x'01'")
    }
  }

  /// The log keeps ids, kinds and times: the activity's name stays in its own row.
  @Test func aCommandAndItsUndoAreInTheChangeLogAndCopyNoText() async throws {
    let store = try SQLiteStore()
    let run = command([try typed("planted-activity-3c1d")])
    #expect(try await store.run(run, at: now) == .done)
    #expect(try await store.undo(run.id, at: later) == .undone)
    let (log, row, kept) = try await store.writer.read { db in
      (
        try Row.fetchAll(db, sql: "SELECT at, entity_kind, op FROM changes ORDER BY seq").map {
          "\($0["entity_kind"] as String) \($0["op"] as String) \($0["at"] as Int64)"
        },
        try Row.fetchOne(db, sql: "SELECT * FROM command").map { String(describing: $0) },
        try String.fetchOne(db, sql: "SELECT activity FROM time_entry")
      )
    }
    #expect(
      log == [
        "time_entry insert \(now.millis)", "command insert \(now.millis)",
        "time_entry delete \(later.millis)", "command update \(later.millis)",
      ])
    #expect(row?.contains("planted-activity") == false)
    #expect(kept == "planted-activity-3c1d")
  }

  @Test func aReopenedFileStillUndoes() async throws {
    let path = temporaryDatabasePath()
    let store = try SQLiteStore(path: path)
    let run = command([try typed("Soup")])
    #expect(try await store.run(run, at: now) == .done)
    try store.close()
    await #expect(throws: (any Error).self) { try await store.undo(run.id, at: later) }
    let reopened = try SQLiteStore(path: path)
    #expect(try await reopened.run(run, at: later) == .alreadyDone)
    #expect(try await reopened.undo(run.id, at: later) == .undone)
    #expect(try await reopened.timeEntries(in: day...day) == TimeRows(rows: []))
  }
}
