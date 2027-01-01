import Foundation
import GRDB
import MoonShineCore
import Testing

@testable import SQLiteStore

/// What only the SQLite store can hold: rows written by hand, as a damaged or future database
/// could hold them, the migration and the change log (spec LT2a). Invented data only.
@Suite struct TimeStoreSQLiteTests {
  static let tokyo = TimeZone(identifier: "Asia/Tokyo")!
  let tuesday = LocalDay(year: 2031, month: 3, day: 4)!
  let now = Date(timeIntervalSince1970: 1_930_000_000)
  var later: Date { now.addingTimeInterval(60) }

  func at(_ hour: Int, _ minute: Int) -> Date {
    Calendar.iso8601(in: Self.tokyo).date(
      from: DateComponents(year: 2031, month: 3, day: 4, hour: hour, minute: minute))!
  }

  func cellKey(section: String = "Section A", item: String = "Item C") throws -> SourceKey {
    try #require(SourceKey.workbook(day: tuesday, section: section, group: "Group B", item: item))
  }

  func cell(section: String = "Section A", item: String = "Item C") throws -> TimeEntry {
    try TimeEntry.validated(
      day: tuesday, clock: nil, minutes: 45, subject: .unmapped, source: .excel,
      sourceKey: try cellKey(section: section, item: item))
  }

  func dictated() throws -> TimeEntry {
    try TimeEntry.validated(
      day: tuesday, clock: nil, minutes: 20, subject: .lifeOps(.food), source: .dictation)
  }

  func wake() throws -> DayBoundary {
    try DayBoundary.validated(
      kind: .wake, at: at(7, 5), timeZone: Self.tokyo, day: tuesday, source: .health)
  }

  /// A `time_entry` row written by hand: a valid dictated row unless `columns` says otherwise.
  @discardableResult
  func insertEntry(
    _ store: SQLiteStore, _ columns: [String: (any DatabaseValueConvertible)?] = [:]
  ) async throws -> TimeEntryID {
    let id = TimeEntryID.generate()
    var values: [String: (any DatabaseValueConvertible)?] = [
      "id": id.uuid, "seq": 1_000, "day": "2031-03-04", "minutes": 20, "subject": "lifeOps",
      "life_category": "food", "source": "dictation", "edited": false,
      "recorded_at": now.millis, "attrs": "{}",
    ]
    values.merge(columns) { $1 }
    try await insert(values, into: "time_entry", store)
    return id
  }

  func insert(
    _ values: [String: (any DatabaseValueConvertible)?], into table: String, _ store: SQLiteStore
  ) async throws {
    let names = values.keys.sorted()
    let row: [DatabaseValue] = names.map { (values[$0] ?? nil)?.databaseValue ?? .null }
    try await store.writer.write { db in
      try db.execute(
        sql: """
          INSERT INTO \(table) (\(names.joined(separator: ", ")))
          VALUES (\(names.map { _ in "?" }.joined(separator: ", ")))
          """,
        arguments: StatementArguments(row))
    }
  }

  /// `v4` adds the time tables to a store at `v3` and leaves its rows as they were.
  @Test func aDatabaseAtVersionThreeMigratesAndKeepsItsRows() async throws {
    let queue = try DatabaseQueue()
    try SQLiteStore.migrator.migrate(queue, upTo: "v3")
    try await queue.write { db in
      try db.execute(
        sql: """
          INSERT INTO workspace (id, time_zone, committed_at, version, attrs)
          VALUES (1, 'Asia/Tokyo', 1, 3, '{"issues":[]}')
          """)
      try db.execute(
        sql: """
          INSERT INTO imports
            (trigger, started_at, finished_at, waited_ms, duration_ms, held_ms, outcome, attrs)
          VALUES ('timer', 0, 1, 0, 1, NULL, 'committed',
            '{"lines":0,"notes":0,"artifacts":0,"projects":0,"tasks":2,"tags":0}')
          """)
    }
    let store = try SQLiteStore(writer: queue, timeZone: .gmt)
    #expect(try await store.identityMap().version == 3)
    #expect(try await store.workspace().timeZone == Self.tokyo)
    #expect(try await store.lastCommittedImport()?.trigger == .timer)
    #expect(try await store.timeEntries(in: tuesday...tuesday) == TimeRows(rows: []))
    let applied = try await queue.read { try SQLiteStore.migrator.appliedIdentifiers($0) }
    #expect(applied == ["v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8"])
    try await store.apply(TimeChange(insertedEntries: [Identified(try dictated())]), at: now)
    #expect(try await store.timeEntries(in: tuesday...tuesday).rows.count == 1)
  }

  /// aTimeLogger's key (spec AT): its start is part of the text, `+` on the repeated hour, and it
  /// reads back as the same key; a start in any other spelling does not read.
  @Test func anATimeLoggerKeyReadsBackWithItsStart() async throws {
    let store = try SQLiteStore()
    let start = Date(timeIntervalSince1970: 1_929_999_600)
    let day = LocalDay(containing: start, timeZone: Self.tokyo)!
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = Self.tokyo
    let parts = calendar.dateComponents([.hour, .minute], from: start)
    let wall = SourceKey.Start(hour: parts.hour!, minute: parts.minute!)
    let entry = try TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: start + 1800, timeZone: Self.tokyo),
      minutes: 30, subject: .unmapped, source: .atimelogger,
      sourceKey: SourceKey.atimelogger(day: day, start: wall, activity: "Bus "))
    try await store.apply(TimeChange(insertedEntries: [Identified(entry)]), at: now)
    let rows = try await store.timeEntries(in: day...day)
    #expect(rows.problems.isEmpty)
    #expect(rows.rows.map(\.value) == [entry])
    let text = TimeRecords.text(try #require(entry.sourceKey))
    #expect(text.hasSuffix(String(format: #","Bus ","%02d:%02d"]"#, wall.hour, wall.minute)))
    let repeated = SourceKey.atimelogger(
      day: day, start: SourceKey.Start(hour: 2, minute: 30, repeated: true), activity: "Bus")!
    #expect(TimeRecords.sourceKey(TimeRecords.text(repeated)) == repeated)
    #expect(TimeRecords.text(repeated).hasSuffix(#""02:30+"]"#))
    for wrong in ["2:30", "02:30:00", "24:00", "02:60", "02:30-", "+02:30"] {
      let spelled = TimeRecords.text(repeated).replacingOccurrences(of: "02:30+", with: wrong)
      #expect(TimeRecords.sourceKey(spelled) == nil)
    }
    let workbookShaped = TimeRecords.text(repeated).replacingOccurrences(
      of: #"["atimelogger""#, with: #"["workbook""#)
    #expect(TimeRecords.sourceKey(workbookShaped) == nil)
  }

  /// The key is stored as composed text, whatever form the labels came in.
  @Test func aKeyFromDecomposedLabelsIsStoredComposed() async throws {
    let store = try SQLiteStore()
    let entry = try cell(section: " Cafe\u{301} ", item: "Re\u{301}sume\u{301}")
    try await store.apply(TimeChange(insertedEntries: [Identified(entry)]), at: now)
    let stored = try await store.writer.read { db in
      try String.fetchOne(db, sql: "SELECT source_key FROM time_entry")
    }
    let expected = #"["workbook","2031-03-04","Caf\#u{E9}","Group B","R\#u{E9}sum\#u{E9}"]"#
    #expect(stored.map { Array($0.utf8) } == Array(expected.utf8))
  }

  @Test func aRowThatDoesNotReadBackIsReportedByIdAndKindNeverThrown() async throws {
    let store = try SQLiteStore()
    let good = Identified(try dictated())
    try await store.apply(TimeChange(insertedEntries: [good]), at: now)
    let planted = "planted-secret-7f3a"
    let key = TimeRecords.text(try cellKey())
    let decomposedKey = #"["workbook","2031-03-04","Cafe\#u{301}","Group B","Item C"]"#
    let clock: [String: (any DatabaseValueConvertible)?] = [
      "start_at": at(9, 0).millis, "end_at": at(9, 30).millis, "time_zone": "Asia/Tokyo",
      "minutes": 30,
    ]
    let cases: [([String: (any DatabaseValueConvertible)?], TimeRowProblem)] = [
      (["minutes": 0], .entry(.minutesOutOfRange)),
      (
        clock.merging([
          "source": "excel", "source_key": key, "subject": "unmapped", "life_category": nil,
        ]) { $1 },
        .entry(.clockOnWorkbookEntry)
      ),
      (["source": planted], .unreadable(column: "time_entry.source")),
      (
        [
          "source": "excel", "subject": "unmapped", "life_category": nil,
          "source_key": decomposedKey,
        ],
        .unreadable(column: "time_entry.source_key")
      ),
      (clock.merging(["time_zone": planted]) { $1 }, .unreadable(column: "time_entry.time_zone")),
      (["start_at": at(9, 0).millis], .unreadable(column: "time_entry.start_at")),
      (["subject": "line", "life_category": nil], .unreadable(column: "time_entry.subject")),
      (["life_category": nil, "subject": planted], .unreadable(column: "time_entry.subject")),
      (["line_id": UUID()], .unreadable(column: "time_entry.subject")),
      (
        ["subject": "unmapped", "life_category": nil, "line_id": UUID()],
        .unreadable(column: "time_entry.subject")
      ),
      (["minutes": "abc"], .unreadable(column: "time_entry.minutes")),
      (["minutes": 45.9], .unreadable(column: "time_entry.minutes")),
      (["edited": "yes"], .unreadable(column: "time_entry.edited")),
      (["edited": 0.5], .unreadable(column: "time_entry.edited")),
      (["recorded_at": "noon"], .unreadable(column: "time_entry.recorded_at")),
    ]
    var expected: [UnreadableRow<TimeEntry>] = []
    for (columns, problem) in cases {
      let id = try await insertEntry(store, columns)
      expected.append(UnreadableRow(id: id, day: tuesday, problem: problem))
    }
    // SQLite's calendar has 1582-10-10; Foundation's, Julian before 10-15, does not.
    let badDay = try await insertEntry(store, ["day": "1582-10-10"])
    let jsonless = try await insertEntry(store, ["attrs": "not json"])

    let read = try await store.timeEntries(in: tuesday...tuesday)
    #expect(read.rows.map(\.id) == [good.id, jsonless])
    #expect(Set(read.problems) == Set(expected))
    #expect(read.problems.count == expected.count)
    let october = try await store.timeEntries(
      in: try #require(LocalDay(year: 1582, month: 10, day: 1))...#require(
        LocalDay(year: 1582, month: 10, day: 31)))
    #expect(
      october.problems
        == [UnreadableRow(id: badDay, day: nil, problem: .unreadable(column: "time_entry.day"))])
    for problem in read.problems + october.problems {
      #expect(!String(describing: problem).contains(planted))
      #expect(!String(reflecting: problem).contains(planted))
    }
  }

  /// A `day_boundary` row written by hand: a valid dictated wake unless `columns` says otherwise.
  @discardableResult
  func insertBoundary(
    _ store: SQLiteStore, _ columns: [String: (any DatabaseValueConvertible)?] = [:]
  ) async throws -> DayBoundaryID {
    let id = DayBoundaryID.generate()
    var values: [String: (any DatabaseValueConvertible)?] = [
      "id": id.uuid, "seq": 1_000, "day": "2031-03-04", "kind": "wake", "at": at(7, 5).millis,
      "time_zone": "Asia/Tokyo", "source": "dictation", "recorded_at": now.millis,
      "attrs": "{}",
    ]
    values.merge(columns) { $1 }
    try await insert(values, into: "day_boundary", store)
    return id
  }

  @Test func aBoundaryThatDoesNotReadBackIsReportedByIdAndKind() async throws {
    let store = try SQLiteStore()
    let good = Identified(try wake())
    try await store.apply(TimeChange(insertedBoundaries: [good]), at: now)
    let cases: [([String: (any DatabaseValueConvertible)?], TimeRowProblem)] = [
      (["at": at(7, 5).millis - 2 * 86_400_000], .boundary(.dayFarFromInstant)),
      (["at": at(7, 5).millis + 30_000], .boundary(.atNotWholeMinute)),
      (["kind": "nap"], .unreadable(column: "day_boundary.kind")),
      (["at": "dawn"], .unreadable(column: "day_boundary.at")),
      // An integral REAL is stored as an integer by the column's affinity; this one stays REAL.
      (["at": Double(at(7, 5).millis) + 0.5], .unreadable(column: "day_boundary.at")),
      (["time_zone": "Planted/Zone"], .unreadable(column: "day_boundary.time_zone")),
      (["source": "planted-source"], .unreadable(column: "day_boundary.source")),
      (
        ["source_key": #"["workbook","2031-03-04",null,"Sleep","Wake "]"#],
        .unreadable(column: "day_boundary.source_key")
      ),
      (
        ["source_key": TimeRecords.text(try cellKey())],
        .boundary(.workbookKeyOnBoundary)
      ),
    ]
    var expected: [UnreadableRow<DayBoundary>] = []
    for (columns, problem) in cases {
      let id = try await insertBoundary(store, columns)
      expected.append(UnreadableRow(id: id, day: tuesday, problem: problem))
    }
    let read = try await store.dayBoundaries(in: tuesday...tuesday)
    #expect(read.rows.map(\.id) == [good.id])
    #expect(Set(read.problems) == Set(expected))
    #expect(read.problems.count == expected.count)
  }

  /// Rows written by hand in reverse: the order is `seq`, not the order of the table.
  @Test func withinOneRecordedTimeRowsGoBySeq() async throws {
    let store = try SQLiteStore()
    let late = try await insertEntry(store, ["seq": 2])
    let early = try await insertEntry(store, ["seq": 1])
    let lateWake = try await insertBoundary(store, ["seq": 2])
    let earlyWake = try await insertBoundary(store, ["seq": 1])
    #expect(try await store.timeEntries(in: tuesday...tuesday).rows.map(\.id) == [early, late])
    #expect(
      try await store.dayBoundaries(in: tuesday...tuesday).rows.map(\.id) == [earlyWake, lateWake])
  }

  /// A damaged row keeps its cell's key until a change removes it by the id it was reported by.
  @Test func aDamagedCellBlocksItsKeyUntilRemovedById() async throws {
    let store = try SQLiteStore()
    try await insertEntry(
      store,
      [
        "source": "planted-source", "subject": "unmapped", "life_category": nil,
        "source_key": TimeRecords.text(try cellKey()),
      ])
    let fresh = Identified(try cell())
    await #expect(throws: TimeChangeRefused.sourceKeyTaken) {
      try await store.apply(TimeChange(insertedEntries: [fresh]), at: now)
    }
    let damaged = try #require(try await store.timeEntries(in: tuesday...tuesday).problems.first)
    try await store.apply(
      TimeChange(removedEntries: [damaged.id], insertedEntries: [fresh]), at: later)
    let read = try await store.timeEntries(in: tuesday...tuesday)
    #expect(read.rows.map(\.id) == [fresh.id])
    #expect(read.problems.isEmpty)
  }

  /// What no read could place in a range of days, or would trap on, is never written.
  @Test func whatAReadCouldNotPlaceOrDecodeCannotBeWritten() async throws {
    let store = try SQLiteStore()
    let refused: [[String: (any DatabaseValueConvertible)?]] = [
      ["day": "2031-3-4"], ["day": Data("2031-03-04".utf8)], ["day": 20_310_304],
      ["day": "2031-02-30"], ["day": "2031-13-01"], ["day": "0000-01-01"],
      ["id": UUID().uuidString], ["id": Data(repeating: 1, count: 15)],
      ["seq": Int64.max], ["seq": 0], ["seq": "first"],
      ["source_key": Data(TimeRecords.text(try cellKey()).utf8)],
    ]
    for columns in refused {
      await #expect(throws: DatabaseError.self, "\(columns.keys.sorted())") {
        try await insertEntry(store, columns)
      }
      await #expect(throws: DatabaseError.self, "\(columns.keys.sorted())") {
        try await insertBoundary(store, columns)
      }
    }
    #expect(try await store.timeEntries(in: tuesday...tuesday) == TimeRows(rows: []))
    #expect(try await store.dayBoundaries(in: tuesday...tuesday) == TimeRows(rows: []))
  }

  @Test func theChangeLogRecordsEachInsertAndRemovalAndTheRowsStay() async throws {
    let store = try SQLiteStore()
    let entry = Identified(try dictated())
    let boundary = Identified(try wake())
    try await store.apply(
      TimeChange(insertedEntries: [entry], insertedBoundaries: [boundary]), at: now)
    try await store.apply(
      TimeChange(removedEntries: [entry.id], removedBoundaries: [boundary.id]), at: later)
    let (log, removed) = try await store.writer.read { db in
      (
        try Row.fetchAll(
          db, sql: "SELECT at, entity_kind, entity_id, op FROM changes ORDER BY seq"
        ).map { "\($0["entity_kind"] as String) \($0["op"] as String) \($0["at"] as Int64)" },
        try Int64.fetchAll(
          db,
          sql: """
            SELECT removed_at FROM time_entry UNION ALL SELECT removed_at FROM day_boundary
            """)
      )
    }
    #expect(
      log == [
        "time_entry insert \(now.millis)", "day_boundary insert \(now.millis)",
        "time_entry delete \(later.millis)", "day_boundary delete \(later.millis)",
      ])
    #expect(removed == [later.millis, later.millis])
  }

  @Test func timeRowsSurviveClosingAndReopeningTheFile() async throws {
    let path = temporaryDatabasePath()
    let entry = Identified(try cell())
    let boundary = Identified(try wake())
    let store = try SQLiteStore(path: path)
    try await store.apply(
      TimeChange(insertedEntries: [entry], insertedBoundaries: [boundary]), at: now)
    try store.close()
    let reopened = try SQLiteStore(path: path)
    #expect(
      try await reopened.timeEntries(in: tuesday...tuesday).rows
        == [StoredRow(id: entry.id, value: entry.value, recordedAt: now)])
    #expect(
      try await reopened.dayBoundaries(in: tuesday...tuesday).rows
        == [StoredRow(id: boundary.id, value: boundary.value, recordedAt: now)])
  }
}
