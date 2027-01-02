import Foundation
import MoonShineCore

/// A `Store` kept in memory, for tests and Demo mode; same retention rule as the SQLite store.
public actor InMemoryStore: Store, CaptureStore, PlanStore, EveryDayStore {
  private var identities = IdentityMap()
  private var current: StoredWorkspace
  private var version = 0
  private var runs: [ImportRun] = []
  private var entries: [TimeRow<TimeEntry>] = []
  private var boundaries: [TimeRow<DayBoundary>] = []
  /// The activity log, in the order written.
  private var commands: [LoggedCommand] = []
  /// Captures, in the order stored.
  private var captures: [Capture] = []
  /// The records of the plan, oldest first (BH).
  private var plans: [PlanRecord] = []
  /// The chosen rows of `Every day` (U-19b).
  private var everyDay: [EveryDayRowID: EveryDayRow] = [:]

  /// A time row in the order written, kept after its removal.
  private struct TimeRow<Value: Hashable & Sendable> {
    let row: StoredRow<Value>
    var removedAt: Date?
  }

  public init(timeZone: TimeZone = .current) {
    current = StoredWorkspace(timeZone: timeZone)
  }

  public func identityMap() -> VersionedIdentityMap {
    VersionedIdentityMap(map: identities, version: version)
  }

  public func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) throws {
    guard expectedVersion == version else {
      throw IdentityConflict(expectedVersion: expectedVersion, actualVersion: version)
    }
    current = current.merging(workspace, at: now)
    self.identities = identities
    version += 1
    if let plan = workspace.planRead {
      let today = LocalDay(containing: now, timeZone: workspace.timeZone)
      switch PlanHistory.change(for: plan, on: today, stored: storedPlans()) {
      case .nothing: break
      case .removeDay(let day): plans.removeAll { $0.day == day }
      case .record(let record):
        plans.removeAll { $0.day == record.day }
        plans.append(record)
        plans.sort { $0.day < $1.day }
      }
    }
    if let run { runs.append(run.finished(counts: ImportCounts(workspace))) }
  }

  public func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) {
    runs.append(run.failed(kind))
  }

  public func lastCommittedImport() -> ImportRun? {
    runs.last { if case .committed = $0.outcome { true } else { false } }
  }

  public func lastImportAttempt() -> ImportRun? { runs.last }

  public func storedPlans() -> StoredPlans {
    StoredPlans(records: plans, newestDay: plans.last?.day, unreadable: 0, unreadableDays: [])
  }

  public func everyDayRows() -> EveryDayRows {
    EveryDayRows(
      rows: everyDay.values.sorted {
        ($0.order, $0.id.uuid.uuidString) < ($1.order, $1.id.uuid.uuidString)
      })
  }

  public func saveEveryDayRow(_ row: EveryDayRow, at now: Date) { everyDay[row.id] = row }

  public func workspace() -> Workspace { current.workspace }

  public func stored() -> StoredWorkspace { current }

  public func timeEntries(in days: ClosedRange<LocalDay>) -> TimeRows<TimeEntry> {
    TimeRows(rows: Self.live(entries, in: days, day: \.day))
  }

  public func dayBoundaries(in days: ClosedRange<LocalDay>) -> TimeRows<DayBoundary> {
    TimeRows(rows: Self.live(boundaries, in: days, day: \.day))
  }

  /// The same checks, in the same order, as `SQLiteStore.apply`; nothing changes on a refusal.
  public func apply(_ change: TimeChange, at now: Date) throws(TimeChangeRefused) {
    if let conflict = change.conflict { throw conflict }
    let now = Self.milliseconds(now)
    var entries = entries
    var boundaries = boundaries
    try Self.remove(change.removedEntries, from: &entries, at: now)
    try Self.remove(change.removedBoundaries, from: &boundaries, at: now)
    try Self.restore(change.restoredEntries, in: &entries, key: \.sourceKey)
    try Self.restore(change.restoredBoundaries, in: &boundaries, key: \.sourceKey)
    try Self.insert(change.insertedEntries, into: &entries, at: now, key: \.sourceKey)
    try Self.insert(change.insertedBoundaries, into: &boundaries, at: now, key: \.sourceKey)
    self.entries = entries
    self.boundaries = boundaries
  }

  /// The same checks, in the same order, as `SQLiteStore.run`.
  public func run(_ command: CommandRun, at now: Date) throws -> CommandOutcome {
    if let stored = commands.first(where: { $0.id == command.id }) {
      guard stored.kind == command.kind, stored.undo == command.undo else {
        throw CommandRefused.idTaken
      }
      guard stored.state == .done else { return .alreadyUndone }
      guard Self.holds(command.entries, entries), Self.holds(command.boundaries, boundaries) else {
        throw CommandRefused.contentDiffers
      }
      // A replay deletes no capture: the one it names was never confirmed by this command.
      return .alreadyDone
    }
    try Self.checkRemoved(command.removed, entries) { TimeEntrySource.typed.contains($0.source) }
    try Self.checkRemoved(command.removedBoundaries, boundaries) {
      DayBoundary.Source.stated.contains($0.source)
    }
    try applyCommand(command.change, at: now)
    captures.removeAll { $0.id == command.capture }
    commands.append(
      LoggedCommand(
        id: command.id, kind: command.kind, origin: command.origin, autonomy: command.autonomy,
        undo: command.undo, recordedAt: Self.milliseconds(now), undoneAt: nil))
    return .done
  }

  public func undo(_ id: CommandID, at now: Date) throws -> CommandOutcome {
    guard let index = commands.firstIndex(where: { $0.id == id }) else {
      throw CommandRefused.notFound
    }
    let stored = commands[index]
    guard stored.state == .done else { return .alreadyUndone }
    try applyCommand(stored.undo.change, at: now)
    commands[index] = LoggedCommand(
      id: id, kind: stored.kind, origin: stored.origin, autonomy: stored.autonomy,
      undo: stored.undo, recordedAt: stored.recordedAt, undoneAt: Self.milliseconds(now))
    return .undone
  }

  public func commands(limit: Int) -> [CommandLogItem] {
    commands.suffix(min(max(limit, 1), 200)).reversed().map(CommandLogItem.read)
  }

  // MARK: Captures, by `SQLiteStore`'s rules

  public func saveCapture(_ capture: Capture, replacing replaced: CaptureID?) throws {
    if let stored = captures.first(where: { $0.id == capture.id }) {
      guard stored.text == capture.text else { throw CaptureRefused.otherText }
    } else {
      captures.append(
        try Capture.validated(
          id: capture.id, text: capture.text, state: capture.state,
          recordedAt: Self.milliseconds(capture.recordedAt),
          interpretedAt: capture.interpretedAt.map(Self.milliseconds), reply: capture.reply))
    }
    if let replaced, replaced != capture.id { captures.removeAll { $0.id == replaced } }
  }

  public func markInterpreted(_ id: CaptureID, at now: Date, reply: KeptReply) throws {
    guard let index = captures.firstIndex(where: { $0.id == id }) else { return }
    let stored = captures[index]
    captures[index] = try Capture.validated(
      id: id, text: stored.text, state: .interpreted, recordedAt: stored.recordedAt,
      interpretedAt: Self.milliseconds(now), reply: reply)
  }

  public func openCaptures(limit: Int) -> OpenCaptures {
    let newest = captures.enumerated()
      .sorted { ($1.element.recordedAt, $1.offset) < ($0.element.recordedAt, $0.offset) }
      .prefix(min(max(limit, 1), OpenCaptures.maxListed))
    return OpenCaptures(items: newest.map { .read($0.element) }, total: captures.count)
  }

  public func deleteCapture(_ id: CaptureID) {
    captures.removeAll { $0.id == id }
  }

  public func purgeCaptures(interpretedBefore date: Date) -> Int {
    let before = captures.count
    captures.removeAll { $0.state == .interpreted && $0.interpretedAt.map { $0 < date } == true }
    return before - captures.count
  }

  private func applyCommand(_ change: TimeChange, at now: Date) throws(CommandRefused) {
    do throws(TimeChangeRefused) {
      try apply(change, at: now)
    } catch {
      throw .change(error)
    }
  }

  /// Every row is live with the same value.
  private static func holds<Value>(
    _ rows: [Identified<Value>], _ stored: [TimeRow<Value>]
  ) -> Bool {
    rows.allSatisfy { row in
      stored.contains {
        $0.removedAt == nil && $0.row.id == row.id && $0.row.value == row.value
      }
    }
  }

  /// To the millisecond, as SQLite keeps every instant.
  private static func milliseconds(_ date: Date) -> Date {
    Date(timeIntervalSince1970: (date.timeIntervalSince1970 * 1000).rounded() / 1000)
  }

  private static func live<Value>(
    _ rows: [TimeRow<Value>], in days: ClosedRange<LocalDay>, day: (Value) -> LocalDay
  ) -> [StoredRow<Value>] {
    rows.enumerated()
      .filter { $0.element.removedAt == nil && days.contains(day($0.element.row.value)) }
      .sorted {
        (day($0.element.row.value), $0.element.row.recordedAt, $0.offset)
          < (day($1.element.row.value), $1.element.row.recordedAt, $1.offset)
      }
      .map(\.element.row)
  }

  private static func remove<Value>(
    _ ids: [EntityID<Value>], from rows: inout [TimeRow<Value>], at now: Date
  ) throws(TimeChangeRefused) {
    for id in ids {
      guard let index = rows.firstIndex(where: { $0.row.id == id && $0.removedAt == nil }) else {
        throw .notStored
      }
      rows[index].removedAt = now
    }
  }

  /// The same check as `SQLiteStore.run`: each row a command removes is live, typed, and as the
  /// command saw it (U-19a; boundaries: U-19b).
  private static func checkRemoved<Value>(
    _ removed: [Identified<Value>], _ rows: [TimeRow<Value>], isTyped: (Value) -> Bool
  ) throws(CommandRefused) {
    for row in removed {
      guard let stored = rows.first(where: { $0.row.id == row.id && $0.removedAt == nil }) else {
        throw .contentDiffers
      }
      guard isTyped(stored.row.value) else { throw .notTyped }
      guard stored.row.value == row.value else { throw .contentDiffers }
    }
  }

  /// A removed row back with its id and value, as `SQLiteStore` does (U-19a).
  private static func restore<Value>(
    _ ids: [EntityID<Value>], in rows: inout [TimeRow<Value>], key: (Value) -> SourceKey?
  ) throws(TimeChangeRefused) {
    for id in ids {
      guard let index = rows.firstIndex(where: { $0.row.id == id && $0.removedAt != nil }) else {
        throw .notStored
      }
      if let sourceKey = key(rows[index].row.value),
        rows.contains(where: { $0.removedAt == nil && key($0.row.value) == sourceKey })
      {
        throw .sourceKeyTaken
      }
      rows[index].removedAt = nil
    }
  }

  private static func insert<Value>(
    _ inserts: [Identified<Value>], into rows: inout [TimeRow<Value>], at now: Date,
    key: (Value) -> SourceKey?
  ) throws(TimeChangeRefused) {
    for insert in inserts {
      if rows.contains(where: { $0.row.id == insert.id }) { throw .idTaken }
    }
    for insert in inserts {
      guard let sourceKey = key(insert.value) else { continue }
      if rows.contains(where: { $0.removedAt == nil && key($0.row.value) == sourceKey }) {
        throw .sourceKeyTaken
      }
    }
    rows += inserts.map {
      TimeRow(row: StoredRow(id: $0.id, value: $0.value, recordedAt: now), removedAt: nil)
    }
  }
}
