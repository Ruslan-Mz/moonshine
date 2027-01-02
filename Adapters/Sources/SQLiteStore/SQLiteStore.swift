import Foundation
import GRDB
import MoonShineCore

/// The local store on SQLite (ADR-0002). A commit is one transaction: the version is checked
/// (optimistic concurrency), the identity map is upserted by `ExternalRef`, the import is
/// merged by Core's retention rule, and only rows that changed are written, each with an
/// entry in the append-only `changes` log.
public struct SQLiteStore: Store {
  let writer: any DatabaseWriter
  let fallbackTimeZone: TimeZone

  /// A database file in WAL mode, so views keep reading while an import writes.
  public init(path: String, timeZone: TimeZone = .current) throws {
    try self.init(writer: DatabasePool(path: path), timeZone: timeZone)
  }

  /// An in-memory database, for tests and previews.
  public init(timeZone: TimeZone = .current) throws {
    try self.init(writer: DatabaseQueue(), timeZone: timeZone)
  }

  /// After a capture is deleted: the WAL still holds the pages that held its text until they are
  /// folded into the file and the WAL is cut to zero bytes. The barrier waits for this store's
  /// reads in flight, which would make the checkpoint busy (PR #123 round 1). Another process's
  /// open reader, such as `moonshine-import`'s read-only opens, can still keep it from finishing;
  /// then the next capture delete or the quit (`close`) does it.
  func foldDeletedPages() async {
    try? await writer.barrierWriteWithoutTransaction { try $0.checkpoint(.truncate) }
  }

  init(writer: any DatabaseWriter, timeZone: TimeZone) throws {
    self.writer = writer
    fallbackTimeZone = timeZone
    try Self.migrator.migrate(writer)
    // The writer, the one connection that deletes, overwrites what it deletes: a deleted capture's
    // text must not stay in a free page that a backup copies (plan revision 2 § 3.6). This build's
    // SQLite keeps it otherwise, as `CaptureStoreSQLiteTests` showed.
    try writer.writeWithoutTransaction { try $0.execute(sql: "PRAGMA secure_delete = ON") }
  }

  /// At quit (S4-4b-2): folds the WAL into the main file and truncates it to zero bytes, then
  /// closes every connection, also when the checkpoint fails. Later reads and commits throw.
  public func close() throws {
    // GRDB closes the writer before the readers, so its close alone would not fold the WAL in.
    // The barrier waits for reads in flight, which would make the checkpoint busy.
    let checkpoint = Result {
      try writer.barrierWriteWithoutTransaction { try $0.checkpoint(.truncate) }
    }
    try writer.close()
    _ = try checkpoint.get()
  }

  public func identityMap() async throws -> VersionedIdentityMap {
    try await writer.read { db in
      var entries: [IdentityMap.Key: UUID] = [:]
      let rows = try Row.fetchCursor(
        db, sql: "SELECT kind, provider, external_id, entity_id FROM external_ref")
      while let row = try rows.next() {
        let key = IdentityMap.Key(
          kind: row["kind"], provider: ProviderID(rawValue: row["provider"]),
          externalId: row["external_id"])
        entries[key] = row["entity_id"]
      }
      return VersionedIdentityMap(
        map: IdentityMap(entries: entries), version: try WorkspaceRecord.fetchOne(db)?.version ?? 0)
    }
  }

  public func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) async throws {
    let fallback = fallbackTimeZone
    try await writer.write { db in
      let version = try WorkspaceRecord.fetchOne(db)?.version ?? 0
      guard version == expectedVersion else {
        throw IdentityConflict(expectedVersion: expectedVersion, actualVersion: version)
      }
      try Self.saveIdentities(identities, seenIn: workspace, db)
      let merged = try Self.load(db, includeRemoved: true, fallback: fallback)
        .merging(workspace, at: now)
      let at = now.millis
      try Self.sync(merged.lines, as: LineRecord.self, db, at: at)
      try Self.sync(merged.notes, as: NoteRecord.self, db, at: at)
      try Self.sync(merged.artifacts, as: ArtifactRecord.self, db, at: at)
      try Self.sync(merged.tags, as: TagRecord.self, db, at: at)
      try Self.sync(merged.projects, as: ProjectRecord.self, db, at: at)
      try Self.sync(merged.tasks, as: TaskRecord.self, db, at: at)
      try WorkspaceRecord(merged, committedAt: at, version: version + 1).save(db)
      if let plan = workspace.planRead {
        try PlanRecords.commit(plan, timeZone: workspace.timeZone, now: now, db)
      }
      // Read the clocks last: only this insert and the transaction's commit fall outside.
      if let run { try ImportRecord(run.finished(counts: ImportCounts(workspace))).insert(db) }
    }
  }

  public func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) async throws {
    try await writer.write { db in try ImportRecord(run.failed(kind)).insert(db) }
  }

  public func lastCommittedImport() async throws -> ImportRun? {
    try await writer.read { db in
      try ImportRecord.filter(Column("outcome") == ImportRecord.committed)
        .order(Column("id").desc).fetchOne(db)?.run()
    }
  }

  public func lastImportAttempt() async throws -> ImportRun? {
    try await writer.read { db in
      try ImportRecord.order(Column("id").desc).fetchOne(db)?.run()
    }
  }

  /// Every recorded run, oldest first, for `moonshine-import timings` (S4-4c-3). Opened
  /// read-only and never migrated: nothing is written, and no side file is created, so a store
  /// whose `-shm` and `-wal` are missing (a copy made without them) cannot be opened; a crash
  /// leaves them in place.
  public static func importRuns(readOnlyAt path: String) throws -> [ImportRun] {
    var configuration = Configuration()
    configuration.readonly = true
    do {
      let queue = try DatabaseQueue(path: path, configuration: configuration)
      defer { try? queue.close() }
      return try queue.read { db in
        guard try db.tableExists(ImportRecord.databaseTableName) else {
          throw SQLiteStoreError.missingTable(ImportRecord.databaseTableName)
        }
        return try ImportRecord.order(Column("id")).fetchAll(db).map { try $0.run() }
      }
    } catch let error as DatabaseError where error.resultCode == .SQLITE_CANTOPEN {
      throw SQLiteStoreError.cannotOpenReadOnly
    }
  }

  /// The store at `path` copied to a new file at `destination` with SQLite's backup, for X4's
  /// live check, which then writes the copy only. The source is opened read-only, as
  /// `importRuns(readOnlyAt:)` opens it, so it needs its `-wal` and `-shm` beside it; it is opened
  /// before the destination, so a source that cannot be opened creates nothing.
  public static func copy(readOnlyFrom path: String, to destination: String) throws {
    var configuration = Configuration()
    configuration.readonly = true
    let source: any DatabaseReader
    do {
      source = try DatabaseQueue(path: path, configuration: configuration)
    } catch let error as DatabaseError where error.resultCode == .SQLITE_CANTOPEN {
      throw SQLiteStoreError.cannotOpenReadOnly
    }
    defer { try? source.close() }
    let copy = try DatabaseQueue(path: destination)
    defer { try? copy.close() }
    try source.backup(to: copy)
    // The live check's copy holds no capture, as no backup copy does (PR #123 round 1).
    try copy.writeWithoutTransaction { db in
      guard try db.tableExists(CaptureRecords.table) else { return }
      try db.execute(sql: "PRAGMA secure_delete = ON")
      try db.execute(sql: "DELETE FROM \(CaptureRecords.table)")
      try db.checkpoint(.truncate)
    }
  }

  /// This open store copied to a new file at `destination` with SQLite's backup, one state even
  /// while an import writes (BK). The file leaves WAL mode, so it reads alone and read-only, and
  /// passes SQLite's own check. Returns its live time entries.
  func backup(toNewFile destination: String) throws(StoreCopyProblem) -> Int {
    do {
      let copy = try DatabaseQueue(path: destination)
      defer { try? copy.close() }
      try writer.backup(to: copy)
      return try copy.writeWithoutTransaction { db in
        guard try String.fetchOne(db, sql: "PRAGMA journal_mode = DELETE") == "delete" else {
          throw StoreCopyProblem.unfinished
        }
        // No copy in the owner's folder holds a capture, nor its text in a free page (§ 3.6).
        try db.execute(sql: "PRAGMA secure_delete = ON")
        try db.execute(sql: "DELETE FROM \(CaptureRecords.table)")
        guard try String.fetchAll(db, sql: "PRAGMA integrity_check") == ["ok"] else {
          throw StoreCopyProblem.damaged
        }
        return try Self.liveEntries(db)
      }
    } catch let problem as StoreCopyProblem {
      throw problem
    } catch let error as DatabaseError {
      switch error.resultCode {
      case .SQLITE_CORRUPT, .SQLITE_NOTADB: throw .damaged
      case .SQLITE_FULL: throw .noSpace
      default: throw .unfinished
      }
    } catch {
      throw .unfinished
    }
  }

  /// The live time entries of a copy, opened read-only; nil when it cannot be read. The folder is
  /// not only ours: entries that are not an ordinary table are not counted, since a view under
  /// that name can run without end (PR #110 round 1).
  static func liveEntries(inCopyAt path: String) -> Int? {
    var configuration = Configuration()
    configuration.readonly = true
    guard let queue = try? DatabaseQueue(path: path, configuration: configuration) else {
      return nil
    }
    defer { try? queue.close() }
    return try? queue.read { db in
      let isTable = try Bool.fetchOne(
        db,
        sql: "SELECT type = 'table' AND rootpage > 0 FROM sqlite_master WHERE name = ?",
        arguments: [TimeRecords.entries])
      return isTable == true ? try liveEntries(db) : nil
    }
  }

  private static func liveEntries(_ db: Database) throws -> Int {
    try Int.fetchOne(
      db, sql: "SELECT COUNT(*) FROM \(TimeRecords.entries) WHERE removed_at IS NULL") ?? 0
  }

  /// The rows of the append-only `changes` log: X4's live check shows a second import adds none.
  public func changeCount() async throws -> Int {
    try await writer.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM changes") ?? 0 }
  }

  public func workspace() async throws -> Workspace {
    let fallback = fallbackTimeZone
    return try await writer.read { db in
      try Self.load(db, includeRemoved: false, fallback: fallback).workspace
    }
  }

  public func stored() async throws -> StoredWorkspace {
    let fallback = fallbackTimeZone
    return try await writer.read { db in
      try Self.load(db, includeRemoved: true, fallback: fallback)
    }
  }

  public func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry> {
    try await writer.read { db in
      try TimeRecords.rows(db, TimeRecords.entries, in: days, value: TimeRecords.entry)
    }
  }

  public func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary> {
    try await writer.read { db in
      try TimeRecords.rows(db, TimeRecords.boundaries, in: days, value: TimeRecords.boundary)
    }
  }

  /// One transaction, checked in `InMemoryStore.apply`'s order: a refusal thrown inside the
  /// write rolls all of it back. Every row written logs one `changes` entry.
  public func apply(_ change: TimeChange, at now: Date) async throws {
    guard !change.isEmpty else { return }
    let at = now.millis
    try await writer.write { db in try Self.apply(change, db, at: at) }
  }

  /// The change's rows inside the caller's transaction, which a refusal must roll back.
  static func apply(_ change: TimeChange, _ db: Database, at: Millis) throws {
    if let conflict = change.conflict { throw conflict }
    try Self.remove(change.removedEntries, from: TimeRecords.entries, db, at: at)
    try Self.remove(change.removedBoundaries, from: TimeRecords.boundaries, db, at: at)
    try Self.restore(change.restoredEntries, in: TimeRecords.entries, db, at: at)
    try Self.restore(change.restoredBoundaries, in: TimeRecords.boundaries, db, at: at)
    try Self.insert(change.insertedEntries, into: TimeRecords.entries, db, at: at) {
      TimeEntryRecord($0, seq: $1, recordedAt: at)
    }
    try Self.insert(change.insertedBoundaries, into: TimeRecords.boundaries, db, at: at) {
      DayBoundaryRecord($0, seq: $1, recordedAt: at)
    }
  }

  static func remove<Value>(
    _ ids: [EntityID<Value>], from table: String, _ db: Database, at: Millis
  ) throws {
    for id in ids {
      try db.execute(
        sql: "UPDATE \(table) SET removed_at = ? WHERE id = ? AND removed_at IS NULL",
        arguments: [at, id.uuid])
      guard db.changesCount == 1 else { throw TimeChangeRefused.notStored }
      try log(table, id.uuid, "delete", db, at: at)
    }
  }

  /// A removed row back with its id and values (U-19a): refused unless exactly that row is
  /// removed, and when a live row holds its source key.
  static func restore<Value>(
    _ ids: [EntityID<Value>], in table: String, _ db: Database, at: Millis
  ) throws {
    for id in ids {
      let key = try Row.fetchOne(
        db, sql: "SELECT source_key FROM \(table) WHERE id = ? AND removed_at IS NOT NULL",
        arguments: [id.uuid])
      guard let key else { throw TimeChangeRefused.notStored }
      if let text: String = key["source_key"] {
        let taken = try Bool.fetchOne(
          db,
          sql: "SELECT EXISTS (SELECT 1 FROM \(table) WHERE source_key = ? AND removed_at IS NULL)",
          arguments: [text])
        if taken == true { throw TimeChangeRefused.sourceKeyTaken }
      }
      try db.execute(
        sql: "UPDATE \(table) SET removed_at = NULL WHERE id = ? AND removed_at IS NOT NULL",
        arguments: [id.uuid])
      guard db.changesCount == 1 else { throw TimeChangeRefused.notStored }
      try log(table, id.uuid, "update", db, at: at)
    }
  }

  static func insert<Value, Record: PersistableRecord>(
    _ inserts: [Identified<Value>], into table: String, _ db: Database, at: Millis,
    record: (Identified<Value>, Int64) -> Record
  ) throws where Value: TimeKeyed {
    for insert in inserts {
      let taken = try Bool.fetchOne(
        db, sql: "SELECT EXISTS (SELECT 1 FROM \(table) WHERE id = ?)",
        arguments: [insert.id.uuid])
      if taken == true { throw TimeChangeRefused.idTaken }
    }
    for insert in inserts {
      guard let key = insert.value.sourceKey else { continue }
      let taken = try Bool.fetchOne(
        db,
        sql: """
          SELECT EXISTS (
            SELECT 1 FROM \(table) WHERE source_key = ? AND removed_at IS NULL)
          """, arguments: [TimeRecords.text(key)])
      if taken == true { throw TimeChangeRefused.sourceKeyTaken }
    }
    var seq = try Int64.fetchOne(db, sql: "SELECT COALESCE(MAX(seq), 0) FROM \(table)") ?? 0
    for insert in inserts {
      seq += 1
      try record(insert, seq).insert(db)
      try log(table, insert.id.uuid, "insert", db, at: at)
    }
  }

  static func log(_ table: String, _ id: UUID, _ op: String, _ db: Database, at: Millis) throws {
    try db.execute(
      sql: "INSERT INTO changes (at, entity_kind, entity_id, op) VALUES (?, ?, ?, ?)",
      arguments: [at, table, id, op])
  }

  // MARK: - Tested query functions

  static func load(_ db: Database, includeRemoved: Bool, fallback: TimeZone) throws
    -> StoredWorkspace
  {
    let refs = try entityRefs(db)
    func rows<Record: EntityRecord>(_: Record.Type) throws -> [Stored<Record.Entity>] {
      var request = Record.order(Column("ordinal"))
      if !includeRemoved { request = request.filter(Column("removed_at") == nil) }
      return try request.fetchAll(db).map { try $0.stored(refs: refs) }
    }
    let record = try WorkspaceRecord.fetchOne(db)
    return StoredWorkspace(
      timeZone: record.flatMap { TimeZone(identifier: $0.timeZone) } ?? fallback,
      defaultTimeSettings: try record?.defaultTimeSettings() ?? DefaultTimeSettings(),
      lines: try rows(LineRecord.self), artifacts: try rows(ArtifactRecord.self),
      notes: try rows(NoteRecord.self), projects: try rows(ProjectRecord.self),
      tasks: try rows(TaskRecord.self), tags: try rows(TagRecord.self),
      issues: record?.issues ?? [],
      completedSince: record?.attrs.completedSince.map(Date.init(millis:)),
      budgetNoteID: record?.attrs.budgetNote.map(NoteID.init(uuid:)),
      activeLines: try record?.attrs.activeLines.map { stored in
        // A rule this store never writes: a range the reader refuses.
        guard let rule = ActiveLines(min: stored.min, max: stored.max) else {
          throw SQLiteStoreError.unknownValue(column: "workspace.attrs.activeLines")
        }
        return rule
      })
  }

  /// The refs entities carry (those with `last_seen`), grouped by MoonShine id.
  static func entityRefs(_ db: Database) throws -> [UUID: [ExternalRef]] {
    var refs: [UUID: [ExternalRef]] = [:]
    let rows = try Row.fetchCursor(
      db,
      sql: """
        SELECT entity_id, provider, external_id, last_seen FROM external_ref
        WHERE last_seen IS NOT NULL ORDER BY provider, external_id
        """)
    while let row = try rows.next() {
      let ref = ExternalRef(
        provider: ProviderID(rawValue: row["provider"]), externalId: row["external_id"],
        lastSeen: Date(millis: row["last_seen"]))
      refs[row["entity_id"], default: []].append(ref)
    }
    return refs
  }

  /// Upserts by `ExternalRef`: every identity-map entry, then `last_seen` of every ref the
  /// imported entities carry. The identity table is kind-scoped, like `IdentityMap`.
  static func saveIdentities(_ identities: IdentityMap, seenIn workspace: Workspace, _ db: Database)
    throws
  {
    let entry = try db.cachedStatement(
      sql: """
        INSERT INTO external_ref (kind, provider, external_id, entity_id) VALUES (?, ?, ?, ?)
        ON CONFLICT (kind, provider, external_id) DO UPDATE SET entity_id = excluded.entity_id
        """)
    for (key, uuid) in identities.entries {
      try entry.execute(arguments: [key.kind, key.provider.rawValue, key.externalId, uuid])
    }
    let seen = try db.cachedStatement(
      sql: """
        INSERT INTO external_ref (kind, provider, external_id, entity_id, last_seen)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT (kind, provider, external_id)
        DO UPDATE SET entity_id = excluded.entity_id, last_seen = excluded.last_seen
        """)
    func markSeen<Entity: Identifiable>(_ entities: [Entity], refs: (Entity) -> [ExternalRef])
      throws where Entity: KindedEntity, Entity.ID == EntityID<Entity>
    {
      let kind = Entity.kind.rawValue
      for entity in entities {
        for ref in refs(entity) {
          try seen.execute(arguments: [
            kind, ref.provider.rawValue, ref.externalId, entity.id.uuid, ref.lastSeen.millis,
          ])
        }
      }
    }
    try markSeen(workspace.lines, refs: \.refs)
    try markSeen(workspace.notes, refs: \.refs)
    try markSeen(workspace.artifacts, refs: \.refs)
    try markSeen(workspace.tags, refs: \.refs)
    try markSeen(workspace.projects, refs: \.refs)
    try markSeen(workspace.tasks, refs: \.refs)
  }

  /// Writes only rows that differ. Logs `insert` for new rows, `delete` when `removed_at` gets
  /// set, `update` for any other change; a pure reorder (`ordinal` only) is written, not logged.
  static func sync<Record: EntityRecord>(
    _ stored: [Stored<Record.Entity>], as _: Record.Type, _ db: Database, at: Millis
  ) throws {
    let existing = Dictionary(
      try Record.fetchAll(db).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let log = try db.cachedStatement(
      sql: "INSERT INTO changes (at, entity_kind, entity_id, op) VALUES (?, ?, ?, ?)")
    for (ordinal, item) in stored.enumerated() {
      let record = Record(item, ordinal: ordinal)
      let op: String?
      if var previous = existing[record.id] {
        guard previous != record else { continue }
        try record.update(db)
        let wasRemoved = previous.removedAt != nil
        previous.ordinal = ordinal
        op =
          previous == record ? nil : !wasRemoved && record.removedAt != nil ? "delete" : "update"
      } else {
        try record.insert(db)
        op = "insert"
      }
      if let op {
        try log.execute(arguments: [at, Record.databaseTableName, record.id, op])
      }
    }
  }
}
