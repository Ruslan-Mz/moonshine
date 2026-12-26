import Foundation
import GRDB
import MoonShineCore

/// Rows of `plan_day` and `plan_line` (BH), written only inside `commit`'s transaction. Never
/// logged in `changes`. A day with any row that does not read back is left out and counted, and
/// still counts as the newest day: a read never throws for it, so it never blocks a commit.
enum PlanRecords {
  /// Writes what the history decides for `read` inside the caller's transaction: on the
  /// workspace's local day of `now`, nothing when that day is not known.
  static func commit(
    _ read: PlanRead, timeZone: TimeZone, now: Date, _ db: Database
  ) throws {
    let change = PlanHistory.change(
      for: read, on: LocalDay(containing: now, timeZone: timeZone), stored: try stored(db))
    try apply(change, db, at: now.millis)
  }

  static func stored(_ db: Database) throws -> StoredPlans {
    var lines: [String: [Row]] = [:]
    let lineRows = try Row.fetchCursor(
      db,
      sql: """
        SELECT day, line_id, state, budget_h_week, floor_h_day FROM plan_line
        ORDER BY day, ordinal
        """)
    while let row = try lineRows.next() {
      guard let day = String.fromDatabaseValue(row["day"]) else { continue }
      lines[day, default: []].append(row.copy())
    }
    var records: [PlanRecord] = []
    var newestDay: LocalDay?
    var unreadable = 0
    var unreadableDays: [LocalDay] = []
    let days = try Row.fetchAll(db, sql: "SELECT day, sleep_h_day FROM plan_day ORDER BY day")
    for row in days {
      guard let text = String.fromDatabaseValue(row["day"]), let day = TimeRecords.day(text)
      else {
        unreadable += 1
        continue
      }
      newestDay = max(day, newestDay ?? day)
      let read = lines[text, default: []].map(linePlan)
      guard let sleep = hours(row["sleep_h_day"], max: 24, above: true),
        !read.contains(where: { $0 == nil })
      else {
        unreadable += 1
        unreadableDays.append(day)
        continue
      }
      records.append(
        PlanRecord(
          day: day,
          content: PlanContent(lines: read.compactMap { $0 }, sleepHoursPerDay: sleep.value)))
    }
    return StoredPlans(
      records: records, newestDay: newestDay, unreadable: unreadable,
      unreadableDays: unreadableDays.sorted())
  }

  static func apply(_ change: PlanChange, _ db: Database, at millis: Int64) throws {
    switch change {
    case .nothing: return
    case .removeDay(let day): try deleteDay(day, db)
    case .record(let record):
      try deleteDay(record.day, db)
      try db.execute(
        sql: "INSERT INTO plan_day (day, sleep_h_day, recorded_at) VALUES (?, ?, ?)",
        arguments: [record.day.description, record.content.sleepHoursPerDay, millis])
      for (ordinal, line) in record.content.lines.enumerated() {
        try db.execute(
          sql: """
            INSERT INTO plan_line (day, line_id, ordinal, state, budget_h_week, floor_h_day)
            VALUES (?, ?, ?, ?, ?, ?)
            """,
          arguments: [
            record.day.description, line.lineID.uuid, ordinal, line.state.rawValue,
            line.budgetHoursPerWeek, line.floorHoursPerDay,
          ])
      }
    }
  }

  private static func deleteDay(_ day: LocalDay, _ db: Database) throws {
    try db.execute(sql: "DELETE FROM plan_line WHERE day = ?", arguments: [day.description])
    try db.execute(sql: "DELETE FROM plan_day WHERE day = ?", arguments: [day.description])
  }

  private static func linePlan(_ row: Row) -> LinePlan? {
    guard let blob = Data.fromDatabaseValue(row["line_id"]), blob.count == 16,
      let uuid = UUID.fromDatabaseValue(row["line_id"]),
      let state = String.fromDatabaseValue(row["state"]).flatMap(LineState.init(rawValue:)),
      let budget = hours(row["budget_h_week"], max: 168),
      let floor = hours(row["floor_h_day"], max: 24)
    else { return nil }
    return LinePlan(
      lineID: LineID(uuid: uuid), state: state, budgetHoursPerWeek: budget.value,
      floorHoursPerDay: floor.value)
  }

  /// A stored number of hours: null, or a REAL in its range. Nil when it does not read back.
  private static func hours(_ value: DatabaseValue, max: Double, above: Bool = false)
    -> Hours?
  {
    switch value.storage {
    case .null: return Hours(value: nil)
    case .double(let hours)
    where hours.isFinite && (above ? hours > 0 : hours >= 0) && hours <= max:
      return Hours(value: hours)
    default: return nil
    }
  }

  private struct Hours {
    let value: Double?
  }
}

extension SQLiteStore: PlanStore {
  public func storedPlans() async throws -> StoredPlans {
    try await writer.read { try PlanRecords.stored($0) }
  }
}
