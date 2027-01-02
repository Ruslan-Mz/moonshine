import Foundation
import GRDB
import MoonShineCore

/// Rows of `every_day_row` (U-19b): the chosen rows of `Every day`, in every backup copy. Written
/// one at a time, each write in `changes`; read column by column like the time rows, so a damaged
/// one stays where it is and is counted.
enum EveryDayRecords {
  static let table = "every_day_row"

  static func stored(_ db: Database) throws -> EveryDayRows {
    var rows: [EveryDayRow] = []
    var unreadable = 0
    for row in try Row.fetchAll(db, sql: "SELECT * FROM \(table) ORDER BY ordinal, id") {
      if let read = read(row) { rows.append(read) } else { unreadable += 1 }
    }
    return EveryDayRows(rows: rows, unreadable: unreadable)
  }

  /// Nil for one that does not read back whole.
  private static func read(_ row: Row) -> EveryDayRow? {
    let columns = TimeRecords.Columns(row: row, table: table)
    guard let uuid = UUID.fromDatabaseValue(row["id"]) else { return nil }
    do {
      let names: String = try columns.required("earlier_names")
      // 0 or 1 only: GRDB reads any other number as true.
      let isOn: Int = try columns.required("is_on")
      guard (0...1).contains(isOn) else { return nil }
      // A part of a line without its subject is damage, never a row without a line.
      let hasLine = ["subject", "line_id", "life_category"].contains {
        !(row[$0] as DatabaseValue).isNull
      }
      return try EveryDayRow.validated(
        id: EveryDayRowID(uuid: uuid), kind: try columns.known("kind"),
        name: try columns.optional("name"),
        earlierNames: try JSONDecoder().decode([String].self, from: Data(names.utf8)),
        line: hasLine ? try columns.subject() : nil,
        order: try columns.required("ordinal"), isOn: isOn == 1)
    } catch {
      return nil
    }
  }

  static func save(_ row: EveryDayRow, _ db: Database, at: Millis) throws {
    let stored = try Row.fetchOne(
      db, sql: "SELECT * FROM \(table) WHERE id = ?", arguments: [row.id.uuid])
    if let stored, read(stored) == row { return }
    let subject = row.line.map(TimeRecords.columns)
    let names = String(decoding: try JSONEncoder().encode(row.earlierNames), as: UTF8.self)
    try db.execute(
      sql: """
        INSERT INTO \(table)
          (id, kind, name, earlier_names, subject, line_id, life_category, ordinal, is_on,
           recorded_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT (id) DO UPDATE SET
          kind = excluded.kind, name = excluded.name, earlier_names = excluded.earlier_names,
          subject = excluded.subject, line_id = excluded.line_id,
          life_category = excluded.life_category, ordinal = excluded.ordinal,
          is_on = excluded.is_on, recorded_at = excluded.recorded_at
        """,
      arguments: [
        row.id.uuid, row.kind.rawValue, row.name, names, subject?.subject, subject?.line,
        subject?.category, row.order, row.isOn, at,
      ])
    try SQLiteStore.log(table, row.id.uuid, stored == nil ? "insert" : "update", db, at: at)
  }
}

extension SQLiteStore: EveryDayStore {
  public func everyDayRows() async throws -> EveryDayRows {
    try await writer.read { try EveryDayRecords.stored($0) }
  }

  public func saveEveryDayRow(_ row: EveryDayRow, at now: Date) async throws {
    let at = now.millis
    try await writer.write { try EveryDayRecords.save(row, $0, at: at) }
  }
}
