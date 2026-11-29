import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

/// The `Store` contract for time rows (spec LT2a): every test runs against both stores.
/// Invented labels and days only (CLAUDE.md rule 5).
@Suite struct TimeStoreContractTests {
  static let tokyo = TimeZone(identifier: "Asia/Tokyo")!
  let monday = LocalDay(year: 2031, month: 3, day: 3)!
  let tuesday = LocalDay(year: 2031, month: 3, day: 4)!
  let wednesday = LocalDay(year: 2031, month: 3, day: 5)!
  let thursday = LocalDay(year: 2031, month: 3, day: 6)!
  let now = Date(timeIntervalSince1970: 1_930_000_000)
  var later: Date { now.addingTimeInterval(60) }
  let line = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)

  func at(_ day: LocalDay, _ hour: Int, _ minute: Int, in zone: TimeZone = tokyo) -> Date {
    Calendar.iso8601(in: zone).date(
      from: DateComponents(
        year: day.year, month: day.month, day: day.day, hour: hour, minute: minute))!
  }

  func timer(_ day: LocalDay, at hour: Int, minutes: Int = 30, in zone: TimeZone = tokyo)
    throws -> TimeEntry
  {
    let start = at(day, hour, 0, in: zone)
    return try TimeEntry.validated(
      day: day,
      clock: ClockSpan(
        start: start, end: start.addingTimeInterval(Double(minutes) * 60), timeZone: zone),
      minutes: minutes, subject: .line(line), source: .timer)
  }

  func dictated(_ day: LocalDay, minutes: Int = 20) throws -> TimeEntry {
    try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: .lifeOps(.food), source: .dictation)
  }

  func cell(
    _ day: LocalDay, section: String = "Section A", item: String = "Item C", minutes: Int = 45
  ) throws -> TimeEntry {
    let key = try #require(
      SourceKey.workbook(day: day, section: section, group: "Group B", item: item))
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: .unmapped, source: .excel, sourceKey: key)
  }

  func bed(_ day: LocalDay, at hour: Int = 23, _ minute: Int = 10) throws -> DayBoundary {
    try DayBoundary.validated(
      kind: .bed, at: at(day, hour, minute), timeZone: Self.tokyo, day: day, source: .dictation)
  }

  func entries(_ store: any Store, _ days: ClosedRange<LocalDay>) async throws -> [TimeEntry] {
    try await store.timeEntries(in: days).rows.map(\.value)
  }

  @Test(arguments: StoreKind.allCases)
  func anEmptyStoreReadsNoRowsAndNoProblems(kind: StoreKind) async throws {
    let store = try kind.make()
    #expect(try await store.timeEntries(in: monday...thursday) == TimeRows(rows: []))
    #expect(try await store.dayBoundaries(in: monday...thursday) == TimeRows(rows: []))
  }

  @Test(arguments: StoreKind.allCases)
  func everyFieldReadsBackInOrder(kind: StoreKind) async throws {
    let store = try kind.make()
    let project = ProjectID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000002")!)
    let task = TaskItemID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000003")!)
    let start = at(tuesday, 9, 15)
    let timed = try TimeEntry.validated(
      day: tuesday,
      clock: ClockSpan(start: start, end: start.addingTimeInterval(5_400), timeZone: Self.tokyo),
      minutes: 90, subject: .line(line), project: project, task: task, source: .timer,
      edited: true)
    let inserted = [
      Identified(timed), Identified(try cell(tuesday)), Identified(try dictated(monday)),
    ]
    let wake = try DayBoundary.validated(
      kind: .wake, at: at(tuesday, 7, 5), timeZone: Self.tokyo, day: tuesday, source: .health)
    let lateBed = try DayBoundary.validated(
      kind: .bed, at: at(tuesday, 0, 40), timeZone: Self.tokyo, day: monday, source: .dictation)
    let boundaries = [Identified(wake), Identified(lateBed)]
    try await store.apply(
      TimeChange(insertedEntries: inserted, insertedBoundaries: boundaries), at: now)

    let read = try await store.timeEntries(in: monday...tuesday)
    #expect(read.problems.isEmpty)
    #expect(
      read.rows
        == [inserted[2], inserted[0], inserted[1]].map {
          StoredRow(id: $0.id, value: $0.value, recordedAt: now)
        })
    #expect(
      try await store.dayBoundaries(in: monday...tuesday).rows
        == [boundaries[1], boundaries[0]].map {
          StoredRow(id: $0.id, value: $0.value, recordedAt: now)
        })
  }

  @Test(arguments: StoreKind.allCases)
  func aRangeHoldsBothEndsAndNothingOutside(kind: StoreKind) async throws {
    let store = try kind.make()
    let days = [monday, tuesday, wednesday, thursday]
    try await store.apply(
      TimeChange(
        insertedEntries: try days.map { Identified(try dictated($0)) },
        insertedBoundaries: try days.map { Identified(try bed($0)) }),
      at: now)
    #expect(try await entries(store, tuesday...wednesday).map(\.day) == [tuesday, wednesday])
    #expect(try await entries(store, tuesday...tuesday).map(\.day) == [tuesday])
    #expect(
      try await store.dayBoundaries(in: tuesday...wednesday).rows.map(\.value.day)
        == [tuesday, wednesday])
  }

  /// Within a day: the earlier `now` first, then the order the change listed its rows, also
  /// for two changes at one `now`.
  @Test(arguments: StoreKind.allCases)
  func withinADayRowsGoByRecordedTimeThenByTheChangesOrder(kind: StoreKind) async throws {
    let store = try kind.make()
    let beds = try [23, 22, 21, 20].map { Identified(try bed(tuesday, at: $0)) }
    let notes = try [10, 11, 12, 13].map { Identified(try dictated(tuesday, minutes: $0)) }
    try await store.apply(
      TimeChange(insertedEntries: [notes[0], notes[1]], insertedBoundaries: [beds[0], beds[1]]),
      at: later)
    try await store.apply(
      TimeChange(insertedEntries: [notes[2]], insertedBoundaries: [beds[2]]), at: now)
    try await store.apply(
      TimeChange(insertedEntries: [notes[3]], insertedBoundaries: [beds[3]]), at: later)

    let order = [2, 0, 1, 3]
    #expect(
      try await store.dayBoundaries(in: tuesday...tuesday).rows.map(\.id)
        == order.map { beds[$0].id })
    #expect(
      try await store.timeEntries(in: tuesday...tuesday).rows.map(\.id)
        == order.map { notes[$0].id })
  }

  @Test(arguments: StoreKind.allCases)
  func aRemovedRowIsHiddenAndCannotBeRemovedAgain(kind: StoreKind) async throws {
    let store = try kind.make()
    let entry = Identified(try dictated(tuesday))
    let boundary = Identified(try bed(tuesday))
    try await store.apply(
      TimeChange(insertedEntries: [entry], insertedBoundaries: [boundary]), at: now)
    try await store.apply(
      TimeChange(removedEntries: [entry.id], removedBoundaries: [boundary.id]), at: later)

    #expect(try await store.timeEntries(in: tuesday...tuesday) == TimeRows(rows: []))
    #expect(try await store.dayBoundaries(in: tuesday...tuesday) == TimeRows(rows: []))
    await #expect(throws: TimeChangeRefused.notStored) {
      try await store.apply(TimeChange(removedEntries: [entry.id]), at: later)
    }
    await #expect(throws: TimeChangeRefused.notStored) {
      try await store.apply(TimeChange(removedBoundaries: [boundary.id]), at: later)
    }
    await #expect(throws: TimeChangeRefused.notStored) {
      try await store.apply(TimeChange(removedEntries: [TimeEntryID.generate()]), at: later)
    }
  }

  /// Ids are never used again (owner, 2026-11-29).
  @Test(arguments: StoreKind.allCases)
  func aRemovedRowsIdIsNeverUsedAgain(kind: StoreKind) async throws {
    let store = try kind.make()
    let entry = Identified(try dictated(tuesday))
    try await store.apply(TimeChange(insertedEntries: [entry]), at: now)
    await #expect(throws: TimeChangeRefused.idTaken) {
      try await store.apply(TimeChange(insertedEntries: [entry]), at: later)
    }
    try await store.apply(TimeChange(removedEntries: [entry.id]), at: later)
    await #expect(throws: TimeChangeRefused.idTaken) {
      try await store.apply(
        TimeChange(insertedEntries: [Identified(try dictated(wednesday), id: entry.id)]),
        at: later)
    }
  }

  @Test(arguments: StoreKind.allCases)
  func aChangeThatRepeatsItselfWritesNothing(kind: StoreKind) async throws {
    let store = try kind.make()
    let stored = Identified(try dictated(monday))
    try await store.apply(TimeChange(insertedEntries: [stored]), at: now)
    let fresh = Identified(try dictated(tuesday))
    let twice = [
      (TimeChange(removedEntries: [stored.id, stored.id]), TimeChangeRefused.notStored),
      (TimeChange(insertedEntries: [fresh, fresh]), .idTaken),
      (
        TimeChange(insertedEntries: [Identified(try cell(tuesday)), Identified(try cell(tuesday))]),
        .sourceKeyTaken
      ),
    ]
    for (change, refusal) in twice {
      await #expect(throws: refusal) { try await store.apply(change, at: later) }
      #expect(try await entries(store, monday...thursday) == [stored.value])
    }
  }

  @Test(arguments: StoreKind.allCases)
  func aChangeThatRepeatsABoundaryWritesNothing(kind: StoreKind) async throws {
    let store = try kind.make()
    let stored = Identified(try bed(monday))
    try await store.apply(TimeChange(insertedBoundaries: [stored]), at: now)
    let fresh = Identified(try bed(tuesday))
    for (change, refusal) in [
      (TimeChange(removedBoundaries: [stored.id, stored.id]), TimeChangeRefused.notStored),
      (TimeChange(insertedBoundaries: [fresh, fresh]), .idTaken),
    ] {
      await #expect(throws: refusal) { try await store.apply(change, at: later) }
      #expect(try await store.dayBoundaries(in: monday...thursday).rows.map(\.id) == [stored.id])
    }
  }

  /// Derived entries are computed when read, never stored (spec, `omnifocusEstimate`).
  @Test(arguments: StoreKind.allCases)
  func anEstimateIsNeverStored(kind: StoreKind) async throws {
    let store = try kind.make()
    let estimate = try TimeEntry.validated(
      day: tuesday, clock: nil, minutes: 60, subject: .line(line), source: .omnifocusEstimate)
    await #expect(throws: TimeChangeRefused.derivedEntry) {
      try await store.apply(
        TimeChange(insertedEntries: [Identified(try dictated(tuesday)), Identified(estimate)]),
        at: now)
    }
    #expect(try await entries(store, monday...thursday).isEmpty)
  }

  /// Both stores keep the change's time to the millisecond, so they read back alike.
  @Test(arguments: StoreKind.allCases)
  func theRecordedTimeIsKeptToTheMillisecond(kind: StoreKind) async throws {
    let store = try kind.make()
    let first = Identified(try dictated(tuesday, minutes: 10))
    let second = Identified(try dictated(tuesday, minutes: 11))
    try await store.apply(TimeChange(insertedEntries: [first]), at: now.addingTimeInterval(0.0004))
    try await store.apply(
      TimeChange(insertedEntries: [second]), at: now.addingTimeInterval(0.0001))
    #expect(
      try await store.timeEntries(in: tuesday...tuesday).rows
        == [first, second].map { StoredRow(id: $0.id, value: $0.value, recordedAt: now) })
  }

  @Test(arguments: StoreKind.allCases)
  func aRefusedChangeLeavesBothTablesAsTheyWere(kind: StoreKind) async throws {
    let store = try kind.make()
    let stored = Identified(try dictated(monday))
    let storedBed = Identified(try bed(monday))
    try await store.apply(
      TimeChange(insertedEntries: [stored], insertedBoundaries: [storedBed]), at: now)
    let before = (
      try await store.timeEntries(in: monday...thursday),
      try await store.dayBoundaries(in: monday...thursday)
    )
    await #expect(throws: TimeChangeRefused.idTaken) {
      try await store.apply(
        TimeChange(
          removedBoundaries: [storedBed.id],
          insertedEntries: [Identified(try dictated(tuesday)), stored],
          insertedBoundaries: [Identified(try bed(tuesday))]),
        at: later)
    }
    #expect(try await store.timeEntries(in: monday...thursday) == before.0)
    #expect(try await store.dayBoundaries(in: monday...thursday) == before.1)
  }

  /// One cell, one row (#80, author finding 2): a key from decomposed, padded labels and one
  /// from composed labels are the same key.
  @Test(arguments: StoreKind.allCases)
  func oneCellGivesOneRowWhateverTheLabelsNormalForm(kind: StoreKind) async throws {
    let store = try kind.make()
    let decomposed = try cell(tuesday, section: " Cafe\u{301} ", item: "Re\u{301}sume\u{301} ")
    let composed = try cell(tuesday, section: "Caf\u{E9}", item: "R\u{E9}sum\u{E9}")
    try await store.apply(TimeChange(insertedEntries: [Identified(decomposed)]), at: now)
    await #expect(throws: TimeChangeRefused.sourceKeyTaken) {
      try await store.apply(TimeChange(insertedEntries: [Identified(composed)]), at: later)
    }
    #expect(try await entries(store, tuesday...tuesday) == [decomposed])
  }

  @Test(arguments: StoreKind.allCases)
  func aCellIsReplacedByKeyInOneChange(kind: StoreKind) async throws {
    let store = try kind.make()
    let old = Identified(try cell(tuesday, minutes: 45))
    try await store.apply(TimeChange(insertedEntries: [old]), at: now)
    let new = Identified(try cell(tuesday, minutes: 60))
    try await store.apply(TimeChange(removedEntries: [old.id], insertedEntries: [new]), at: later)
    #expect(
      try await store.timeEntries(in: tuesday...tuesday).rows
        == [StoredRow(id: new.id, value: new.value, recordedAt: later)])
  }

  @Test(arguments: StoreKind.allCases)
  func anAutoupdatingZoneReadsBackEqual(kind: StoreKind) async throws {
    let store = try kind.make()
    let zone = TimeZone.autoupdatingCurrent
    let named = try #require(TimeZone(identifier: zone.identifier))
    let start = at(tuesday, 12, 0, in: named)
    let entry = try TimeEntry.validated(
      day: try #require(LocalDay(containing: start, timeZone: named)),
      clock: ClockSpan(start: start, end: start.addingTimeInterval(1_800), timeZone: zone),
      minutes: 30, subject: .line(line), source: .timer)
    try await store.apply(TimeChange(insertedEntries: [Identified(entry)]), at: now)
    #expect(try await entries(store, monday...wednesday) == [entry])
  }

  @Test(arguments: StoreKind.allCases)
  func timeRowsAndImportsLeaveEachOtherAlone(kind: StoreKind) async throws {
    let store = try kind.make()
    let entry = Identified(try dictated(tuesday))
    try await store.apply(TimeChange(insertedEntries: [entry]), at: now)
    #expect(try await store.identityMap().version == 0)
    try await store.commit(
      Workspace(timeZone: .gmt), identities: IdentityMap(), expectedVersion: 0, at: later, run: nil)
    #expect(try await entries(store, tuesday...tuesday) == [entry.value])
    try await store.apply(TimeChange(), at: later)
    #expect(try await store.identityMap().version == 1)
  }
}
