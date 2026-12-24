import Foundation

/// A time on a day's wall clock, 00:00 to 23:59.
public struct ClockTime: Hashable, Comparable, Sendable, Redacted {
  public let hour: Int
  public let minute: Int

  public init?(hour: Int, minute: Int) {
    guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
    self.hour = hour
    self.minute = minute
  }

  /// What the zone's clock shows at `instant`.
  public init?(of instant: Date, in zone: TimeZone) {
    let parts = Calendar.iso8601(in: zone).dateComponents([.hour, .minute], from: instant)
    guard let hour = parts.hour, let minute = parts.minute else { return nil }
    self.init(hour: hour, minute: minute)
  }

  /// Minutes since the day's 00:00.
  public var minuteOfDay: Int { hour * 60 + minute }

  public static func < (lhs: ClockTime, rhs: ClockTime) -> Bool {
    lhs.minuteOfDay < rhs.minuteOfDay
  }
}

/// What an Add time row's Time field says (`design/screens/add-time.md` § Fields): minutes with no
/// clock times, or a from–to on the row's day. Built only by `parse`.
public enum TypedTime: Hashable, Sendable, Redacted {
  case empty
  case minutes(Int)
  /// An end before the start is on the next day, by the bound the parse was given (04:00, or 12:00
  /// for sleep and the rows below it). `chained` when the start is the ghost start (`-22:14`).
  case range(start: ClockTime, end: ClockTime, chained: Bool)
  /// `+40`: this many minutes from the ghost start, counted in elapsed time, so a clock change
  /// between them does not change the row's length (PR #115 round 1). The draft resolves the end.
  case after(minutes: Int)

  /// Why the field does not read: a kind and the clock times typed, never the text.
  public enum Refusal: Error, Hashable, Sendable {
    /// A start and a dash with no end (`22:14–`).
    case incomplete
    case zero
    case unreadable
    case endBeforeStart(start: ClockTime, end: ClockTime)
    case overADay
  }

  /// A range's end may fall on the next day up to 04:00, the hour "yesterday" ends (owner,
  /// 2026-12-22).
  public static let latestNextDayEnd = 4 * 60
  /// A Sleep row, and every row below a sleep that crosses midnight, may end the next day up to
  /// 12:00, so the night is one list (LT2c-3).
  public static let latestSleepEnd = 12 * 60

  /// The text as typed, the ghost start (the end of the nearest row above with clock times, else
  /// of the day's last stored entry), and the latest next-day end, in minutes: no default, so every
  /// caller chooses the bound.
  public static func parse(_ text: String, ghost: ClockTime?, nextDayEnd: Int)
    -> Result<TypedTime, Refusal>
  {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let first = text.first else { return .success(.empty) }
    let rest = String(text.dropFirst()).trimmingCharacters(in: .whitespaces)
    if first == "+" {
      guard ghost != nil, let minutes = duration(rest) else { return .failure(.unreadable) }
      return validated(after: minutes)
    }
    if dashes.contains(first) {
      guard let ghost, let end = clock(rest) else { return .failure(.unreadable) }
      return validated(range: ghost, end, chained: true, nextDayEnd: nextDayEnd)
    }
    if !text.contains(where: dashes.contains), let minutes = duration(text) {
      guard minutes > 0 else { return .failure(.zero) }
      return minutes <= 24 * 60 ? .success(.minutes(minutes)) : .failure(.overADay)
    }
    let parts = text.split { dashes.contains($0) || $0.isWhitespace }.map(String.init)
    if parts.count == 1, let last = text.last, dashes.contains(last), clock(parts[0]) != nil {
      return .failure(.incomplete)
    }
    guard parts.count == 2, let start = clock(parts[0]), let end = clock(parts[1]) else {
      return .failure(.unreadable)
    }
    return validated(range: start, end, chained: false, nextDayEnd: nextDayEnd)
  }

  private static let dashes: Set<Character> = ["-", "–", "—", "−"]

  /// `+N`'s bounds, for `parse` and Log by text alike (LT1b, A3).
  static func validated(after minutes: Int) -> Result<TypedTime, Refusal> {
    guard minutes > 0 else { return .failure(.zero) }
    // A whole day from the ghost is no evening's row; it would read as 0 minutes on the clock.
    guard minutes < 24 * 60 else { return .failure(.overADay) }
    return .success(.after(minutes: minutes))
  }

  /// A range's bounds, for `parse` and Log by text alike (LT1b, A3), with the latest next-day end
  /// in minutes: no default (LT2c-3).
  static func validated(range start: ClockTime, _ end: ClockTime, chained: Bool, nextDayEnd: Int)
    -> Result<TypedTime, Refusal>
  {
    if end == start { return .failure(.zero) }
    if end < start, end.minuteOfDay > nextDayEnd {
      return .failure(.endBeforeStart(start: start, end: end))
    }
    return .success(.range(start: start, end: end, chained: chained))
  }

  /// `21:40`, `21.40`, `9:05`, `2140`, `905`: exact, never a half of the day.
  static func clock(_ text: String) -> ClockTime? {
    let pieces = text.split(separator: ":", omittingEmptySubsequences: false)
      .flatMap { $0.split(separator: ".", omittingEmptySubsequences: false) }
    let digits: (hour: Substring, minute: Substring)
    if pieces.count == 2 {
      digits = (pieces[0], pieces[1])
    } else if pieces.count == 1, (3...4).contains(text.count) {
      digits = (text.dropLast(2)[...], text.suffix(2))
    } else {
      return nil
    }
    guard (1...2).contains(digits.hour.count), digits.minute.count == 2,
      digits.hour.allSatisfy(\.isASCIIDigit), digits.minute.allSatisfy(\.isASCIIDigit),
      let hour = Int(digits.hour), let minute = Int(digits.minute)
    else { return nil }
    return ClockTime(hour: hour, minute: minute)
  }

  /// `40`, `1:20`, `1h20`, `1h`, `90m`, `90min`, `1 h 20 m`, `1ч20`, `45мин`: minutes, or nil.
  private static func duration(_ text: String) -> Int? {
    let text = text.lowercased().filter { !$0.isWhitespace }
    guard !text.isEmpty else { return nil }
    let colon = text.split(separator: ":", omittingEmptySubsequences: false)
    if colon.count == 2 {
      guard let hours = number(colon[0]), colon[1].count == 2, let minutes = number(colon[1]),
        minutes < 60
      else { return nil }
      return hours * 60 + minutes
    }
    // Numbers, each followed by its unit: "1", "h", "20", "m".
    var tokens: [(value: Int, unit: String)] = []
    var rest = Substring(text)
    while !rest.isEmpty {
      let digits = rest.prefix(while: \.isASCIIDigit)
      guard let value = number(digits) else { return nil }
      rest = rest.dropFirst(digits.count)
      let unit = rest.prefix { !$0.isASCIIDigit }
      rest = rest.dropFirst(unit.count)
      tokens.append((value, String(unit)))
    }
    let hourUnits: Set<String> = ["h", "ч"]
    let minuteUnits: Set<String> = ["", "m", "min", "м", "мин"]
    switch tokens.count {
    case 1 where minuteUnits.contains(tokens[0].unit): return tokens[0].value
    case 1 where hourUnits.contains(tokens[0].unit): return tokens[0].value * 60
    case 2
    where hourUnits.contains(tokens[0].unit) && minuteUnits.contains(tokens[1].unit)
      && tokens[1].value < 60:
      return tokens[0].value * 60 + tokens[1].value
    default: return nil
    }
  }

  /// Up to five ASCII digits: anything longer is no time of a day.
  private static func number(_ text: Substring) -> Int? {
    guard (1...5).contains(text.count), text.allSatisfy(\.isASCIIDigit) else { return nil }
    return Int(text)
  }

  /// Minutes on the wall clock; nil when empty. A range's real minutes come from its instants.
  public var minutes: Int? {
    switch self {
    case .empty: nil
    case .minutes(let minutes), .after(let minutes): minutes
    case .range(let start, let end, _):
      end > start
        ? end.minuteOfDay - start.minuteOfDay : 24 * 60 - start.minuteOfDay + end.minuteOfDay
    }
  }

  public var crossesMidnight: Bool {
    if case .range(let start, let end, _) = self { end <= start } else { false }
  }

  /// Why a time has no instants on its day.
  public enum SpanProblem: Error, Hashable, Sendable {
    case unreadable
    /// An end past the next day's `until`: 04:00 (`+8h` at 22:00; PR #115 round 1), or 12:00 for
    /// the night (LT2c-3).
    case endsAfterNextMorning
    /// A next-morning start with an end before it (LT2c-3).
    case endBeforeStart(start: ClockTime, end: ClockTime)
  }

  /// A time's instants on `day`: nil for minutes. A chained row starts at the ghost's own instant,
  /// and `+N` ends N elapsed minutes later; every end is at the next day's `until` (04:00, or
  /// 12:00 for the night) at the latest. A plain range starting before `nextMorningBefore` is the
  /// next day's (below a night, or a bed after the evening), and an end before a next-day start is
  /// the wrong way round (LT2c-3). The add-time window's and Log by text's one rule (LT1b, moved
  /// from `AddTimeDraft`); both bounds have no default, so every caller chooses them.
  public static func span(
    _ time: TypedTime, on day: LocalDay, ghost: Date?, until: Int, nextMorningBefore: Int?,
    in zone: TimeZone
  ) -> Result<DateInterval?, SpanProblem> {
    guard
      let nextDay = day.adding(days: 1),
      let limit = instant(ClockTime(hour: until / 60, minute: until % 60), on: nextDay, in: zone)
    else { return .failure(.unreadable) }
    let start: Date
    let end: Date
    switch time {
    case .empty, .minutes: return .success(nil)
    case .after(let minutes):
      guard let ghost else { return .failure(.unreadable) }
      start = ghost
      end = ghost.addingTimeInterval(Double(minutes) * 60)
    case .range(let from, let to, let chained):
      if chained {
        guard let ghost else { return .failure(.unreadable) }
        start = ghost
      } else {
        let onDay = from.minuteOfDay < (nextMorningBefore ?? 0) ? nextDay : day
        guard let first = instant(from, on: onDay, in: zone) else { return .failure(.unreadable) }
        start = first
      }
      let startDay = LocalDay(containing: start, timeZone: zone) ?? day
      // Only a start after `day`: Log by text's row back before midnight starts the day before and
      // splits at midnight (PR #121).
      if to < from, startDay > day { return .failure(.endBeforeStart(start: from, end: to)) }
      guard let endDay = to > from ? startDay : startDay.adding(days: 1),
        let after = instant(to, on: endDay, in: zone, after: start)
      else { return .failure(.unreadable) }
      end = after
    }
    guard end <= limit else { return .failure(.endsAfterNextMorning) }
    return .success(DateInterval(start: start, end: end))
  }

  /// The first instant the zone's clock shows `time` on `day`, after `after` when given: none in an
  /// hour the clock skips.
  static func instant(
    _ time: ClockTime?, on day: LocalDay, in zone: TimeZone, after: Date? = nil
  ) -> Date? {
    guard let time, let wall = WallMinute(day: day, hour: time.hour, minute: time.minute) else {
      return nil
    }
    return TimeLogClock.instants(wall, in: zone).first { instant in
      after.map { instant > $0 } ?? true
    }
  }
}

extension Character {
  /// 0–9 only: `Int(_:)` would take other scripts' digits too, and `isNumber` takes fractions.
  fileprivate var isASCIIDigit: Bool { isASCII && isWholeNumber }
}
