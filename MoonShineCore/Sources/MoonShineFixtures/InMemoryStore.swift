import Foundation
import MoonShineCore

/// A `Store` kept in memory, for tests and Demo mode; same retention rule as the SQLite store.
public actor InMemoryStore: Store {
  private var identities = IdentityMap()
  private var current: StoredWorkspace
  private var version = 0
  private var runs: [ImportRun] = []
  private var entries: [TimeRow<TimeEntry>] = []
  private var boundaries: [TimeRow<DayBoundary>] = []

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
    if let run { runs.append(run.finished(counts: ImportCounts(workspace))) }
  }

  public func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) {
    runs.append(run.failed(kind))
  }

  public func lastCommittedImport() -> ImportRun? {
    runs.last { if case .committed = $0.outcome { true } else { false } }
  }

  public func lastImportAttempt() -> ImportRun? { runs.last }

  public func workspace() -> Workspace { current.workspace }

  public func stored() -> StoredWorkspace { current }

  public func timeEntries(in days: ClosedRange<LocalDay>) -> TimeRows<TimeEntry> {
    TimeRows(rows: Self.live(entries, in: days, day: \.day))
  }

  public func dayBoundaries(in days: ClosedRange<LocalDay>) -> TimeRows<DayBoundary> {
    TimeRows(rows: Self.live(boundaries, in: days, day: \.day))
  }

  /// The same checks, in the same order, as `SQLiteStore.apply`; nothing changes on a refusal.
  public func apply(_ change: TimeChange, at now: Date) throws {
    if let conflict = change.conflict { throw conflict }
    // To the millisecond, as SQLite keeps every instant.
    let now = Date(timeIntervalSince1970: (now.timeIntervalSince1970 * 1000).rounded() / 1000)
    var entries = entries
    var boundaries = boundaries
    try Self.remove(change.removedEntries, from: &entries, at: now)
    try Self.remove(change.removedBoundaries, from: &boundaries, at: now)
    try Self.insert(change.insertedEntries, into: &entries, at: now, key: \.sourceKey)
    try Self.insert(change.insertedBoundaries, into: &boundaries, at: now, key: \.sourceKey)
    self.entries = entries
    self.boundaries = boundaries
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
