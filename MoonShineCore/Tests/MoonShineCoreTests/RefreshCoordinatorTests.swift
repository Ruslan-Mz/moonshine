import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// Collects the coordinator's events.
actor EventLog {
  private(set) var events: [RefreshEvent] = []

  func append(_ event: RefreshEvent) {
    events.append(event)
  }

  func count(_ event: RefreshEvent) -> Int {
    events.filter { $0 == event }.count
  }

  var started: [ImportTrigger] {
    events.compactMap { if case .started(let trigger, _) = $0 { trigger } else { nil } }
  }

  var startedAt: [Date] {
    events.compactMap { if case .started(_, let at) = $0 { at } else { nil } }
  }

  /// The triggers of the hours read alone that were shown (U-17).
  var hoursStarted: [ImportTrigger] {
    events.compactMap { if case .hoursStarted(let trigger, _) = $0 { trigger } else { nil } }
  }

  var hoursStartedAt: [Date] {
    events.compactMap { if case .hoursStarted(_, let at) = $0 { at } else { nil } }
  }
}

extension RefreshEvent {
  var endsAnImport: Bool {
    switch self {
    case .committed, .notCommitted: true
    default: false
    }
  }
}

/// Yields the given signals, then ends.
struct ListSource: ChangeSignalSource {
  let list: [ChangeSignal]

  func signals() -> AsyncStream<ChangeSignal> {
    AsyncStream { continuation in
      for signal in list { continuation.yield(signal) }
      continuation.finish()
    }
  }
}

/// A workbook with no stamps, so every import reads it, whose every read waits on the gate.
struct HeldWorkbook: TimeSource {
  let gate: SettleGate

  func stamps() async -> WorkbookStamps { WorkbookStamps(workbook: nil, mapping: nil) }

  func read() async -> WorkbookInput {
    await gate.sleep(.zero)
    return .unavailable(.mappingMissing)
  }
}

/// The settle's sleep: every settle waits until the test opens the gate.
actor SettleGate {
  private var waiting: [CheckedContinuation<Void, Never>] = []
  private(set) var asked: [Duration] = []

  var sleepers: Int { waiting.count }

  func sleep(_ duration: Duration) async {
    asked.append(duration)
    await withCheckedContinuation { waiting.append($0) }
  }

  func open() {
    for continuation in waiting { continuation.resume() }
    waiting = []
  }
}

/// A coordinator over a real `ImportService` and `InMemoryStore`, with one settable clock and
/// a settle that ends only when the test says so.
struct Rig {
  static let start = Date(timeIntervalSince1970: 1_790_000_000)

  let provider: GatedTaskProvider
  let time = SettableClock(Rig.start)
  let store = InMemoryStore()
  let service: ImportService
  let coordinator: RefreshCoordinator
  let log = EventLog()
  let gate = SettleGate()

  init(
    open: Bool = true, timerInterval: Duration = .seconds(15 * 60),
    workbook: (any TimeSource)? = nil
  ) {
    provider = GatedTaskProvider(open: open)
    service = ImportService(
      tasks: provider, notes: DemoVault(), store: store, importer: Importer(metaTagGroups: []),
      vaultTimeZone: { TestWorld.timeZone }, workbook: workbook, clock: time.clock)
    coordinator = RefreshCoordinator(
      service: service, timerInterval: timerInterval, sleep: { [gate] in await gate.sleep($0) })
    let (events, log) = (coordinator.events, log)
    Task { for await event in events { await log.append(event) } }
  }

  func send(_ signals: ChangeSignal...) async {
    for signal in signals { await coordinator.handle(signal) }
  }

  /// Sends what makes the coordinator see `trigger`; resign-active after its settle.
  func signal(_ trigger: ImportTrigger) async {
    switch trigger {
    case .launch: await send(.launch)
    case .manual: await send(.manual)
    case .timer: await send(.timer)
    case .resignActive:
      await send(.omniFocus(.frontmost), .omniFocus(.background))
      await settle()
    }
  }

  /// Ends the open settle, and waits until the coordinator has taken its request.
  func settle() async {
    await eventually { await gate.sleepers > 0 }
    await gate.open()
    await eventually { await coordinator.settling == nil }
  }

  func committed(_ count: Int) async {
    await eventually { await log.count(.committed) == count }
  }

  /// Gives a wrongly started import time to show itself before a negative check.
  func quiesce() async {
    for _ in 0..<500 { await Task.yield() }
  }

  func lastTrigger() async throws -> ImportTrigger? {
    try await store.lastCommittedImport()?.trigger
  }
}

@Suite struct RefreshCoordinatorTests {
  @Test func signalsDuringAnImportStartExactlyOneMoreImport() async throws {
    let rig = Rig(open: false)
    await rig.send(.omniFocus(.background), .launch)
    await eventually { await rig.provider.calls == 1 }
    await rig.send(.manual, .manual, .manual)
    await rig.signal(.resignActive)
    await rig.quiesce()
    // The coordinator holds the follow-up itself; the service's own queue stays empty.
    #expect(await rig.service.followUpRequests == 0)
    #expect(await rig.provider.calls == 1)
    await rig.provider.open()
    await rig.committed(2)
    await rig.quiesce()
    #expect(await rig.provider.calls == 2)
    #expect(await rig.log.started == [.launch, .resignActive])
  }

  /// A signal while OmniFocus is frontmost is dropped, not held: resign-active brings its own
  /// request, and a quit then reports only the state (owner, 2026-11-05).
  @Test func aSignalWhileOmniFocusIsFrontmostIsDroppedAndResignActiveImportsOnItsOwn()
    async throws
  {
    let rig = Rig()
    await rig.send(.omniFocus(.frontmost), .launch, .timer)
    await rig.quiesce()
    #expect(await rig.provider.calls == 0)
    await rig.send(.omniFocus(.background))
    await rig.settle()
    await rig.committed(1)
    #expect(try await rig.lastTrigger() == .resignActive)
    #expect(await rig.provider.calls == 1)

    let quit = Rig()
    await quit.send(
      .omniFocus(.frontmost), .launch, .omniFocus(.notRunning), .omniFocus(.background))
    await eventually { await quit.log.count(.omniFocusState(.notRunning)) == 1 }
    await quit.quiesce()
    #expect(await quit.provider.calls == 0)
    #expect(await quit.log.count(.omniFocusNotRunning) == 0)
    #expect(await quit.log.count(.omniFocusState(.notRunning)) == 1)
  }

  @Test func refreshIsAllowedWhileOmniFocusIsFrontmost() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.frontmost), .manual)
    await rig.committed(1)
    #expect(try await rig.lastTrigger() == .manual)
  }

  @Test func theTimerIsSkippedWithinTheIntervalFromTheLastImportsStart() async throws {
    let rig = Rig(open: false)
    await rig.send(.omniFocus(.background))
    // The first tick, before any commit, imports; the import commits 11 s after it.
    await rig.send(.timer)
    await eventually { await rig.provider.calls == 1 }
    rig.time.advance(by: .seconds(11))
    await rig.provider.open()
    await rig.committed(1)

    rig.time.advance(by: .seconds(15 * 60 - 12))
    await rig.send(.timer)
    await rig.quiesce()
    #expect(await rig.provider.calls == 1)

    rig.time.advance(by: .seconds(1))
    await rig.send(.timer)
    await rig.committed(2)

    // A failed import is not a start the timer counts from.
    rig.time.advance(by: .seconds(10 * 60))
    await rig.provider.setFailing(true)
    await rig.send(.manual)
    await eventually { await rig.log.count(.notCommitted(.other)) == 1 }
    await rig.provider.setFailing(false)
    rig.time.advance(by: .seconds(5 * 60))
    await rig.send(.timer)
    await rig.committed(3)
    #expect(await rig.log.started == [.timer, .timer, .manual, .timer])
  }

  /// Over an empty store: frontmost drops the tick, and with OmniFocus not running there are no
  /// stored lines to read the hours on, so nothing is read and nothing said (U-17, critic 4).
  @Test func theTimerImportsNothingWhileOmniFocusIsFrontmostOrNotRunning() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.frontmost), .timer, .omniFocus(.notRunning), .timer)
    await rig.quiesce()
    #expect(await rig.provider.calls == 0)
    #expect(await rig.log.count(.omniFocusNotRunning) == 0)
    #expect(await rig.log.hoursStarted.isEmpty)
    #expect(await rig.log.count(.hoursEnded) == 0)
  }

  /// U-17: with OmniFocus not running, a launch, ⌘R and the timer read the hours alone; the tick
  /// silently, the others shown with the service clock's wall time. The tasks are not read.
  @Test func withOmniFocusNotRunningTheHoursAreReadForLaunchRefreshAndTimer() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.background), .manual)
    await rig.committed(1)
    rig.time.advance(by: .seconds(60))
    await rig.send(.omniFocus(.notRunning), .launch)
    await eventually { await rig.log.count(.hoursEnded) == 1 }
    await rig.send(.manual)
    await eventually { await rig.log.count(.hoursEnded) == 2 }
    await rig.send(.timer)
    await eventually { await rig.log.count(.hoursEnded) == 3 }
    await rig.quiesce()
    #expect(await rig.log.hoursStarted == [.launch, .manual])
    let later = Rig.start.addingTimeInterval(60)
    #expect(await rig.log.hoursStartedAt == [later, later])
    #expect(await rig.log.started == [.manual])
    #expect(await rig.log.count(.omniFocusNotRunning) == 2)
    #expect(await rig.provider.calls == 1)
    #expect(await rig.service.hoursPass?.committed == false)
  }

  /// A ⌘R that joined a pending tick is not silent (decisions 2): the test is every trigger, not
  /// the one recorded, which stays the tick's.
  @Test func aRefreshThatJoinedATickIsShown() async throws {
    let hold = SettleGate()
    let rig = Rig(workbook: HeldWorkbook(gate: hold))
    await rig.send(.omniFocus(.background), .manual)
    await eventually { await hold.sleepers > 0 }
    await hold.open()
    await rig.committed(1)
    // An hours run reads the workbook and waits on the gate; a tick, then a ⌘R, join behind it.
    await rig.send(.omniFocus(.notRunning), .manual)
    await eventually { await hold.sleepers > 0 }
    await rig.send(.timer, .manual)
    await hold.open()
    await eventually { await hold.sleepers > 0 }
    await hold.open()
    await eventually { await rig.log.count(.hoursEnded) == 2 }
    #expect(await rig.log.hoursStarted == [.manual, .timer])
  }

  @Test func aPausedCoordinatorReadsNoHours() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.background), .manual)
    await rig.committed(1)
    await rig.coordinator.setPaused(true)
    await rig.send(.omniFocus(.notRunning), .launch, .manual, .timer)
    await rig.quiesce()
    #expect(await rig.log.hoursStarted.isEmpty)
    #expect(await rig.log.count(.hoursEnded) == 0)
    #expect(await rig.log.count(.omniFocusNotRunning) == 0)
  }

  /// A request during an hours run waits for it, and imports once OmniFocus runs.
  @Test func aRequestDuringAnHoursRunWaitsForIt() async throws {
    let hold = SettleGate()
    let rig = Rig(workbook: HeldWorkbook(gate: hold))
    await rig.send(.omniFocus(.background), .manual)
    await eventually { await hold.sleepers > 0 }
    await hold.open()
    await rig.committed(1)
    await rig.send(.omniFocus(.notRunning), .manual)
    await eventually { await hold.sleepers > 0 }
    await rig.send(.omniFocus(.background), .manual)
    await rig.quiesce()
    #expect(await rig.provider.calls == 1)
    await hold.open()
    await eventually { await rig.provider.calls == 2 }
    await eventually { await hold.sleepers > 0 }
    await hold.open()
    await rig.committed(2)
    let ends = await rig.log.events.filter { $0 == .hoursEnded || $0.endsAnImport }
    #expect(ends == [.committed, .hoursEnded, .committed])
  }

  /// PR #141 round 1: a store that cannot say whether it holds a commit goes on to the run, which
  /// records that it could not be read and ends as any hours run does.
  @Test func anHoursRunOverAnUnreadableStoreEndsAndIsRecorded() async throws {
    let store = UnreadableStore()
    let service = ImportService(
      tasks: GatedTaskProvider(open: true), notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: []), vaultTimeZone: { TestWorld.timeZone },
      workbook: nil, clock: SettableClock(Rig.start).clock)
    let coordinator = RefreshCoordinator(
      service: service, timerInterval: RefreshCoordinator.minimumTimerInterval)
    let log = EventLog()
    Task { for await event in coordinator.events { await log.append(event) } }
    await coordinator.handle(.omniFocus(.background))
    await coordinator.handle(.manual)
    await eventually { await log.count(.committed) == 1 }
    await store.setUnreadable(true)
    await coordinator.handle(.omniFocus(.notRunning))
    await coordinator.handle(.manual)
    await eventually { await log.count(.hoursEnded) == 1 }
    #expect(await log.hoursStarted == [.manual])
    #expect(await service.hoursStoreUnreadable)
  }

  /// The timer counts from the last commit's start; an hours run is no commit (U-17).
  @Test func anHoursRunDoesNotMoveTheTimersReference() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.background), .manual)
    await rig.committed(1)
    rig.time.advance(by: .seconds(10 * 60))
    await rig.send(.omniFocus(.notRunning), .manual)
    await eventually { await rig.log.count(.hoursEnded) == 1 }
    rig.time.advance(by: .seconds(6 * 60))
    await rig.send(.omniFocus(.background), .timer)
    await rig.committed(2)
    #expect(await rig.log.started == [.manual, .timer])
  }

  @Test func nothingImportsWhileOmniFocusIsNotRunningAndTheModelIsTold() async throws {
    let rig = Rig(open: false)
    await rig.send(.omniFocus(.notRunning), .launch, .manual)
    await eventually { await rig.log.count(.omniFocusNotRunning) == 2 }
    #expect(await rig.provider.calls == 0)

    // A ⌘R left pending when OmniFocus quits is dropped, and said so.
    await rig.send(.omniFocus(.background), .manual)
    await eventually { await rig.provider.calls == 1 }
    await rig.send(.manual, .omniFocus(.notRunning))
    await rig.provider.open()
    await rig.committed(1)
    await eventually { await rig.log.count(.omniFocusNotRunning) == 3 }
    await rig.quiesce()
    #expect(await rig.provider.calls == 1)
    #expect(await rig.log.count(.omniFocusState(.notRunning)) == 2)
    #expect(await rig.log.count(.omniFocusState(.background)) == 1)
  }

  @Test func aPendingImportDoesNotStartOnceOmniFocusIsFrontmostUnlessARefreshJoinedIt()
    async throws
  {
    let dropped = Rig(open: false)
    await dropped.send(.omniFocus(.background), .launch)
    await eventually { await dropped.provider.calls == 1 }
    await dropped.signal(.resignActive)
    await dropped.send(.omniFocus(.frontmost))
    await dropped.provider.open()
    await dropped.committed(1)
    await dropped.quiesce()
    #expect(await dropped.provider.calls == 1)

    let refreshed = Rig(open: false)
    await refreshed.send(.omniFocus(.background), .launch)
    await eventually { await refreshed.provider.calls == 1 }
    await refreshed.signal(.resignActive)
    await refreshed.send(.manual, .omniFocus(.frontmost))
    await refreshed.provider.open()
    await refreshed.committed(2)
    // Resign-active stays recorded, so its median keeps the signal (owner, 2026-11-05).
    #expect(try await refreshed.lastTrigger() == .resignActive)

    // A return within the settle is not a leave: the ⌘R that joined meanwhile is recorded as
    // ⌘R (owner, 2026-11-07).
    let returned = Rig(open: false)
    await returned.send(.omniFocus(.background), .launch)
    await eventually { await returned.provider.calls == 1 }
    await returned.send(.omniFocus(.frontmost), .omniFocus(.background), .manual)
    await returned.send(.omniFocus(.frontmost))
    await returned.provider.open()
    await returned.committed(2)
    #expect(try await returned.lastTrigger() == .manual)
  }

  /// Owner, 2026-11-05: a pending request that starts only because a joined ⌘R exempts it from
  /// the frontmost drop is recorded as ⌘R, with ⌘R's own wait.
  @Test func aRefreshThatAloneStartsAPendingImportIsRecordedAsARefresh() async throws {
    let rig = Rig(open: false)
    await rig.send(.omniFocus(.background), .manual)
    await eventually { await rig.provider.calls == 1 }
    await rig.send(.timer)
    rig.time.advance(by: .seconds(5))
    await rig.send(.manual, .omniFocus(.frontmost))
    rig.time.advance(by: .seconds(20))
    await rig.provider.open()
    await rig.committed(2)
    let run = try #require(try await rig.store.lastCommittedImport())
    #expect(run.trigger == .manual)
    #expect(run.waited == .seconds(20))
  }

  @Test func quittingOmniFocusWhileFrontmostStartsNothing() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.frontmost), .omniFocus(.notRunning))
    await rig.quiesce()
    #expect(await rig.provider.calls == 0)
    #expect(await rig.log.started.isEmpty)
  }

  @Test func aResignActiveRequestOutranksEveryOtherAndOtherwiseTheFirstIsRecorded()
    async throws
  {
    let table: [(first: ImportTrigger, then: ImportTrigger, recorded: ImportTrigger)] = [
      (.launch, .resignActive, .resignActive), (.manual, .resignActive, .resignActive),
      (.timer, .resignActive, .resignActive), (.resignActive, .launch, .resignActive),
      (.resignActive, .manual, .resignActive), (.resignActive, .timer, .resignActive),
      (.manual, .timer, .manual), (.timer, .manual, .timer), (.launch, .manual, .launch),
    ]
    for row in table {
      let rig = Rig(open: false)
      await rig.send(.omniFocus(.background), .launch)
      await eventually { await rig.provider.calls == 1 }
      await rig.signal(row.first)
      await rig.signal(row.then)
      await rig.provider.open()
      await rig.committed(2)
      #expect(try await rig.lastTrigger() == row.recorded, "\(row.first) then \(row.then)")
    }
  }

  @Test func signalsBeforeTheFirstStateWaitForIt() async throws {
    let rig = Rig()
    await rig.send(.launch, .manual)
    await rig.quiesce()
    #expect(await rig.provider.calls == 0)
    await rig.coordinator.run(ListSource(list: [.omniFocus(.background)]))
    await rig.committed(1)
    await rig.quiesce()
    #expect(await rig.provider.calls == 1)
    #expect(try await rig.lastTrigger() == .launch)
  }

  @Test func aSourceThatEndsWithoutAStateDropsItsPendingRequestsAndSaysSo() async throws {
    let rig = Rig()
    await rig.send(.launch)
    await rig.coordinator.run(ListSource(list: []))
    await eventually { await rig.log.count(.omniFocusNotRunning) == 1 }
    #expect(await rig.log.count(.omniFocusState(.notRunning)) == 1)
    await rig.send(.manual)
    await eventually { await rig.log.count(.omniFocusNotRunning) == 2 }
    #expect(await rig.provider.calls == 0)
  }

  @Test func aTimerIntervalUnderFifteenMinutesIsFifteen() async {
    #expect(Rig(timerInterval: .seconds(60)).coordinator.timerInterval == .seconds(15 * 60))
    #expect(Rig(timerInterval: .seconds(30 * 60)).coordinator.timerInterval == .seconds(30 * 60))
  }

  @Test func aTickDuringAnImportStartsNoFollowUp() async throws {
    let rig = Rig(open: false)
    await rig.send(.omniFocus(.background), .manual)
    await eventually { await rig.provider.calls == 1 }
    rig.time.advance(by: .seconds(5))
    await rig.send(.timer)
    await rig.provider.open()
    await rig.committed(1)
    await rig.quiesce()
    #expect(await rig.provider.calls == 1)
  }

  @Test func theFollowUpRecordsTheWaitFromItsSignal() async throws {
    let rig = Rig(open: false)
    await rig.send(.omniFocus(.background), .launch)
    await eventually { await rig.provider.calls == 1 }
    rig.time.advance(by: .seconds(2))
    await rig.send(.manual)
    rig.time.advance(by: .seconds(9))
    await rig.provider.open()
    await rig.committed(2)
    let run = try #require(try await rig.store.lastCommittedImport())
    #expect(run.trigger == .manual)
    #expect(run.waited == .seconds(9))
  }

  /// S4-4c-1: the kind of a failed import reaches the model; an error with no kind is `other`.
  @Test func aFailedImportReportsItsKind() async throws {
    struct Denied: ImportFailureKind { var importFailure: ImportFailure { .permissionDenied } }
    let rig = Rig()
    await rig.send(.omniFocus(.background))
    let cases: [(any Error, ImportFailure)] = [
      (Denied(), .permissionDenied), (GatedTaskProvider.Unreadable(), .other),
      (PartialSnapshotError(modifiedSince: Rig.start), .partialSnapshot),
    ]
    for (number, (error, kind)) in cases.enumerated() {
      await rig.provider.setFailure(error)
      await rig.send(.manual)
      await eventually { await rig.log.events.filter(\.endsAnImport).count == number + 1 }
      #expect(await rig.log.events.last == .notCommitted(kind))
    }
  }

  @Test func aResignActiveImportStartsAfterTheSettleAndCountsItInTheWait() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.frontmost), .omniFocus(.background))
    await rig.quiesce()
    #expect(await rig.provider.calls == 0)
    #expect(await rig.gate.asked == [.milliseconds(500)])
    rig.time.advance(by: .milliseconds(500))
    await rig.settle()
    await rig.committed(1)
    let run = try #require(try await rig.store.lastCommittedImport())
    #expect(run.trigger == .resignActive)
    #expect(run.waited == .milliseconds(500))
  }

  /// The quit ends the settle at once: a ⌘R that joined is dropped and said so before the
  /// settle's sleep would have ended, and the resign-active request says nothing (owner,
  /// 2026-11-07).
  @Test func aQuitDuringTheSettleDropsAJoinedRefreshAtOnce() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.frontmost), .omniFocus(.background), .manual)
    await eventually { await rig.gate.sleepers > 0 }
    await rig.send(.omniFocus(.notRunning))
    await eventually { await rig.log.count(.omniFocusNotRunning) == 1 }
    #expect(await rig.log.count(.omniFocusNotRunning) == 1)
    await rig.gate.open()
    await rig.quiesce()
    #expect(await rig.provider.calls == 0)
    #expect(await rig.log.count(.omniFocusNotRunning) == 1)
    #expect(await rig.log.count(.omniFocusState(.notRunning)) == 1)
  }

  /// The start event carries the service clock's wall time when the import starts, so a choice
  /// made before it is read by it, and one after it is not (U-8 round 1).
  @Test func theStartCarriesTheImportsWallTime() async {
    let rig = Rig()
    await rig.send(.omniFocus(.background), .manual)
    await rig.committed(1)
    let startedAt = await rig.log.startedAt
    #expect(startedAt == [Rig.start])
  }

  /// The return ends the settle at once: a ⌘R that joined starts as ⌘R before the settle's
  /// sleep would have ended, and a second leave settles on its own.
  @Test func aReturnToOmniFocusDuringTheSettleStartsAJoinedRefreshAtOnce() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.frontmost), .omniFocus(.background), .manual)
    await eventually { await rig.gate.sleepers > 0 }
    await rig.send(.omniFocus(.frontmost))
    await rig.committed(1)
    #expect(await rig.log.started == [.manual])
    #expect(try await rig.lastTrigger() == .manual)
    await rig.gate.open()
    await rig.quiesce()
    #expect(await rig.provider.calls == 1)

    await rig.send(.omniFocus(.background))
    await rig.settle()
    await rig.committed(2)
    #expect(try await rig.lastTrigger() == .resignActive)
  }

  @Test func nothingStartsDuringTheSettleAndWhatJoinedIsRecordedAsResignActive() async throws {
    let rig = Rig()
    await rig.send(.omniFocus(.frontmost), .omniFocus(.background), .timer, .manual)
    await rig.quiesce()
    #expect(await rig.provider.calls == 0)
    await rig.settle()
    await rig.committed(1)
    await rig.quiesce()
    #expect(await rig.provider.calls == 1)
    #expect(await rig.log.started == [.resignActive])
  }

  @Test func aPausedCoordinatorStartsNothingAndKeepsTheState() async throws {
    let rig = Rig()
    await rig.coordinator.setPaused(true)
    await rig.send(.omniFocus(.background), .launch, .timer, .manual)
    await rig.signal(.resignActive)
    await eventually { await rig.log.count(.omniFocusState(.background)) == 2 }
    #expect(await rig.log.count(.omniFocusState(.frontmost)) == 1)
    #expect(await rig.log.count(.omniFocusState(.background)) == 2)
    await rig.quiesce()
    #expect(await rig.provider.calls == 0)
    #expect(await rig.log.count(.omniFocusNotRunning) == 0)

    // What was dropped stays dropped: the switch back imports once, as ⌘R.
    await rig.coordinator.setPaused(false)
    await rig.quiesce()
    #expect(await rig.provider.calls == 0)
    await rig.send(.manual)
    await rig.committed(1)
    #expect(try await rig.lastTrigger() == .manual)
  }

  /// The settle stays within 0…2 s, like the timer's floor: a long one would hold every
  /// request, ⌘R included.
  @Test func theSettleIsClampedToAtMostTwoSeconds() {
    let service = Rig().service
    let table: [(Duration, Duration)] = [
      (.seconds(-1), .zero), (.zero, .zero), (.milliseconds(500), .milliseconds(500)),
      (.seconds(2), .seconds(2)), (.seconds(3600), .seconds(2)),
    ]
    for (asked, kept) in table {
      let coordinator = RefreshCoordinator(service: service, timerInterval: .zero, settle: asked)
      #expect(coordinator.settle == kept, "\(asked)")
    }
  }

  @Test func joinedByIsTheRuleImportServiceApplies() {
    func request(_ trigger: ImportTrigger, _ second: Int64) -> ImportRequest {
      ImportRequest(trigger: trigger, signalledAt: .seconds(second))
    }
    let triggers = ImportTrigger.allCases
    for first in triggers {
      for then in triggers {
        let joined = request(first, 1).joined(by: request(then, 2))
        let expected =
          then == .resignActive && first != .resignActive ? request(then, 2) : request(first, 1)
        #expect(joined == expected, "\(first) then \(then)")
      }
    }
  }
}
