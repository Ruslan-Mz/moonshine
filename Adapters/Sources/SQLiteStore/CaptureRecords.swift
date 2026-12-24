import Foundation
import GRDB
import MoonShineCore

/// Rows of `capture` (plan revision 2 § 3.6), read column by column like the time rows, so one
/// damaged row keeps its place and fails no read. Never logged in `changes`.
enum CaptureRecords {
  static let table = "capture"

  static func read(_ row: Row) throws -> CaptureItem {
    let columns = TimeRecords.Columns(row: row, table: table)
    guard let uuid = UUID.fromDatabaseValue(row["id"]) else {
      throw SQLiteStoreError.outOfRange(column: columns.name("id"))
    }
    let id = CaptureID(uuid: uuid)
    do throws(TimeRowProblem) {
      return .read(try capture(columns, id: id))
    } catch {
      return .unreadable(id, error)
    }
  }

  private static func capture(_ columns: TimeRecords.Columns, id: CaptureID)
    throws(TimeRowProblem) -> Capture
  {
    let text: String = try columns.required("text")
    let state: Capture.State = try columns.known("state")
    let recordedAt: Int64 = try columns.required("recorded_at")
    let interpretedAt: Int64? = try columns.optional("interpreted_at")
    do throws(CaptureProblem) {
      return try Capture.validated(
        id: id, text: text, state: state, recordedAt: Date(millis: recordedAt),
        interpretedAt: interpretedAt.map(Date.init(millis:)))
    } catch {
      throw .unreadable(column: columns.name(error == .textInvalid ? "text" : "interpreted_at"))
    }
  }

  /// Deletes one capture inside the caller's transaction; an id not stored writes nothing.
  static func delete(_ id: CaptureID, _ db: Database) throws {
    try db.execute(sql: "DELETE FROM capture WHERE id = ?", arguments: [id.uuid])
  }
}

extension SQLiteStore: CaptureStore {
  public func saveCapture(_ capture: Capture, replacing replaced: CaptureID?) async throws {
    try await writer.write { db in
      let stored = try String.fetchOne(
        db, sql: "SELECT text FROM capture WHERE id = ?", arguments: [capture.id.uuid])
      if let stored {
        guard stored == capture.text else { throw CaptureRefused.otherText }
      } else {
        let seq = try Int64.fetchOne(db, sql: "SELECT COALESCE(MAX(seq), 0) FROM capture") ?? 0
        try db.execute(
          sql: """
            INSERT INTO capture (id, seq, text, state, recorded_at, interpreted_at)
            VALUES (?, ?, ?, ?, ?, ?)
            """,
          arguments: [
            capture.id.uuid, seq + 1, capture.text, capture.state.rawValue,
            capture.recordedAt.millis, capture.interpretedAt?.millis,
          ])
      }
      if let replaced, replaced != capture.id { try CaptureRecords.delete(replaced, db) }
    }
    if replaced != nil { await foldDeletedPages() }
  }

  public func markInterpreted(_ id: CaptureID, at now: Date) async throws {
    try await writer.write { db in
      try db.execute(
        sql: "UPDATE capture SET state = ?, interpreted_at = ? WHERE id = ?",
        arguments: [Capture.State.interpreted.rawValue, now.millis, id.uuid])
    }
  }

  public func openCaptures(limit: Int) async throws -> OpenCaptures {
    try await writer.read { db in
      let rows = try Row.fetchAll(
        db, sql: "SELECT * FROM capture ORDER BY recorded_at DESC, seq DESC LIMIT ?",
        arguments: [min(max(limit, 1), OpenCaptures.maxListed)])
      let total = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM capture") ?? 0
      return OpenCaptures(items: try rows.map(CaptureRecords.read), total: total)
    }
  }

  public func deleteCapture(_ id: CaptureID) async throws {
    try await writer.write { db in try CaptureRecords.delete(id, db) }
    await foldDeletedPages()
  }

  public func purgeCaptures(interpretedBefore date: Date) async throws -> Int {
    let purged = try await writer.write { db in
      try db.execute(
        sql: "DELETE FROM capture WHERE state = ? AND interpreted_at < ?",
        arguments: [Capture.State.interpreted.rawValue, date.millis])
      return db.changesCount
    }
    if purged > 0 { await foldDeletedPages() }
    return purged
  }
}
