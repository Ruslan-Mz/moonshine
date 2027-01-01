import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

/// U-19a: the day's list deletes and changes typed entries in one command, whose undo brings the
/// removed rows back by id, and the store itself refuses to remove a row that is not typed or not
/// as the command saw it. Every test runs against both stores. Invented data only.
@Suite struct EditCommandContractTests {
  static let tokyo = TimeZone(identifier: "Asia/Tokyo")!
  let tuesday = LocalDay(year: 2031, month: 3, day: 4)!
  let now = Date(timeIntervalSince1970: 1_930_000_000)
  var later: Date { now.addingTimeInterval(60) }
  let line = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)

  func typed(_ minutes: Int = 30, source: TimeEntrySource = .manual, edited: Bool = false) throws
    -> TimeEntry
  {
    try TimeEntry.validated(
      day: tuesday, clock: nil, minutes: minutes, subject: .line(line), source: source,
      edited: edited, activity: "Whittling")
  }

  func phone() throws -> TimeEntry {
    let start = Date(timeIntervalSince1970: 1_929_999_600)
    let day = LocalDay(containing: start, timeZone: Self.tokyo)!
    let parts = Calendar.iso8601(in: Self.tokyo).dateComponents([.hour, .minute], from: start)
    return try TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: start + 1800, timeZone: Self.tokyo),
      minutes: 30, subject: .unmapped, source: .atimelogger,
      sourceKey: SourceKey.atimelogger(
        day: day, start: SourceKey.Start(hour: parts.hour!, minute: parts.minute!),
        activity: "Stroll"))
  }

  /// One entry stored by a command of its own, returned as the list would hold it.
  func stored(_ value: TimeEntry, _ store: any Store) async throws -> StoredRow<TimeEntry> {
    let row = Identified(value)
    let command = try LogEntries(id: .generate(), entries: [row], boundaries: [])
    _ = try await store.run(command.run, at: now)
    return try #require(
      try await store.timeEntries(in: value.day...value.day).rows.first { $0.id == row.id })
  }

  func live(_ store: any Store, _ day: LocalDay) async throws -> [StoredRow<TimeEntry>] {
    try await store.timeEntries(in: day...day).rows
  }

  @Test(arguments: StoreKind.allCases)
  func aDeleteIsUndoneByBringingTheSameRowBack(kind: StoreKind) async throws {
    let store = try kind.make()
    let row = try await stored(try typed(), store)
    let delete = try LogEntries(id: .generate(), entries: [], boundaries: [], replacing: [row])
    #expect(delete.run.kind == .deleteEntries)
    #expect(try await store.run(delete.run, at: later) == .done)
    #expect(try await live(store, tuesday).isEmpty)
    #expect(try await store.undo(delete.id, at: later) == .undone)
    let back = try await live(store, tuesday)
    #expect(back.map(\.id) == [row.id])
    #expect(back.map(\.value) == [row.value])
  }

  @Test(arguments: StoreKind.allCases)
  func aChangeIsOneCommandAndItsUndoPutsTheOldRowBack(kind: StoreKind) async throws {
    let store = try kind.make()
    let row = try await stored(try typed(30), store)
    let new = Identified(try typed(45, edited: true))
    let edit = try LogEntries(id: .generate(), entries: [new], boundaries: [], replacing: [row])
    #expect(edit.run.kind == .editEntries)
    #expect(try await store.run(edit.run, at: later) == .done)
    #expect(try await live(store, tuesday).map(\.id) == [new.id])
    #expect(try await store.run(edit.run, at: later) == .alreadyDone)
    #expect(try await store.undo(edit.id, at: later) == .undone)
    #expect(try await live(store, tuesday).map(\.id) == [row.id])
  }

  @Test(arguments: StoreKind.allCases)
  func aRemovedRowsIdIsNeverInsertedAgain(kind: StoreKind) async throws {
    let store = try kind.make()
    let row = try await stored(try typed(), store)
    let delete = try LogEntries(id: .generate(), entries: [], boundaries: [], replacing: [row])
    _ = try await store.run(delete.run, at: later)
    let again = try LogEntries(
      id: .generate(), entries: [Identified(row.value, id: row.id)], boundaries: [])
    await #expect(throws: CommandRefused.change(.idTaken)) {
      try await store.run(again.run, at: later)
    }
  }

  @Test(arguments: StoreKind.allCases)
  func aRestoreOfARowThatIsLiveIsRefusedAsAWhole(kind: StoreKind) async throws {
    let store = try kind.make()
    let row = try await stored(try typed(), store)
    let other = Identified(try typed(15))
    await #expect(throws: TimeChangeRefused.notStored) {
      try await store.apply(
        TimeChange(restoredEntries: [row.id], insertedEntries: [other]), at: later)
    }
    #expect(try await live(store, tuesday).map(\.id) == [row.id])
  }

  /// u19-decisions F3: the store refuses, whatever the caller says about the row.
  @Test(arguments: StoreKind.allCases)
  func theStoreNeverRemovesARowOfThePhone(kind: StoreKind) async throws {
    let store = try kind.make(timeZone: Self.tokyo)
    let walk = Identified(try phone())
    try await store.apply(TimeChange(insertedEntries: [walk]), at: now)
    let day = walk.value.day
    let stored = try #require(try await live(store, day).first)
    // With its own value the command is never made.
    #expect(throws: LogEntriesProblem.sourceNotAllowed) {
      try LogEntries(id: .generate(), entries: [], boundaries: [], replacing: [stored])
    }
    // Its id with a typed value, as a wrong pairing might hand it over: the store reads the row.
    let disguised = StoredRow(id: stored.id, value: try typed(), recordedAt: stored.recordedAt)
    let wrong = try LogEntries(id: .generate(), entries: [], boundaries: [], replacing: [disguised])
    await #expect(throws: CommandRefused.notTyped) {
      try await store.run(wrong.run, at: later)
    }
    #expect(try await live(store, day).map(\.id) == [walk.id])
  }

  @Test(arguments: StoreKind.allCases)
  func aRowChangedOrGoneSinceTheListReadItIsNotRemoved(kind: StoreKind) async throws {
    let store = try kind.make()
    let row = try await stored(try typed(), store)
    let stale = StoredRow(id: row.id, value: try typed(50), recordedAt: row.recordedAt)
    let edit = try LogEntries(
      id: .generate(), entries: [Identified(try typed(55))], boundaries: [], replacing: [stale])
    await #expect(throws: CommandRefused.contentDiffers) {
      try await store.run(edit.run, at: later)
    }
    let delete = try LogEntries(id: .generate(), entries: [], boundaries: [], replacing: [row])
    _ = try await store.run(delete.run, at: later)
    let twice = try LogEntries(id: .generate(), entries: [], boundaries: [], replacing: [row])
    await #expect(throws: CommandRefused.contentDiffers) {
      try await store.run(twice.run, at: later)
    }
    #expect(try await live(store, tuesday).isEmpty)
  }

  /// A dictated entry changed stays dictated (F4) and the store takes it.
  @Test(arguments: StoreKind.allCases)
  func aDictatedEntryIsChangedAsDictated(kind: StoreKind) async throws {
    let store = try kind.make()
    let row = try await stored(try typed(source: .dictation), store)
    let new = Identified(try typed(20, source: .dictation, edited: true))
    let edit = try LogEntries(id: .generate(), entries: [new], boundaries: [], replacing: [row])
    #expect(try await store.run(edit.run, at: later) == .done)
    #expect(try await live(store, tuesday).map(\.value.source) == [.dictation])
    #expect(try await live(store, tuesday).map(\.value.edited) == [true])
  }

  /// The activity log keeps the command and its kind; an undo that finds its new row gone is
  /// refused as a whole, and the removed row stays removed.
  @Test(arguments: StoreKind.allCases)
  func anUndoWhoseNewRowIsGoneChangesNothing(kind: StoreKind) async throws {
    let store = try kind.make()
    let row = try await stored(try typed(30), store)
    let new = Identified(try typed(45, edited: true))
    let edit = try LogEntries(id: .generate(), entries: [new], boundaries: [], replacing: [row])
    _ = try await store.run(edit.run, at: later)
    let newRow = try #require(try await live(store, tuesday).first)
    let delete = try LogEntries(id: .generate(), entries: [], boundaries: [], replacing: [newRow])
    _ = try await store.run(delete.run, at: later)
    await #expect(throws: (any Error).self) { try await store.undo(edit.id, at: later) }
    #expect(try await live(store, tuesday).isEmpty)
    let log = try await store.commands(limit: 10)
    #expect(log.count == 3)
  }
}
