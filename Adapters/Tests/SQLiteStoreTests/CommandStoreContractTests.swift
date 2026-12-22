import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

/// The `Store` contract for commands (spec LT2b): every test runs against both stores. Invented
/// data only (CLAUDE.md rule 5).
@Suite struct CommandStoreContractTests {
  static let tokyo = TimeZone(identifier: "Asia/Tokyo")!
  let monday = LocalDay(year: 2031, month: 3, day: 3)!
  let tuesday = LocalDay(year: 2031, month: 3, day: 4)!
  let now = Date(timeIntervalSince1970: 1_930_000_000)
  var later: Date { now.addingTimeInterval(60) }
  let line = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)

  func typed(
    _ minutes: Int = 30, _ activity: String? = nil, unmapped: Bool = false
  ) throws -> TimeEntry {
    try TimeEntry.validated(
      day: tuesday, clock: nil, minutes: minutes, subject: unmapped ? .unmapped : .line(line),
      source: .manual, activity: activity)
  }

  func bed() throws -> DayBoundary {
    let at = Calendar.iso8601(in: Self.tokyo).date(
      from: DateComponents(year: 2031, month: 3, day: 4, hour: 23, minute: 10))!
    return try DayBoundary.validated(
      kind: .bed, at: at, timeZone: Self.tokyo, day: tuesday, source: .dictation)
  }

  func command(
    _ entries: [Identified<TimeEntry>], _ boundaries: [Identified<DayBoundary>] = [],
    id: CommandID = .generate()
  ) -> CommandRun {
    try! LogEntries(id: id, entries: entries, boundaries: boundaries).run
  }

  func logged(_ run: CommandRun, at: Date, undone: Date? = nil) -> CommandLogItem {
    .read(
      LoggedCommand(
        id: run.id, kind: run.kind, origin: run.origin, autonomy: run.autonomy, undo: run.undo,
        recordedAt: at, undoneAt: undone))
  }

  func entryIDs(_ store: any Store) async throws -> [TimeEntryID] {
    try await store.timeEntries(in: monday...tuesday).rows.map(\.id)
  }

  func boundaryIDs(_ store: any Store) async throws -> [DayBoundaryID] {
    try await store.dayBoundaries(in: monday...tuesday).rows.map(\.id)
  }

  @Test(arguments: StoreKind.allCases)
  func anUndoRemovesExactlyTheRowsItsCommandInserted(kind: StoreKind) async throws {
    let store = try kind.make()
    // Equal values of the same day, stored before and after: only ids tell the rows apart.
    let first = Identified(try typed())
    let firstBed = Identified(try bed())
    let last = Identified(try typed())
    try await store.apply(
      TimeChange(insertedEntries: [first], insertedBoundaries: [firstBed]), at: now)
    let run = command(
      [Identified(try typed()), Identified(try typed(45, "Woodwork", unmapped: true))],
      [Identified(try bed())])
    #expect(try await store.run(run, at: now) == .done)
    try await store.apply(TimeChange(insertedEntries: [last]), at: now)

    let stored = try await store.timeEntries(in: tuesday...tuesday)
    #expect(stored.problems.isEmpty)
    #expect(stored.rows.map(\.id) == [first.id] + run.entries.map(\.id) + [last.id])
    #expect(stored.rows.dropFirst().prefix(2).map(\.value) == run.entries.map(\.value))
    #expect(try await boundaryIDs(store) == [firstBed.id, run.boundaries[0].id])
    #expect(try await store.commands(limit: 10) == [logged(run, at: now)])

    #expect(try await store.undo(run.id, at: later) == .undone)
    #expect(try await entryIDs(store) == [first.id, last.id])
    #expect(try await boundaryIDs(store) == [firstBed.id])
    #expect(try await store.commands(limit: 10) == [logged(run, at: now, undone: later)])
  }

  @Test(arguments: StoreKind.allCases)
  func aRefusedCommandLeavesNoRowAndNoLog(kind: StoreKind) async throws {
    let store = try kind.make()
    let stored = Identified(try bed())
    try await store.apply(TimeChange(insertedBoundaries: [stored]), at: now)
    // The last row written is the one refused.
    let taken = command([Identified(try typed())], [Identified(try bed()), stored])
    await #expect(throws: CommandRefused.change(.idTaken)) {
      try await store.run(taken, at: later)
    }
    let twice = Identified(try typed())
    await #expect(throws: CommandRefused.change(.idTaken)) {
      try await store.run(command([twice, twice]), at: later)
    }
    #expect(try await entryIDs(store).isEmpty)
    #expect(try await boundaryIDs(store) == [stored.id])
    #expect(try await store.commands(limit: 10).isEmpty)
    // Nothing was kept, so the same command can run once its rows are right.
    let fixed = command(taken.entries, [taken.boundaries[0]], id: taken.id)
    #expect(try await store.run(fixed, at: later) == .done)
  }

  @Test(arguments: StoreKind.allCases)
  func theSameCommandIsStoredOnce(kind: StoreKind) async throws {
    let store = try kind.make()
    let run = command([Identified(try typed(30, "Scales"))], [Identified(try bed())])
    #expect(try await store.run(run, at: now) == .done)
    #expect(try await store.run(run, at: later) == .alreadyDone)
    #expect(try await entryIDs(store) == run.entries.map(\.id))
    #expect(try await store.commands(limit: 10) == [logged(run, at: now)])
  }

  /// The list was corrected after it was stored: never answered as if the correction were kept.
  @Test(arguments: StoreKind.allCases)
  func theSameIdsWithOtherValuesAreRefused(kind: StoreKind) async throws {
    let store = try kind.make()
    let row = Identified(try typed(30, "Scales"))
    let run = command([row], [Identified(try bed())])
    #expect(try await store.run(run, at: now) == .done)
    for value in [try typed(45, "Scales"), try typed(30, "Arpeggios"), try typed(30)] {
      let changed = command([Identified(value, id: row.id)], run.boundaries, id: run.id)
      await #expect(throws: CommandRefused.contentDiffers) {
        try await store.run(changed, at: later)
      }
    }
    let earlier = try DayBoundary.validated(
      kind: .bed, at: run.boundaries[0].value.at.addingTimeInterval(-600), timeZone: Self.tokyo,
      day: tuesday, source: .dictation)
    let moved = command([row], [Identified(earlier, id: run.boundaries[0].id)], id: run.id)
    await #expect(throws: CommandRefused.contentDiffers) {
      try await store.run(moved, at: later)
    }
    #expect(try await store.timeEntries(in: tuesday...tuesday).rows.map(\.value) == [row.value])
  }

  @Test(arguments: StoreKind.allCases)
  func anIdStoredWithOtherRowsIsTaken(kind: StoreKind) async throws {
    let store = try kind.make()
    let run = command([Identified(try typed())])
    #expect(try await store.run(run, at: now) == .done)
    for other in [
      command([Identified(try typed())], id: run.id),
      command(run.entries + [Identified(try typed())], id: run.id),
      command(run.entries, [Identified(try bed())], id: run.id),
    ] {
      await #expect(throws: CommandRefused.idTaken) { try await store.run(other, at: later) }
    }
    #expect(try await entryIDs(store) == run.entries.map(\.id))
  }

  @Test(arguments: StoreKind.allCases)
  func anUndoneCommandStaysUndone(kind: StoreKind) async throws {
    let store = try kind.make()
    let run = command([Identified(try typed())])
    #expect(try await store.run(run, at: now) == .done)
    #expect(try await store.undo(run.id, at: later) == .undone)
    #expect(try await store.undo(run.id, at: later.addingTimeInterval(60)) == .alreadyUndone)
    #expect(try await store.run(run, at: later.addingTimeInterval(120)) == .alreadyUndone)
    #expect(try await entryIDs(store).isEmpty)
    #expect(try await store.commands(limit: 10) == [logged(run, at: now, undone: later)])
    await #expect(throws: CommandRefused.notFound) {
      try await store.undo(.generate(), at: later)
    }
  }

  /// Storing an undone list again takes a new command id and new row ids.
  @Test(arguments: StoreKind.allCases)
  func anUndoneListIsStoredAgainUnderNewIds(kind: StoreKind) async throws {
    let store = try kind.make()
    let run = command([Identified(try typed(30, "Scales"))])
    #expect(try await store.run(run, at: now) == .done)
    #expect(try await store.undo(run.id, at: later) == .undone)
    await #expect(throws: CommandRefused.change(.idTaken)) {
      try await store.run(command(run.entries), at: later)
    }
    let again = command(run.entries.map { Identified($0.value) })
    #expect(try await store.run(again, at: later) == .done)
    #expect(try await entryIDs(store) == again.entries.map(\.id))
  }

  /// A second ⌘↩ while the first is still being written.
  @Test(arguments: StoreKind.allCases)
  func theSameCommandTwiceAtOnceIsStoredOnce(kind: StoreKind) async throws {
    let store = try kind.make()
    let run = command([Identified(try typed())])
    async let one = store.run(run, at: now)
    async let two = store.run(run, at: now)
    #expect(try await Set([one, two]) == [.done, .alreadyDone])
    #expect(try await entryIDs(store) == run.entries.map(\.id))
    #expect(try await store.commands(limit: 10) == [logged(run, at: now)])
  }

  /// Two undos at once: one of them undoes, the other finds it undone.
  @Test(arguments: StoreKind.allCases)
  func twoUndosAtOnceUndoOnce(kind: StoreKind) async throws {
    let store = try kind.make()
    let run = command([Identified(try typed())])
    #expect(try await store.run(run, at: now) == .done)
    async let one = store.undo(run.id, at: later)
    async let two = store.undo(run.id, at: later)
    #expect(try await Set([one, two]) == [.undone, .alreadyUndone])
  }

  @Test(arguments: StoreKind.allCases)
  func anUndoWithARowGoneChangesNothing(kind: StoreKind) async throws {
    let store = try kind.make()
    let run = command([Identified(try typed(10)), Identified(try typed(20))])
    #expect(try await store.run(run, at: now) == .done)
    try await store.apply(TimeChange(removedEntries: [run.entries[1].id]), at: later)
    await #expect(throws: CommandRefused.change(.notStored)) {
      try await store.undo(run.id, at: later)
    }
    #expect(try await entryIDs(store) == [run.entries[0].id])
    #expect(try await store.commands(limit: 10) == [logged(run, at: now)])
    await #expect(throws: CommandRefused.contentDiffers) { try await store.run(run, at: later) }
  }

  /// The order written, not the clock's: a clock set back does not hide the last command.
  @Test(arguments: StoreKind.allCases)
  func theLogListsTheLastCommandFirst(kind: StoreKind) async throws {
    let store = try kind.make()
    let runs = try (1...3).map { command([Identified(try typed($0))]) }
    for (run, at) in zip(runs, [later, now, now]) {
      #expect(try await store.run(run, at: at) == .done)
    }
    let all = [logged(runs[2], at: now), logged(runs[1], at: now), logged(runs[0], at: later)]
    #expect(try await store.commands(limit: .max) == all)
    #expect(try await store.commands(limit: 2) == Array(all.prefix(2)))
    #expect(try await store.commands(limit: 0) == Array(all.prefix(1)))
    #expect(try await store.commands(limit: -1) == Array(all.prefix(1)))
  }

  @Test(arguments: StoreKind.allCases)
  func theLogGivesAtMostTwoHundredCommands(kind: StoreKind) async throws {
    let store = try kind.make()
    let runs = try (0...200).map { _ in command([Identified(try typed())]) }
    for run in runs { _ = try await store.run(run, at: now) }
    let log = try await store.commands(limit: .max)
    #expect(log.count == 200)
    #expect(log.first == logged(runs[200], at: now))
    #expect(log.last == logged(runs[1], at: now))
  }

  /// The name's limits are Core's alone: what `validated` takes, both stores keep.
  @Test(arguments: StoreKind.allCases)
  func anActivitysNameReadsBack(kind: StoreKind) async throws {
    let store = try kind.make()
    let names = [
      " Re\u{301}sume\u{301} ", "👨\u{200D}👩\u{200D}👧 Park", String(repeating: "a", count: 200),
      String(repeating: "👩\u{200D}🌾", count: 66),
    ]
    let rows = try names.map { Identified(try typed(30, $0, unmapped: true)) }
    #expect(try await store.run(command(rows), at: now) == .done)
    let read = try await store.timeEntries(in: tuesday...tuesday).rows.map(\.value.activity)
    #expect(
      read.map { $0.map { Array($0.unicodeScalars) } }
        == rows.map { $0.value.activity.map { Array($0.unicodeScalars) } })
    #expect(read.first == "R\u{E9}sum\u{E9}")
  }

  /// LT2c: the store has two writers in one process. A command and its undo, between an
  /// import's read of the identity map and its commit, never move the version the commit checks
  /// (ADR-0002, the note of 2026-10-01; ADR-0011, amendment of 2026-12-22).
  @Test(arguments: StoreKind.allCases)
  func aCommandLeavesTheImportsVersionAlone(kind: StoreKind) async throws {
    let store = try kind.make()
    let read = try await store.identityMap()
    let run = command([Identified(try typed())])
    #expect(try await store.run(run, at: now) == .done)
    #expect(try await store.undo(run.id, at: later) == .undone)
    #expect(try await store.identityMap().version == read.version)
    try await store.commit(
      Workspace(timeZone: Self.tokyo), identities: read.map, expectedVersion: read.version,
      at: later, run: nil)
    #expect(try await store.identityMap().version == read.version + 1)
  }
}
