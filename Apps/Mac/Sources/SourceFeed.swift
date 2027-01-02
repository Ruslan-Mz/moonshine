import AppKit
import Foundation
import MoonShineCore
import Observation

/// What one source shows: its store's Today, its imports and OmniFocus' state. Built once per
/// source and process, so a store keeps one writer (ADR-0002) and the coordinator one consumer.
@MainActor @Observable
final class SourceFeed {
  /// What the status bar and Today say about OmniFocus, beside or instead of the data.
  enum OmniFocusNote: Equatable {
    case notRunning
    case failure(ImportFailure)
  }

  private(set) var state: AppModel.State = .loading {
    didSet { revision += 1 }
  }
  /// Counts changes to what is shown and to the time rows, so a reader can keep what it built
  /// from them until either changes (the add-time window's context, PR #119 round 1).
  @ObservationIgnored private(set) var revision = 0
  /// The last committed import; nil before one, or when it could not be read.
  private(set) var lastImport: ImportRun?
  /// An import is running ("Updating…").
  private(set) var isImporting = false
  /// When the running import started, on the service clock; nil while none runs. A source chosen
  /// at or before it is being read (U-8): one chosen after waits for the next.
  private(set) var importStartedAt: Date?
  /// Imports that ended, committed or not.
  private(set) var importOutcomes = 0
  /// ⌘R and launch requests that found OmniFocus not running: its tasks were not read; the
  /// hours are, alone (U-17).
  private(set) var droppedRequests = 0
  /// Nil until the coordinator knows it.
  private(set) var omniFocusState: OmniFocusState?
  /// The kind of the last import that did not commit; a commit clears it. The store's last
  /// attempt seeds it at the start, so a relaunch still says why (S4-4c-3).
  private(set) var lastFailure: ImportFailure?
  /// What the import service holds as approved for removal, read after Remove and after every
  /// import (S4-4e).
  private(set) var approvedLineRemovals: Set<LineKey> = []
  /// An import read the approval and kept it, its read of the budget note incomplete (S4-4d).
  private(set) var approvalKept = false
  /// The import service's last workbook step (X4b), read after every run that may have read the
  /// hours: a commit, an import that did not commit, and the hours alone (U-17).
  private(set) var workbookStatus: WorkbookStatus?
  /// The import service's last aTimeLogger step (AT), read with the workbook's.
  private(set) var timeLogStatus: TimeLogStatus?
  /// The exports' times and days from its last step that stored a whole read (TD), read with it.
  private(set) var timeLogDays: TimeLogExportDays?
  /// Read from the service, and shown with the rows it describes (PR #149 round 1): a day the
  /// phone gave is never shown before its records are read.
  @ObservationIgnored private var readTimeLogDays: TimeLogExportDays?
  /// The import service's last pass over the hours (U-17), read with the steps.
  private(set) var hoursPass: HoursPass?
  /// Its last pass that read a source or found it as stored (PR #141 round 1).
  private(set) var hoursUpdated: HoursPass?
  /// The last attempt at that pass could not read the store (U-17, critic 2).
  private(set) var hoursStoreUnreadable = false
  /// The hours are read alone, shown: never for a tick (u17-decisions 2).
  private(set) var isReadingHours = false
  /// When the running read of the hours started, an import's or the hours' own; nil while none
  /// runs. A source chosen at or before it is being read (U-8).
  private(set) var hoursStartedAt: Date?
  /// Reads of the hours alone that ended, shown or not.
  private(set) var hoursOutcomes = 0
  /// Nil when it could not be built: Today is then unavailable.
  let environment: AppEnvironment?
  private var starting: Task<Void, Never>?
  private var consumer: Task<Void, Never>?
  /// The last call to the coordinator from `pause` or `refresh`, so they reach it in order.
  private var control: Task<Void, Never>?
  private var observers: [any NSObjectProtocol] = []

  /// The last read of the store's time entries did not succeed (U-3): the logged time shown is
  /// the last one read, or none; the status bar says so (owner, 2026-12-07).
  private(set) var loggedTimeUnreadable = false
  /// The last read that succeeded: its rows with when each was stored, for "the line stored most
  /// recently" (LT2c), and the stored days of the rows that did not read (nil: none known).
  private(set) var timeRows: [StoredRow<TimeEntry>] = [] {
    didSet { revision += 1 }
  }
  private(set) var unreadTimeDays: [LocalDay?] = []
  /// The newest entry read threw: nothing of it read, as opposed to some rows that did not.
  private(set) var timeReadFailed = false
  /// An entry read has succeeded: until then `timeRows` is empty because nothing was read.
  private var timeWasRead = false
  /// The stored day boundaries of the days the entries are read for, read on their own (TD): a
  /// failure here never marks the entries unread.
  private(set) var dayBoundaries: DayBoundariesRead = .notRead

  /// How far the hours the app holds are read, for what may be chosen only from all of those (LT3d-2).
  var hoursRead: HoursRead {
    if timeReadFailed { return .failed }
    if !timeWasRead { return .notReadYet }
    return unreadTimeDays.isEmpty ? .read : .partly
  }
  /// The add-time window's model, its draft kept in memory with this source (LT2c).
  @ObservationIgnored private(set) lazy var addTime = AddTimeModel(feed: self)
  /// Log by text's model (LT4b): one per source, so a capture is open once in all windows.
  @ObservationIgnored private(set) lazy var logText = LogTextModel(feed: self)

  /// The hours workbook's mapping file as last read, for Line detail's Sources (U-4); nil in
  /// Demo and before the first read. Read with the store, in its order, so an older read never
  /// lands after a newer one (critic finding 6).
  private(set) var workbookMapping: Result<WorkbookMapping, WorkbookUnavailable>?

  /// aTimeLogger's mapping file as last read, for Line detail's Sources (U-9); nil in Demo and
  /// before the first read. Read right after the workbook's, in the store's order.
  private(set) var timeLogMapping: Result<TimeLogMapping, TimeLogUnavailable>? {
    didSet { revision += 1 }
  }

  private func readMappings() async {
    if let reader = environment?.workbookMapping { workbookMapping = await reader() }
    await readTimeLogMapping()
  }

  /// The newest read of aTimeLogger's mapping file: an older one that ends later changes nothing.
  @ObservationIgnored private var timeLogMappingRead: Task<Void, Never>?
  @ObservationIgnored private var timeLogMappingReads = 0

  /// Also read each time the add-time window opens: the one copy its lines, a text's reading and
  /// the names that go are all taken from, so none of them sees another file (LT4b, author 1).
  /// Returns when the newest read has ended, also when that is a later one than its own.
  func readTimeLogMapping() async {
    guard let reader = environment?.timeLogMapping else { return }
    timeLogMappingReads += 1
    let mine = timeLogMappingReads
    timeLogMappingRead = Task {
      let read = await reader()
      if mine == timeLogMappingReads { timeLogMapping = read }
    }
    while let newest = timeLogMappingRead {
      await newest.value
      if newest == timeLogMappingRead { return }
    }
  }

  /// Every overview this feed builds uses it; a change rebuilds the one shown from the workspace
  /// and logged time it holds: no import and no store read or write (S4-3c-2).
  var deadlineRule: DeadlineRule {
    didSet {
      guard deadlineRule != oldValue, case .loaded(let shown) = state else { return }
      state = .loaded(overview(shown.workspace, logged: shown.logged))
    }
  }

  /// As `deadlineRule`, for the milestone tag (U-5).
  var milestoneRule: MilestoneRule {
    didSet {
      guard milestoneRule != oldValue, case .loaded(let shown) = state else { return }
      state = .loaded(overview(shown.workspace, logged: shown.logged))
    }
  }

  /// No default for either rule: the model passes its own, in its language (U-5, finding 2).
  init(environment: AppEnvironment?, deadlineRule: DeadlineRule, milestoneRule: MilestoneRule) {
    self.environment = environment
    self.deadlineRule = deadlineRule
    self.milestoneRule = milestoneRule
  }

  /// The one way this feed builds an overview: the rules and the logged time have no default,
  /// so no rebuild can drop them (U-3, finding 1).
  private func overview(_ workspace: Workspace, logged: LoggedTime) -> Overview {
    Overview(
      workspace: workspace, now: clock.wall(), deadlineRule: deadlineRule,
      milestoneRule: milestoneRule, logged: logged)
  }

  /// The logged time shown now; none before anything is shown.
  private var shownLogged: LoggedTime {
    if case .loaded(let shown) = state { shown.logged } else { .none }
  }

  /// Counts the entry reads started, so the day change's read applies only when no later read
  /// started while it waited (PR #90 round 1).
  private var loggedReads = 0

  /// The store's entries for the days `LoggedTime.readDays` names (U-3). A failed read keeps
  /// what is shown and sets `loggedTimeUnreadable`; a read that returns unreadable rows sets it
  /// too and counts the readable ones (owner, PR #90 round 1); a clean read clears it.
  private func readLogged(_ store: any Store, _ workspace: Workspace) async -> LoggedTime {
    loggedReads += 1
    let mine = loggedReads
    guard let days = LoggedTime.readDays(workspace: workspace, now: clock.wall()) else {
      return shownLogged
    }
    let boundaries: DayBoundariesRead
    do {
      boundaries = DayBoundariesRead(try await store.dayBoundaries(in: days))
    } catch {
      boundaries = .failed
    }
    if mine == loggedReads { dayBoundaries = boundaries }
    do {
      let rows = try await store.timeEntries(in: days)
      loggedTimeUnreadable = !rows.problems.isEmpty
      // Only the newest read's rows are kept: an older one finishing later is stale.
      if mine == loggedReads {
        timeRows = rows.rows
        unreadTimeDays = rows.problems.map(\.day)
        timeLogDays = readTimeLogDays
        timeReadFailed = false
        timeWasRead = true
      }
      return LoggedTime(entries: rows.rows.map(\.value))
    } catch {
      loggedTimeUnreadable = true
      if mine == loggedReads { timeReadFailed = true }
      return shownLogged
    }
  }

  /// The clock the import was timed by, so "updated …" counts from the same origin.
  var clock: ImportClock { environment?.clock ?? .system }

  /// A quit seen only by an import says not running until OmniFocus is seen running again.
  var omniFocusNote: OmniFocusNote? {
    if omniFocusState == .notRunning || lastFailure == .providerNotRunning { return .notRunning }
    return lastFailure.map { .failure($0) }
  }

  /// The lines whose removal waits for the owner, as the workspace shown says (S4-4e).
  var heldLineRemoval: [Line] {
    if case .loaded(let overview) = state { overview.workspace.heldLineRemoval } else { [] }
  }

  /// Remove was pressed for exactly the set held now; it lands with the next import.
  var removalApproved: Bool {
    let held = heldLineRemoval
    return !held.isEmpty && Set(held.map(\.key)) == approvedLineRemovals
  }

  /// Approved, and an import since then could not read the budget note in full (S4-4d).
  var removalKept: Bool { removalApproved && approvalKept }

  /// The store holds data that could not be read: never "not read yet" (`TodayPlaceholder`).
  private(set) var storeUnreadable = false
  /// What the store holds has been looked at: until then an empty Today is not "not read yet".
  private(set) var storeChecked = false

  /// Shows what the store holds, then sends the launch and the source's signals. Idempotent.
  /// The work runs in a task the feed keeps, so a window's cancelled `.task` never loses it.
  func start() {
    guard starting == nil else { return }
    guard let environment else {
      state = .unavailable
      return
    }
    consumer = Task {
      for await event in environment.coordinator.events { await apply(event) }
    }
    observeDayChanges()
    starting = Task {
      await showStored(environment.store)
      await environment.coordinator.handle(.launch)
      await environment.coordinator.run(environment.source)
    }
  }

  /// ⌘R, and a switch back to this source, which ends a pause. Live first tells the
  /// coordinator what OmniFocus' state is now, a resync of the held state.
  func refresh() {
    refresh(approving: nil)
  }

  /// Remove N lines: approves exactly the held set, then imports as ⌘R in the same call, so
  /// that import reads the approval (S4-4e).
  func approveHeldRemoval() {
    let keys = Set(heldLineRemoval.map(\.key))
    guard !keys.isEmpty else { return }
    refresh(approving: keys)
  }

  private func refresh(approving keys: Set<LineKey>?) {
    guard let environment else { return }
    let signal = Self.stateSignal(held: omniFocusState, reading: environment.omniFocusReading?())
    send { [weak self] coordinator in
      if let keys {
        await coordinator.service.approveLineRemovals(keys)
        await self?.readApproval()
      }
      await coordinator.setPaused(false)
      if let signal { await coordinator.handle(signal) }
      await coordinator.handle(.manual)
    }
  }

  private func readApproval() async {
    let service = environment?.coordinator.service
    approvedLineRemovals = await service?.approvedLineRemovals ?? []
    approvalKept = await service?.approvalKeptByIncompleteRead ?? false
  }

  /// A source not shown imports nothing and keeps tracking OmniFocus (owner, 2026-11-07).
  func pause() {
    send { await $0.setPaused(true) }
  }

  private func send(_ work: @escaping @Sendable (RefreshCoordinator) async -> Void) {
    guard let coordinator = environment?.coordinator else { return }
    let previous = control
    control = Task {
      await previous?.value
      await work(coordinator)
    }
  }

  /// What ⌘R sends before itself: a start or a quit since the held state. Never frontmost →
  /// background, which the coordinator takes as resign-active (ADR-0011's median): a running
  /// OmniFocus is sent as background, and only when the held state says not running.
  nonisolated static func stateSignal(held: OmniFocusState?, reading: OmniFocusState?)
    -> ChangeSignal?
  {
    guard let reading, let held else { return nil }
    if reading == .notRunning { return held == .notRunning ? nil : .omniFocus(.notRunning) }
    return held == .notRunning ? .omniFocus(.background) : nil
  }

  /// A store that has committed shows its data, with or without an import row; an empty
  /// store (version 0) shows nothing yet; a store that cannot be read is unavailable.
  private func showStored(_ store: any Store) async {
    defer { storeChecked = true }
    // Before the version check: failure rows do not bump it. The mapping file is read by this
    // process, so a stored mapping failure says nothing about it now.
    if case .failed(let kind) = try? await store.lastImportAttempt()?.outcome,
      kind != .mappingInvalid
    {
      lastFailure = kind
    }
    do {
      guard try await store.identityMap().version > 0 else { return }
      let workspace = try await store.workspace()
      // Its own error handling: a failed read never makes Today unavailable (U-3, finding 7).
      let logged = await readLogged(store, workspace)
      await readMappings()
      let last = try? await store.lastCommittedImport()
      guard case .loading = state else { return }
      lastImport = last
      state = .loaded(overview(workspace, logged: logged))
    } catch {
      storeUnreadable = true
      if case .loading = state { state = .unavailable }
    }
  }

  private func apply(_ event: RefreshEvent) async {
    switch event {
    case .started(_, let at):
      isImporting = true
      importStartedAt = at
      hoursStartedAt = at
    case .committed:
      lastFailure = nil
      // `reload()` reads the time rows, so every change counted so far is applied.
      if let changes = await readHoursState() { appliedHoursChanges = changes }
      await reload()
      await readApproval()
      isImporting = false
      importStartedAt = nil
      hoursStartedAt = nil
      importOutcomes += 1
    case .notCommitted(let failure):
      lastFailure = failure
      if case .loading = state { state = .unavailable }
      await readApproval()
      // The import read the hours on the stored lines all the same (U-17).
      await readHours()
      isImporting = false
      importStartedAt = nil
      hoursStartedAt = nil
      importOutcomes += 1
    case .omniFocusNotRunning:
      droppedRequests += 1  // The note follows `omniFocusState`.
    case .omniFocusState(let new):
      omniFocusState = new
      if new != .notRunning, lastFailure == .providerNotRunning { lastFailure = nil }
    case .hoursStarted(_, let at):
      isReadingHours = true
      hoursStartedAt = at
    case .hoursEnded:
      await readHours()
      isReadingHours = false
      hoursStartedAt = nil
      hoursOutcomes += 1
    }
  }

  /// The service's hours state in one call, so no reader pairs one pass's status with another's
  /// time: the rows count a source as read from `hoursPass` (U-17). Returns the count of storing
  /// passes; nil without an environment.
  private func readHoursState() async -> Int? {
    guard let state = await environment?.coordinator.service.hoursState else { return nil }
    (workbookStatus, timeLogStatus, hoursPass, hoursUpdated, hoursStoreUnreadable) = (
      state.workbook, state.timeLog, state.read, state.updated, state.storeUnreadable
    )
    readTimeLogDays = state.timeLogDays
    return state.changes
  }

  /// The count of storing passes whose rows this feed has read (`HoursState.changes`).
  private var appliedHoursChanges = 0

  /// After a run that did not commit: a new pass reads the mapping files again. The time rows are
  /// read again when a pass stored a change since the feed last read them, whichever pass it was,
  /// or when the last read of them did not succeed (critic 5; PR #141 round 1).
  private func readHours() async {
    let before = hoursPass
    guard let changes = await readHoursState() else { return }
    if hoursPass != before { await readMappings() }
    guard changes != appliedHoursChanges || loggedTimeUnreadable,
      let store = environment?.store
    else {
      // No row changed: the rows shown are the ones the new days describe.
      timeLogDays = readTimeLogDays
      return
    }
    appliedHoursChanges = changes
    await readLoggedAgain(store)
  }

  /// A new calendar day, or a wake from sleep past midnight, rebuilds Today from the workspace
  /// already shown: no import and no store write (owner, 2026-11-06). The entries are read
  /// again, for the new day: the last read ended at the old one (PR #90 round 1).
  func dayMayHaveChanged() {
    guard case .loaded(let shown) = state else { return }
    guard !shown.calendar.isDate(shown.now, inSameDayAs: clock.wall()) else { return }
    state = .loaded(overview(shown.workspace, logged: shown.logged))
    guard let store = environment?.store else { return }
    Task { [weak self] in await self?.readLoggedAgain(store) }
  }

  /// A command or an undo changed the time rows (LT2c): they are read again, no import.
  func timeChanged() async {
    guard let store = environment?.store else { return }
    await readLoggedAgain(store)
  }

  /// Applies to what is shown then, and only when no later read started meanwhile: a reload's
  /// read is as new, and its workspace newer.
  private func readLoggedAgain(_ store: any Store) async {
    guard case .loaded(let shown) = state else { return }
    // `readLogged` counts itself before its first suspension, so this is its number.
    let mine = loggedReads + 1
    let logged = await readLogged(store, shown.workspace)
    guard case .loaded(let current) = state, mine == loggedReads else { return }
    state = .loaded(overview(current.workspace, logged: logged))
  }

  private func observeDayChanges() {
    let centres = [
      (NotificationCenter.default, Notification.Name.NSCalendarDayChanged),
      (NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification),
    ]
    for (centre, name) in centres {
      observers.append(
        centre.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
          MainActor.assumeIsolated { self?.dayMayHaveChanged() }
        })
    }
  }

  /// The import is read on its own: a store that cannot read it loses only the freshness text.
  /// A failed read keeps what is shown, and with nothing shown Today is unavailable.
  private func reload() async {
    guard let store = environment?.store else { return }
    lastImport = try? await store.lastCommittedImport()
    do {
      let workspace = try await store.workspace()
      let mine = loggedReads + 1
      let read = await readLogged(store, workspace)
      await readMappings()
      // A read started after this one (a command's) is newer: its entries stand, never these
      // older ones (LT2c plan, critic finding 1).
      let logged = mine == loggedReads ? read : shownLogged
      state = .loaded(overview(workspace, logged: logged))
    } catch {
      if case .loading = state { state = .unavailable }
    }
  }
}
