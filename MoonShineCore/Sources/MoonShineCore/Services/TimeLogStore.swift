import Foundation

/// What one aTimeLogger import did to the stored `atimelogger` entries: counts only.
public struct TimeLogStoreCounts: Equatable, Sendable {
  public var inserted = 0
  /// Removed under the old id and inserted under a new one: the export's value changed.
  public var replaced = 0
  /// Gone from the export, or before the cutover after `from` moved later.
  public var removed = 0
  public var unchanged = 0
  /// Days left as stored, because a stored entry of theirs does not read.
  public var leftAlone = 0
  /// Days with stored entries that were not changed, because an export was not read.
  public var keptWhileNotRead = 0
  /// Night pieces not used, the stored ones that overlap an entry included.
  public var nightPiecesNotUsed = 0
  /// Days with a record that could not be imported, by whether its line left the budget note.
  public var problemDays = 0
  public var unknownLineDays = 0
  /// Exports read, and exports not read (of any age).
  public var exports = 0
  public var notRead = 0

  public init() {}
}

/// How the last aTimeLogger step ended (spec AT): kinds and counts only.
public enum TimeLogStatus: Equatable, Sendable {
  case unavailable(TimeLogUnavailable)
  /// The store refused or failed the change: nothing was written, and the next import reads
  /// again.
  case notStored
  case stored(TimeLogStoreCounts)
}

/// The import's record of what it stored from: equal stamps and lines mean nothing to read.
public struct TimeLogKey: Equatable, Sendable {
  let stamps: TimeLogStamps
  let lines: [LineKey: LineID]
  /// The cutover whose earlier days were last cleared; nil while a read was not complete.
  let clearedBefore: LocalDay?
}

public struct TimeLogStepResult: Sendable {
  public let status: TimeLogStatus
  /// The key to record: only when the store took the read.
  public let key: TimeLogKey?
  /// The days as read, when the exports were read.
  public let imported: TimeLogImport?
}

/// The aTimeLogger step: `ImportService`'s, and the live check's on its copy of the store.
public enum TimeLogStep {
  /// No aTimeLogger entry is before this day: the mapping file's years start here.
  static let earliest = LocalDay(year: 2000, month: 1, day: 1)!

  /// Nil when the stamps and the lines equal `recorded`'s: nothing to read. The stamps are taken
  /// before the read, so a save during the read leaves a newer stamp than the key it gives.
  public static func run(
    _ source: any TimeLogSource, store: any Store, lines: [LineKey: LineID],
    recorded: TimeLogKey?, now: @Sendable () -> Date
  ) async -> TimeLogStepResult? {
    let stamps = await source.stamps()
    if let stamps, let recorded, stamps == recorded.stamps, lines == recorded.lines { return nil }
    let mapping: TimeLogMapping
    let snapshot: TimeLogSnapshot
    switch await source.read() {
    case .unavailable(let kind):
      return TimeLogStepResult(status: .unavailable(kind), key: nil, imported: nil)
    case .read(let read, let exports):
      (mapping, snapshot) = (read, exports)
    }
    let imported = TimeLogRows.read(snapshot, mapping: mapping, lines: lines)
    do {
      var stored = TimeRows<TimeEntry>(rows: [])
      if let first = imported.days.keys.min(), let last = imported.days.keys.max() {
        stored = try await store.timeEntries(in: first...last)
      }
      // The port reads by day, so the days before the cutover are read only when it moved.
      var before: TimeRows<TimeEntry>?
      if imported.isComplete, recorded?.clearedBefore != mapping.from,
        let last = mapping.from.adding(days: -1), earliest <= last
      {
        before = try await store.timeEntries(in: earliest...last)
      }
      var (change, counts) = TimeLogStoreChange.change(
        imported, stored: stored, before: before, from: mapping.from)
      counts.exports = snapshot.exports.count
      counts.notRead = snapshot.unread.values.reduce(0, +)
      if !change.isEmpty { try await store.apply(change, at: now()) }
      // Cleared only by a read of the days before the cutover (a complete one) that left none of
      // them alone; a read that did not look before it keeps what the record says.
      let cleared: LocalDay?
      if let before {
        cleared = before.problems.contains { $0.day != nil } ? nil : mapping.from
      } else {
        cleared = recorded?.clearedBefore
      }
      let key = stamps.map { TimeLogKey(stamps: $0, lines: lines, clearedBefore: cleared) }
      return TimeLogStepResult(status: .stored(counts), key: key, imported: imported)
    } catch {
      return TimeLogStepResult(status: .notStored, key: nil, imported: imported)
    }
  }
}

/// The retention rule for aTimeLogger's entries (spec AT; `docs/discovery/atimelogger-contract.md`
/// § Which export gives a day): replaced by key, day by day. Only a covered day without a problem
/// removes what it no longer has; a day of night pieces only, or with a problem, adds and
/// replaces; a day in no export keeps everything. While an export is not read, a day with
/// anything stored is kept as it is. Rows of other sources are never looked at, and a replaced
/// value gets a new id (LT2a).
public enum TimeLogStoreChange {
  /// `stored` holds the live rows of at least the imported days; `before` those before the
  /// cutover, when they were read.
  public static func change(
    _ imported: TimeLogImport, stored: TimeRows<TimeEntry>, before: TimeRows<TimeEntry>?,
    from: LocalDay
  ) -> (change: TimeChange, counts: TimeLogStoreCounts) {
    var change = TimeChange()
    var counts = TimeLogStoreCounts()
    // A row that does not read may be of any source, and its key is unknown: its day is left
    // alone. One without a day leaves nothing alone (as the workbook's, owner 2026-12-05).
    let blocked = Set(stored.problems.compactMap(\.day))
    var mine: [LocalDay: [StoredRow<TimeEntry>]] = [:]
    for row in stored.rows where row.value.source == .atimelogger {
      mine[row.value.day, default: []].append(row)
    }
    for (day, read) in imported.days.sorted(by: { $0.key < $1.key }) {
      if read.problems[.unknownLine] != nil { counts.unknownLineDays += 1 }
      if read.problems.keys.contains(where: { $0 != .unknownLine }) { counts.problemDays += 1 }
      counts.nightPiecesNotUsed += read.nightPiecesNotUsed
      if blocked.contains(day) {
        counts.leftAlone += 1
        continue
      }
      let rows = mine[day] ?? []
      // An export not read may be the newest: only a day with nothing stored is written.
      if !imported.isComplete, !rows.isEmpty {
        counts.keptWhileNotRead += 1
        continue
      }
      var kept: [SourceKey: StoredRow<TimeEntry>] = [:]
      for row in rows {
        if let key = row.value.sourceKey { kept[key] = row }
      }
      for entry in read.entries {
        guard let key = entry.sourceKey else { continue }
        switch kept.removeValue(forKey: key) {
        case nil:
          change.insertedEntries.append(Identified(entry))
          counts.inserted += 1
        case let row? where row.value == entry:
          counts.unchanged += 1
        case let row?:
          change.removedEntries.append(row.id)
          change.insertedEntries.append(Identified(entry))
          counts.replaced += 1
        }
      }
      guard read.isCovered, read.problems.isEmpty else { continue }
      // Covered and clean: what is stored and no longer read goes, except a night piece at the
      // edge of the export that gives the day, which that export begins or ends too late to hold.
      for row in rows {
        guard let key = row.value.sourceKey, kept[key]?.id == row.id else { continue }
        switch edgePiece(row.value, of: read) {
        case .keep: continue
        case .overlaps: counts.nightPiecesNotUsed += 1
        case .none: break
        }
        change.removedEntries.append(row.id)
        counts.removed += 1
      }
    }
    if imported.isComplete, let before {
      // A day before the cutover with a row that does not read stays as stored, as above.
      let held = Set(before.problems.compactMap(\.day))
      counts.leftAlone += held.count
      for row in before.rows
      where row.value.source == .atimelogger && row.value.day < from
        && !held.contains(row.value.day)
      {
        change.removedEntries.append(row.id)
        counts.removed += 1
      }
    }
    return (change, counts)
  }

  private enum Edge {
    case none, keep, overlaps
  }

  /// Whether a stored entry is a piece at 00:00 on the export's first day or at 24:00 on its
  /// last, and if so whether it overlaps an entry the day has now.
  private static func edgePiece(_ entry: TimeEntry, of day: TimeLogDay) -> Edge {
    guard let clock = entry.clock, let span = entry.day.interval(in: clock.timeZone) else {
      return .none
    }
    if day.keepsMorningPiece, clock.start == span.start {
      let earliest = day.entries.compactMap(\.clock?.start).min() ?? .distantFuture
      return earliest < clock.end ? .overlaps : .keep
    }
    if day.keepsEveningPiece, clock.end == span.end {
      let latest = day.entries.compactMap(\.clock?.end).max() ?? .distantPast
      return latest > clock.start ? .overlaps : .keep
    }
    return .none
  }
}
