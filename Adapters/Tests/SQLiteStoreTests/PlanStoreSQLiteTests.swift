import Foundation
import GRDB
import MoonShineCore
import Testing

@testable import SQLiteStore

/// What only the SQLite store can hold for the record of the plan (BH): a failure late in the
/// commit, the schema's checks, a damaged day, a backup copy and the migration. Invented data.
@Suite struct PlanStoreSQLiteTests {
  /// 2031-03-04 at 22:30 UTC.
  let now = Date(timeIntervalSince1970: 1_930_429_800)
  let day = LocalDay(year: 2031, month: 3, day: 4)!
  let harp = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000021")!)

  func read(budget: Double = 6) -> PlanRead {
    PlanRead(
      lines: [
        LinePlan(lineID: harp, state: .active, budgetHoursPerWeek: budget, floorHoursPerDay: nil)
      ], sleep: .hours(8))
  }

  func commit(_ store: SQLiteStore, _ plan: PlanRead?, at date: Date, run: PendingImportRun? = nil)
    async throws
  {
    let version = try await store.identityMap().version
    try await store.commit(
      Workspace(timeZone: .gmt, planRead: plan), identities: IdentityMap(),
      expectedVersion: version, at: date, run: run)
  }

  func execute(_ store: SQLiteStore, _ sql: String, _ arguments: StatementArguments = [])
    async throws
  {
    try await store.writer.write { try $0.execute(sql: sql, arguments: arguments) }
  }

  func count(_ store: SQLiteStore, _ table: String) async throws -> Int {
    try await store.writer.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM \(table)") ?? 0 }
  }

  // 25: the record is written before the import's row, so a failure there must take it back.
  @Test func aFailedCommitWritesNoRecord() async throws {
    let store = try SQLiteStore(timeZone: .gmt)
    try await execute(
      store,
      "CREATE TEMP TRIGGER refuse BEFORE INSERT ON imports BEGIN SELECT RAISE(ABORT, 'refused'); END"
    )
    let run = PendingImportRun(
      request: ImportRequest(trigger: .manual), startedAt: now, started: .zero,
      clock: .frozen(at: now))
    await #expect(throws: DatabaseError.self) {
      try await commit(store, read(), at: now, run: run)
    }
    #expect(try await store.identityMap().version == 0)
    #expect(try await count(store, "imports") == 0)
    #expect(try await count(store, "plan_day") == 0)
    #expect(try await count(store, "plan_line") == 0)
  }

  // 27
  @Test func theSchemaRefusesABadDayStateOrNumber() async throws {
    let store = try SQLiteStore(timeZone: .gmt)
    try await commit(store, read(), at: now)
    let line = "INSERT INTO plan_line (day, line_id, ordinal, state, budget_h_week, floor_h_day)"
    let other = UUID(uuidString: "00000000-0000-7000-8000-000000000022")!
    let refused: [(String, StatementArguments)] = [
      ("INSERT INTO plan_day (day, sleep_h_day, recorded_at) VALUES ('2031-02-30', NULL, 1)", []),
      ("INSERT INTO plan_day (day, sleep_h_day, recorded_at) VALUES ('2031-3-5', NULL, 1)", []),
      ("INSERT INTO plan_day (day, sleep_h_day, recorded_at) VALUES ('2031-03-05', 0, 1)", []),
      ("INSERT INTO plan_day (day, sleep_h_day, recorded_at) VALUES ('2031-03-05', 24.5, 1)", []),
      ("INSERT INTO plan_day (day, sleep_h_day, recorded_at) VALUES ('2031-03-05', 'x', 1)", []),
      ("INSERT INTO plan_day (day, sleep_h_day, recorded_at) VALUES ('2031-03-05', 8, 'x')", []),
      ("\(line) VALUES ('2031-03-04', ?, 1, 'gone', NULL, NULL)", [other]),
      ("\(line) VALUES ('2031-03-04', ?, 1, 'active', 168.5, NULL)", [other]),
      ("\(line) VALUES ('2031-03-04', ?, 1, 'active', -1, NULL)", [other]),
      ("\(line) VALUES ('2031-03-04', ?, 1, 'active', NULL, 24.5)", [other]),
      ("\(line) VALUES ('2031-03-04', ?, 1, 'active', 'x', NULL)", [other]),
      ("\(line) VALUES ('2031-03-04', ?, 'x', 'active', NULL, NULL)", [other]),
      ("\(line) VALUES ('2031-03-04', X'0011', 1, 'active', NULL, NULL)", []),
      // A line on a day with no record, and one twice on a day.
      ("\(line) VALUES ('2031-03-05', ?, 1, 'active', NULL, NULL)", [other]),
      ("\(line) VALUES ('2031-03-04', ?, 2, 'active', NULL, NULL)", [harp.uuid]),
    ]
    for (sql, arguments) in refused {
      await #expect(throws: DatabaseError.self, "\(sql)") {
        try await execute(store, sql, arguments)
      }
    }
    #expect(try await store.storedPlans().records.count == 1)
  }

  // 28
  @Test func aDamagedTodayIsRewrittenAndTheImportCommits() async throws {
    let store = try SQLiteStore(timeZone: .gmt)
    try await commit(store, read(), at: now)
    try await store.writer.writeWithoutTransaction { db in
      try db.execute(sql: "PRAGMA ignore_check_constraints = ON")
      try db.execute(sql: "UPDATE plan_line SET state = 'planted-7f3a'")
      try db.execute(sql: "PRAGMA ignore_check_constraints = OFF")
    }
    let damaged = try await store.storedPlans()
    #expect(damaged.records.isEmpty)
    #expect(damaged.newestDay == day)
    #expect(damaged.unreadable == 1)
    #expect(!String(reflecting: damaged).contains("planted"))

    try await commit(store, read(budget: 7), at: now.addingTimeInterval(60))
    let stored = try await store.storedPlans()
    #expect(stored.unreadable == 0)
    #expect(
      stored.records == [
        PlanRecord(
          day: day, content: PlanContent(lines: read(budget: 7).lines, sleepHoursPerDay: 8))
      ])
    #expect(try await store.identityMap().version == 2)
  }

  // 28a (round 1): each read-back check, with the schema's checks off, leaves its day out.
  @Test func aRowOutOfRangeLeavesItsDayOutAndNamesNoValue() async throws {
    let damages = [
      "UPDATE plan_day SET sleep_h_day = 0", "UPDATE plan_day SET sleep_h_day = 24.5",
      "UPDATE plan_day SET sleep_h_day = 'x'", "UPDATE plan_line SET budget_h_week = 168.5",
      "UPDATE plan_line SET budget_h_week = -1", "UPDATE plan_line SET floor_h_day = 24.5",
      "UPDATE plan_line SET floor_h_day = -0.5", "UPDATE plan_line SET floor_h_day = 'x'",
      "UPDATE plan_line SET line_id = X'00112233445566778899AABBCCDDEE'",
      "UPDATE plan_line SET line_id = 'harp'", "UPDATE plan_line SET state = 'planted-7f3a'",
    ]
    for damage in damages {
      let store = try SQLiteStore(timeZone: .gmt)
      try await commit(store, read(), at: now)
      try await store.writer.writeWithoutTransaction { db in
        try db.execute(sql: "PRAGMA ignore_check_constraints = ON")
        try db.execute(sql: damage)
        try db.execute(sql: "PRAGMA ignore_check_constraints = OFF")
      }
      let stored = try await store.storedPlans()
      #expect(stored.records.isEmpty, "\(damage)")
      #expect(stored.unreadable == 1, "\(damage)")
      #expect(stored.newestDay == day, "\(damage)")
      #expect(stored.unreadableDays == [day], "\(damage)")
    }
  }

  // 28b (PR #128 round 1, the owner's (b)): a stored day whose date does not read is counted
  // only; one whose rows do not read is named, and the plan on it is unknown.
  @Test func aDamagedDayIsNamedUnlessItsDateDoesNotRead() async throws {
    let store = try SQLiteStore(timeZone: .gmt)
    try await commit(store, read(), at: now)
    try await commit(store, read(budget: 9), at: now.addingTimeInterval(86_400))
    let next = try #require(day.adding(days: 1))
    try await store.writer.writeWithoutTransaction { db in
      try db.execute(sql: "PRAGMA ignore_check_constraints = ON")
      try db.execute(
        sql: "UPDATE plan_line SET state = 'planted-7f3a' WHERE day = ?",
        arguments: [next.description])
      try db.execute(
        sql: "INSERT INTO plan_day (day, sleep_h_day, recorded_at) VALUES ('2031-3-9', NULL, 1)")
      try db.execute(sql: "PRAGMA ignore_check_constraints = OFF")
    }
    let stored = try await store.storedPlans()
    #expect(stored.records.map(\.day) == [day])
    #expect(stored.unreadable == 2)
    #expect(stored.unreadableDays == [next])
    #expect(PlanHistory.plan(on: next, in: stored) == .unknown(from: next))
  }

  // 29
  @Test func aBackupCopyHoldsThePlan() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "plan-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let store = try SQLiteStore(path: root.appending(path: "store.sqlite").path(), timeZone: .gmt)
    try await commit(store, read(), at: now)
    let copyPath = root.appending(path: "copy.sqlite").path()
    _ = try store.backup(toNewFile: copyPath)
    try store.close()
    let copy = try SQLiteStore(path: copyPath, timeZone: .gmt)
    defer { try? copy.close() }
    #expect(try await copy.storedPlans().records.map(\.day) == [day])
  }

  // 30
  @Test func aV6StoreMigratesWithEveryRowKept() async throws {
    let queue = try DatabaseQueue()
    try SQLiteStore.migrator.migrate(queue, upTo: "v6")
    let entry = TimeEntryID.generate()
    let capture = UUID(uuidString: "00000000-0000-7000-8000-000000000023")!
    try await queue.write { db in
      try db.execute(
        sql: """
          INSERT INTO time_entry
            (id, seq, day, minutes, subject, life_category, source, edited, recorded_at, attrs)
          VALUES (?, 1, '2031-03-04', 20, 'lifeOps', 'food', 'dictation', 0, 5, '{}')
          """, arguments: [entry.uuid])
      try db.execute(
        sql: """
          INSERT INTO capture (id, seq, text, state, recorded_at)
          VALUES (?, 1, 'an invented capture', 'new', 5)
          """, arguments: [capture])
    }
    let store = try SQLiteStore(writer: queue, timeZone: .gmt)
    let applied = try await queue.read { try SQLiteStore.migrator.appliedIdentifiers($0) }
    #expect(applied.contains("v7"))
    #expect(try await store.timeEntries(in: day...day).rows.map(\.id) == [entry])
    #expect(try await store.openCaptures(limit: 5).total == 1)
    #expect(try await store.storedPlans().records.isEmpty)
    try await commit(store, read(), at: now)
    #expect(try await store.storedPlans().records.count == 1)
  }
}
