import Foundation

/// Why a record was not imported: a kind only. It marks every day the record touches, and such a
/// day never loses an entry (`docs/specs/phase-2-plan.md` § Rules this phase adds).
public enum TimeLogProblem: String, Error, Equatable, Sendable, CaseIterable {
  /// The start falls in the hour the zone skips.
  case timeNotInZone
  /// The start falls in the hour that comes twice, and neither the end nor the duration decides.
  case ambiguousTime
  /// Longer than seven days.
  case tooLong
  /// The activity's line is not in the budget note.
  case unknownLine
  /// Two records give one key: neither is imported.
  case duplicateKey
  /// Any other refusal of `TimeEntry.validated`.
  case entryRefused
}

/// A fact about a record that is not a problem: its day stays clean.
public enum TimeLogNote: String, Equatable, Sendable, CaseIterable {
  /// The end is the start plus the duration, since the two wall times disagree with it.
  case clockShifted
  case running, underAMinute
  /// The mapping's target is `ignore`.
  case ignored
}

/// One day of the exports, from the cutover on.
public struct TimeLogDay: Equatable, Sendable {
  public internal(set) var entries: [TimeEntry] = []
  /// An export has a record that starts and ends on this day: `entries` are the whole day. If
  /// not, they are night pieces only, and nothing stored may be removed for them.
  public internal(set) var isCovered = false
  /// The export that gives the day begins or ends with it, so a stored piece at that midnight that
  /// it does not hold stays.
  public internal(set) var keepsMorningPiece = false
  public internal(set) var keepsEveningPiece = false
  public internal(set) var problems: [TimeLogProblem: Int] = [:]
  public internal(set) var notes: [TimeLogNote: Int] = [:]
  /// Night pieces of other exports that overlap an entry of the day.
  public internal(set) var nightPiecesNotUsed = 0
}

public struct TimeLogImport: Equatable, Sendable {
  public let days: [LocalDay: TimeLogDay]
  /// Records that end before the cutover, in the newest export.
  public let beforeCutover: Int
  /// Every export was read. If not, an unread one may be the newest: only a day with nothing
  /// stored may be written.
  public let isComplete: Bool
}

/// The exports' records into time entries by day (spec AT): wall times into instants, the split at
/// midnight, the mapping, and which export gives each day.
public enum TimeLogRows {
  /// The longest record read as one, in minutes.
  static let longest = 7 * 1440

  /// The newest export that covers a day gives the whole day. Other exports only add night pieces:
  /// the part of a record over midnight that the day's export begins or ends too late to hold, or
  /// all there is of a day no export covers.
  public static func read(
    _ snapshot: TimeLogSnapshot, mapping: TimeLogMapping, lines: [LineKey: LineID]
  ) -> TimeLogImport {
    let exports = snapshot.exports.map { ExportDays($0, mapping: mapping, lines: lines) }
    var days: [LocalDay: TimeLogDay] = [:]
    for day in Set(exports.flatMap(\.days.keys)) where day >= mapping.from {
      let giver = exports.first { $0.covered.contains(day) }
      let holder = giver ?? exports.first { $0.days[day] != nil }
      let held = holder?.days[day] ?? ExportDay()
      var result = TimeLogDay()
      result.isCovered = giver != nil
      result.keepsMorningPiece = giver?.first == day
      result.keepsEveningPiece = giver?.last == day
      result.problems = held.problems
      result.notes = held.notes
      result.entries = unique(held.pieces, into: &result.problems)
      let offered = exports.compactMap { $0.days[day]?.pieces }.flatMap { $0 }.filter { piece in
        giver == nil || (piece.isMorning && result.keepsMorningPiece)
          || (piece.isEvening && result.keepsEveningPiece)
      }
      var refused = Set<TimeEntry>()
      for piece in offered where piece.isMorning || piece.isEvening {
        guard !held.pieces.contains(where: { $0.entry.sourceKey == piece.entry.sourceKey }),
          !result.entries.contains(piece.entry)
        else { continue }
        if result.entries.contains(where: { overlap($0, piece.entry) }) {
          refused.insert(piece.entry)
        } else {
          result.entries.append(piece.entry)
        }
      }
      result.nightPiecesNotUsed = refused.count
      days[day] = result
    }
    return TimeLogImport(
      days: days, beforeCutover: exports.first?.beforeCutover ?? 0,
      isComplete: snapshot.unread.isEmpty)
  }

  /// The pieces' entries, without those whose key comes twice: neither is imported.
  private static func unique(_ pieces: [Piece], into problems: inout [TimeLogProblem: Int])
    -> [TimeEntry]
  {
    let keys = Dictionary(grouping: pieces, by: \.entry.sourceKey).mapValues(\.count)
    let twice = pieces.count { keys[$0.entry.sourceKey, default: 0] > 1 }
    if twice > 0 { problems[.duplicateKey] = twice }
    return pieces.filter { keys[$0.entry.sourceKey] == 1 }.map(\.entry)
  }

  private static func overlap(_ first: TimeEntry, _ second: TimeEntry) -> Bool {
    guard let first = first.clock, let second = second.clock else { return false }
    return first.start < second.end && second.start < first.end
  }

  /// A record's part on one day.
  fileprivate struct Piece {
    let entry: TimeEntry
    /// The record began on an earlier day, or goes on into a later one.
    let isMorning: Bool
    let isEvening: Bool
  }

  fileprivate struct ExportDay {
    var pieces: [Piece] = []
    var problems: [TimeLogProblem: Int] = [:]
    var notes: [TimeLogNote: Int] = [:]
  }

  /// One export's records by day.
  fileprivate struct ExportDays {
    private(set) var days: [LocalDay: ExportDay] = [:]
    /// Days with a record that starts and ends on them.
    private(set) var covered = Set<LocalDay>()
    /// The first and the last day a record starts on.
    private(set) var first: LocalDay?
    private(set) var last: LocalDay?
    private(set) var beforeCutover = 0

    init(_ records: [TimeLogRecord], mapping: TimeLogMapping, lines: [LineKey: LineID]) {
      first = records.map(\.from.day).min()
      last = records.map(\.from.day).max()
      // Far enough before the cutover that no record of the longest length reaches it.
      let reach = mapping.from.adding(days: -9) ?? mapping.from
      for record in records {
        guard record.from.day >= reach || (record.to?.day ?? reach) >= mapping.from else {
          beforeCutover += 1
          continue
        }
        add(record, mapping: mapping, lines: lines)
      }
    }

    private mutating func add(
      _ record: TimeLogRecord, mapping: TimeLogMapping, lines: [LineKey: LineID]
    ) {
      let from = record.from.day
      guard let to = record.to else {
        note(.running, from)
        return
      }
      let span: DateInterval
      switch TimeLogClock.span(record, to: to, in: mapping.timeZone) {
      case .failure(let problem):
        problems(problem, [from, to.day])
        return
      case .success(let read):
        span = read.span
        if read.shifted { note(.clockShifted, from) }
      }
      guard span.duration > 0 else {
        note(.underAMinute, from)
        return
      }
      guard span.duration <= Double(longest * 60) else {
        problems(.tooLong, [from, to.day])
        return
      }
      let parts = TimeLogClock.days(of: span, in: mapping.timeZone)
      if parts.last?.day ?? from < mapping.from { beforeCutover += 1 }
      if parts.count == 1 { covered.insert(from) }
      let subject: TimeSubject
      switch mapping.target(for: record.activity) {
      case nil: subject = .unmapped
      case .ignore:
        note(.ignored, from)
        return
      case .lifeOps(let category): subject = .lifeOps(category)
      case .line(let key):
        guard let line = lines[key] else {
          problems(.unknownLine, parts.map(\.day))
          return
        }
        subject = .line(line)
      }
      for (index, part) in parts.enumerated() where part.day >= mapping.from {
        let clock = ClockSpan(
          start: part.span.start, end: part.span.end, timeZone: mapping.timeZone)
        guard
          let entry = try? TimeEntry.validated(
            day: part.day, clock: clock, minutes: Int(part.span.duration / 60), subject: subject,
            source: .atimelogger,
            sourceKey: SourceKey.atimelogger(
              day: part.day, start: TimeLogClock.start(part.span.start, in: mapping.timeZone),
              activity: record.activity))
        else {
          problems(.entryRefused, [part.day])
          continue
        }
        days[part.day, default: ExportDay()].pieces.append(
          Piece(entry: entry, isMorning: index > 0, isEvening: index < parts.count - 1))
      }
    }

    private mutating func note(_ note: TimeLogNote, _ day: LocalDay) {
      days[day, default: ExportDay()].notes[note, default: 0] += 1
    }

    private mutating func problems(_ problem: TimeLogProblem, _ touched: [LocalDay]) {
      if touched.allSatisfy({ $0 == touched[0] }) { covered.insert(touched[0]) }
      for day in Set(touched) {
        days[day, default: ExportDay()].problems[problem, default: 0] += 1
      }
    }
  }
}

/// Wall times of one zone into instants and back.
enum TimeLogClock {
  /// The record's real span. Its two wall times stand when the time between them is its duration,
  /// or a minute more or less, since each is cut to whole minutes; if they disagree (a flight), the
  /// span is the start plus the duration, `shifted`.
  static func span(_ record: TimeLogRecord, to: WallMinute, in zone: TimeZone)
    -> Result<(span: DateInterval, shifted: Bool), TimeLogProblem>
  {
    let starts = instants(record.from, in: zone)
    guard let start = starts.first else { return .failure(.timeNotInZone) }
    let agreeing = starts.flatMap { start in
      instants(to, in: zone).filter { end in
        end >= start && abs(end.timeIntervalSince(start) - Double(record.duration) * 60) <= 60
      }.map { DateInterval(start: start, end: $0) }
    }
    if starts.count == 1 || agreeing.count == 1 {
      if let span = agreeing.first { return .success((span, false)) }
      return .success((DateInterval(start: start, duration: Double(record.duration) * 60), true))
    }
    return .failure(.ambiguousTime)
  }

  /// The instants at which the zone's clock shows `wall`, earliest first: none in the hour it
  /// skips, two in the one it repeats.
  static func instants(_ wall: WallMinute, in zone: TimeZone) -> [Date] {
    guard let midnight = wall.day.interval(in: .gmt)?.start else { return [] }
    let utc = midnight.addingTimeInterval(Double(wall.hour * 60 + wall.minute) * 60)
    let offsets = Set([-86_400.0, 86_400].map { zone.secondsFromGMT(for: utc + $0) })
    return offsets.map { utc - Double($0) }
      .filter { utc.timeIntervalSince($0) == Double(zone.secondsFromGMT(for: $0)) }.sorted()
  }

  /// What the zone's clock shows at `date`, and whether it shows it for the second time.
  static func start(_ date: Date, in zone: TimeZone) -> SourceKey.Start {
    let parts = Calendar.iso8601(in: zone).dateComponents([.hour, .minute], from: date)
    let start = SourceKey.Start(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    guard let day = LocalDay(containing: date, timeZone: zone),
      let wall = WallMinute(day: day, hour: start.hour, minute: start.minute),
      let earliest = instants(wall, in: zone).first, earliest < date
    else { return start }
    return SourceKey.Start(hour: start.hour, minute: start.minute, repeated: true)
  }

  /// The span cut at the zone's midnights, in order.
  static func days(of span: DateInterval, in zone: TimeZone) -> [(
    day: LocalDay, span: DateInterval
  )] {
    var parts: [(day: LocalDay, span: DateInterval)] = []
    var start = span.start
    while start < span.end, let day = LocalDay(containing: start, timeZone: zone),
      let end = day.interval(in: zone)?.end
    {
      parts.append((day, DateInterval(start: start, end: min(end, span.end))))
      start = end
    }
    return parts
  }
}
