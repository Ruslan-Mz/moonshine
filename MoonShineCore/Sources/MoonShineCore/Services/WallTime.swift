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
    // A time the clock skips stands at its place in the gap, so the nearest is never the same
    // time a day later (PR #117 round 1).
    let candidates = days.flatMap { day in
      times.compactMap { WallMinute(day: day, hour: $0.hour, minute: $0.minute) }
        .flatMap { wall -> [(at: Date, skipped: Bool)] in
          let instants = TimeLogClock.instants(wall, in: zone)
          guard instants.isEmpty else { return instants.map { ($0, false) } }
          return gap(wall, in: zone).map { [($0, true)] } ?? []
        }
    }
    let fitting = candidates.filter { candidate in
      let offset = candidate.at.timeIntervalSince(to)
      return forwardOnly ? (0..<86_400).contains(offset) : abs(offset) <= 12 * 3_600
    }
    // The nearer; of two as near, the later.
    let nearest = fitting.min { a, b in
      let (da, db) = (abs(a.at.timeIntervalSince(to)), abs(b.at.timeIntervalSince(to)))
      return da == db ? a.at > b.at : da < db
    }
    return nearest?.skipped == false ? nearest?.at : nil
  }

  /// Where a skipped wall time would be, by the offset before the change.
  private static func gap(_ wall: WallMinute, in zone: TimeZone) -> Date? {
    guard let midnight = wall.day.interval(in: .gmt)?.start else { return nil }
    let utc = midnight.addingTimeInterval(Double(wall.hour * 60 + wall.minute) * 60)
    return utc - Double(zone.secondsFromGMT(for: utc - 86_400))
  }
}
