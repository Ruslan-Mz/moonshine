import Foundation

/// A day's wake and bed, by the one rule every reader uses (spec LT2b; ADR-0022 § The day, ADR-0023
/// § Adherence): Health's, then the one he typed or dictated last (U-19b), then for the wake a Sleep
/// entry with clock times, then the day window's start. A bed has no Sleep fallback until P2-R2 (owner, 2026-12-21).
public struct DayBoundaries: Hashable, Sendable {
  public enum Source: Hashable, Sendable {
    case health, dictation, manual, sleepEntry, dayWindow
  }

  public struct Boundary: Hashable, Sendable {
    public let at: Date
    public let source: Source

    public init(at: Date, source: Source) {
      self.at = at
      self.source = source
    }
  }

  /// Nil only for a day the zone skipped, with nothing stored for it.
  public let wake: Boundary?
  public let bed: Boundary?
  /// The wake and the bed when a stored boundary gave them: a Sleep's end and the day window's start
  /// are not ones, and `Every day` shows its cell empty.
  public var storedWake: Date? { Self.stored(wake) }
  public var storedBed: Date? { Self.stored(bed) }

  private static func stored(_ boundary: Boundary?) -> Date? {
    switch boundary?.source {
    case .health, .dictation, .manual: boundary?.at
    case .sleepEntry, .dayWindow, nil: nil
    }
  }

  /// A stored row of the day does not read, or its day does not: a stronger or a later boundary may
  /// be missing from the answer.
  public let incomplete: Bool

  public init(wake: Boundary?, bed: Boundary?, incomplete: Bool) {
    self.wake = wake
    self.bed = bed
    self.incomplete = incomplete
  }

  /// `boundaries` and `entries` are the store's rows, problems included, of a range that holds
  /// `day`; other days are ignored. `timeZone` places the day window only: a stored row keeps the
  /// day and zone it was captured in.
  public static func resolve(
    day: LocalDay, boundaries: TimeRows<DayBoundary>, entries: TimeRows<TimeEntry>,
    window: DayWindow, timeZone: TimeZone
  ) -> DayBoundaries {
    func stored(_ kind: DayBoundary.Kind) -> Boundary? {
      let rows = boundaries.rows.filter { $0.value.day == day && $0.value.kind == kind }
      for sources in [[DayBoundary.Source.health], DayBoundary.Source.stated] {
        // The one recorded last; at one time, the later in the store's order.
        let last = rows.filter { sources.contains($0.value.source) }.enumerated()
          .max { ($0.element.recordedAt, $0.offset) < ($1.element.recordedAt, $1.offset) }
        if let value = last?.element.value {
          return Boundary(at: value.at, source: source(value.source))
        }
      }
      return nil
    }
    return DayBoundaries(
      wake: stored(.wake) ?? sleepEnd(day, entries.rows.map(\.value))
        ?? windowStart(day, window, timeZone),
      bed: stored(.bed),
      incomplete: boundaries.problems.contains { $0.day == nil || $0.day == day }
        || entries.problems.contains { $0.day == nil || $0.day == day })
  }

  private static func source(_ source: DayBoundary.Source) -> Source {
    switch source {
    case .health: .health
    case .dictation: .dictation
    case .manual: .manual
    }
  }

  /// A Sleep entry wakes the day when no other record of the day, one that is no Sleep entry,
  /// starts between 06:00 on its clock and it; of those that do, the latest end is the wake. So a
  /// nap after the day began never moves it, and a night split before the alarm wakes at its last
  /// piece (PR #149 round 1). One that ends with the day runs on past midnight, where the night's
  /// Sleep is split: no wake.
  private static func sleepEnd(_ day: LocalDay, _ entries: [TimeEntry]) -> Boundary? {
    let ofDay = entries.filter { $0.day == day }
    let starts = ofDay.filter { $0.subject != .lifeOps(.sleep) }.compactMap(\.clock?.start)
    return ofDay.filter { $0.subject == .lifeOps(.sleep) }.compactMap(\.clock)
      .filter { sleep in
        let interval = day.interval(in: sleep.timeZone)
        guard sleep.end != interval?.end else { return false }
        let six = interval.map {
          fromSix.interval(on: $0.start, calendar: .iso8601(in: sleep.timeZone)).start
        }
        return !starts.contains { start in
          (six.map { $0 <= start } ?? true) && start < sleep.start
        }
      }
      .map(\.end).max()
      .map { Boundary(at: $0, source: .sleepEntry) }
  }

  /// 06:00 to the day's end, on the wall clock.
  private static let fromSix = DayWindow(startMinute: 6 * 60, endMinute: 24 * 60)!

  private static func windowStart(
    _ day: LocalDay, _ window: DayWindow, _ timeZone: TimeZone
  ) -> Boundary? {
    day.interval(in: timeZone).map {
      let span = window.interval(on: $0.start, calendar: .iso8601(in: timeZone))
      return Boundary(at: span.start, source: .dayWindow)
    }
  }
}

/// One read of the stored day boundaries, held on its own (TD; U-19b reads it too): its failure
/// never marks the entries unread.
public enum DayBoundariesRead: Hashable, Sendable {
  case notRead
  /// Every row read.
  case read([StoredRow<DayBoundary>])
  /// Some rows did not: the days they are stored on, nil when a row's day is unknown.
  case partly([StoredRow<DayBoundary>], unreadDays: [LocalDay?])
  case failed

  public init(_ rows: TimeRows<DayBoundary>) {
    self =
      rows.problems.isEmpty
      ? .read(rows.rows) : .partly(rows.rows, unreadDays: rows.problems.map(\.day))
  }

  /// The rows stored for `day`, or nil when the day's boundaries are not known whole.
  public func rows(of day: LocalDay) -> [StoredRow<DayBoundary>]? {
    switch self {
    case .notRead, .failed: nil
    case .read(let rows): rows.filter { $0.value.day == day }
    case .partly(let rows, let unread):
      unread.contains(nil) || unread.contains(day) ? nil : rows.filter { $0.value.day == day }
    }
  }
}
