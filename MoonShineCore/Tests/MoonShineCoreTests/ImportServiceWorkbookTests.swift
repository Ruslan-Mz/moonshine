import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// The workbook step of `ImportService` (spec X4): it reads when either file's stamp or the lines
/// changed, records what it read only after the store took it, and never fails the task import.
/// Invented data.
@Suite struct ImportServiceWorkbookTests {
  static let june = CalendarMonth(year: 2031, month: 6)!
  static let violin = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)
  static let lines: [LineKey: LineID] = ["violin": violin]
  static let now = Date(timeIntervalSince1970: 1_950_000_000)

  static let mapping = try! WorkbookMapping.validated(
    markers: WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: ["SIGNALS"]),
    versions: [
      WorkbookMappingVersion(
        from: CalendarMonth(year: 2031, month: 1)!,
        groups: [WorkbookGroupRule(group: "🎻 Music", target: .line("violin"))], items: [])
    ])

  /// June: one group with one item, 30 minutes on the 1st and `minutes` on the 2nd.
  static func snapshot(minutes: Int = 20) -> WorkbookSnapshot {
    .read([
      WorkbookMonth(
        month: june,
        read: .success([
          WorkbookRow(number: 1, label: "🎻 Music", days: [:]),
          WorkbookRow(
            number: 2, label: "  Scales", days: [1: .minutes(30), 2: .minutes(minutes)]),
        ]))
    ])
  }

  static func stamp(_ n: Int64) -> FileStamp {
    FileStamp(modifiedNanoseconds: n, size: 100 + n, inode: 7)
  }

  static let stamps = WorkbookStamps(workbook: stamp(1), mapping: stamp(2))

  func service(_ source: FakeWorkbook, store: any Store = InMemoryStore()) -> ImportService {
    ImportService(
      tasks: GatedTaskProvider(open: true), notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: []), vaultTimeZone: { TestWorld.timeZone },
      workbook: source, clock: .frozen(at: Self.now))
  }

  func juneEntries(_ store: any Store) async throws -> [TimeEntry] {
    let days = Self.june.days.first!...Self.june.days.last!
    return try await store.timeEntries(in: days).rows.map(\.value)
  }

  @Test func itReadsOnceWhileNothingChanges() async throws {
    let source = FakeWorkbook(
      stamps: Self.stamps, input: .read(mapping: Self.mapping, snapshot: Self.snapshot()))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importWorkbook(lines: Self.lines)
    await service.importWorkbook(lines: Self.lines)
    #expect(await source.reads == 1)
    #expect(try await juneEntries(store).map(\.minutes) == [30, 20])
    var counts = WorkbookStoreCounts()
    counts.inserted = 2
    #expect(await service.workbookStatus == .stored(counts))
  }

  @Test func itReadsAgainWhenEitherStampChanges() async throws {
    let source = FakeWorkbook(
      stamps: Self.stamps, input: .read(mapping: Self.mapping, snapshot: Self.snapshot()))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importWorkbook(lines: Self.lines)
    await source.set(stamps: WorkbookStamps(workbook: Self.stamp(3), mapping: Self.stamp(2)))
    await source.set(input: .read(mapping: Self.mapping, snapshot: Self.snapshot(minutes: 45)))
    await service.importWorkbook(lines: Self.lines)
    #expect(await source.reads == 2)
    #expect(try await juneEntries(store).map(\.minutes).sorted() == [30, 45])
    await source.set(stamps: WorkbookStamps(workbook: Self.stamp(3), mapping: Self.stamp(4)))
    await service.importWorkbook(lines: Self.lines)
    #expect(await source.reads == 3)
  }

  @Test func itReadsAgainWhenTheLinesChange() async throws {
    let source = FakeWorkbook(
      stamps: Self.stamps, input: .read(mapping: Self.mapping, snapshot: Self.snapshot()))
    let store = InMemoryStore()
    let service = service(source, store: store)
    // Without its line the month is not clean: nothing is stored yet.
    await service.importWorkbook(lines: [:])
    #expect(try await juneEntries(store).isEmpty)
    await service.importWorkbook(lines: Self.lines)
    #expect(await source.reads == 2)
    #expect(try await juneEntries(store).count == 2)
  }

  @Test func aMissingStampAlwaysReads() async throws {
    let source = FakeWorkbook(
      stamps: WorkbookStamps(workbook: nil, mapping: Self.stamp(2)),
      input: .read(mapping: Self.mapping, snapshot: Self.snapshot()))
    let service = service(source)
    await service.importWorkbook(lines: Self.lines)
    await service.importWorkbook(lines: Self.lines)
    #expect(await source.reads == 2)
  }

  @Test func theStampsAreTakenBeforeTheRead() async throws {
    // The file is saved while it is read: the next import must read the saved file.
    let source = FakeWorkbook(
      stamps: Self.stamps, input: .read(mapping: Self.mapping, snapshot: Self.snapshot()),
      stampsAfterRead: WorkbookStamps(workbook: Self.stamp(9), mapping: Self.stamp(2)))
    let service = service(source)
    await service.importWorkbook(lines: Self.lines)
    await service.importWorkbook(lines: Self.lines)
    #expect(await source.reads == 2)
  }

  @Test func anUnavailableInputIsReportedAndReadAgain() async throws {
    let source = FakeWorkbook(stamps: Self.stamps, input: .unavailable(.mappingMissing))
    let service = service(source)
    await service.importWorkbook(lines: Self.lines)
    #expect(await service.workbookStatus == .unavailable(.mappingMissing))
    await service.importWorkbook(lines: Self.lines)
    #expect(await source.reads == 2)
  }

  @Test func aWorkbookNotReadIsReportedKeepsWhatIsStoredAndIsReadAgain() async throws {
    let source = FakeWorkbook(
      stamps: Self.stamps, input: .read(mapping: Self.mapping, snapshot: Self.snapshot()))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importWorkbook(lines: Self.lines)
    await source.set(stamps: WorkbookStamps(workbook: Self.stamp(5), mapping: Self.stamp(2)))
    await source.set(input: .read(mapping: Self.mapping, snapshot: .notRead(.workbookInvalid)))
    await service.importWorkbook(lines: Self.lines)
    #expect(await service.workbookStatus == .unavailable(.workbook(.workbookInvalid)))
    #expect(try await juneEntries(store).count == 2)
    await service.importWorkbook(lines: Self.lines)
    #expect(await source.reads == 3)
  }

  @Test func aStoreThatRefusesIsReportedAndReadAgain() async throws {
    let source = FakeWorkbook(
      stamps: Self.stamps, input: .read(mapping: Self.mapping, snapshot: Self.snapshot()))
    let store = RefusingStore()
    let service = service(source, store: store)
    await service.importWorkbook(lines: Self.lines)
    #expect(await service.workbookStatus == .notStored)
    await store.accept()
    await service.importWorkbook(lines: Self.lines)
    #expect(await source.reads == 2)
    #expect(try await juneEntries(store).count == 2)
  }

  @Test func theTaskImportCommitsWhateverTheWorkbookDoes() async throws {
    let source = FakeWorkbook(
      stamps: Self.stamps, input: .unavailable(.workbook(.permissionDenied)))
    let store = InMemoryStore()
    let service = service(source, store: store)
    try await service.run(ImportRequest(trigger: .manual))
    #expect(await store.lastCommittedImport() != nil)
    #expect(await service.workbookStatus == .unavailable(.workbook(.permissionDenied)))
  }

  @Test func theImportRunsTheWorkbookStepAfterItsCommit() async throws {
    let source = FakeWorkbook(
      stamps: Self.stamps, input: .read(mapping: Self.mapping, snapshot: Self.snapshot()))
    let service = service(source)
    try await service.run(ImportRequest(trigger: .manual))
    #expect(await source.reads == 1)
  }

  @Test func noWorkbookNoStatus() async throws {
    let service = ImportService(
      tasks: GatedTaskProvider(open: true), notes: DemoVault(), store: InMemoryStore(),
      importer: Importer(metaTagGroups: []), vaultTimeZone: { TestWorld.timeZone },
      workbook: nil, clock: .frozen(at: Self.now))
    try await service.run(ImportRequest(trigger: .manual))
    #expect(await service.workbookStatus == nil)
  }

  @Test func twoLinesWithOneKeyKeepTheFirst() {
    var world = TestWorld()
    let first = world.line("violin")
    let second = world.line("violin")
    let other = world.line("piano")
    #expect(
      WorkbookStoreChange.lines([first, second, other]) == ["violin": first.id, "piano": other.id])
  }
}

/// A workbook whose stamps and input the test sets; it counts reads.
actor FakeWorkbook: TimeSource {
  private var currentStamps: WorkbookStamps
  private var input: WorkbookInput
  private let stampsAfterRead: WorkbookStamps?
  private(set) var reads = 0

  init(stamps: WorkbookStamps, input: WorkbookInput, stampsAfterRead: WorkbookStamps? = nil) {
    currentStamps = stamps
    self.input = input
    self.stampsAfterRead = stampsAfterRead
  }

  func set(stamps: WorkbookStamps) { currentStamps = stamps }
  func set(input: WorkbookInput) { self.input = input }

  func stamps() -> WorkbookStamps { currentStamps }

  func read() -> WorkbookInput {
    reads += 1
    if let stampsAfterRead { currentStamps = stampsAfterRead }
    return input
  }
}

/// An `InMemoryStore` whose `apply` refuses until the test accepts.
actor RefusingStore: Store {
  private let inner = InMemoryStore()
  private var refusing = true

  func accept() { refusing = false }

  func identityMap() async throws -> VersionedIdentityMap { await inner.identityMap() }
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
  func workspace() async throws -> Workspace { await inner.workspace() }
  func stored() async throws -> StoredWorkspace { await inner.stored() }
  func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry> {
    await inner.timeEntries(in: days)
  }
  func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary> {
    await inner.dayBoundaries(in: days)
  }
  func apply(_ change: TimeChange, at now: Date) async throws {
    if refusing { throw TimeChangeRefused.sourceKeyTaken }
    try await inner.apply(change, at: now)
  }
}
