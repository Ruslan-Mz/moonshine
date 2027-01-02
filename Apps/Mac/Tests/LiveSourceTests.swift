import AppKit
import Foundation
import MoonShineCore
import MoonShineFixtures
import ObsidianAdapter
import OmniFocusAdapter
import Synchronization
import Testing

@testable import MoonShineMac

/// The tracked fixture, read from the checkout (CLAUDE.md rule 5), not the bundled copy.
private let trackedSnapshot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")

/// Counts reads and records writes; never the owner's defaults.
final class CountingSettings: AppSettings, @unchecked Sendable {
  private let stored: String?
  private(set) var reads = 0
  private(set) var writes: [String] = []

  init(_ stored: String?) {
    self.stored = stored
  }

  var source: String? {
    reads += 1
    return writes.last ?? stored
  }

  func setSource(_ value: String) {
    writes.append(value)
  }

  /// The vault bookmark (S4-4d), counted apart from the source.
  private(set) var vaultReads = 0
  private(set) var vaultWrites: [StoredBookmark] = []
  var storedBookmark: StoredBookmark?

  var vaultBookmark: StoredBookmark? {
    vaultReads += 1
    return vaultWrites.last ?? storedBookmark
  }

  func setVaultBookmark(_ value: StoredBookmark) {
    vaultWrites.append(value)
  }

  /// The workbook's bookmark (X4b).
  private(set) var workbookWrites: [StoredBookmark] = []

  var workbookBookmark: StoredBookmark? { workbookWrites.last }

  func setWorkbookBookmark(_ value: StoredBookmark) {
    workbookWrites.append(value)
  }

  /// The aTimeLogger folder's bookmark (AT).
  private(set) var timeLogWrites: [StoredBookmark] = []

  var timeLogBookmark: StoredBookmark? { timeLogWrites.last }

  func setTimeLogBookmark(_ value: StoredBookmark) {
    timeLogWrites.append(value)
  }

  /// The backup folder's bookmark (BK).
  private(set) var backupWrites: [StoredBookmark] = []

  var backupBookmark: StoredBookmark? { backupWrites.last }

  func setBackupBookmark(_ value: StoredBookmark) {
    backupWrites.append(value)
  }

  /// The deadline rule (S4-3c-2).
  var storedRule = DeadlineRule.allDueDates
  private(set) var ruleWrites: [DeadlineRule] = []

  var deadlineRule: DeadlineRule { ruleWrites.last ?? storedRule }

  func setDeadlineRule(_ value: DeadlineRule) {
    ruleWrites.append(value)
  }

  /// The milestone tag (U-5).
  var storedMilestone = MilestoneRule.english
  private(set) var milestoneWrites: [MilestoneRule] = []

  var milestoneRule: MilestoneRule { milestoneWrites.last ?? storedMilestone }

  func setMilestoneRule(_ value: MilestoneRule) {
    milestoneWrites.append(value)
  }

  /// The calendar rules (S4-3d).
  var storedVisibility = CalendarVisibility()
  private(set) var calendarSettingWrites: [CalendarID] = []
  var storedWindow = DayWindow.standard
  private(set) var windowWrites: [DayWindow] = []
  var storedNotNow: Date?
  private(set) var notNowWrites: [Date] = []

  var calendarVisibility: CalendarVisibility { storedVisibility }

  func setCalendarSetting(_ value: CalendarSetting, for id: CalendarID) {
    calendarSettingWrites.append(id)
    storedVisibility.stored[id] = value
  }

  var dayWindow: DayWindow { windowWrites.last ?? storedWindow }

  func setDayWindow(_ value: DayWindow) {
    windowWrites.append(value)
  }

  var calendarNotNow: Date? { notNowWrites.last ?? storedNotNow }

  func setCalendarNotNow(_ value: Date) {
    notNowWrites.append(value)
  }
}

/// An error that names its kind, as the bridge's do.
struct KindedError: ImportFailureKind {
  let importFailure: ImportFailure
}

/// The tracked snapshot, or a set failure; while closed, every snapshot waits for `open()`.
actor FakeTasks: TaskProvider {
  private let inner = SnapshotFileTaskProvider(url: trackedSnapshot)
  private var failure: (any Error)?
  private var isOpen: Bool
  private var waiting: [CheckedContinuation<Void, Never>] = []
  private(set) var calls = 0

  init(open: Bool = true) {
    isOpen = open
  }

  func snapshot(modifiedSince: Date?) async throws -> TaskSourceSnapshot {
    calls += 1
    if !isOpen { await withCheckedContinuation { waiting.append($0) } }
    if let failure { throw failure }
    return try await inner.snapshot(modifiedSince: modifiedSince)
  }

  func fail(_ error: (any Error)?) {
    failure = error
  }

  func open() {
    isOpen = true
    for continuation in waiting { continuation.resume() }
    waiting = []
  }
}

/// One OmniFocus state, then nothing, as Live's 4c-1 source.
struct OneState: ChangeSignalSource {
  let state: OmniFocusState

  func signals() -> AsyncStream<ChangeSignal> {
    AsyncStream { continuation in
      continuation.yield(.omniFocus(state))
      continuation.finish()
    }
  }
}

/// The signals the test sends after the start, as Live's Mac source would.
final class PushSource: ChangeSignalSource, Sendable {
  private let stream: AsyncStream<ChangeSignal>
  private let continuation: AsyncStream<ChangeSignal>.Continuation

  init() {
    (stream, continuation) = AsyncStream.makeStream()
  }

  func signals() -> AsyncStream<ChangeSignal> { stream }

  func send(_ signals: ChangeSignal...) {
    for signal in signals { continuation.yield(signal) }
  }
}

/// Counts the store closes asked for.
final class Closes: Sendable {
  let count = Mutex(0)
}

/// What ⌘R reads as OmniFocus' state now.
final class Reading: Sendable {
  private let value: Mutex<OmniFocusState>

  init(_ value: OmniFocusState) {
    self.value = Mutex(value)
  }

  func set(_ new: OmniFocusState) {
    value.withLock { $0 = new }
  }

  func get() -> OmniFocusState { value.withLock { $0 } }
}

/// A store whose identity map cannot be read.
struct UnreadableStore: Store, NoCaptures {
  let inner = InMemoryStore(timeZone: DemoVault.calendar.timeZone)
  struct Unreadable: Error {}

  func identityMap() async throws -> VersionedIdentityMap { throw Unreadable() }
  func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) async throws {
    try await inner.commit(
      workspace, identities: identities, expectedVersion: expectedVersion, at: now, run: run)
  }
  func lastCommittedImport() async throws -> ImportRun? { try await inner.lastCommittedImport() }
  func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) async throws {
    try await inner.recordFailure(run, kind)
  }
  func lastImportAttempt() async throws -> ImportRun? { try await inner.lastImportAttempt() }
  func workspace() async throws -> Workspace { try await inner.workspace() }
  func stored() async throws -> StoredWorkspace { try await inner.stored() }
  func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry> {
    try await inner.timeEntries(in: days)
  }
  func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary> {
    try await inner.dayBoundaries(in: days)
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
    try await inner.commands(limit: limit)
  }
}

/// A store that has committed once, but whose workspace cannot be read; with `gate`, the
/// identity map waits until the gate opens.
struct HalfReadableStore: Store, NoCaptures {
  let inner = InMemoryStore(timeZone: DemoVault.calendar.timeZone)
  var gate: FakeTasks?
  struct Unreadable: Error {}

  func identityMap() async throws -> VersionedIdentityMap {
    if let gate { _ = try await gate.snapshot(modifiedSince: nil) }
    return VersionedIdentityMap(map: try await inner.identityMap().map, version: 1)
  }
  func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) async throws {
    try await inner.commit(
      workspace, identities: identities, expectedVersion: expectedVersion, at: now, run: run)
  }
  func lastCommittedImport() async throws -> ImportRun? { nil }
  func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) async throws {
    try await inner.recordFailure(run, kind)
  }
  func lastImportAttempt() async throws -> ImportRun? { nil }
  func workspace() async throws -> Workspace { throw Unreadable() }
  func stored() async throws -> StoredWorkspace { try await inner.stored() }
  func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry> {
    try await inner.timeEntries(in: days)
  }
  func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary> {
    try await inner.dayBoundaries(in: days)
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
    try await inner.commands(limit: limit)
  }
}

/// Records every read and write; `StandardSettings` must not reach it in a test host.
final class RecordingStorage: SettingsStorage {
  private(set) var reads: [String] = []
  private(set) var writes: [String] = []
  private var values: [String: Any] = [:]

  /// A number comes back as text, as from `UserDefaults`.
  func string(forKey key: String) -> String? {
    reads.append(key)
    return values[key] as? String ?? (values[key] as? NSNumber)?.stringValue
  }

  func data(forKey key: String) -> Data? {
    reads.append(key)
    return values[key] as? Data
  }

  func set(_ value: Any?, forKey key: String) {
    writes.append(key)
    values[key] = value
  }

  func object(forKey key: String) -> Any? {
    reads.append(key)
    return values[key]
  }

  /// Everything stored, printed, to look for a text that must not be there (LT3d).
  var printed: String {
    values.values.map { value in
      (value as? Data).map { String(decoding: $0, as: UTF8.self) } ?? "\(value)"
    }.joined(separator: "\n")
  }
}

/// A Live-like environment over fakes: the clock is Demo's unless given, so the dataset's
/// Today shows; the mapping file names Demo's groups unless `mapping` says otherwise.
private func live(
  _ state: OmniFocusState, tasks: FakeTasks = FakeTasks(),
  notes: any NoteProvider = DemoVault(),
  store: any Store & CaptureStore = InMemoryStore(timeZone: DemoVault.calendar.timeZone),
  reading: Reading? = nil, clock: ImportClock = DemoEnvironment.clock,
  source: (any ChangeSignalSource)? = nil, closes: Closes? = nil,
  mapping: Result<MappingFile.Read, MappingFileError> = .success(
    .groups(DemoMapping.metaTagGroups)),
  workbookMapping: WorkbookMappingReader? = nil, timeLogMapping: TimeLogMappingReader? = nil,
  timeLog: (any TimeLogSource)? = nil
) -> AppEnvironment {
  let mapped = LiveMapping(mapping, tasks: tasks)
  var now: (@Sendable () -> OmniFocusState)?
  if let reading { now = { @Sendable in reading.get() } }
  var close: (@Sendable () -> Void)?
  if let closes { close = { @Sendable in closes.count.withLock { $0 += 1 } } }
  return AppEnvironment.make(
    tasks: mapped.tasks, notes: notes, store: store, importer: mapped.importer,
    vaultTimeZone: { DemoVault.calendar.timeZone }, workbook: nil,
    workbookMapping: workbookMapping, timeLog: timeLog, timeLogMapping: timeLogMapping,
    mapping: mapped.state, clock: clock,
    source: source ?? OneState(state: state), omniFocusReading: now, close: close)
}

/// One invented export of one record, with its mapping (PR #149 round 1).
struct OneExport: TimeLogSource {
  let mapping: TimeLogMapping
  let file: TimeLogFile

  func stamps() async -> TimeLogStamps? {
    TimeLogStamps(
      exports: [FileStamp(modifiedNanoseconds: 1, size: 1, inode: 1)],
      mapping: FileStamp(modifiedNanoseconds: 1, size: 1, inode: 2))
  }

  func read() async -> TimeLogInput {
    .read(mapping: mapping, snapshot: TimeLogSnapshot(exports: [file]))
  }
}

/// Demo's vault, with `dropped` left out of a clean read, or its lines unavailable.
actor ShrinkingVault: NoteProvider {
  private var dropped: Set<LineKey> = []
  private var unavailable = false

  func drop(_ keys: Set<LineKey>) { dropped = keys }
  func makeUnavailable() { unavailable = true }

  func vault(timeZone: TimeZone) async -> VaultSnapshot {
    let full = DemoVault.snapshot
    return VaultSnapshot(
      lines: unavailable
        ? .unavailable
        : .read(full.lines.read.filter { !dropped.contains($0.key) }, complete: true),
      artifacts: full.artifacts, notes: full.notes, issues: full.issues, unread: full.unread,
      budgetNote: full.budgetNote, sleep: full.sleep)
  }
}

/// A failed attempt as the import service records it.
private func failedAttempt() -> PendingImportRun {
  PendingImportRun(
    request: ImportRequest(trigger: .launch, signalledAt: .zero), startedAt: DemoEnvironment.now,
    started: .zero, clock: DemoEnvironment.clock)
}

/// A store holding one committed launch import of the tracked snapshot.
private func storeWithAnImport() async throws -> InMemoryStore {
  let store = InMemoryStore(timeZone: DemoVault.calendar.timeZone)
  try await AppEnvironment.demo(snapshot: trackedSnapshot, store: store).coordinator.service
    .run(ImportRequest(trigger: .launch))
  return store
}

/// Live selected, outside a test host as far as the model knows.
@MainActor private func liveModel(_ environment: AppEnvironment?) -> AppModel {
  AppModel(isTestHost: false, settings: CountingSettings("live")) {
    $0 == .live ? environment : nil
  }
}

@MainActor
private func waitFor(_ condition: () -> Bool) async {
  for _ in 0..<1_000 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
}

/// Friday's due task of `design/demo-data.md`, the one without the `deadline` tag: its Week badge.
private func fridayBadge(_ overview: Overview) -> Bool? {
  overview.week().days.flatMap(\.items)
    .first { $0.task.title == "Book rehearsal room for November" }?.hasDueBadge
}

private func isLoaded(_ state: AppModel.State) -> Bool {
  if case .loaded = state { true } else { false }
}

private func isLoading(_ state: AppModel.State) -> Bool {
  if case .loading = state { true } else { false }
}

private func isUnavailable(_ state: AppModel.State) -> Bool {
  if case .unavailable = state { true } else { false }
}

@Suite(.serialized) struct LiveSourceTests {
  @MainActor @Test func aTestHostReadsDemoOnlyWhateverTheSettingSays() {
    let settings = CountingSettings("live")
    #expect(AppModel.source(isTestHost: true, settings: settings) == .demo)
    let model = AppModel(isTestHost: true, settings: settings) { _ in live(.background) }
    #expect(model.source == .demo)
    #expect(settings.reads == 0)
    model.select(.live)
    #expect(model.source == .demo)
    #expect(settings.writes.isEmpty)
    #expect(AppModel.production().source == .demo)
  }

  @Test func aLaunchOutsideTestsFollowsTheSetting() {
    #expect(AppModel.source(isTestHost: false, settings: CountingSettings("live")) == .live)
    for stored in ["LIVE", "demo", "x", ""] as [String?] + [nil] {
      #expect(
        AppModel.source(isTestHost: false, settings: CountingSettings(stored)) == .demo,
        "\(stored ?? "nil")")
    }
  }

  @MainActor @Test func liveWithNothingStoredAndOmniFocusNotRunningSaysSo() async {
    let model = liveModel(live(.notRunning))
    model.start()
    await waitFor { model.omniFocusState == .notRunning }
    try? await Task.sleep(for: .milliseconds(100))
    #expect(isLoading(model.state))
    #expect(model.omniFocusNote == .notRunning)
    #expect(model.importOutcomes == 0)
    #expect(TodayPlaceholder(model) == .notReadYet(.notRunning))
  }

  @MainActor @Test func liveWithAStoredImportShowsItWhileOmniFocusIsNotRunning() async throws {
    let store = try await storeWithAnImport()
    let model = liveModel(live(.notRunning, store: store))
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    #expect(isLoaded(model.state))
    #expect(model.omniFocusNote == .notRunning)
    #expect(model.lastImport?.trigger == .launch)
    #expect(TodayPlaceholder(model) == nil)
  }

  /// The feed keeps the running import's start, as the coordinator stamped it, and clears it
  /// when the import ends, committed or not: what the rows' `Reading…` reads (U-8 round 1).
  @MainActor @Test func theRunningImportsStartIsKeptUntilItEnds() async {
    let tasks = FakeTasks(open: false)
    let model = liveModel(live(.background, tasks: tasks))
    #expect(model.importStartedAt == nil)
    model.start()
    await waitFor { model.isImporting }
    #expect(model.importStartedAt == DemoEnvironment.now)
    await tasks.open()
    await waitFor { model.importOutcomes == 1 }
    #expect(model.importStartedAt == nil)
    await tasks.fail(KindedError(importFailure: .permissionDenied))
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(model.lastFailure == .permissionDenied)
    #expect(model.importStartedAt == nil)
  }

  @MainActor @Test func aFailedLiveImportNamesItsKindAndTheNextCommitClearsIt() async {
    let tasks = FakeTasks()
    await tasks.fail(KindedError(importFailure: .permissionDenied))
    let model = liveModel(live(.background, tasks: tasks))
    await model.load()
    #expect(isUnavailable(model.state))
    #expect(model.lastFailure == .permissionDenied)
    #expect(model.omniFocusNote == .failure(.permissionDenied))
    #expect(TodayPlaceholder(model) == .notReadYet(.failure(.permissionDenied)))
    await tasks.fail(nil)
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(isLoaded(model.state))
    #expect(model.lastFailure == nil)
    #expect(model.omniFocusNote == nil)
    #expect(model.lastImport?.trigger == .manual)
  }

  @MainActor @Test func aQuitSeenOnlyByAFailedRefreshStillSaysNotRunning() async {
    let tasks = FakeTasks()
    let model = liveModel(live(.background, tasks: tasks, reading: Reading(.background)))
    await model.load()
    #expect(isLoaded(model.state))
    await tasks.fail(KindedError(importFailure: .providerNotRunning))
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(model.omniFocusNote == .notRunning)
    #expect(isLoaded(model.state))
  }

  @MainActor @Test func eachSourceIsBuiltOnceAndASwitchBackImportsAsManual() async {
    let settings = CountingSettings(nil)
    var built: [AppModel.Source] = []
    let model = AppModel(isTestHost: false, settings: settings) { source in
      built.append(source)
      return source == .live
        ? live(.background) : try? AppEnvironment.demo(snapshot: trackedSnapshot)
    }
    await model.load()
    #expect(model.source == .demo)
    model.select(.live)
    #expect(model.source == .live)
    await waitFor { model.importOutcomes == 1 }
    #expect(model.lastImport?.trigger == .launch)
    model.select(.demo)
    await waitFor { model.importOutcomes == 2 }
    #expect(model.lastImport?.trigger == .manual)
    model.select(.live)
    await waitFor { model.importOutcomes == 2 }
    #expect(model.lastImport?.trigger == .manual)
    #expect(built == [.demo, .live])
    #expect(settings.writes == ["live", "demo", "live"])
  }

  @MainActor @Test func eventsOfTheSourceNotShownChangeNothingShown() async {
    let tasks = FakeTasks(open: false)
    let model = AppModel(isTestHost: false, settings: CountingSettings(nil)) { source in
      source == .live
        ? live(.background, tasks: tasks) : try? AppEnvironment.demo(snapshot: trackedSnapshot)
    }
    await model.load()
    model.select(.live)
    await waitFor { model.isImporting }
    #expect(model.isImporting)
    model.select(.demo)
    await waitFor { model.importOutcomes == 2 }
    let shown = model.lastImport
    await tasks.open()
    try? await Task.sleep(for: .milliseconds(200))
    #expect(model.source == .demo)
    #expect(model.lastImport == shown)
    #expect(!model.isImporting)
    #expect(model.importOutcomes == 2)
  }

  @MainActor @Test func liveThatCannotBeOpenedIsUnavailableAndDemoStaysSelectable() async {
    let model = AppModel(isTestHost: false, settings: CountingSettings("live")) { source in
      source == .live ? nil : try? AppEnvironment.demo(snapshot: trackedSnapshot)
    }
    model.start()
    #expect(model.source == .live)
    #expect(isUnavailable(model.state))
    #expect(TodayPlaceholder(model) == .liveUnavailable)
    model.select(.demo)
    await waitFor { isLoaded(model.state) }
    #expect(isLoaded(model.state))
  }

  @Test func theAppAsksForAutomationAndCarriesTheBridge() throws {
    let usage = try #require(
      Bundle.main.object(forInfoDictionaryKey: "NSAppleEventsUsageDescription") as? String)
    #expect(!usage.isEmpty)
    let path = try #require(Bundle.main.path(forResource: "ru", ofType: "lproj"))
    let russian = try #require(Bundle(path: path)).localizedString(
      forKey: "NSAppleEventsUsageDescription", value: nil, table: "InfoPlist")
    #expect(russian.hasPrefix("MoonShine читает"))
    #expect(Bundle.main.url(forResource: "snapshot", withExtension: "js") != nil)
  }

  @MainActor @Test func refreshAfterOmniFocusStartsImportsOnceAsManual() async {
    let reading = Reading(.notRunning)
    let model = liveModel(live(.notRunning, reading: reading))
    model.start()
    await waitFor { model.omniFocusState == .notRunning }
    model.refresh()
    try? await Task.sleep(for: .milliseconds(100))
    #expect(model.importOutcomes == 0)
    reading.set(.background)
    model.refresh()
    await waitFor { model.importOutcomes == 1 }
    try? await Task.sleep(for: .milliseconds(100))
    #expect(model.importOutcomes == 1)
    #expect(model.lastImport?.trigger == .manual)
    #expect(model.omniFocusNote == nil)
  }

  /// ADR-0011's not-running sentence ends when OmniFocus is seen running again (S4-4b-2).
  @MainActor @Test func anOmniFocusStartClearsTheNotRunningSentence() async {
    for (kind, note) in [
      (ImportFailure.providerNotRunning, nil), (.permissionDenied, .failure(.permissionDenied)),
    ] as [(ImportFailure, SourceFeed.OmniFocusNote?)] {
      let (tasks, source) = (FakeTasks(), PushSource())
      await tasks.fail(KindedError(importFailure: kind))
      let model = liveModel(live(.background, tasks: tasks, source: source))
      source.send(.omniFocus(.background))
      await model.load()
      #expect(model.lastFailure == kind)
      // Each state is applied before the next is sent: the feed already holds background.
      source.send(.omniFocus(.notRunning))
      await waitFor { model.omniFocusState == .notRunning }
      #expect(model.omniFocusState == .notRunning)
      source.send(.omniFocus(.background))
      await waitFor { model.omniFocusState == .background }
      #expect(model.omniFocusState == .background)
      #expect(model.omniFocusNote == note, "\(kind)")
      #expect(model.importOutcomes == 1)
    }
  }

  @MainActor @Test func liveImportsNothingWhileDemoIsShownAndASwitchBackImportsOnce() async {
    let (tasks, source) = (FakeTasks(), PushSource())
    let model = AppModel(isTestHost: false, settings: CountingSettings(nil)) { selected in
      selected == .live
        ? live(.background, tasks: tasks, source: source)
        : try? AppEnvironment.demo(snapshot: trackedSnapshot)
    }
    await model.load()
    source.send(.omniFocus(.background))
    model.select(.live)
    await waitFor { model.importOutcomes == 1 }
    #expect(await tasks.calls == 1)

    model.select(.demo)
    await waitFor { model.importOutcomes == 2 }
    // A leave past its settle and a tick, while Demo is shown: Live stays put.
    source.send(.omniFocus(.frontmost), .omniFocus(.background), .timer)
    try? await Task.sleep(for: .seconds(1))
    source.send(.omniFocus(.frontmost))
    try? await Task.sleep(for: .milliseconds(100))
    #expect(await tasks.calls == 1)

    model.select(.live)
    #expect(model.omniFocusState == .frontmost)
    await waitFor { model.importOutcomes == 2 }
    #expect(model.lastImport?.trigger == .manual)
    try? await Task.sleep(for: .milliseconds(100))
    #expect(await tasks.calls == 2)
  }

  /// L2, 2026-11-07: an OmniFocus start that macOS posts as activate, then launch, imports
  /// nothing while OmniFocus is frontmost; a real leave afterwards imports once.
  @MainActor @Test func anOmniFocusStartSeenAsActivateThenLaunchImportsNothing() async {
    let (tasks, center) = (FakeTasks(), NotificationCenter())
    let source = MacChangeSignals(
      bundleIdentifier: NSRunningApplication.current.bundleIdentifier ?? "", center: center,
      reading: { .notRunning })
    let model = liveModel(live(.notRunning, tasks: tasks, source: source))
    model.start()
    await waitFor { model.omniFocusState == .notRunning }
    let info = [NSWorkspace.applicationUserInfoKey: NSRunningApplication.current]
    for name in [
      NSWorkspace.didActivateApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
    ] {
      center.post(name: name, object: nil, userInfo: info)
    }
    // Past the 0.5 s settle a fake leave would have opened.
    try? await Task.sleep(for: .seconds(1))
    #expect(model.omniFocusState == .frontmost)
    #expect(!model.isImporting)
    #expect(await tasks.calls == 0)

    center.post(name: NSWorkspace.didDeactivateApplicationNotification, object: nil, userInfo: info)
    await waitFor { model.importOutcomes == 1 }
    #expect(model.lastImport?.trigger == .resignActive)
    #expect(await tasks.calls == 1)
  }

  /// Live is closed at quit also when Demo is shown: every built store, not the shown one.
  @MainActor @Test func quittingClosesEachBuiltStoreOnce() async {
    let (closes, center) = (Closes(), NotificationCenter())
    var built: [AppModel.Source] = []
    let model = AppModel(isTestHost: false, settings: CountingSettings("live")) { selected in
      built.append(selected)
      return selected == .live
        ? live(.background, closes: closes) : try? AppEnvironment.demo(snapshot: trackedSnapshot)
    }
    model.closeStores(onTerminationOf: center)
    await model.load()
    model.select(.demo)
    await waitFor { model.importOutcomes == 1 }
    #expect(model.importOutcomes == 1)
    center.post(name: NSApplication.willTerminateNotification, object: nil)
    center.post(name: NSApplication.willTerminateNotification, object: nil)
    #expect(closes.count.withLock { $0 } == 1)
    #expect(built == [.live, .demo])
  }

  @Test func refreshSendsAStateOnlyWhenRunningChanged() {
    let table: [(OmniFocusState?, OmniFocusState?, ChangeSignal?)] = [
      (.notRunning, .background, .omniFocus(.background)),
      (.notRunning, .frontmost, .omniFocus(.background)),
      (.notRunning, .notRunning, nil),
      (.background, .notRunning, .omniFocus(.notRunning)),
      (.frontmost, .notRunning, .omniFocus(.notRunning)),
      (.frontmost, .background, nil), (.background, .frontmost, nil),
      (.background, .background, nil), (.notRunning, nil, nil), (nil, .background, nil),
    ]
    for (held, reading, signal) in table {
      #expect(
        SourceFeed.stateSignal(held: held, reading: reading) == signal,
        "\(String(describing: held)) → \(String(describing: reading))")
    }
  }

  @MainActor @Test func aStoredWorkspaceThatCannotBeReadIsNotNotReadYet() async {
    let model = liveModel(live(.notRunning, store: UnreadableStore()))
    model.start()
    await waitFor { isUnavailable(model.state) }
    #expect(isUnavailable(model.state))
    #expect(TodayPlaceholder(model) == .liveUnavailable)
  }

  @MainActor @Test func liveWithNothingStoredAndNoImportRunningShowsNoSpinner() async {
    let model = liveModel(live(.frontmost))
    model.start()
    await waitFor { model.omniFocusState == .frontmost }
    try? await Task.sleep(for: .milliseconds(100))
    #expect(isLoading(model.state))
    #expect(!model.isImporting)
    #expect(TodayPlaceholder(model) == .notReadYet(nil))
  }

  @MainActor @Test func aTestHostNeverBuildsTheLiveEnvironment() throws {
    try #require(AppModel.isTestHost)
    let base = FileManager.default.temporaryDirectory.appending(path: "base-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: base, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: base) }
    #expect(
      AppEnvironment.live(
        base: base, vault: VaultFolder(settings: NoSettings(names: .english)),
        workbook: WorkbookFile(settings: NoSettings(names: .english)),
        timeLog: TimeLogExports(settings: NoSettings(names: .english))) == nil)
    #expect(try FileManager.default.contentsOfDirectory(atPath: base.path).isEmpty)
  }

  /// The real defaults are never touched: the storage is an in-memory stub.
  @Test func standardSettingsReadAndWriteNothingInATestHost() throws {
    try #require(AppModel.isTestHost)
    let storage = RecordingStorage()
    let host = StandardSettings(storage: storage, names: .english)
    #expect(host.source == nil)
    host.setSource("live")
    #expect(storage.reads.isEmpty)
    #expect(storage.writes.isEmpty)
    let app = StandardSettings(storage: storage, isTestHost: false, names: .english)
    app.setSource("live")
    #expect(app.source == "live")
    #expect(storage.writes == ["source"])
  }

  /// S4-4d: the bookmark too; read and written as one value, data, name and time together.
  @Test func aTestHostReadsNoBookmarkAndWritesNone() throws {
    try #require(AppModel.isTestHost)
    let storage = RecordingStorage()
    let bookmark = StoredBookmark(
      data: Data([1, 2]), name: "Vault", savedAt: Date(timeIntervalSince1970: 1_790_000_000))
    let host = StandardSettings(storage: storage, names: .english)
    #expect(host.vaultBookmark == nil)
    host.setVaultBookmark(bookmark)
    #expect(storage.reads.isEmpty && storage.writes.isEmpty)
    let app = StandardSettings(storage: storage, isTestHost: false, names: .english)
    app.setVaultBookmark(bookmark)
    #expect(app.vaultBookmark == bookmark)
    #expect(storage.writes == ["vaultBookmark"])
  }

  /// S4-3c-2: the rule as two strings, the mode's pinned name and the trimmed tag.
  @Test func theDeadlineRuleIsStoredAsTwoStrings() throws {
    try #require(AppModel.isTestHost)
    let storage = RecordingStorage()
    let rule = DeadlineRule(mode: .dueDateAndTag, tag: " Hard ", fallback: "deadline")
    let host = StandardSettings(storage: storage, names: .english)
    #expect(host.deadlineRule == .allDueDates)
    host.setDeadlineRule(rule)
    #expect(storage.reads.isEmpty && storage.writes.isEmpty)
    let app = StandardSettings(storage: storage, isTestHost: false, names: .english)
    #expect(app.deadlineRule == .allDueDates)
    app.setDeadlineRule(rule)
    #expect(storage.writes == ["deadlineMode", "deadlineTag"])
    #expect(storage.string(forKey: "deadlineMode") == "dueDateAndTag")
    #expect(storage.string(forKey: "deadlineTag") == "Hard")
    #expect(
      app.deadlineRule == DeadlineRule(mode: .dueDateAndTag, tag: "Hard", fallback: "deadline"))
  }

  @Test func anUnknownStoredModeReadsAsAllDueDates() {
    let storage = RecordingStorage()
    storage.set("everyOtherDate", forKey: "deadlineMode")
    storage.set("Hard", forKey: "deadlineTag")
    #expect(
      StandardSettings(storage: storage, isTestHost: false, names: .english).deadlineRule
        == DeadlineRule(mode: .allDueDates, tag: "Hard", fallback: "deadline"))
  }

  /// S4-3c-2: the launch build from the stored workspace (`showStored`; OmniFocus is not running,
  /// so no import follows) and the midnight rebuild (`dayMayHaveChanged`) keep the rule.
  @MainActor @Test func theStoredOverviewAndMidnightKeepTheDeadlineRule() async throws {
    let store = try await storeWithAnImport()
    let time = SettableClock(DemoEnvironment.now)
    let settings = CountingSettings("live")
    settings.storedRule = DeadlineRule(mode: .dueDateAndTag, tag: "deadline", fallback: "deadline")
    let model = AppModel(isTestHost: false, settings: settings) {
      $0 == .live ? live(.notRunning, store: store, clock: time.clock) : nil
    }
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    guard case .loaded(let stored) = model.state else {
      Issue.record("not loaded")
      return
    }
    #expect(model.importOutcomes == 0)
    #expect(stored.deadlineRule == settings.storedRule)
    #expect(fridayBadge(stored) == false)
    let tomorrow = DemoEnvironment.now.addingTimeInterval(9 * 3_600)
    time.set(tomorrow)
    NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
    await waitFor {
      if case .loaded(let overview) = model.state { overview.now == tomorrow } else { false }
    }
    guard case .loaded(let after) = model.state else {
      Issue.record("not loaded")
      return
    }
    #expect(after.now == tomorrow)
    #expect(after.deadlineRule == settings.storedRule)
  }

  /// S4-3c-2: a rule set while Live is shown reaches Demo's feed, built but not shown.
  @MainActor @Test func theRuleReachesASourceNotShown() async throws {
    let demo = try AppEnvironment.demo(snapshot: trackedSnapshot)
    let model = AppModel(isTestHost: false, settings: CountingSettings(nil)) {
      $0 == .demo ? demo : live(.notRunning)
    }
    await model.load()
    #expect(model.source == .demo)
    model.select(.live)
    model.setDeadlineRule(DeadlineRule(mode: .dueDateAndTag, tag: "deadline", fallback: "deadline"))
    model.select(.demo)
    guard case .loaded(let shown) = model.state else {
      Issue.record("not loaded")
      return
    }
    #expect(shown.deadlineRule.mode == .dueDateAndTag)
    #expect(fridayBadge(shown) == false)
  }

  /// S4-3c-2: the tag commits through the model; an unchanged one writes nothing. Since U-5 an
  /// empty draft stores no name and the field stays empty, its placeholder showing `deadline`.
  @MainActor @Test func aCommittedTagIsTheStoredOne() async throws {
    let settings = CountingSettings(nil)
    settings.storedRule = DeadlineRule(mode: .dueDateAndTag, tag: "Hard", fallback: "deadline")
    let model = AppModel(isTestHost: false, settings: settings) { _ in nil }
    #expect(model.commitDeadlineTag("Hard") == "Hard")
    #expect(settings.ruleWrites.isEmpty)
    #expect(model.commitDeadlineTag("  ") == "")
    #expect(
      settings.ruleWrites == [DeadlineRule(mode: .dueDateAndTag, tag: "", fallback: "deadline")])
    #expect(model.deadlineRule.tag == "deadline")
  }

  @MainActor @Test func aReadableIdentityMapOverAnUnreadableWorkspaceIsUnavailable() async {
    let model = liveModel(live(.notRunning, store: HalfReadableStore()))
    model.start()
    await waitFor { isUnavailable(model.state) }
    #expect(isUnavailable(model.state))
    #expect(model.storeUnreadable)
    #expect(TodayPlaceholder(model) == .liveUnavailable)
  }

  @MainActor @Test func liveBeforeItsStoreIsCheckedIsNotNotReadYet() async {
    let gate = FakeTasks(open: false)
    let model = liveModel(live(.notRunning, store: HalfReadableStore(gate: gate)))
    model.start()
    try? await Task.sleep(for: .milliseconds(100))
    #expect(!model.storeChecked)
    #expect(TodayPlaceholder(model) == .importing)
    await gate.open()
    await waitFor { model.storeChecked }
    #expect(TodayPlaceholder(model) == .liveUnavailable)
  }

  @MainActor @Test func aLiveImportWithNothingStoredShowsTheSpinner() async {
    let tasks = FakeTasks(open: false)
    let model = liveModel(live(.background, tasks: tasks))
    model.start()
    await waitFor { model.isImporting }
    #expect(isLoading(model.state))
    #expect(TodayPlaceholder(model) == .importing)
    await tasks.open()
    await waitFor { isLoaded(model.state) }
    #expect(TodayPlaceholder(model) == nil)
  }

  /// Owner, 2026-11-06: past midnight Today shows the new day from what it holds.
  @MainActor @Test func midnightRebuildsTodayWithoutAnImport() async throws {
    let store = try await storeWithAnImport()
    let time = SettableClock(DemoEnvironment.now)
    let model = liveModel(live(.notRunning, store: store, clock: time.clock))
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    guard case .loaded(let before) = model.state else {
      Issue.record("not loaded")
      return
    }
    let tomorrow = DemoEnvironment.now.addingTimeInterval(9 * 3_600)
    #expect(!before.calendar.isDate(before.now, inSameDayAs: tomorrow))
    time.set(tomorrow)
    NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
    await waitFor {
      if case .loaded(let overview) = model.state { overview.now == tomorrow } else { false }
    }
    guard case .loaded(let after) = model.state else {
      Issue.record("not loaded")
      return
    }
    #expect(after.calendar.isDate(after.now, inSameDayAs: tomorrow))
    #expect(model.importOutcomes == 0)
    #expect(try await store.identityMap().version == 1)
  }

  /// An unmeasured duration reads `last full import` with no number, never 0.
  @Test func theOmniFocusLineOfSettings() throws {
    func run(_ duration: Duration?) -> ImportRun {
      ImportRun(
        trigger: .launch, startedAt: DemoEnvironment.now, finishedAt: DemoEnvironment.now,
        waited: nil, duration: duration, providerHeld: nil,
        outcome: .committed(
          ImportCounts(lines: 0, notes: 0, artifacts: 0, projects: 0, tasks: 1, tags: 0)))
    }
    let line = {
      (source: AppModel.Source, run: ImportRun?, note: SourceFeed.OmniFocusNote?, off: Bool) in
      OmniFocusLine(source: source, lastImport: run, note: note, importing: false, unavailable: off)
    }
    #expect(line(.demo, run(nil), .notRunning, false) == .notReadInDemo)
    #expect(line(.live, run(nil), nil, false) == .lastImport(nil))
    let timed = run(.milliseconds(4_000))
    #expect(line(.live, timed, nil, false) == .lastImport(.seconds(4)))
    #expect(line(.live, nil, nil, false) == .notReadYet)
    #expect(line(.live, run(nil), .failure(.timedOut), false) == .note(.failure(.timedOut)))
    // Where Today says `Live data could not be opened.`, Settings says it too.
    #expect(line(.live, nil, nil, true) == .unavailable)
    #expect(line(.live, run(nil), .notRunning, true) == .unavailable)
    #expect(line(.demo, nil, nil, true) == .notReadInDemo)
  }

  /// The first import, while it runs, is reading OmniFocus; after it, its time (U-8).
  @Test func theFirstImportIsReadingOmniFocus() {
    let line = { (run: ImportRun?, importing: Bool) in
      OmniFocusLine(source: .live, lastImport: run, note: nil, importing: importing)
    }
    #expect(line(nil, true) == .reading)
    #expect(line(nil, false) == .notReadYet)
    // A later import keeps the last one's time: Reading… is for the first only.
    let earlier = ImportRun(
      trigger: .launch, startedAt: DemoEnvironment.now, finishedAt: DemoEnvironment.now,
      waited: nil, duration: .seconds(4), providerHeld: nil,
      outcome: .committed(
        ImportCounts(lines: 0, notes: 0, artifacts: 0, projects: 0, tasks: 1, tags: 0)))
    #expect(line(earlier, true) == .lastImport(.seconds(4)))
    #expect(
      OmniFocusLine(source: .demo, lastImport: nil, note: nil, importing: true) == .notReadInDemo)
  }

  /// The groups read from the file reach the importer; a missing file means none; an invalid
  /// one refuses every import and never reaches OmniFocus.
  @Test func theMappingFileDecidesTheTasksTheImporterAndTheState() async throws {
    let tasks = FakeTasks()
    let mapped = LiveMapping(.success(.groups(["Effort", "Other"])), tasks: tasks)
    #expect(mapped.importer.metaTagGroups == ["Effort", "Other"])
    #expect(mapped.state == .groups(["Effort", "Other"]))
    #expect(mapped.tasks is FakeTasks)
    let missing = LiveMapping(.success(.missing), tasks: tasks)
    #expect(missing.importer.metaTagGroups.isEmpty)
    #expect(missing.state == .missing)
    #expect(missing.tasks is FakeTasks)
    let invalid = LiveMapping(.failure(.invalid(.invalidValue, key: .root)), tasks: tasks)
    #expect(invalid.importer.metaTagGroups.isEmpty)
    #expect(invalid.state == .invalid)
    await #expect(throws: MappingFileError.invalid(.invalidValue, key: .root)) {
      _ = try await invalid.tasks.snapshot(modifiedSince: nil)
    }
    #expect(await tasks.calls == 0)
  }

  /// With OmniFocus running, an invalid file shows the stored workspace, refuses the import
  /// without asking OmniFocus, and says why in the status bar and Settings.
  @MainActor @Test func liveWithAnInvalidMappingFileShowsTheStoreAndImportsNothing() async throws {
    let store = try await storeWithAnImport()
    let tasks = FakeTasks()
    let model = liveModel(
      live(.background, tasks: tasks, store: store, mapping: .failure(.unreadable)))
    await model.load()
    #expect(isLoaded(model.state))
    #expect(model.importOutcomes == 1)
    #expect(await tasks.calls == 0)
    #expect(model.lastImport?.trigger == .launch)
    #expect(model.omniFocusNote == .failure(.mappingInvalid))
    #expect(LiveNote.notes(model) == [.mappingInvalid])
    #expect(TagGroupsLine(model) == .invalid)
  }

  @MainActor @Test func notRunningAndAnInvalidMappingFileAreBothSaid() async throws {
    let store = try await storeWithAnImport()
    let model = liveModel(live(.notRunning, store: store, mapping: .failure(.unreadable)))
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    #expect(LiveNote.notes(model) == [.notRunning, .mappingInvalid])
  }

  @MainActor @Test func demoHasNoLiveNotes() async {
    let model = AppModel(snapshot: trackedSnapshot, isTestHost: true)
    await model.load()
    #expect(LiveNote.notes(model).isEmpty)
  }

  /// Counted from the workspace shown: a misspelt group finds no tag.
  @MainActor @Test func theTagGroupsLineCountsTheGroupsFound() async throws {
    let model = liveModel(
      live(.background, mapping: .success(.groups(["Effort", "Setting", "Misspelt"]))))
    await model.load()
    #expect(TagGroupsLine(model) == .found(2, of: 3))
    let demo = AppModel(snapshot: trackedSnapshot, isTestHost: true)
    await demo.load()
    #expect(TagGroupsLine(demo) == .found(2, of: 2))
  }

  /// The store was imported under Demo's groups; the file now names others. Before an import
  /// runs (OmniFocus not running), the count is the current file's names among the shown
  /// workspace's top-level tags: a misspelt name is not found, and n never exceeds m.
  @MainActor @Test func theTagGroupsLineCountsTheCurrentFileNotTheLastImport() async throws {
    for (groups, line) in [
      (["Effort", "Settng"], TagGroupsLine.found(1, of: 2)),
      (["Effort"], .found(1, of: 1)),
    ] {
      let store = try await storeWithAnImport()
      let model = liveModel(
        live(.notRunning, store: store, mapping: .success(.groups(Set(groups)))))
      model.start()
      await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
      #expect(model.importOutcomes == 0)
      #expect(TagGroupsLine(model) == line)
    }
  }

  @Test func theTagGroupsLineOfSettings() {
    let workspace = Workspace(timeZone: .gmt)
    #expect(
      TagGroupsLine(source: .live, mapping: .groups(["A", "B"]), workspace: nil) == .notCountedYet)
    #expect(
      TagGroupsLine(source: .live, mapping: .groups(["A", "B"]), workspace: workspace)
        == .found(0, of: 2))
    #expect(TagGroupsLine(source: .live, mapping: .missing, workspace: workspace) == .missing)
    #expect(TagGroupsLine(source: .live, mapping: .missing, workspace: nil) == .missing)
    #expect(TagGroupsLine(source: .live, mapping: .invalid, workspace: workspace) == .invalid)
    #expect(TagGroupsLine(source: .live, mapping: nil, workspace: nil) == .liveUnavailable)
    #expect(TagGroupsLine(source: .demo, mapping: nil, workspace: nil) == .demoUnavailable)
    #expect(
      TagGroupsLine(source: .demo, mapping: .demo(groups: ["A", "B"]), workspace: workspace)
        == .found(0, of: 2))
  }

  @MainActor @Test func settingsTakesTodaysUnavailableState() async {
    let model = liveModel(live(.notRunning, store: UnreadableStore()))
    model.start()
    await waitFor { isUnavailable(model.state) }
    #expect(TodayPlaceholder(model) == .liveUnavailable)
    #expect(
      OmniFocusLine(
        source: model.source, lastImport: model.lastImport, note: model.omniFocusNote,
        importing: model.isImporting, unavailable: TodayPlaceholder(model) == .liveUnavailable)
        == .unavailable)
  }

  // MARK: S4-4c-3, a recorded failure

  /// A launch that imports nothing (OmniFocus not running) still says why the last one failed.
  @MainActor @Test func aStoredFailureSaysWhyAfterARelaunch() async throws {
    let store = try await storeWithAnImport()
    try await store.recordFailure(failedAttempt(), .permissionDenied)
    let model = liveModel(live(.notRunning, store: store))
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    #expect(model.lastFailure == .permissionDenied)
  }

  /// A store with only failure rows is at version 0: the failure is still said.
  @MainActor @Test func aStoredFailureInAStoreThatNeverCommittedSaysWhy() async throws {
    let store = InMemoryStore(timeZone: DemoVault.calendar.timeZone)
    try await store.recordFailure(failedAttempt(), .timedOut)
    let model = liveModel(live(.notRunning, store: store))
    model.start()
    await waitFor { model.storeChecked && model.omniFocusState == .notRunning }
    #expect(model.lastFailure == .timedOut)
  }

  /// This process reads the mapping file itself: a stored mapping failure says nothing.
  @MainActor @Test func aStoredMappingFailureIsNotSeeded() async throws {
    let store = try await storeWithAnImport()
    try await store.recordFailure(failedAttempt(), .mappingInvalid)
    let model = liveModel(live(.notRunning, store: store))
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    #expect(model.lastFailure == nil)
  }

  // MARK: S4-4d, choosing the vault

  /// `design/screens/settings.md`: a folder chosen in Live is read at once, as ⌘R; in Demo a
  /// choice imports nothing (PR #53 round 1).
  @MainActor @Test func choosingAFolderInLiveImportsAtOnceAndInDemoDoesNot() async throws {
    let root = try VaultFolderTests.folder()
    defer { try? FileManager.default.removeItem(at: root) }
    let model = liveModel(live(.background))
    await model.load()
    let before = model.importOutcomes
    model.chooseVault(root)
    await waitFor { model.importOutcomes == before + 1 }
    #expect(model.importOutcomes == before + 1)
    #expect(model.vaultRefusal == nil)

    let demo = AppModel(snapshot: trackedSnapshot, isTestHost: true)
    await demo.load()
    let demoBefore = demo.importOutcomes
    demo.chooseVault(root)
    try await Task.sleep(for: .milliseconds(300))
    #expect(demo.importOutcomes == demoBefore)
  }

  // MARK: S4-4e, a held removal

  /// Launch with every line, then a clean read without the first four: held.
  @MainActor private func heldModel(
    _ vault: ShrinkingVault, source: PushSource
  ) async throws -> (AppModel, [LineKey]) {
    let model = liveModel(live(.background, notes: vault, source: source))
    source.send(.omniFocus(.background))
    await model.load()
    guard case .loaded(let overview) = model.state else { throw NotLoaded() }
    let keys = Array(overview.workspace.lines.map(\.key).prefix(4))
    await vault.drop(Set(keys))
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(model.heldLineRemoval.map(\.key) == keys)
    #expect(!model.removalApproved)
    return (model, keys)
  }

  struct NotLoaded: Error {}

  @MainActor @Test
  func theNoticeListsTheHeldLinesAndRemoveApprovesExactlyThemAndTheRemovalLandsOnThatImport()
    async throws
  {
    let vault = ShrinkingVault()
    let (model, keys) = try await heldModel(vault, source: PushSource())
    guard case .loaded(let held) = model.state else { throw NotLoaded() }
    #expect(TodayScreen.heldLines(held).map(\.id) == model.heldLineRemoval.map(\.id))
    model.approveHeldRemoval()
    await waitFor { model.importOutcomes == 3 }
    #expect(model.heldLineRemoval.isEmpty)
    #expect(!model.removalApproved)
    guard case .loaded(let overview) = model.state else { throw NotLoaded() }
    #expect(!overview.workspace.lines.contains { keys.contains($0.key) })
    #expect(TodayScreen.heldLines(overview).isEmpty)
  }

  @MainActor @Test func removeWhileOmniFocusIsNotRunningShowsApprovedPending() async throws {
    let source = PushSource()
    let (model, _) = try await heldModel(ShrinkingVault(), source: source)
    source.send(.omniFocus(.notRunning))
    await waitFor { model.omniFocusState == .notRunning }
    let dropped = model.droppedRequests
    model.approveHeldRemoval()
    // Remove's ⌘R found OmniFocus not running, so no import ran; the hours are read alone,
    // which leaves the lines and their hold as they are (U-17).
    await waitFor { model.droppedRequests == dropped + 1 }
    #expect(model.removalApproved)
    #expect(model.omniFocusNote == .notRunning)
    #expect(model.importOutcomes == 2)
    #expect(model.heldLineRemoval.count == 4)
  }

  @MainActor @Test func anIncompleteReadAfterRemoveKeepsTheButtonsStateHonest() async throws {
    let source = PushSource()
    let vault = ShrinkingVault()
    let (model, _) = try await heldModel(vault, source: source)
    source.send(.omniFocus(.notRunning))
    await waitFor { model.omniFocusState == .notRunning }
    model.approveHeldRemoval()
    await waitFor { model.removalApproved }
    #expect(!model.removalKept)
    await vault.makeUnavailable()
    source.send(.omniFocus(.background))
    await waitFor { model.omniFocusState == .background }
    model.refresh()
    await waitFor { model.importOutcomes == 3 }
    #expect(model.heldLineRemoval.count == 4)
    #expect(model.removalApproved)
    // S4-4d: the notice says the budget note was not read in full.
    #expect(model.removalKept)
  }

  @MainActor @Test func aChangedHeldSetAfterRemoveShowsTheButtonAgain() async throws {
    let source = PushSource()
    let vault = ShrinkingVault()
    let (model, keys) = try await heldModel(vault, source: source)
    source.send(.omniFocus(.notRunning))
    await waitFor { model.omniFocusState == .notRunning }
    model.approveHeldRemoval()
    await waitFor { model.removalApproved }
    await vault.drop(Set(keys.dropLast()))
    source.send(.omniFocus(.background))
    await waitFor { model.omniFocusState == .background }
    model.refresh()
    await waitFor { model.importOutcomes == 3 }
    #expect(model.heldLineRemoval.map(\.key) == Array(keys.dropLast()))
    #expect(!model.removalApproved)
  }
}

// MARK: - U-3: the store's logged time on the feed's paths

/// A store whose time-entry reads fail while `failing` is set, and add one invented unreadable
/// row while `withAnUnreadableRow` is set; everything else is the inner one.
final class EntriesFailingStore: Store, NoCaptures {
  let inner = InMemoryStore(timeZone: DemoVault.calendar.timeZone)
  private let flag = Mutex(false)
  private let unreadableRow = Mutex(false)
  private let namesFailing = Mutex(false)
  private let boundariesFailing = Mutex(false)
  struct Unreadable: Error {}

  func setFailing(_ failing: Bool) { flag.withLock { $0 = failing } }
  /// `stored()` throws, as over a damaged entity row (BK).
  func setNamesFailing(_ failing: Bool) { namesFailing.withLock { $0 = failing } }
  func setUnreadableRow(_ on: Bool) { unreadableRow.withLock { $0 = on } }
  /// `dayBoundaries(in:)` throws (TD).
  func setBoundariesFailing(_ failing: Bool) { boundariesFailing.withLock { $0 = failing } }

  func identityMap() async throws -> VersionedIdentityMap { try await inner.identityMap() }
  func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) async throws {
    try await inner.commit(
      workspace, identities: identities, expectedVersion: expectedVersion, at: now, run: run)
  }
  func lastCommittedImport() async throws -> ImportRun? { try await inner.lastCommittedImport() }
  func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) async throws {
    try await inner.recordFailure(run, kind)
  }
  func lastImportAttempt() async throws -> ImportRun? { try await inner.lastImportAttempt() }
  func workspace() async throws -> Workspace { try await inner.workspace() }
  func stored() async throws -> StoredWorkspace {
    if namesFailing.withLock({ $0 }) { throw Unreadable() }
    return try await inner.stored()
  }
  func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry> {
    if flag.withLock({ $0 }) { throw Unreadable() }
    let read = try await inner.timeEntries(in: days)
    guard unreadableRow.withLock({ $0 }) else { return read }
    let problem = UnreadableRow<TimeEntry>(
      id: TimeEntryID(uuid: UUID()), day: days.upperBound,
      problem: .unreadable(column: "time_entry.minutes"))
    return TimeRows(rows: read.rows, problems: read.problems + [problem])
  }
  func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary> {
    if boundariesFailing.withLock({ $0 }) { throw Unreadable() }
    return try await inner.dayBoundaries(in: days)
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
    try await inner.commands(limit: limit)
  }
}

/// One invented workbook entry for Italian, `daysBefore` days before Demo's now.
private func logItalian(_ store: any Store, daysBefore: Int) async throws {
  let workspace = try await store.workspace()
  let italian = try #require(workspace.lines.first { $0.key == "italian" })
  let today = try #require(LocalDay(containing: DemoEnvironment.now, timeZone: workspace.timeZone))
  let day = try #require(today.adding(days: -daysBefore))
  let entry = try TimeEntry.validated(
    day: day, clock: nil, minutes: 45, subject: .line(italian.id), source: .excel,
    sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Lesson"))
  try await store.apply(TimeChange(insertedEntries: [Identified(entry)]), at: DemoEnvironment.now)
}

/// Italian's last activity on Lines, as the model shows it; nil while nothing is shown.
@MainActor private func italianLast(_ model: AppModel) -> LastActivity? {
  guard case .loaded(let overview) = model.state else { return nil }
  return overview.lines().tiers.flatMap(\.rows).first { $0.line.key == "italian" }?.activity.last
}

/// Demo's Italian: last completion 2 September, `quiet for 29 days` without logged time.
@Suite(.serialized) struct LoggedTimeFeedTests {
  @MainActor @Test func theLaunchReadShowsLoggedTime() async throws {
    let store = try await storeWithAnImport()
    try await logItalian(store, daysBefore: 3)
    let model = liveModel(live(.notRunning, store: store))
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    #expect(italianLast(model) == .daysAgo(3))
    #expect(!model.loggedTimeUnreadable)
  }

  /// Finding 1: both rebuilds from what is shown keep the logged time.
  @MainActor @Test func midnightAndTheDeadlineRuleKeepTheLoggedTime() async throws {
    let store = try await storeWithAnImport()
    try await logItalian(store, daysBefore: 3)
    let time = SettableClock(DemoEnvironment.now)
    let model = liveModel(live(.notRunning, store: store, clock: time.clock))
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    #expect(italianLast(model) == .daysAgo(3))
    let tomorrow = DemoEnvironment.now.addingTimeInterval(9 * 3_600)
    time.set(tomorrow)
    NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
    await waitFor {
      if case .loaded(let overview) = model.state { overview.now == tomorrow } else { false }
    }
    #expect(italianLast(model) == .daysAgo(4))
    model.setDeadlineRule(DeadlineRule(mode: .dueDateAndTag, tag: "deadline", fallback: "deadline"))
    guard case .loaded(let ruled) = model.state else {
      Issue.record("not loaded")
      return
    }
    #expect(ruled.deadlineRule.mode == .dueDateAndTag)
    #expect(italianLast(model) == .daysAgo(4))
  }

  /// PR #90 round 1: a day stored ahead counts when it comes, with no import (OmniFocus is not
  /// running): the day change reads the entries again.
  @MainActor @Test func aDayStoredAheadCountsWhenItComes() async throws {
    let store = try await storeWithAnImport()
    try await logItalian(store, daysBefore: -1)
    let time = SettableClock(DemoEnvironment.now)
    let model = liveModel(live(.notRunning, store: store, clock: time.clock))
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    #expect(italianLast(model) == .quiet(days: 29))
    let tomorrow = DemoEnvironment.now.addingTimeInterval(9 * 3_600)
    time.set(tomorrow)
    NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
    await waitFor { italianLast(model) == .today }
    #expect(italianLast(model) == .today)
    #expect(model.importOutcomes == 0)
  }

  /// Finding 2: a committed import reads the entries again.
  @MainActor @Test func theReloadAfterAnImportReadsNewEntries() async throws {
    let store = InMemoryStore(timeZone: DemoVault.calendar.timeZone)
    let model = liveModel(live(.background, store: store))
    model.start()
    await waitFor { model.importOutcomes == 1 }
    #expect(italianLast(model) == .quiet(days: 29))
    try await logItalian(store, daysBefore: 3)
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(italianLast(model) == .daysAgo(3))
  }

  /// Q2 (owner, 2026-12-07): a failed read at launch shows completions only, with the note.
  @MainActor @Test func aFailedLaunchReadShowsTodayWithTheNote() async throws {
    let store = EntriesFailingStore()
    try await AppEnvironment.demo(snapshot: trackedSnapshot, store: store).coordinator.service
      .run(ImportRequest(trigger: .launch))
    try await logItalian(store, daysBefore: 3)
    store.setFailing(true)
    let model = liveModel(live(.notRunning, store: store))
    model.start()
    await waitFor { isLoaded(model.state) && model.omniFocusState == .notRunning }
    #expect(italianLast(model) == .quiet(days: 29))
    #expect(model.loggedTimeUnreadable)
    #expect(LiveNote.notes(model).contains(.loggedTimeUnreadable))
  }

  /// PR #149 round 1: the exports' days reach the model from the import, with the rows they describe.
  @MainActor @Test func theExportsDaysReachTheModel() async throws {
    let zone = DemoVault.calendar.timeZone
    let today = try #require(LocalDay(containing: DemoEnvironment.now, timeZone: zone))
    let mapping = try TimeLogMapping.validated(
      from: today, timeZone: zone,
      rules: [TimeLogRule(activity: "Tea", target: .lifeOps(.food), also: [], background: false)])
    let record = TimeLogRecord(
      activity: "Tea", duration: 30, from: try #require(WallMinute(day: today, hour: 8, minute: 0)),
      to: try #require(WallMinute(day: today, hour: 8, minute: 30)))
    let saved = DemoEnvironment.now.addingTimeInterval(-600)
    let source = OneExport(mapping: mapping, file: TimeLogFile(modified: saved, records: [record]))
    let model = liveModel(live(.background, store: try await storeWithAnImport(), timeLog: source))
    #expect(model.timeLogDays == nil)
    model.start()
    await waitFor { model.importOutcomes == 1 }
    let days = try #require(model.timeLogDays)
    #expect(days.newest == saved && days.lastDay == today && days.days == [today: saved])
    #expect(model.timeLogStatus.map { if case .stored = $0 { true } else { false } } == true)
  }

  /// TD: the day boundaries are read with the entries, on their own: a failed read of them is
  /// `failed` and leaves the entries read.
  @MainActor @Test func theDayBoundariesAreReadOnTheirOwn() async throws {
    let store = EntriesFailingStore()
    try await AppEnvironment.demo(snapshot: trackedSnapshot, store: store).coordinator.service
      .run(ImportRequest(trigger: .launch))
    let zone = DemoVault.calendar.timeZone
    let today = try #require(LocalDay(containing: DemoEnvironment.now, timeZone: zone))
    let minute = (DemoEnvironment.now.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60
    let wake = try DayBoundary.validated(
      kind: .wake, at: Date(timeIntervalSinceReferenceDate: minute - 3600), timeZone: zone,
      day: today, source: .health)
    try await store.apply(
      TimeChange(insertedBoundaries: [Identified(wake)]), at: DemoEnvironment.now)
    let model = liveModel(live(.background, store: store))
    #expect(model.dayBoundaries == .notRead)
    model.start()
    await waitFor { model.importOutcomes == 1 }
    guard case .read(let rows) = model.dayBoundaries else {
      Issue.record("the boundaries read")
      return
    }
    #expect(rows.map(\.value) == [wake])
    store.setBoundariesFailing(true)
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(model.dayBoundaries == .failed)
    #expect(!model.loggedTimeUnreadable)
  }

  /// The names that go with a text are chosen from all the stored hours: before a read, after one
  /// that failed and over rows that did not read, none goes (LT3d-2).
  @MainActor @Test func theNamesGoOnlyFromHoursReadInFull() async throws {
    let store = EntriesFailingStore()
    try await AppEnvironment.demo(snapshot: trackedSnapshot, store: store).coordinator.service
      .run(ImportRequest(trigger: .launch))
    try await logItalian(store, daysBefore: 3)
    let model = liveModel(live(.background, store: store))
    func names() -> NamesThatGo? { model.assistantInput(Locale(identifier: "en_GB")).names }
    #expect(names() == nil)
    model.assistant.setSendsNames(true)
    #expect(names() == .hoursNotRead)
    // A feed that has read nothing yet holds no entry, which is not "no entry stored".
    let feed = SourceFeed(
      environment: nil, deadlineRule: model.deadlineRule, milestoneRule: model.milestoneRule)
    #expect(feed.hoursRead == .notReadYet)
    store.setFailing(true)
    model.start()
    await waitFor { model.importOutcomes == 1 }
    #expect(names() == .hoursNotRead)
    store.setFailing(false)
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    guard case .names = names() else {
      Issue.record("hours read in full give the names")
      return
    }
    store.setUnreadableRow(true)
    model.refresh()
    await waitFor { model.importOutcomes == 3 }
    #expect(names() == .hoursNotRead)
    store.setUnreadableRow(false)
    model.refresh()
    await waitFor { model.importOutcomes == 4 }
    #expect(names() != .hoursNotRead)
    model.assistant.setSendsNames(false)
    #expect(names() == nil)
  }

  /// Q2: a failed read on a reload keeps what was shown; a good read clears the note.
  @MainActor @Test func aFailedReloadKeepsTheLoggedTimeShown() async throws {
    let store = EntriesFailingStore()
    let model = liveModel(live(.background, store: store))
    model.start()
    await waitFor { model.importOutcomes == 1 }
    try await logItalian(store, daysBefore: 3)
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(italianLast(model) == .daysAgo(3))
    store.setFailing(true)
    model.refresh()
    await waitFor { model.importOutcomes == 3 }
    #expect(italianLast(model) == .daysAgo(3))
    #expect(model.loggedTimeUnreadable)
    store.setFailing(false)
    model.refresh()
    await waitFor { model.importOutcomes == 4 }
    #expect(!model.loggedTimeUnreadable)
  }

  /// The app hands the rule its entries and lines, and leaving a line out while the names are on
  /// takes its names away at once (PR #142 round 1).
  @MainActor @Test func leavingALineOutTakesItsNamesAway() async throws {
    let store = try await storeWithAnImport()
    let workspace = try await store.workspace()
    let italian = try #require(workspace.lines.first { $0.key == "italian" })
    let other = try #require(workspace.lines.first { $0.key != "italian" })
    let day = try #require(LocalDay(containing: DemoEnvironment.now, timeZone: workspace.timeZone))
    let entries = try [(italian, "Verb tables"), (other, "Humming")].map { line, name in
      Identified(
        try TimeEntry.validated(
          day: day, clock: nil, minutes: 20, subject: .line(line.id), source: .manual,
          activity: name))
    }
    try await store.apply(TimeChange(insertedEntries: entries), at: DemoEnvironment.now)
    let model = liveModel(live(.background, store: store))
    model.start()
    await waitFor { model.importOutcomes == 1 }
    func input() -> AssistantInput { model.assistantInput(Locale(identifier: "en_GB")) }
    #expect(input().goes?.names == [])
    model.assistant.setSendsNames(true)
    #expect(input().names == .names(["Humming", "Verb tables"]))
    #expect(input().goes?.names == ["Humming", "Verb tables"])
    model.assistant.leaveOut(["italian"], shown: Set(workspace.lines.map(\.key)))
    #expect(input().goes?.names == ["Humming"])
    model.assistant.putBack("italian")
    #expect(input().goes?.names == ["Humming", "Verb tables"])
  }

  /// PR #90 round 1 (owner): a read that returns an unreadable row shows the same note, and the
  /// readable rows still count; a later read with none clears it.
  @MainActor @Test func anUnreadableRowShowsTheNoteAndTheRestCounts() async throws {
    let store = EntriesFailingStore()
    let model = liveModel(live(.background, store: store))
    model.start()
    await waitFor { model.importOutcomes == 1 }
    try await logItalian(store, daysBefore: 3)
    store.setUnreadableRow(true)
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(italianLast(model) == .daysAgo(3))
    #expect(model.loggedTimeUnreadable)
    #expect(LiveNote.notes(model).contains(.loggedTimeUnreadable))
    store.setUnreadableRow(false)
    model.refresh()
    await waitFor { model.importOutcomes == 3 }
    #expect(italianLast(model) == .daysAgo(3))
    #expect(!model.loggedTimeUnreadable)
  }
}

/// U-4: Live reads the workbook's mapping file with the store, at launch and after each
/// committed import; Demo has none.
@Suite(.serialized) struct WorkbookMappingFeedTests {
  final class Reads: Sendable {
    let count = Mutex(0)
    let result = Mutex<Result<WorkbookMapping, WorkbookUnavailable>>(.failure(.mappingMissing))
  }

  @MainActor @Test func theLaunchAndEachImportReadTheMappingFile() async throws {
    let reads = Reads()
    let reader = WorkbookMappingReader {
      reads.count.withLock { $0 += 1 }
      return reads.result.withLock { $0 }
    }
    let store = try await storeWithAnImport()
    let model = liveModel(live(.background, store: store, workbookMapping: reader))
    model.start()
    await waitFor { model.importOutcomes == 1 }
    #expect(reads.count.withLock { $0 } == 2)
    #expect(model.lineWorkbook.mapping == .failure(.mappingMissing))
    // Live with no workbook chosen (owner decision 5; PR #92 round 1).
    #expect(!model.lineWorkbook.workbookChosen)
    reads.result.withLock { $0 = .failure(.mappingInvalid) }
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(model.lineWorkbook.mapping == .failure(.mappingInvalid))
  }

  /// U-9: aTimeLogger's mapping file is read with the workbook's, at launch and after each
  /// committed import; Live with no exports folder chosen says so. The Assistant's answer line
  /// takes one that does not read as a stop, and a missing one not (LT3d).
  @MainActor @Test func aTimeLoggersMappingIsReadWithTheWorkbooks() async throws {
    final class TimeLogReads: Sendable {
      let count = Mutex(0)
      let result = Mutex<Result<TimeLogMapping, TimeLogUnavailable>>(.failure(.mappingMissing))
    }
    let state = TimeLogReads()
    let reader = TimeLogMappingReader {
      state.count.withLock { $0 += 1 }
      return state.result.withLock { $0 }
    }
    let store = try await storeWithAnImport()
    let model = liveModel(live(.background, store: store, timeLogMapping: reader))
    model.start()
    await waitFor { model.importOutcomes == 1 }
    #expect(state.count.withLock { $0 } == 2)
    #expect(
      model.lineWorkbook.timeLog == .init(mapping: .failure(.mappingMissing), folderChosen: false))
    #expect(!model.assistantInput(Locale(identifier: "en_GB")).mappingUnreadable)
    model.assistant.setSendsNames(true)
    #expect(model.assistantInput(Locale(identifier: "en_GB")).names != .mappingUnreadable)
    state.result.withLock { $0 = .failure(.mappingInvalid) }
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(model.lineWorkbook.timeLog?.mapping == .failure(.mappingInvalid))
    #expect(model.assistantInput(Locale(identifier: "en_GB")).mappingUnreadable)
    #expect(model.assistantInput(Locale(identifier: "en_GB")).names == .mappingUnreadable)
  }

  /// Demo reads its invented mapping, never a file (X5).
  @MainActor @Test func demoReadsItsInventedMapping() async throws {
    let model = AppModel(isTestHost: false, settings: CountingSettings("demo")) {
      $0 == .demo ? try? AppEnvironment.demo(snapshot: trackedSnapshot) : nil
    }
    model.start()
    await waitFor { isLoaded(model.state) }
    let mapping = try #require(DemoWorkbook.mapping)
    #expect(model.lineWorkbook.mapping == .success(mapping))
    #expect(model.lineWorkbook.workbookChosen)
    // Demo has no aTimeLogger section (U-9).
    #expect(model.lineWorkbook.timeLog == nil)
  }
}
