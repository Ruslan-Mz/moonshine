import Foundation
import GRDB
import MoonShineCore

/// Rows of `time_entry` and `day_boundary` (spec LT2a). They are written through these records
/// and read column by column, never through `Decodable`: SQLite keeps `'abc'` in an INTEGER
/// column, and one such row must not fail the read of a month. Every row read goes through the
/// value's validating constructor; one that does not pass is an `UnreadableRow`.
enum TimeRecords {
  static let entries = "time_entry"
  static let boundaries = "day_boundary"

  /// Live rows of `days`, in the port's order.
  static func rows<Value>(
    _ db: Database, _ table: String, in days: ClosedRange<LocalDay>,
    value: (Columns) throws(TimeRowProblem) -> Value
  ) throws -> TimeRows<Value> {
    let cursor = try Row.fetchCursor(
      db,
      sql: """
        SELECT * FROM \(table) WHERE removed_at IS NULL AND day BETWEEN ? AND ?
        ORDER BY day, recorded_at, seq
        """,
      arguments: [days.lowerBound.description, days.upperBound.description])
    var rows: [StoredRow<Value>] = []
    var problems: [UnreadableRow<Value>] = []
    while let row = try cursor.next() {
      let columns = Columns(row: row, table: table)
      // The schema's check keeps every id a 16-byte blob; if it did not hold, the read throws
      // naming the column, and never traps.
      guard let uuid = UUID.fromDatabaseValue(row["id"]) else {
        throw SQLiteStoreError.outOfRange(column: "\(table).id")
      }
      let id = EntityID<Value>(uuid: uuid)
      do throws(TimeRowProblem) {
        let recordedAt: Int64 = try columns.required("recorded_at")
        rows.append(
          StoredRow(id: id, value: try value(columns), recordedAt: Date(millis: recordedAt)))
      } catch {
        problems.append(UnreadableRow(id: id, day: try? columns.day(), problem: error))
      }
    }
    return TimeRows(rows: rows, problems: problems)
  }

  /// Whether every one of `rows` is live with the same value; throws the problem of one that does
  /// not read.
  static func holds<Value>(
    _ rows: [Identified<Value>], _ db: Database, _ table: String,
    value: (Columns) throws(TimeRowProblem) -> Value
  ) throws -> Bool {
    for row in rows {
      let stored = try Row.fetchOne(
        db, sql: "SELECT * FROM \(table) WHERE id = ? AND removed_at IS NULL",
        arguments: [row.id.uuid])
      guard let stored, try value(Columns(row: stored, table: table)) == row.value else {
        return false
      }
    }
    return true
  }

  static func entry(_ columns: Columns) throws(TimeRowProblem) -> TimeEntry {
    let day = try columns.day()
    let start: Int64? = try columns.optional("start_at")
    let end: Int64? = try columns.optional("end_at")
    let zone: String? = try columns.optional("time_zone")
    let clock: ClockSpan?
    switch (start, end, zone) {
    case (nil, nil, nil): clock = nil
    case (let start?, let end?, let zone?):
      clock = ClockSpan(
        start: Date(millis: start), end: Date(millis: end), timeZone: try columns.zone(zone))
    default: throw .unreadable(column: columns.name("start_at"))
    }
    let subject = try columns.subject()
    let source: TimeEntrySource = try columns.known("source")
    let key = try columns.sourceKey()
    let minutes: Int = try columns.required("minutes")
    let project: UUID? = try columns.optional("project_id")
    let task: UUID? = try columns.optional("task_id")
    let edited: Bool = try columns.required("edited")
    let activity: String? = try columns.optional("activity")
    do {
      return try TimeEntry.validated(
        day: day, clock: clock, minutes: minutes, subject: subject,
        project: project.map(ProjectID.init), task: task.map(TaskItemID.init), source: source,
        sourceKey: key, edited: edited, activity: activity)
    } catch {
      throw .entry(error)
    }
  }

  static func boundary(_ columns: Columns) throws(TimeRowProblem) -> DayBoundary {
    let day = try columns.day()
    let kind: DayBoundary.Kind = try columns.known("kind")
    let at: Int64 = try columns.required("at")
    let zone = try columns.zone(try columns.required("time_zone"))
    let source: DayBoundary.Source = try columns.known("source")
    let key = try columns.sourceKey()
    do {
      return try DayBoundary.validated(
        kind: kind, at: Date(millis: at), timeZone: zone, day: day, source: source,
        sourceKey: key)
    } catch {
      throw .boundary(error)
    }
  }

  /// A subject as its three columns.
  static func columns(_ subject: TimeSubject) -> (subject: String, line: UUID?, category: String?) {
    switch subject {
    case .line(let line): ("line", line.uuid, nil)
    case .lifeOps(let category): ("lifeOps", nil, category?.rawValue)
    case .unmapped: ("unmapped", nil, nil)
    }
  }

  /// One row's columns; a problem names the column, never its value.
  struct Columns {
    let row: Row
    let table: String

    func name(_ column: String) -> String { "\(table).\(column)" }

    func optional<Value: DatabaseValueConvertible>(_ column: String) throws(TimeRowProblem)
      -> Value?
    {
      let stored: DatabaseValue = row[column]
      if stored.isNull { return nil }
      // Integers and booleans only from integer storage: GRDB would read REAL 45.9 as 45.
      if Value.self == Int.self || Value.self == Int64.self || Value.self == Bool.self,
        case .double = stored.storage
      {
        throw .unreadable(column: name(column))
      }
      guard let value = Value.fromDatabaseValue(stored) else {
        throw .unreadable(column: name(column))
      }
      return value
    }

    func required<Value: DatabaseValueConvertible>(_ column: String) throws(TimeRowProblem)
      -> Value
    {
      guard let value: Value = try optional(column) else {
        throw .unreadable(column: name(column))
      }
      return value
    }

    func known<Value: RawRepresentable>(_ column: String) throws(TimeRowProblem) -> Value
    where Value.RawValue == String {
      guard let value = Value(rawValue: try required(column)) else {
        throw .unreadable(column: name(column))
      }
      return value
    }

    /// `subject`, `line_id` and `life_category`, as `TimeRecords.columns` writes them.
    func subject() throws(TimeRowProblem) -> TimeSubject {
      let line: UUID? = try optional("line_id")
      let category: String? = try optional("life_category")
      switch (try required("subject") as String, line, category) {
      case ("line", let line?, nil): return .line(LineID(uuid: line))
      case ("lifeOps", nil, let category):
        return .lifeOps(category.map { LifeCategoryKey(rawValue: $0) })
      case ("unmapped", nil, nil): return .unmapped
      default: throw .unreadable(column: name("subject"))
      }
    }

    func day() throws(TimeRowProblem) -> LocalDay {
      guard let day = TimeRecords.day(try required("day")) else {
        throw .unreadable(column: name("day"))
      }
      return day
    }

    func zone(_ identifier: String) throws(TimeRowProblem) -> TimeZone {
      guard let zone = TimeZone(identifier: identifier) else {
        throw .unreadable(column: name("time_zone"))
      }
      return zone
    }

    func sourceKey() throws(TimeRowProblem) -> SourceKey? {
      guard let text: String = try optional("source_key") else { return nil }
      guard let key = TimeRecords.sourceKey(text) else {
        throw .unreadable(column: name("source_key"))
      }
      return key
    }
  }

  /// `YYYY-MM-DD`, exactly as `LocalDay` prints it.
  static func day(_ text: String) -> LocalDay? {
    let parts = text.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
    guard parts.count == 3, let year = parts[0], let month = parts[1], let day = parts[2],
      let local = LocalDay(year: year, month: month, day: day), local.description == text
    else { return nil }
    return local
  }

  /// A key as one canonical text: `["workbook","2031-03-04",section,group,item]`, and
  /// aTimeLogger's `["atimelogger","2031-03-04",null,null,activity,"09:05"]`, its start `+` for
  /// the hour's second pass (spec AT). Labels are in NFC from `SourceKey`, so keys Swift calls
  /// equal are byte-equal here, as the unique index compares them.
  static func text(_ key: SourceKey) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .withoutEscapingSlashes
    var parts: [String?] = [
      key.kind.rawValue, key.day.description, key.section, key.group, key.item,
    ]
    if let start = key.start {
      parts.append(
        String(format: "%02d:%02d", start.hour, start.minute) + (start.repeated ? "+" : ""))
    }
    // An array of strings and nulls always encodes; an empty text would read back as no key.
    return (try? encoder.encode(parts)).map { String(decoding: $0, as: UTF8.self) } ?? ""
  }

  /// Nil unless `text` is, byte for byte, the canonical text of a key. Bytes, since Swift's `==`
  /// calls a decomposed text equal to its composed form, and the unique index does not.
  static func sourceKey(_ text: String) -> SourceKey? {
    guard let parts = try? JSONDecoder().decode([String?].self, from: Data(text.utf8)),
      parts.count >= 5, let day = parts[1].flatMap(day), let item = parts[4]
    else { return nil }
    let key: SourceKey?
    switch (parts[0], parts.count) {
    case (SourceKey.Kind.workbook.rawValue, 5):
      key = SourceKey.workbook(day: day, section: parts[2], group: parts[3], item: item)
    case (SourceKey.Kind.atimelogger.rawValue, 6):
      key = parts[5].flatMap(start).flatMap {
        SourceKey.atimelogger(day: day, start: $0, activity: item)
      }
    default: key = nil
    }
    guard let key, Self.text(key).utf8.elementsEqual(text.utf8) else { return nil }
    return key
  }

  /// `HH:MM`, `+` after it for the repeated hour; the canonical check refuses any other spelling.
  private static func start(_ text: String) -> SourceKey.Start? {
    let repeated = text.hasSuffix("+")
    let clock = text.split(separator: ":", omittingEmptySubsequences: false)
    guard clock.count == 2, let hour = Int(clock[0]),
      let minute = Int(repeated ? clock[1].dropLast() : clock[1]),
      (0...23).contains(hour), (0...59).contains(minute)
    else { return nil }
    return SourceKey.Start(hour: hour, minute: minute, repeated: repeated)
  }
}

/// A time value whose source key is unique among live rows.
protocol TimeKeyed: Hashable, Sendable {
  var sourceKey: SourceKey? { get }
}

extension TimeEntry: TimeKeyed {}
extension DayBoundary: TimeKeyed {}

struct TimeEntryRecord: Codable, PersistableRecord {
  static let databaseTableName = TimeRecords.entries
  static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase
  struct Attrs: Codable {}
  var id: UUID
  var seq: Int64
  var day: String
  var startAt, endAt: Millis?
  var timeZone: String?
  var minutes: Int
  var subject: String
  var lineId: UUID?
  var lifeCategory: String?
  var projectId, taskId: UUID?
  var source: String
  var sourceKey: String?
  var edited: Bool
  var activity: String?
  var recordedAt: Millis
  var removedAt: Millis?
  var attrs = Attrs()

  init(_ entry: Identified<TimeEntry>, seq: Int64, recordedAt: Millis) {
    let value = entry.value
    id = entry.id.uuid
    self.seq = seq
    day = value.day.description
    startAt = value.clock?.start.millis
    endAt = value.clock?.end.millis
    timeZone = value.clock?.timeZone.identifier
    minutes = value.minutes
    (subject, lineId, lifeCategory) = TimeRecords.columns(value.subject)
    projectId = value.project?.uuid
    taskId = value.task?.uuid
    source = value.source.rawValue
    sourceKey = value.sourceKey.map(TimeRecords.text)
    edited = value.edited
    activity = value.activity
    self.recordedAt = recordedAt
  }
}

struct DayBoundaryRecord: Codable, PersistableRecord {
  static let databaseTableName = TimeRecords.boundaries
  static let databaseColumnEncodingStrategy = DatabaseColumnEncodingStrategy.convertToSnakeCase
  struct Attrs: Codable {}
  var id: UUID
  var seq: Int64
  var day: String
  var kind: String
  var at: Millis
  var timeZone: String
  var source: String
  var sourceKey: String?
  var recordedAt: Millis
  var removedAt: Millis?
  var attrs = Attrs()

  init(_ boundary: Identified<DayBoundary>, seq: Int64, recordedAt: Millis) {
    let value = boundary.value
    id = boundary.id.uuid
    self.seq = seq
    day = value.day.description
    kind = value.kind.rawValue
    at = value.at.millis
    timeZone = value.timeZone.identifier
    source = value.source.rawValue
    sourceKey = value.sourceKey.map(TimeRecords.text)
    self.recordedAt = recordedAt
  }
}
