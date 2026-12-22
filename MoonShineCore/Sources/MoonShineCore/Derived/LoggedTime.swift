import Foundation

/// A line's day with logged minutes: the hours ledger's shown figure and the side it comes from
/// (U-3).
public struct LoggedDay: Hashable, Sendable {
  public let day: LocalDay
  public let minutes: Int
  public let side: TimeSide

  public init(day: LocalDay, minutes: Int, side: TimeSide) {
    self.day = day
    self.minutes = minutes
    self.side = side
  }
}

/// A line's logged minutes over some days, and how many of those days have minutes (U-4).
public struct LoggedTotal: Hashable, Sendable {
  public static let zero = LoggedTotal(minutes: 0, days: 0)
  /// Saturating at `Int.max`.
  public let minutes: Int
  public let days: Int

  public init(minutes: Int, days: Int) {
    self.minutes = minutes
    self.days = days
  }
}

/// The days each line has logged minutes on (U-3, owner 2026-12-07): every entry given but
/// estimates, whatever its source (the workbook today; the timer, dictation and Health later).
/// Life ops and unmapped minutes are no line's.
public struct LoggedTime: Sendable {
  public static let none = LoggedTime(entries: [])
  /// How far back the app reads at least: 365 calendar days (`readDays`).
  public static let lookBackDays = 365

  /// The entries given, estimates left out: the Time view's week reads the same read (X5).
  public let entries: [TimeEntry]
  /// Each line's days with minutes above 0, oldest first.
  private let days: [LineID: [LoggedDay]]
  /// Each source's minutes per line and day, as stored, whatever the ledger shows (PR #92 round 1;
  /// every source from U-9).
  private let stored: [TimeEntrySource: [LineID: [LocalDay: Int]]]

  /// Through the hours ledger, so a day's minutes are its shown figure: native over the
  /// workbook (ADR-0016 § Two sources), never an estimate. The workbook's own minutes are kept
  /// beside them, for the source's row.
  public init(entries: [TimeEntry]) {
    let entries = entries.filter { $0.source.side != .derived }
    self.entries = entries
    let ledger = HoursLedger(entries: entries)
    var days: [LineID: [LoggedDay]] = [:]
    for (unit, cell) in ledger.cells {
      guard case .line(let line) = unit.subject, let minutes = cell.shown, minutes > 0,
        let side = cell.countedSide
      else { continue }
      days[line, default: []].append(LoggedDay(day: unit.day, minutes: minutes, side: side))
    }
    self.days = days.mapValues { $0.sorted { $0.day < $1.day } }
    var stored: [TimeEntrySource: [LineID: [LocalDay: Int]]] = [:]
    for entry in entries {
      guard case .line(let line) = entry.subject else { continue }
      let (sum, overflow) = stored[entry.source, default: [:]][line, default: [:]][
        entry.day, default: 0
      ].addingReportingOverflow(entry.minutes)
      stored[entry.source, default: [:]][line, default: [:]][entry.day] = overflow ? .max : sum
    }
    self.stored = stored
  }

  /// The line's latest logged day on or before `day`; nil when it has none.
  public func last(_ line: LineID, onOrBefore day: LocalDay) -> LoggedDay? {
    days[line]?.last { $0.day <= day }
  }

  /// The line's minutes and days with minutes in `range` (U-4), from the same shown figures as
  /// `last`: the progress card's question, how much time went to the line. The sum saturates.
  public func total(_ line: LineID, in range: ClosedRange<LocalDay>) -> LoggedTotal {
    Self.sum((days[line] ?? []).filter { range.contains($0.day) }.map(\.minutes))
  }

  /// The workbook's own minutes and days for the line in `range`, as stored, whatever the
  /// ledger counts on a day another source also holds: what the source holds, to check
  /// against the sheet (owner, PR #92 round 1). The sum saturates.
  public func workbookTotal(_ line: LineID, in range: ClosedRange<LocalDay>) -> LoggedTotal {
    sourceTotal(line, [.excel], in: range)
  }

  /// The stored minutes and days of `sources` for the line in `range`, whatever the ledger counts
  /// (U-9): aTimeLogger's or the typed entries' own row on Line detail. The sum saturates.
  public func sourceTotal(
    _ line: LineID, _ sources: Set<TimeEntrySource>, in range: ClosedRange<LocalDay>
  ) -> LoggedTotal {
    var days: [LocalDay: Int] = [:]
    for source in sources {
      for (day, minutes) in stored[source]?[line] ?? [:] where range.contains(day) {
        let (sum, overflow) = days[day, default: 0].addingReportingOverflow(minutes)
        days[day] = overflow ? .max : sum
      }
    }
    return Self.sum(days.values.filter { $0 > 0 })
  }

  private static func sum(_ minutes: [Int]) -> LoggedTotal {
    let total = minutes.reduce(0) {
      let (sum, overflow) = $0.addingReportingOverflow($1)
      return overflow ? .max : sum
    }
    return LoggedTotal(minutes: total, days: minutes.count)
  }

  /// The days the app reads: from the earliest of the day of `Overview.knownSince`, 365 days
  /// before today and 1 January of last year (R1-Y, C1: January's year review is whole), through
  /// today, in the workspace's zone. It holds every day the no-activity text names
  /// (`no completions since 6 July`). Nil when today has no day.
  public static func readDays(workspace: Workspace, now: Date) -> ClosedRange<LocalDay>? {
    let zone = workspace.timeZone
    guard let today = LocalDay(containing: now, timeZone: zone) else { return nil }
    let starts = [
      today.adding(days: -lookBackDays), LocalDay(year: today.year - 1, month: 1, day: 1),
      Overview.knownSince(workspace).flatMap { LocalDay(containing: $0, timeZone: zone) },
    ]
    let start = starts.compactMap { $0 }.filter { $0 <= today }.min() ?? today
    return start...today
  }
}
