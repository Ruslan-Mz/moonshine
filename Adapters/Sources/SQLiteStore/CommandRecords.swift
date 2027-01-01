import Foundation
import GRDB
import MoonShineCore

/// Rows of `command`, the activity log (spec LT2b): written through this record, read column by
/// column like the time rows, so one damaged row keeps its place and fails no read.
struct CommandRecord: Codable, PersistableRecord {
  static let databaseTableName = "command"
  static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase
  struct Attrs: Codable {}
  /// The JSON of `undo`: the ids of the rows the command inserted, and of the entries and
  /// boundaries it removed, which one stored before U-19a or U-19b does not name: read as none.
  struct Undo: Codable {
    var entries, boundaries: [UUID]
    var restoredEntries, restoredBoundaries: [UUID]?
  }
  var id: UUID
  var seq: Int64
  var kind, origin, autonomy, state: String
  var undo: Undo
  var recordedAt: Millis
  var undoneAt: Millis?
  var attrs = Attrs()

  init(_ command: CommandRun, seq: Int64, recordedAt: Millis) {
    id = command.id.uuid
    self.seq = seq
    kind = command.kind.rawValue
    origin = command.origin.rawValue
    autonomy = command.autonomy.rawValue
    state = CommandState.done.rawValue
    // A command that removes nothing keeps the JSON it had before U-19a.
    let entries = command.undo.restoredEntries.map(\.uuid)
    let boundaries = command.undo.restoredBoundaries.map(\.uuid)
    undo = Undo(
      entries: command.undo.entries.map(\.uuid), boundaries: command.undo.boundaries.map(\.uuid),
      restoredEntries: entries.isEmpty ? nil : entries,
      restoredBoundaries: boundaries.isEmpty ? nil : boundaries)
    self.recordedAt = recordedAt
  }

  static func read(_ columns: TimeRecords.Columns, id: CommandID) throws(TimeRowProblem)
    -> LoggedCommand
  {
    let text: String = try columns.required("undo")
    guard let undo = try? JSONDecoder().decode(Undo.self, from: Data(text.utf8)) else {
      throw .unreadable(column: columns.name("undo"))
    }
    let recordedAt: Int64 = try columns.required("recorded_at")
    let undoneAt: Int64? = try columns.optional("undone_at")
    let state: CommandState = try columns.known("state")
    guard (state == .undone) == (undoneAt != nil) else {
      throw .unreadable(column: columns.name("state"))
    }
    return LoggedCommand(
      id: id, kind: try columns.known("kind"), origin: try columns.known("origin"),
      autonomy: try columns.known("autonomy"),
      undo: CommandUndo(
        entries: undo.entries.map(TimeEntryID.init),
        boundaries: undo.boundaries.map(DayBoundaryID.init),
        restoredEntries: (undo.restoredEntries ?? []).map(TimeEntryID.init),
        restoredBoundaries: (undo.restoredBoundaries ?? []).map(DayBoundaryID.init)),
      recordedAt: Date(millis: recordedAt), undoneAt: undoneAt.map(Date.init(millis:)))
  }

  /// Nil when no such command is stored; `CommandRefused.unreadable` when its row does not read.
  static func stored(_ id: CommandID, _ db: Database) throws -> LoggedCommand? {
    let row = try Row.fetchOne(db, sql: "SELECT * FROM command WHERE id = ?", arguments: [id.uuid])
    guard let row else { return nil }
    do throws(TimeRowProblem) {
      return try read(TimeRecords.Columns(row: row, table: databaseTableName), id: id)
    } catch {
      throw CommandRefused.unreadable
    }
  }
}

extension SQLiteStore {
  /// One transaction: any refusal thrown inside the write rolls all of it back.
  public func run(_ command: CommandRun, at now: Date) async throws -> CommandOutcome {
    let at = now.millis
    let outcome = try await writer.write { db -> CommandOutcome in
      if let stored = try CommandRecord.stored(command.id, db) {
        guard stored.kind == command.kind, stored.undo == command.undo else {
          throw CommandRefused.idTaken
        }
        guard stored.state == .done else { return .alreadyUndone }
        do {
          guard
            try TimeRecords.holds(
              command.entries, db, TimeRecords.entries, value: TimeRecords.entry),
            try TimeRecords.holds(
              command.boundaries, db, TimeRecords.boundaries, value: TimeRecords.boundary)
          else { throw CommandRefused.contentDiffers }
        } catch is TimeRowProblem {
          throw CommandRefused.unreadable
        }
        // Its capture went with it when it was done; a replay deletes none, since the capture it
        // names is one the stored command never confirmed (PR #123 round 1).
        return .alreadyDone
      }
      try Self.checkRemoved(
        command.removed, db, TimeRecords.entries, value: TimeRecords.entry
      ) { TimeEntrySource.typed.contains($0.source) }
      try Self.checkRemoved(
        command.removedBoundaries, db, TimeRecords.boundaries, value: TimeRecords.boundary
      ) { DayBoundary.Source.stated.contains($0.source) }
      try Self.applyCommand(command.change, db, at: at)
      let last = try Int64.fetchOne(db, sql: "SELECT COALESCE(MAX(seq), 0) FROM command") ?? 0
      try CommandRecord(command, seq: last + 1, recordedAt: at).insert(db)
      try Self.log(CommandRecord.databaseTableName, command.id.uuid, "insert", db, at: at)
      // In the command's transaction: a done command leaves no capture to offer again (§ 3.6).
      if let capture = command.capture { try CaptureRecords.delete(capture, db) }
      return .done
    }
    if command.capture != nil, outcome == .done { await foldDeletedPages() }
    return outcome
  }

  public func undo(_ id: CommandID, at now: Date) async throws -> CommandOutcome {
    let at = now.millis
    return try await writer.write { db in
      guard let stored = try CommandRecord.stored(id, db) else { throw CommandRefused.notFound }
      guard stored.state == .done else { return .alreadyUndone }
      try Self.applyCommand(stored.undo.change, db, at: at)
      try db.execute(
        sql: "UPDATE command SET state = ?, undone_at = ? WHERE id = ?",
        arguments: [CommandState.undone.rawValue, at, id.uuid])
      try Self.log(CommandRecord.databaseTableName, id.uuid, "update", db, at: at)
      return .undone
    }
  }

  public func commands(limit: Int) async throws -> [CommandLogItem] {
    try await writer.read { db in
      let rows = try Row.fetchAll(
        db, sql: "SELECT * FROM command ORDER BY seq DESC LIMIT ?",
        arguments: [min(max(limit, 1), 200)])
      return try rows.map { row in
        let columns = TimeRecords.Columns(row: row, table: CommandRecord.databaseTableName)
        guard let uuid = UUID.fromDatabaseValue(row["id"]) else {
          throw SQLiteStoreError.outOfRange(column: columns.name("id"))
        }
        let id = CommandID(uuid: uuid)
        do throws(TimeRowProblem) {
          return .read(try CommandRecord.read(columns, id: id))
        } catch {
          return .unreadable(id, error)
        }
      }
    }
  }

  private static func applyCommand(_ change: TimeChange, _ db: Database, at: Millis) throws {
    do {
      try apply(change, db, at: at)
    } catch let refused as TimeChangeRefused {
      throw CommandRefused.change(refused)
    }
  }

  /// Inside the command's transaction, each row it removes is read as stored: it must be live,
  /// typed or dictated, and hold the value the command saw. The phone's, the workbook's and
  /// Health's are never removed, whatever the caller says (U-19a, F3; U-19b).
  private static func checkRemoved<Value>(
    _ removed: [Identified<Value>], _ db: Database, _ table: String,
    value: (TimeRecords.Columns) throws(TimeRowProblem) -> Value, isTyped: (Value) -> Bool
  ) throws {
    for row in removed {
      let stored = try Row.fetchOne(
        db, sql: "SELECT * FROM \(table) WHERE id = ? AND removed_at IS NULL",
        arguments: [row.id.uuid])
      guard let stored else { throw CommandRefused.contentDiffers }
      let read: Value
      do throws(TimeRowProblem) {
        read = try value(TimeRecords.Columns(row: stored, table: table))
      } catch {
        throw CommandRefused.unreadable
      }
      guard isTyped(read) else { throw CommandRefused.notTyped }
      guard read == row.value else { throw CommandRefused.contentDiffers }
    }
  }
}
