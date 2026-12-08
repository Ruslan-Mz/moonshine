import Foundation

/// A local calendar date (`2026-11-29`): the day a time entry belongs to, whatever zone it was
/// captured in (ADR-0016 § Records). Year 1…9999, and only a date Foundation's ISO 8601 calendar
/// has (Gregorian from 1582-10-15, Julian before it).
public struct LocalDay: Hashable, Comparable, Sendable, CustomStringConvertible {
  public let year: Int
  public let month: Int
  public let day: Int

  /// Nil for a date the calendar does not have: `Calendar.date(from:)` would roll 02-30 over to
  /// 03-02, so the components are compared after a round trip.
  public init?(year: Int, month: Int, day: Int) {
    guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else {
      return nil
    }
    let calendar = Calendar.iso8601(in: .gmt)
    guard
      let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    else { return nil }
    let parts = calendar.dateComponents([.era, .year, .month, .day], from: noon)
    guard parts.era == 1, parts.year == year, parts.month == month, parts.day == day else {
      return nil
    }
    self.year = year
    self.month = month
    self.day = day
  }

  /// The day `date` falls on in `timeZone`; nil outside year 1…9999, the same rule as above.
  public init?(containing date: Date, timeZone: TimeZone) {
    let parts = Calendar.iso8601(in: timeZone).dateComponents(
      [.era, .year, .month, .day], from: date)
    guard parts.era == 1, let year = parts.year, let month = parts.month, let day = parts.day else {
      return nil
    }
    self.init(year: year, month: month, day: day)
  }

  public var calendarMonth: CalendarMonth { CalendarMonth(valid: year, month) }

  /// The calendar day before; nil before year 1.
  public var previous: LocalDay? {
    let calendar = Calendar.iso8601(in: .gmt)
    guard
      let noon = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)),
      let before = calendar.date(byAdding: .day, value: -1, to: noon)
    else { return nil }
    return LocalDay(containing: before, timeZone: .gmt)
  }

  /// This day moved by `days` calendar days, on the labels in no zone (U-3); nil outside year
  /// 1…9999.
  public func adding(days: Int) -> LocalDay? {
    let calendar = Calendar.iso8601(in: .gmt)
    guard let noon = noon(calendar),
      let moved = calendar.date(byAdding: .day, value: days, to: noon)
    else { return nil }
    return LocalDay(containing: moved, timeZone: .gmt)
  }

  /// Calendar days from this day to `other`, on the labels in no zone, so a day a zone skipped
  /// still counts as its calendar day (owner, 2026-12-07, U-3); negative when `other` is earlier.
  public func days(to other: LocalDay) -> Int {
    let calendar = Calendar.iso8601(in: .gmt)
    guard let from = noon(calendar), let to = other.noon(calendar) else { return 0 }
    return calendar.dateComponents([.day], from: from, to: to).day ?? 0
  }

  private func noon(_ calendar: Calendar) -> Date? {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
  }

  /// The day's first instant to the next day's first one: 23 or 25 hours on a daylight-saving
  /// day; nil for a day the zone skipped (Pacific/Apia 2011-12-30).
  public func interval(in timeZone: TimeZone) -> DateInterval? {
    // From noon, so a zone whose daylight-saving change skips midnight still ends the day at the
    // next day's first instant, not an hour into it.
    let calendar = Calendar.iso8601(in: timeZone)
    guard
      let noon = calendar.date(
        from: DateComponents(year: year, month: month, day: day, hour: 12)),
      let nextNoon = calendar.date(byAdding: .day, value: 1, to: noon)
    else { return nil }
    let start = calendar.startOfDay(for: noon)
    let end = calendar.startOfDay(for: nextNoon)
    // A skipped day's noon falls on the next day, and so does its start.
    guard end > start, LocalDay(containing: start, timeZone: timeZone) == self else { return nil }
    return DateInterval(start: start, end: end)
  }

  public static func < (lhs: LocalDay, rhs: LocalDay) -> Bool {
    (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
  }

  public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }
}

/// A calendar month (`2026-11`), the shape of a workbook sheet's name.
public struct CalendarMonth: Hashable, Comparable, Sendable, CustomStringConvertible {
  public let year: Int
  public let month: Int

  public init?(year: Int, month: Int) {
    guard (1...9999).contains(year), (1...12).contains(month) else { return nil }
    self.init(valid: year, month)
  }

  fileprivate init(valid year: Int, _ month: Int) {
    self.year = year
    self.month = month
  }

  /// Its days, first to last.
  public var days: [LocalDay] {
    (1...31).compactMap { LocalDay(year: year, month: month, day: $0) }
  }

  public static func < (lhs: CalendarMonth, rhs: CalendarMonth) -> Bool {
    (lhs.year, lhs.month) < (rhs.year, rhs.month)
  }

  public var description: String { String(format: "%04d-%02d", year, month) }
}
