import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// U-17: the hours are not OmniFocus'. When the tasks are not read, the workbook and aTimeLogger's
/// exports are read alone, on the stored lines; a source not read changes nothing stored; and the
/// hours alone run on the import's single flight. Invented data: Demo's vault, whose lines hold
/// `violin`, and the workbook and aTimeLogger fakes of their own suites.
@Suite struct HoursAloneTests {
  typealias Book = ImportServiceWorkbookTests
  typealias Log = ImportServiceTimeLogTests
  static let start = Date(timeIntervalSince1970: 1_950_000_000)

  static let firstExport = TimeLogInput.read(
    mapping: Log.mapping(from: Log.day(2, 1)),
    snapshot: TimeLogSnapshot(exports: [[Log.scales(Log.day(3, 4))]]))
  static let secondExport = TimeLogInput.read(
    mapping: Log.mapping(from: Log.day(2, 1)),
    snapshot: TimeLogSnapshot(exports: [
      [Log.scales(Log.day(3, 4)), Log.scales(Log.day(3, 5), minutes: 40)]
    ]))

  /// A service over both hours' sources, a vault that counts its reads and the given store.
  struct Setup {
    let tasks = GatedTaskProvider(open: true)
    let vault = CountingVault()
    let time = SettableClock(HoursAloneTests.start)
    let store: any Store
    let workbook = FakeWorkbook(
      stamps: Book.stamps, input: .read(mapping: Book.mapping, snapshot: Book.snapshot()))
    let timeLog = FakeTimeLog(stamps: Log.stamps(1), input: HoursAloneTests.firstExport)
    let service: ImportService

    init(store: any Store = InMemoryStore()) {
      self.store = store
      service = ImportService(
        tasks: tasks, notes: vault, store: store, importer: Importer(metaTagGroups: []),
        vaultTimeZone: { TestWorld.timeZone }, workbook: workbook, timeLog: timeLog,
        clock: time.clock)
    }

    /// New hours in both sources: 45 minutes in place of 20 on 2 June, and a second record.
    func newHours() async {
      await workbook.set(stamps: WorkbookStamps(workbook: Book.stamp(3), mapping: Book.stamp(2)))
      await workbook.set(input: .read(mapping: Book.mapping, snapshot: Book.snapshot(minutes: 45)))
      await timeLog.set(stamps: Log.stamps(2))
      await timeLog.set(input: HoursAloneTests.secondExport)
    }

    func entries() async throws -> [StoredRow<TimeEntry>] {
      try await store.timeEntries(in: Log.day(1, 1)...Log.day(12, 31)).rows
    }

    /// The stored line the hours map to.
    func violin() async throws -> LineID {
      try #require(try await store.workspace().lines.first { $0.key == "violin" }).id
    }

    func reads() async -> [Int] {
      [await workbook.reads, await timeLog.reads]
    }
  }

  /// Demo's vault, counting its reads.
  actor CountingVault: NoteProvider {
    private(set) var reads = 0

    func vault(timeZone: TimeZone) async -> VaultSnapshot {
      reads += 1
      return await DemoVault().vault(timeZone: timeZone)
    }
  }

  @Test func aFailedImportAfterACommitReadsTheHoursOnTheStoredLines() async throws {
    let setup = Setup()
    try await setup.service.run(ImportRequest(trigger: .manual))
    let version = try await setup.store.identityMap().version
    await setup.newHours()
    await setup.tasks.setFailing(true)
    setup.time.advance(by: .seconds(60))
    await #expect(throws: GatedTaskProvider.Unreadable.self) {
      try await setup.service.run(ImportRequest(trigger: .manual))
    }
    #expect(await setup.reads() == [2, 2])
    let violin = try await setup.violin()
    let entries = try await setup.entries().map(\.value)
    #expect(entries.map(\.minutes).sorted() == [30, 30, 40, 45])
    #expect(entries.allSatisfy { $0.subject == .line(violin) })
    #expect(try await setup.store.identityMap().version == version)
    #expect(try await setup.store.lastImportAttempt()?.outcome == .failed(.other))
    let read = try #require(await setup.service.hoursRead)
    #expect(read.startedAt == Self.start.addingTimeInterval(60))
    #expect(!read.committed)
    #expect(read.changed)
    #expect(await !setup.service.hoursStoreUnreadable)
  }

  @Test func withNothingCommittedNothingIsReadAlone() async throws {
    let setup = Setup()
    await setup.tasks.setFailing(true)
    await #expect(throws: GatedTaskProvider.Unreadable.self) {
      try await setup.service.run(ImportRequest(trigger: .manual))
    }
    await #expect(throws: NothingCommitted.self) {
      try await setup.service.run(ImportRequest(trigger: .timer), hoursOnly: true)
    }
    #expect(await setup.reads() == [0, 0])
    #expect(await setup.service.hoursRead == nil)
    #expect(try await !setup.service.holdsCommittedWorkspace())
  }

  @Test func anHoursRunReadsTheHoursAndLeavesTheTasksAndTheVault() async throws {
    let setup = Setup()
    try await setup.service.run(ImportRequest(trigger: .manual))
    #expect(try await setup.service.holdsCommittedWorkspace())
    let version = try await setup.store.identityMap().version
    let committed = try await setup.store.lastCommittedImport()
    let attempt = try await setup.store.lastImportAttempt()
    await setup.newHours()
    setup.time.advance(by: .seconds(60))
    let workspace = try await setup.service.run(
      ImportRequest(trigger: .launch), hoursOnly: true)
    #expect(await setup.tasks.calls == 1)
    #expect(await setup.vault.reads == 1)
    #expect(try await setup.store.identityMap().version == version)
    #expect(try await setup.store.lastCommittedImport() == committed)
    #expect(try await setup.store.lastImportAttempt() == attempt)
    let stored = try await setup.store.workspace()
    #expect(workspace.lines.map(\.id) == stored.lines.map(\.id))
    #expect(workspace.tasks.map(\.id) == stored.tasks.map(\.id))
    #expect(try await setup.entries().map(\.value.minutes).sorted() == [30, 30, 40, 45])
    let read = try #require(await setup.service.hoursRead)
    #expect(read.startedAt == Self.start.addingTimeInterval(60))
    #expect(!read.committed)
    #expect(read.changed)
  }

  /// The decisions' test 3: the stored lines give the key the committed lines gave.
  @Test func anHoursRunAfterACommitWithNothingChangedReadsNeitherSource() async throws {
    let setup = Setup()
    try await setup.service.run(ImportRequest(trigger: .manual))
    #expect(await setup.reads() == [1, 1])
    try await setup.service.run(ImportRequest(trigger: .timer), hoursOnly: true)
    #expect(await setup.reads() == [1, 1])
    #expect(await setup.tasks.calls == 1)
    let read = try #require(await setup.service.hoursRead)
    #expect(!read.committed)
    #expect(!read.changed)
  }

  /// PR #141 round 1: a new export alone, the case the slice is for, is a change; so is a new
  /// workbook alone. The count of storing passes moves with each, and not with a pass that found
  /// nothing new.
  @Test func eitherSourceAloneIsAChangeAndIsCounted() async throws {
    let setup = Setup()
    try await setup.service.run(ImportRequest(trigger: .manual))
    #expect(await setup.service.hoursState.changes == 1)
    await setup.timeLog.set(stamps: Log.stamps(2))
    await setup.timeLog.set(input: Self.secondExport)
    try await setup.service.run(ImportRequest(trigger: .manual), hoursOnly: true)
    #expect(await setup.reads() == [1, 2])
    #expect(await setup.service.hoursRead?.changed == true)
    #expect(await setup.service.hoursState.changes == 2)
    await setup.workbook.set(
      stamps: WorkbookStamps(workbook: Book.stamp(3), mapping: Book.stamp(2)))
    await setup.workbook.set(
      input: .read(mapping: Book.mapping, snapshot: Book.snapshot(minutes: 45)))
    try await setup.service.run(ImportRequest(trigger: .manual), hoursOnly: true)
    #expect(await setup.reads() == [2, 2])
    #expect(await setup.service.hoursRead?.changed == true)
    #expect(await setup.service.hoursState.changes == 3)
    try await setup.service.run(ImportRequest(trigger: .timer), hoursOnly: true)
    #expect(await setup.service.hoursRead?.changed == false)
    let state = await setup.service.hoursState
    #expect(state.changes == 3)
    #expect(state.read == (await setup.service.hoursRead))
    #expect(state.workbook == (await setup.service.workbookStatus))
    #expect(state.timeLog == (await setup.service.timeLogStatus))
    #expect(!state.storeUnreadable)
  }

  /// PR #141 round 1: a failed import's row is written before its hours are read, so the row ends
  /// when the import did. Every workbook read here takes 30 s on the test clock.
  @Test func aFailedImportsRowEndsBeforeItsHoursAreRead() async throws {
    let time = SettableClock(Self.start)
    let tasks = GatedTaskProvider(open: true)
    let workbook = FakeWorkbook(
      stamps: Book.stamps, input: .read(mapping: Book.mapping, snapshot: Book.snapshot()),
      onRead: { time.advance(by: .seconds(30)) })
    let store = InMemoryStore()
    let service = ImportService(
      tasks: tasks, notes: DemoVault(), store: store, importer: Importer(metaTagGroups: []),
      vaultTimeZone: { TestWorld.timeZone }, workbook: workbook, clock: time.clock)
    try await service.run(ImportRequest(trigger: .manual))
    await workbook.set(stamps: WorkbookStamps(workbook: Book.stamp(3), mapping: Book.stamp(2)))
    await tasks.setFailing(true)
    time.advance(by: .seconds(60))
    let failedAt = Self.start.addingTimeInterval(90)
    await #expect(throws: GatedTaskProvider.Unreadable.self) {
      try await service.run(ImportRequest(trigger: .manual))
    }
    #expect(try await store.lastImportAttempt()?.finishedAt == failedAt)
    #expect(await service.hoursRead?.finishedAt == failedAt.addingTimeInterval(30))
  }

  /// PR #141 round 1, the owner's decision 1: the hours count as updated from a pass that read a
  /// source or found it as stored, never from one whose sources were all refused or not chosen.
  @Test func theHoursAreUpdatedOnlyByAPassThatReadASource() async throws {
    let setup = Setup()
    try await setup.service.run(ImportRequest(trigger: .manual))
    let committed = try #require(await setup.service.hoursUpdated)
    #expect(committed.committed)
    // Found as stored: the stamps and the lines are those recorded.
    setup.time.advance(by: .seconds(60))
    try await setup.service.run(ImportRequest(trigger: .timer), hoursOnly: true)
    let found = try #require(await setup.service.hoursUpdated)
    #expect(!found.committed)
    #expect(found.startedAt == Self.start.addingTimeInterval(60))
    // Both sources refused: the pass ends, the hours stay updated as before.
    await setup.workbook.set(
      stamps: WorkbookStamps(workbook: Book.stamp(3), mapping: Book.stamp(2)))
    await setup.workbook.set(input: .unavailable(.workbook(.permissionDenied)))
    await setup.timeLog.set(stamps: Log.stamps(2))
    await setup.timeLog.set(input: .unavailable(.folderMissing))
    setup.time.advance(by: .seconds(60))
    try await setup.service.run(ImportRequest(trigger: .manual), hoursOnly: true)
    #expect(await setup.service.hoursRead?.startedAt == Self.start.addingTimeInterval(120))
    #expect(await setup.service.hoursUpdated == found)
    #expect(await setup.service.hoursState.updated == found)
    // One source read again is enough.
    await setup.timeLog.set(input: Self.secondExport)
    try await setup.service.run(ImportRequest(trigger: .manual), hoursOnly: true)
    #expect(await setup.service.hoursUpdated == (await setup.service.hoursRead))
  }

  /// With no source at all (none chosen), a pass never updates the hours.
  @Test func withNoSourceThePassUpdatesNothing() async throws {
    let store = InMemoryStore()
    let service = ImportService(
      tasks: GatedTaskProvider(open: true), notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: []), vaultTimeZone: { TestWorld.timeZone },
      workbook: nil, clock: .frozen(at: Self.start))
    try await service.run(ImportRequest(trigger: .manual))
    try await service.run(ImportRequest(trigger: .manual), hoursOnly: true)
    #expect(await service.hoursRead != nil)
    #expect(await service.hoursUpdated == nil)
  }

  @Test func aSourceNotReadChangesNothingStored() async throws {
    let setup = Setup()
    try await setup.service.run(ImportRequest(trigger: .manual))
    let before = try await setup.entries()
    #expect(before.count == 3)
    await setup.workbook.set(
      stamps: WorkbookStamps(workbook: Book.stamp(3), mapping: Book.stamp(2)))
    await setup.workbook.set(input: .unavailable(.workbook(.permissionDenied)))
    await setup.timeLog.set(stamps: Log.stamps(2))
    await setup.timeLog.set(input: .unavailable(.folderMissing))
    try await setup.service.run(ImportRequest(trigger: .manual), hoursOnly: true)
    #expect(await setup.reads() == [2, 2])
    #expect(try await setup.entries() == before)
    #expect(await setup.service.workbookStatus == .unavailable(.workbook(.permissionDenied)))
    #expect(await setup.service.timeLogStatus == .unavailable(.folderMissing))
    #expect(await setup.service.hoursRead?.changed == false)
  }

  /// Critic 2: a store that cannot be read is recorded, whether an hours run or a failed import
  /// met it, and the hours stay as they were; the next pass clears it.
  @Test func aStoreThatCannotBeReadIsRecordedAndReadsNothing() async throws {
    let store = UnreadableStore()
    let setup = Setup(store: store)
    try await setup.service.run(ImportRequest(trigger: .manual))
    let first = try #require(await setup.service.hoursRead)
    await setup.newHours()
    await store.setUnreadable(true)
    await #expect(throws: UnreadableStore.Unreadable.self) {
      try await setup.service.run(ImportRequest(trigger: .manual), hoursOnly: true)
    }
    #expect(await setup.service.hoursStoreUnreadable)
    #expect(await setup.service.hoursRead == first)
    #expect(await setup.reads() == [1, 1])

    await store.setUnreadable(false)
    try await setup.service.run(ImportRequest(trigger: .manual), hoursOnly: true)
    #expect(await !setup.service.hoursStoreUnreadable)
    #expect(await setup.reads() == [2, 2])

    await store.setUnreadable(true)
    await #expect(throws: UnreadableStore.Unreadable.self) {
      try await setup.service.run(ImportRequest(trigger: .manual))
    }
    #expect(await setup.service.hoursStoreUnreadable)
  }

  @Test func anHoursRunAskedForDuringAnImportWaitsForIt() async throws {
    let setup = Setup()
    await setup.tasks.close()
    let full = Task { try await setup.service.run(ImportRequest(trigger: .manual)) }
    await eventually { await setup.tasks.calls == 1 }
    let hours = Task {
      try await setup.service.run(ImportRequest(trigger: .launch), hoursOnly: true)
    }
    await eventually { await setup.service.followUpRequests == 1 }
    #expect(await setup.reads() == [0, 0])
    await setup.tasks.open()
    _ = try await full.value
    _ = try await hours.value
    #expect(await setup.tasks.calls == 1)
    #expect(try await setup.store.identityMap().version == 1)
    #expect(await setup.service.hoursRead?.committed == false)
  }

  @Test func aFullRequestJoiningAnHoursFollowUpMakesItFull() async throws {
    let setup = Setup()
    await setup.tasks.close()
    let first = Task { try await setup.service.run(ImportRequest(trigger: .manual)) }
    await eventually { await setup.tasks.calls == 1 }
    let hours = Task {
      try await setup.service.run(ImportRequest(trigger: .timer), hoursOnly: true)
    }
    await eventually { await setup.service.followUpRequests == 1 }
    let full = Task { try await setup.service.run(ImportRequest(trigger: .manual)) }
    await eventually { await setup.service.followUpRequests == 2 }
    await setup.tasks.open()
    for task in [first, hours, full] { _ = try await task.value }
    #expect(await setup.tasks.calls == 2)
    #expect(try await setup.store.identityMap().version == 2)
    #expect(await setup.service.hoursRead?.committed == true)
  }

  @Test func anHoursRequestJoiningAFullFollowUpAddsNoRun() async throws {
    let setup = Setup()
    await setup.tasks.close()
    let first = Task { try await setup.service.run(ImportRequest(trigger: .manual)) }
    await eventually { await setup.tasks.calls == 1 }
    let full = Task { try await setup.service.run(ImportRequest(trigger: .manual)) }
    await eventually { await setup.service.followUpRequests == 1 }
    let hours = Task {
      try await setup.service.run(ImportRequest(trigger: .timer), hoursOnly: true)
    }
    await eventually { await setup.service.followUpRequests == 2 }
    await setup.tasks.open()
    for task in [first, full, hours] { _ = try await task.value }
    #expect(await setup.tasks.calls == 2)
    #expect(try await setup.store.identityMap().version == 2)
    #expect(await setup.service.hoursRead?.committed == true)
  }
}

/// An `InMemoryStore` whose reads of the identity map and the workspace throw while the test says
/// so; every write goes through.
actor UnreadableStore: Store {
  struct Unreadable: Error {}

  private let inner = InMemoryStore()
  private var unreadable = false

  func setUnreadable(_ value: Bool) { unreadable = value }

  func identityMap() async throws -> VersionedIdentityMap {
    if unreadable { throw Unreadable() }
    return await inner.identityMap()
  }
  func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) async throws {
    try await inner.commit(
      workspace, identities: identities, expectedVersion: expectedVersion, at: now, run: run)
  }
  func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) async throws {
    await inner.recordFailure(run, kind)
  }
  func lastCommittedImport() async throws -> ImportRun? { await inner.lastCommittedImport() }
  func lastImportAttempt() async throws -> ImportRun? { await inner.lastImportAttempt() }
  func workspace() async throws -> Workspace {
    if unreadable { throw Unreadable() }
    return await inner.workspace()
  }
  func stored() async throws -> StoredWorkspace { await inner.stored() }
  func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry> {
    await inner.timeEntries(in: days)
  }
  func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary> {
    await inner.dayBoundaries(in: days)
  }
  func apply(_ change: TimeChange, at now: Date) async throws {
    try await inner.apply(change, at: now)
  }
  func run(_ command: CommandRun, at now: Date) async throws -> CommandOutcome {
    try await inner.run(command, at: now)
  }
  func undo(_ id: CommandID, at now: Date) async throws -> CommandOutcome {
    try await inner.undo(id, at: now)
  }
  func commands(limit: Int) async throws -> [CommandLogItem] {
    await inner.commands(limit: limit)
  }
}
