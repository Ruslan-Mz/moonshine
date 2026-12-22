import Foundation

/// What one workbook import did to the stored `excel` entries: counts and months only.
public struct WorkbookStoreCounts: Equatable, Sendable {
  public var inserted = 0
  /// Removed under the old id and inserted under a new one: the cell's value changed.
  public var replaced = 0
  public var removed = 0
  public var unchanged = 0
  /// Read months left as they are stored, because a stored row of the month does not read.
  public var leftAlone: Set<CalendarMonth> = []

  public init() {}
}

/// How the last workbook step ended (spec X4): kinds and counts only.
public enum WorkbookStatus: Equatable, Sendable {
  case unavailable(WorkbookUnavailable)
  /// The store refused or failed the change: nothing was written, and the next import reads
  /// again.
  case notStored
  case stored(WorkbookStoreCounts)
}

/// The import's record of what it stored from: equal keys mean nothing to read.
public struct WorkbookKey: Equatable, Sendable {
  let workbook: FileStamp
  let mapping: FileStamp
  let lines: [LineKey: LineID]
}

/// One workbook step's outcome (spec X4).
public struct WorkbookStepResult: Sendable {
  public let status: WorkbookStatus
  /// The key to record: only when the store took the read.
  public let key: WorkbookKey?
  /// The rows as read, when the workbook was read.
  public let imported: WorkbookImport?
}

/// The workbook step: `ImportService`'s, and the live check's on its copy of the store.
public enum WorkbookStep {
  /// Nil when both stamps and the lines equal `recorded`: nothing to read. The stamps are taken
  /// before the read, so a save during the read leaves a newer stamp than the key it gives.
  public static func run(
    _ source: any TimeSource, store: any Store, lines: [LineKey: LineID], recorded: WorkbookKey?,
    now: @Sendable () -> Date
  ) async -> WorkbookStepResult? {
    let stamps = await source.stamps()
    let key = stamps.workbook.flatMap { book in
      stamps.mapping.map { WorkbookKey(workbook: book, mapping: $0, lines: lines) }
    }
    if let key, key == recorded { return nil }
    let snapshot: WorkbookSnapshot
    let mapping: WorkbookMapping
    switch await source.read() {
    case .unavailable(let kind):
      return WorkbookStepResult(status: .unavailable(kind), key: nil, imported: nil)
    case .read(let read, let sheets):
      (mapping, snapshot) = (read, sheets)
    }
    let imported = WorkbookRows.read(snapshot, mapping: mapping, lines: lines)
    if case .notRead(let kind) = imported {
      return WorkbookStepResult(status: .unavailable(.workbook(kind)), key: nil, imported: nil)
    }
    do {
      var stored = TimeRows<TimeEntry>(rows: [])
      if let days = WorkbookStoreChange.days(of: imported) {
        stored = try await store.timeEntries(in: days)
      }
      let (change, counts) = WorkbookStoreChange.change(
        imported, stored: stored, until: mapping.until)
      if !change.isEmpty { try await store.apply(change, at: now()) }
      return WorkbookStepResult(status: .stored(counts), key: key, imported: imported)
    } catch {
      return WorkbookStepResult(status: .notStored, key: nil, imported: imported)
    }
  }
}

extension WorkbookStoreChange {
  /// The line ids the workbook's rows map to, by key. Two lines with one key keep the first, in
  /// the workspace's order (as X3's live check does); the app and the live check both call this.
  public static func lines(_ lines: [Line]) -> [LineKey: LineID] {
    Dictionary(lines.map { ($0.key, $0.id) }, uniquingKeysWith: { first, _ in first })
  }
}

/// The retention rule for the workbook's entries (spec X4; `docs/specs/phase-2-plan.md` § Rules
/// this phase adds): entries are replaced by key, month by month. Only a clean month removes what
/// it no longer has; a month not clean adds and replaces; a month not read, without a mapping
/// version or absent from the workbook keeps everything. Rows of other sources are never looked
/// at. A replaced value gets a new id: ids are never used again (LT2a).
public enum WorkbookStoreChange {
  /// Every day of the read months, from the first one's first day to the last one's last day;
  /// nil when no month was read.
  public static func days(of imported: WorkbookImport) -> ClosedRange<LocalDay>? {
    let months = readMonths(imported).map(\.month)
    guard let first = months.min()?.days.first, let last = months.max()?.days.last else {
      return nil
    }
    return first...last
  }

  /// `stored` holds the live rows of at least `days(of:)`. A stored row that does not read and
  /// has a day leaves its month alone: its source is unknown, so nothing may remove it, and an
  /// insert of its key would make the whole change refused. One without a day names no month and
  /// leaves nothing alone (owner, 2026-12-05).
  /// `until` is the mapping's: a read month's stored rows after it go, clean or not.
  public static func change(
    _ imported: WorkbookImport, stored: TimeRows<TimeEntry>, until: LocalDay? = nil
  ) -> (change: TimeChange, counts: WorkbookStoreCounts) {
    var change = TimeChange()
    var counts = WorkbookStoreCounts()
    let blocked = Set(stored.problems.compactMap { $0.day?.calendarMonth })
    for (month, rows) in readMonths(imported) {
      if blocked.contains(month) {
        counts.leftAlone.insert(month)
        continue
      }
      var kept: [SourceKey: StoredRow<TimeEntry>] = [:]
      for row in stored.rows
      where row.value.source == .excel && row.value.day.calendarMonth == month {
        if let until, row.value.day > until {
          change.removedEntries.append(row.id)
          counts.removed += 1
        } else if let key = row.value.sourceKey {
          kept[key] = row
        }
      }
      for entry in rows.entries {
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
      guard rows.problems.isEmpty else { continue }
      // Clean: what is stored and no longer read goes, in the order it was stored.
      for row in stored.rows {
        guard let key = row.value.sourceKey, kept[key]?.id == row.id else { continue }
        change.removedEntries.append(row.id)
        counts.removed += 1
      }
    }
    return (change, counts)
  }

  private static func readMonths(_ imported: WorkbookImport) -> [(
    month: CalendarMonth, rows: WorkbookMonthRows
  )] {
    guard case .read(let months, _) = imported else { return [] }
    return months.compactMap { month in
      if case .read(let rows) = month.outcome { (month.month, rows) } else { nil }
    }
  }
}
