import Foundation

/// A spoken clock time on the zone's wall clock (A2).
public enum WallTime {
  /// The first instant `day` shows `time`; nil in an hour the clock skips.
  public static func on(_ time: ClockTime, day: LocalDay, in zone: TimeZone) -> Date? {
    WallMinute(day: day, hour: time.hour, minute: time.minute)
      .flatMap { TimeLogClock.instants($0, in: zone).first }
  }

  /// Of the instants showing any of `times`, the one nearest `to`: within 12 hours either way, or
  /// with `forwardOnly` at or after it and within a day. Inclusive; a tie goes forward.
  public static func nearest(
    _ times: [ClockTime], to: Date, forwardOnly: Bool = false, in zone: TimeZone
  ) -> Date? {
    guard let day = LocalDay(containing: to, timeZone: zone) else { return nil }
    let days = [day.previous, day, day.adding(days: 1), day.adding(days: 2)].compactMap { $0 }
    let candidates = days.flatMap { day in
      times.compactMap { WallMinute(day: day, hour: $0.hour, minute: $0.minute) }
        .flatMap { TimeLogClock.instants($0, in: zone) }
    }
    let fitting = candidates.filter { instant in
      let offset = instant.timeIntervalSince(to)
      return forwardOnly ? (0..<86_400).contains(offset) : abs(offset) <= 12 * 3_600
    }
    // The nearer; of two as near, the later.
    return fitting.min { a, b in
      let (da, db) = (abs(a.timeIntervalSince(to)), abs(b.timeIntervalSince(to)))
      return da == db ? a > b : da < db
    }
  }
}
