import Foundation
import GRDB
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import SQLiteStore

/// U-19b: a command replaces a typed or dictated boundary and its undo brings it back, and the
/// chosen rows of `Every day` are kept. Both stores unless a test needs SQL. Invented data only.
@Suite struct EveryDayStoreContractTests {
  static let zone = TimeZone(identifier: "Asia/Tokyo")!
  /// A whole minute, as every boundary is.
  let now = Date(timeIntervalSince1970: 1_929_999_600)
  var later: Date { now.addingTimeInterval(60) }

  func make(_ kind: StoreKind) throws -> any Store & EveryDayStore {
    switch kind {
    case .inMemory: InMemoryStore(timeZone: Self.zone)
    case .sqlite: try SQLiteStore(timeZone: Self.zone)
    }
  }

  // MARK: - Boundaries in a command

  func wake(_ minutes: Int = 0, _ source: DayBoundary.Source = .manual) throws -> DayBoundary {
    let at = now.addingTimeInterval(Double(minutes * 60))
    return try DayBoundary.validated(
      kind: .wake, at: at, timeZone: Self.zone,
      day: try #require(DayBoundary.day(for: .wake, at: at, in: Self.zone)), source: source)
  }

  func live(_ store: any Store) async throws -> [StoredRow<DayBoundary>] {
    let day = try wake().day
    return try await store.dayBoundaries(in: day...day).rows
  }

  func stored(_ boundary: DayBoundary, _ store: any Store) async throws -> StoredRow<DayBoundary> {
    let row = Identified(boundary)
    try await store.apply(TimeChange(insertedBoundaries: [row]), at: now)
    return try #require(try await live(store).first { $0.id == row.id })
  }

  func replace(_ old: [StoredRow<DayBoundary>], with new: [Identified<DayBoundary>] = []) throws
    -> LogEntries
  {
    try LogEntries(id: .generate(), entries: [], boundaries: new, replacingBoundaries: old)
  }

  @Test(arguments: StoreKind.allCases)
  func aReplacedBoundaryComesBackWithItsUndo(kind: StoreKind) async throws {
    let store = try make(kind)
    let told = try await stored(try wake(0, .dictation), store)
    let typed = try await stored(try wake(5), store)
    let new = Identified(try wake(20))
    let command = try replace([told, typed], with: [new])
    #expect(try await store.run(command.run, at: later) == .done)
    #expect(try await live(store).map(\.id) == [new.id])
    #expect(try await live(store).map(\.value.source) == [.manual])
    #expect(try await store.run(command.run, at: later) == .alreadyDone)
    #expect(try await store.undo(command.id, at: later) == .undone)
    #expect(Set(try await live(store)) == [told, typed])
    guard case .read(let logged) = try await store.commands(limit: 1).first else {
      Issue.record("no command")
      return
    }
    #expect(logged.undo.restoredBoundaries == [told.id, typed.id])
    #expect(logged.kind == .editEntries)
  }

  /// The store reads the row itself: Health's is never removed, nor one changed or gone.
  @Test(arguments: StoreKind.allCases)
  func onlyAStatedBoundaryAsSeenIsReplaced(kind: StoreKind) async throws {
    let store = try make(kind)
    let measured = try await stored(try wake(0, .health), store)
    let disguised = StoredRow(id: measured.id, value: try wake(), recordedAt: now)
    let wrong = try replace([disguised], with: [Identified(try wake(9))])
    await #expect(throws: CommandRefused.notTyped) { try await store.run(wrong.run, at: later) }
    #expect(try await live(store) == [measured])

    let typed = try await stored(try wake(5), store)
    let stale = try replace([StoredRow(id: typed.id, value: try wake(6), recordedAt: now)])
    await #expect(throws: CommandRefused.contentDiffers) {
      try await store.run(stale.run, at: later)
    }
    #expect(try await store.run(try replace([typed]).run, at: later) == .done)
    let twice = try replace([typed])
    await #expect(throws: CommandRefused.contentDiffers) {
      try await store.run(twice.run, at: later)
    }
    #expect(try await live(store) == [measured])
  }

  @Test(arguments: StoreKind.allCases)
  func aRestoreOfALiveBoundaryIsRefusedAsAWhole(kind: StoreKind) async throws {
    let store = try make(kind)
    let row = try await stored(try wake(), store)
    let other = Identified(try wake(30))
    await #expect(throws: TimeChangeRefused.notStored) {
      try await store.apply(
        TimeChange(restoredBoundaries: [row.id], insertedBoundaries: [other]), at: later)
    }
    #expect(try await live(store).map(\.id) == [row.id])
    for change in [
      TimeChange(removedBoundaries: [row.id], restoredBoundaries: [row.id]),
      TimeChange(restoredBoundaries: [other.id, other.id]),
      TimeChange(
        restoredBoundaries: [other.id], insertedBoundaries: [other]),
    ] {
      await #expect(throws: (any Error).self) { try await store.apply(change, at: later) }
    }
    #expect(!TimeChange(restoredBoundaries: [row.id]).isEmpty)
  }

  /// A command stored before U-19b names no restored boundaries, and one that replaces none still
  /// writes the same JSON.
  @Test func aCommandStoredBeforeReadsAsRestoringNoBoundary() async throws {
    let store = try SQLiteStore(timeZone: Self.zone)
    let command = try LogEntries(
      id: .generate(), entries: [], boundaries: [Identified(try wake())])
    _ = try await store.run(command.run, at: now)
    let json = try await store.writer.read {
      try String.fetchOne($0, sql: "SELECT undo FROM command") ?? ""
    }
    #expect(json.contains("boundaries") && !json.contains("restored"))
    #expect(try await store.undo(command.id, at: later) == .undone)
    #expect(try await live(store).isEmpty)
  }

  // MARK: - The chosen rows

  let line = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000031")!)

  func chosen() throws -> [EveryDayRow] {
    [
      try EveryDayRow.validated(kind: .wokeUp, order: 0),
      try EveryDayRow.validated(
        kind: .gotUp, name: "Lying awake", earlierNames: ["Slow start", "Dozing"],
        line: .unmapped, order: 1),
      try EveryDayRow.validated(kind: .activity, name: "Ukulele", line: .line(line), order: 2),
      try EveryDayRow.validated(
        kind: .activity, name: "Dusting", line: .lifeOps(.house), order: 3, isOn: false),
      try EveryDayRow.validated(kind: .wentToBed, order: 4),
    ]
  }

  @Test(arguments: StoreKind.allCases)
  func theChosenRowsReadBackAsSavedInTheirOrder(kind: StoreKind) async throws {
    let store = try make(kind)
    #expect(try await store.everyDayRows() == EveryDayRows(rows: []))
    let rows = try chosen()
    for row in rows.reversed() { try await store.saveEveryDayRow(row, at: now) }
    #expect(try await store.everyDayRows() == EveryDayRows(rows: rows))
  }

  @Test(arguments: StoreKind.allCases)
  func aChangedRowReplacesItselfAndNoOther(kind: StoreKind) async throws {
    let store = try make(kind)
    let rows = try chosen()
    for row in rows { try await store.saveEveryDayRow(row, at: now) }
    let off = try rows[1].renamed("Late rise").with(line: .line(line), isOn: false)
    try await store.saveEveryDayRow(off, at: later)
    #expect(try await store.everyDayRows().rows == [rows[0], off, rows[2], rows[3], rows[4]])
  }

  func execute(_ store: SQLiteStore, _ sql: String) async throws {
    try await store.writer.write { try $0.execute(sql: sql) }
  }

  @Test func eachWriteIsLoggedByIdAndAnUnchangedOneIsNot() async throws {
    let store = try SQLiteStore(timeZone: Self.zone)
    let row = try chosen()[2]
    try await store.saveEveryDayRow(row, at: now)
    try await store.saveEveryDayRow(row, at: later)
    try await store.saveEveryDayRow(try row.with(isOn: false), at: later)
    let (ops, ids) = try await store.writer.read { db in
      let from = "FROM changes WHERE entity_kind = 'every_day_row' ORDER BY seq"
      return (
        try String.fetchAll(db, sql: "SELECT op \(from)"),
        try UUID.fetchAll(db, sql: "SELECT entity_id \(from)")
      )
    }
    #expect(ops == ["insert", "update"])
    #expect(ids == [row.id.uuid, row.id.uuid])
  }

  /// A damaged row stays stored and is counted; the others read, and writing one leaves it alone.
  @Test func aRowThatDoesNotReadIsCountedAndKept() async throws {
    let damages = [
      "kind = 'planted-7f3a'", "name = NULL", "name = X'00'", "earlier_names = '{'",
      "earlier_names = '[\" \"]'", "subject = 'planted-7f3a'", "line_id = X'0011'",
      "life_category = 'food'", "ordinal = -1", "ordinal = 1.5", "is_on = 7", "is_on = 'x'",
    ]
    for damage in damages {
      let store = try SQLiteStore(timeZone: Self.zone)
      let rows = try chosen()
      for row in rows { try await store.saveEveryDayRow(row, at: now) }
      try await store.writer.writeWithoutTransaction { db in
        try db.execute(sql: "PRAGMA ignore_check_constraints = ON")
        try db.execute(
          sql: "UPDATE every_day_row SET \(damage) WHERE id = ?", arguments: [rows[2].id.uuid])
        try db.execute(sql: "PRAGMA ignore_check_constraints = OFF")
      }
      let read = try await store.everyDayRows()
      #expect(read.rows == [rows[0], rows[1], rows[3], rows[4]], "\(damage)")
      #expect(read.unreadable == 1, "\(damage)")
      #expect(!EveryDayChoice.read(read).offersChoosing)
      try await store.saveEveryDayRow(try rows[3].with(isOn: true), at: later)
      #expect(try await store.everyDayRows().unreadable == 1, "\(damage)")
    }
  }

  /// A row for a time has no line: one with a part of it is damaged, not whole.
  @Test(arguments: ["line_id = X'00112233445566778899AABBCCDDEEFF'", "life_category = 'food'"])
  func aTimeRowWithAPartOfALineIsCounted(damage: String) async throws {
    let store = try SQLiteStore(timeZone: Self.zone)
    let row = try EveryDayRow.validated(kind: .wokeUp)
    try await store.saveEveryDayRow(row, at: now)
    try await store.writer.writeWithoutTransaction { db in
      try db.execute(sql: "PRAGMA ignore_check_constraints = ON")
      try db.execute(sql: "UPDATE every_day_row SET \(damage)")
      try db.execute(sql: "PRAGMA ignore_check_constraints = OFF")
    }
    let read = try await store.everyDayRows()
    #expect(read.rows.isEmpty && read.unreadable == 1)
  }

  @Test func theSchemaRefusesAnIdThatIsNoUUID() async throws {
    let store = try SQLiteStore(timeZone: Self.zone)
    try await store.saveEveryDayRow(try chosen()[0], at: now)
    for id in ["X'0011'", "'text'"] {
      await #expect(throws: DatabaseError.self) {
        try await execute(store, "UPDATE every_day_row SET id = \(id)")
      }
    }
    #expect(try await store.everyDayRows().rows.count == 1)
  }

  @Test func aBackupCopyHoldsTheChosenRows() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "rows-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let store = try SQLiteStore(
      path: root.appending(path: "store.sqlite").path(), timeZone: Self.zone)
    let rows = try chosen()
    for row in rows { try await store.saveEveryDayRow(row, at: now) }
    let copyPath = root.appending(path: "copy.sqlite").path()
    _ = try store.backup(toNewFile: copyPath)
    try store.close()
    let copy = try SQLiteStore(path: copyPath, timeZone: Self.zone)
    defer { try? copy.close() }
    #expect(try await copy.everyDayRows().rows == rows)
  }

  /// What an older build does with a store a newer one migrated: it opens it (ADR-0002, amendment
  /// 2027-01-01). Here this build is the older one.
  @Test func aStoreWithALaterMigrationStillOpens() async throws {
    let queue = try DatabaseQueue()
    try SQLiteStore.migrator.migrate(queue)
    try await queue.write {
      try $0.execute(sql: "INSERT INTO grdb_migrations (identifier) VALUES ('v999')")
    }
    let store = try SQLiteStore(writer: queue, timeZone: Self.zone)
    #expect(try await store.everyDayRows() == EveryDayRows(rows: []))
  }

  @Test func aV7StoreMigratesWithEveryRowKept() async throws {
    let queue = try DatabaseQueue()
    try SQLiteStore.migrator.migrate(queue, upTo: "v7")
    let boundary = DayBoundaryRecord(
      Identified(try wake(0, .dictation)), seq: 1, recordedAt: now.millis)
    try await queue.write { try boundary.insert($0) }
    let store = try SQLiteStore(writer: queue, timeZone: Self.zone)
    let applied = try await queue.read { try SQLiteStore.migrator.appliedIdentifiers($0) }
    #expect(applied.contains("v8"))
    #expect(try await live(store).map(\.id.uuid) == [boundary.id])
    #expect(try await store.everyDayRows() == EveryDayRows(rows: []))
    let row = try chosen()[2]
    try await store.saveEveryDayRow(row, at: now)
    #expect(try await store.everyDayRows().rows == [row])
  }
}
