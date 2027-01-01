import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// The aTimeLogger step of `ImportService` (spec AT): it reads when a stamp or the lines changed,
/// records what it read only after the store took it, and clears the days before a cutover that
/// moved later. Invented data; Riga's zone.
@Suite struct ImportServiceTimeLogTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  static let violin = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)
  static let lines: [LineKey: LineID] = ["violin": violin]
  static let now = Date(timeIntervalSince1970: 1_950_000_000)

  static func day(_ month: Int, _ day: Int) -> LocalDay {
    LocalDay(year: 2031, month: month, day: day)!
  }

  static func mapping(from: LocalDay) -> TimeLogMapping {
    try! TimeLogMapping.validated(
      from: from, timeZone: riga,
      rules: [TimeLogRule(activity: "Scales", target: .line("violin"), also: [], background: false)]
    )
  }

  static func scales(_ day: LocalDay, minutes: Int = 30) -> TimeLogRecord {
    TimeLogRecord(
      activity: "Scales", duration: minutes, from: WallMinute(day: day, hour: 9, minute: 0)!,
      to: WallMinute(day: day, hour: 9, minute: minutes)!)
  }

  static func stamps(_ n: Int64) -> TimeLogStamps {
    TimeLogStamps(
      exports: [FileStamp(modifiedNanoseconds: n, size: 100, inode: 7)],
      mapping: FileStamp(modifiedNanoseconds: 1, size: 10, inode: 8))
  }

  func service(_ source: FakeTimeLog, store: any Store) -> ImportService {
    ImportService(
      tasks: GatedTaskProvider(open: true), notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: []), vaultTimeZone: { TestWorld.timeZone },
      workbook: nil, timeLog: source, clock: .frozen(at: Self.now))
  }

  func stored(_ store: any Store) async throws -> [TimeEntry] {
    try await store.timeEntries(in: Self.day(1, 1)...Self.day(12, 31)).rows.map(\.value)
  }

  @Test func itReadsOnceWhileNothingChanges() async throws {
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)),
        snapshot: TimeLogSnapshot(records: [[Self.scales(Self.day(3, 4))]])))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    await service.importTimeLog(lines: Self.lines)
    #expect(await source.reads == 1)
    #expect(try await stored(store).map(\.minutes) == [30])
    var counts = TimeLogStoreCounts()
    counts.inserted = 1
    counts.exports = 1
    #expect(await service.timeLogStatus == .stored(counts))
  }

  /// Plan test 9's rule in Core: a second read of the same export stores nothing new.
  @Test func aSecondReadOfTheSameExportChangesNothing() async throws {
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)),
        snapshot: TimeLogSnapshot(records: [[Self.scales(Self.day(3, 4))]])))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    await source.set(stamps: Self.stamps(2))
    await service.importTimeLog(lines: Self.lines)
    #expect(await source.reads == 2)
    var counts = TimeLogStoreCounts()
    counts.unchanged = 1
    counts.exports = 1
    #expect(await service.timeLogStatus == .stored(counts))
  }

  /// PR #113 round 1 (owner, fix b): the removed count is the last read's. An import that finds
  /// the exports unchanged does not read them and keeps it; the next read replaces it.
  @Test func theRemovedCountLastsUntilTheNextRead() async throws {
    let mapping = Self.mapping(from: Self.day(2, 1))
    let moved = TimeLogRecord(
      activity: "Scales", duration: 20, from: WallMinute(day: Self.day(3, 4), hour: 10, minute: 0)!,
      to: WallMinute(day: Self.day(3, 4), hour: 10, minute: 20)!)
    let two = [Self.scales(Self.day(3, 4)), moved]
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(mapping: mapping, snapshot: TimeLogSnapshot(records: [[two[0]]])))
    let service = service(source, store: InMemoryStore())
    await service.importTimeLog(lines: Self.lines)
    await source.set(stamps: Self.stamps(2))
    await source.set(input: .read(mapping: mapping, snapshot: TimeLogSnapshot(records: [[two[1]]])))
    await service.importTimeLog(lines: Self.lines)
    func removed() async -> Int? {
      if case .stored(let counts) = await service.timeLogStatus { counts.removed } else { nil }
    }
    #expect(await removed() == 1)
    await service.importTimeLog(lines: Self.lines)
    #expect(await removed() == 1)
    await source.set(stamps: Self.stamps(3))
    await service.importTimeLog(lines: Self.lines)
    #expect(await removed() == 0)
  }

  /// Plan test 13 through the step: a trial in January, then `from` moved to February.
  @Test func fromMovedLaterClearsTheDaysBeforeIt() async throws {
    let export = [Self.scales(Self.day(1, 20)), Self.scales(Self.day(3, 4))]
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(1, 1)), snapshot: TimeLogSnapshot(records: [export])))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    #expect(try await stored(store).count == 2)
    await source.set(stamps: Self.stamps(2))
    await source.set(
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)), snapshot: TimeLogSnapshot(records: [export])))
    await service.importTimeLog(lines: Self.lines)
    #expect(try await stored(store).map(\.day) == [Self.day(3, 4)])
  }

  @Test func anUnreadExportIsCountedAndClearsNothing() async throws {
    let export = [Self.scales(Self.day(1, 20))]
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(1, 1)), snapshot: TimeLogSnapshot(records: [export])))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    await source.set(stamps: Self.stamps(2))
    await source.set(
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)),
        snapshot: TimeLogSnapshot(records: [], unread: [.notDownloaded: 1])))
    await service.importTimeLog(lines: Self.lines)
    #expect(try await stored(store).count == 1)
    var counts = TimeLogStoreCounts()
    counts.notRead = 1
    #expect(await service.timeLogStatus == .stored(counts))
    // PR #113 round 1: once every export is read, the same `from` clears the days before it.
    await source.set(stamps: Self.stamps(3))
    await source.set(
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)), snapshot: TimeLogSnapshot(records: [export])))
    await service.importTimeLog(lines: Self.lines)
    #expect(try await stored(store).isEmpty)
  }

  /// PR #113 round 1: a day before `from` with a row that does not read keeps the cutover not
  /// cleared, so a later import looks at it again.
  @Test func aDayLeftAloneBeforeFromIsLookedAtAgain() async throws {
    let input = TimeLogInput.read(
      mapping: Self.mapping(from: Self.day(2, 1)),
      snapshot: TimeLogSnapshot(records: [[Self.scales(Self.day(3, 4))]]))
    let store = HeldBeforeStore()
    let source = FakeTimeLog(stamps: Self.stamps(1), input: input)
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    await source.set(stamps: Self.stamps(2))
    await service.importTimeLog(lines: Self.lines)
    #expect(await store.readsBefore == 2)
  }

  /// TD: only a step that stored a whole read sets the exports' times; every other keeps them.
  @Test func onlyAStoredWholeReadSetsTheExportsTimes() async throws {
    let mapping = Self.mapping(from: Self.day(2, 1))
    let first = TimeLogFile(
      modified: Self.now.addingTimeInterval(-7200), records: [Self.scales(Self.day(3, 4))])
    let second = TimeLogFile(
      modified: Self.now.addingTimeInterval(-3600), records: [Self.scales(Self.day(3, 5))])
    func input(_ exports: [TimeLogFile], unread: [TimeLogUnread: Int] = [:]) -> TimeLogInput {
      .read(mapping: mapping, snapshot: TimeLogSnapshot(exports: exports, unread: unread))
    }
    let store = RefusingStore()
    let source = FakeTimeLog(stamps: Self.stamps(1), input: input([first]))
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    #expect(await service.timeLogStatus == .notStored)
    #expect(await service.timeLogDays == nil)
    await store.accept()
    await service.importTimeLog(lines: Self.lines)
    let kept = try #require(await service.timeLogDays)
    #expect(kept.newest == first.modified && kept.lastDay == Self.day(3, 4))
    #expect(kept.days == [Self.day(3, 4): first.modified])
    #expect(await service.hoursState.timeLogDays == kept)
    // A read with an export unread sets nothing; equal stamps then read nothing.
    await source.set(stamps: Self.stamps(2))
    await source.set(input: input([second, first], unread: [.notDownloaded: 1]))
    await service.importTimeLog(lines: Self.lines)
    await service.importTimeLog(lines: Self.lines)
    #expect(await source.reads == 3)
    #expect(await service.timeLogDays == kept)
    await source.set(stamps: nil)
    await source.set(input: .unavailable(.folderMissing))
    await service.importTimeLog(lines: Self.lines)
    #expect(await service.timeLogDays == kept)
    await source.set(stamps: Self.stamps(3))
    await source.set(input: input([second, first]))
    await service.importTimeLog(lines: Self.lines)
    let read = try #require(await service.timeLogDays)
    #expect(read.newest == second.modified && read.lastDay == Self.day(3, 5))
    #expect(read.days == [Self.day(3, 4): first.modified, Self.day(3, 5): second.modified])
  }

  @Test func anUnavailableFolderForgetsTheKeySoTheSameExportIsReadAgain() async throws {
    let input = TimeLogInput.read(
      mapping: Self.mapping(from: Self.day(2, 1)),
      snapshot: TimeLogSnapshot(records: [[Self.scales(Self.day(3, 4))]]))
    let source = FakeTimeLog(stamps: Self.stamps(1), input: input)
    let service = service(source, store: InMemoryStore())
    await service.importTimeLog(lines: Self.lines)
    await source.set(input: .unavailable(.folderMissing))
    await source.set(stamps: nil)
    await service.importTimeLog(lines: Self.lines)
    #expect(await service.timeLogStatus == .unavailable(.folderMissing))
    await source.set(stamps: Self.stamps(1))
    await source.set(input: input)
    await service.importTimeLog(lines: Self.lines)
    #expect(await source.reads == 3)
  }

  /// PR #113 round 1: the step gets the budget note's lines from the import, and runs after the
  /// workbook's.
  @Test func theStepRunsAfterTheWorkbookWithTheImportsLines() async throws {
    let store = InMemoryStore()
    let order = Order()
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)),
        snapshot: TimeLogSnapshot(records: [[Self.scales(Self.day(3, 4))]])),
      onRead: { await order.add("timeLog") })
    let workbook = FakeWorkbook(
      stamps: ImportServiceWorkbookTests.stamps,
      input: .read(
        mapping: ImportServiceWorkbookTests.mapping,
        snapshot: ImportServiceWorkbookTests.snapshot()),
      onRead: { await order.add("workbook") })
    let service = ImportService(
      tasks: GatedTaskProvider(open: true), notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: []), vaultTimeZone: { TestWorld.timeZone },
      workbook: workbook, timeLog: source, clock: .frozen(at: Self.now))
    let workspace = try await service.run(ImportRequest(trigger: .manual))
    let violin = try #require(workspace.lines.first { $0.key == "violin" })
    let entries = try await stored(store).filter { $0.source == .atimelogger }
    #expect(entries.map(\.subject) == [.line(violin.id)])
    #expect(await order.names == ["workbook", "timeLog"])
    guard case .stored(let counts) = await service.timeLogStatus else {
      Issue.record("not stored")
      return
    }
    #expect(counts.unknownLineDays == 0)
  }
}

actor Order {
  private(set) var names: [String] = []
  func add(_ name: String) { names.append(name) }
}

/// The in-memory store, except that every read of days before 2031-02-01 also holds a row that
/// does not read, on 2031-01-15; it counts those reads.
actor HeldBeforeStore: Store {
  let base = InMemoryStore()
  private(set) var readsBefore = 0
  static let cutover = LocalDay(year: 2031, month: 2, day: 1)!

  func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry> {
    let rows = try await base.timeEntries(in: days)
    guard days.upperBound < Self.cutover else { return rows }
    readsBefore += 1
    let broken = UnreadableRow<TimeEntry>(
      id: .generate(), day: LocalDay(year: 2031, month: 1, day: 15),
      problem: .unreadable(column: "time_entry.source"))
    return TimeRows(rows: rows.rows, problems: rows.problems + [broken])
  }

  func identityMap() async throws -> VersionedIdentityMap { try await base.identityMap() }
  func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) async throws {
    try await base.commit(
      workspace, identities: identities, expectedVersion: expectedVersion, at: now, run: run)
  }
  func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) async throws {
    try await base.recordFailure(run, kind)
  }
  func lastCommittedImport() async throws -> ImportRun? { try await base.lastCommittedImport() }
  func lastImportAttempt() async throws -> ImportRun? { try await base.lastImportAttempt() }
  func workspace() async throws -> Workspace { try await base.workspace() }
  func stored() async throws -> StoredWorkspace { try await base.stored() }
  func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary> {
    try await base.dayBoundaries(in: days)
  }
  func apply(_ change: TimeChange, at now: Date) async throws {
    try await base.apply(change, at: now)
  }
  func run(_ command: CommandRun, at now: Date) async throws -> CommandOutcome {
    try await base.run(command, at: now)
  }
  func undo(_ id: CommandID, at now: Date) async throws -> CommandOutcome {
    try await base.undo(id, at: now)
  }
  func commands(limit: Int) async throws -> [CommandLogItem] {
    try await base.commands(limit: limit)
  }
}

actor FakeTimeLog: TimeLogSource {
  private var currentStamps: TimeLogStamps?
  private var input: TimeLogInput
  private let onRead: (@Sendable () async -> Void)?
  private(set) var reads = 0

  init(
    stamps: TimeLogStamps?, input: TimeLogInput, onRead: (@Sendable () async -> Void)? = nil
  ) {
    currentStamps = stamps
    self.input = input
    self.onRead = onRead
  }

  func set(stamps: TimeLogStamps?) { currentStamps = stamps }
  func set(input: TimeLogInput) { self.input = input }

  func stamps() -> TimeLogStamps? { currentStamps }

  func read() async -> TimeLogInput {
    reads += 1
    if let onRead { await onRead() }
    return input
  }
}
