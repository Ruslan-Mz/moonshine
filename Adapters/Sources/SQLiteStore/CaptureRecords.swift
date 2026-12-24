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
    let replyJSON: String? = try columns.optional("reply")
    // A reply that does not read, or one that does not match the state, names its own column.
    guard (state == .interpreted) == (replyJSON != nil) else {
      throw .unreadable(column: columns.name("reply"))
    }
    let reply: KeptReply?
    do throws(CaptureProblem) {
      reply = try replyJSON.map(Self.reply)
    } catch {
      throw .unreadable(column: columns.name("reply"))
    }
    do throws(CaptureProblem) {
      return try Capture.validated(
        id: id, text: text, state: state, recordedAt: Date(millis: recordedAt),
        interpretedAt: interpretedAt.map(Date.init(millis:)), reply: reply)
    } catch {
      throw .unreadable(column: columns.name(error == .textInvalid ? "text" : "interpreted_at"))
    }
  }

  /// The `reply` column: the reply's text and what was sent, as one JSON object.
  private struct StoredReply: Codable {
    let text: String
    let lineKeys: [String]
    let categoryKeys: [String]
    let names: [String]
  }

  static func json(_ reply: KeptReply) throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    let stored = StoredReply(
      text: String(decoding: reply.text, as: UTF8.self), lineKeys: reply.sent.lineKeys.sorted(),
      categoryKeys: reply.sent.categoryKeys.sorted(), names: reply.sent.names)
    return String(decoding: try encoder.encode(stored), as: UTF8.self)
  }

  /// A key twice in one list is a damaged column, not a set to be made.
  private static func reply(_ json: String) throws(CaptureProblem) -> KeptReply {
    guard let stored = try? JSONDecoder().decode(StoredReply.self, from: Data(json.utf8)),
      Set(stored.lineKeys).count == stored.lineKeys.count,
      Set(stored.categoryKeys).count == stored.categoryKeys.count
    else { throw .replyInvalid }
    return try KeptReply.validated(
      text: Data(stored.text.utf8),
      sent: SentToModel(
        lineKeys: Set(stored.lineKeys), categoryKeys: Set(stored.categoryKeys),
        names: stored.names))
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
            INSERT INTO capture (id, seq, text, state, recorded_at, interpreted_at, reply)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
          arguments: [
            capture.id.uuid, seq + 1, capture.text, capture.state.rawValue,
            capture.recordedAt.millis, capture.interpretedAt?.millis,
            try capture.reply.map(CaptureRecords.json),
          ])
      }
      if let replaced, replaced != capture.id { try CaptureRecords.delete(replaced, db) }
    }
    if replaced != nil { await foldDeletedPages() }
  }

  public func markInterpreted(_ id: CaptureID, at now: Date, reply: KeptReply) async throws {
    let json = try CaptureRecords.json(reply)
    try await writer.write { db in
      try db.execute(
        sql: "UPDATE capture SET state = ?, interpreted_at = ?, reply = ? WHERE id = ?",
        arguments: [Capture.State.interpreted.rawValue, now.millis, json, id.uuid])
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
