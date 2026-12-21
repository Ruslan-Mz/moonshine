import Foundation

/// A day's wake and bed, by the one rule every reader uses (spec LT2b; ADR-0022 § The day, ADR-0023
/// § Adherence): Health's, then the dictated one, then for the wake a Sleep entry with clock times,
/// then the day window's start. A bed has no Sleep fallback until P2-R2 (owner, 2026-12-21).
public struct DayBoundaries: Hashable, Sendable {
  public enum Source: Hashable, Sendable {
    case health, dictation, sleepEntry, dayWindow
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
      for (from, source) in [(DayBoundary.Source.health, Source.health), (.dictation, .dictation)] {
        // The one recorded last; at one time, the later in the store's order.
        let last = rows.filter { $0.value.source == from }.enumerated()
          .max { ($0.element.recordedAt, $0.offset) < ($1.element.recordedAt, $1.offset) }
        if let last { return Boundary(at: last.element.value.at, source: source) }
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

  /// The first Sleep entry's end on the day, so a nap later in the day never moves it. One that
  /// ends with the day runs on past midnight, where the night's Sleep is split: no wake.
  private static func sleepEnd(_ day: LocalDay, _ entries: [TimeEntry]) -> Boundary? {
    entries.filter { $0.day == day && $0.subject == .lifeOps(.sleep) }
      .compactMap(\.clock)
      .filter { $0.end != day.interval(in: $0.timeZone)?.end }
      .map(\.end).min()
      .map { Boundary(at: $0, source: .sleepEntry) }
  }

  private static func windowStart(
    _ day: LocalDay, _ window: DayWindow, _ timeZone: TimeZone
  ) -> Boundary? {
    day.interval(in: timeZone).map {
      let span = window.interval(on: $0.start, calendar: .iso8601(in: timeZone))
      return Boundary(at: span.start, source: .dayWindow)
    }
  }
}
