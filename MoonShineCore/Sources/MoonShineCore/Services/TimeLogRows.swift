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
  public let exports: TimeLogExportDays
}

/// What the exports read say of the phone's days (TD): the import keeps it in memory only, from a
/// step that stored a whole read.
public struct TimeLogExportDays: Equatable, Sendable {
  /// The mapping's cutover.
  public let from: LocalDay
  /// Each day's export: the one that gives the day, else the newest that holds a piece of it.
  public let days: [LocalDay: Date]
  /// The newest export read, and the last day it holds; nil with none.
  public let newest: Date?
  public let lastDay: LocalDay?
  /// Days with a record that was not imported (`TimeLogDay.problems`): not whole.
  public let problemDays: Set<LocalDay>
  /// Days the import gave an entry, the phone's records.
  public let recordDays: Set<LocalDay>
  /// The newest export's records still running; nil with none (PR #149 round 1).
  public let running: TimeLogRunning?

  public init(
    from: LocalDay, days: [LocalDay: Date], newest: Date?, lastDay: LocalDay?,
    problemDays: Set<LocalDay>, recordDays: Set<LocalDay>, running: TimeLogRunning?
  ) {
    self.from = from
    self.days = days
    self.newest = newest
    self.lastDay = lastDay
    self.problemDays = problemDays
    self.recordDays = recordDays
    self.running = running
  }
}

/// Records with an empty To in the newest export: the import stores none of them, and the phone
/// was tracking from their start on (TD, PR #149 round 1).
public struct TimeLogRunning: Equatable, Sendable {
  /// The earliest start, and its day in the mapping's zone.
  public let since: Date
  public let day: LocalDay
  /// The earliest start of one that is no background; nil when each is one.
  public let notBackground: Date?

  public init(since: Date, day: LocalDay, notBackground: Date?) {
    self.since = since
    self.day = day
    self.notBackground = notBackground
  }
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
    let exports = snapshot.exports.map {
      ExportDays($0.records, modified: $0.modified, mapping: mapping, lines: lines)
    }
    var days: [LocalDay: TimeLogDay] = [:]
    var times: [LocalDay: Date] = [:]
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
      // A morning piece begins with the day and an evening one ends with it, so the day's earliest
      // start and latest end decide every overlap.
      var known = Set(held.pieces.map(\.entry.sourceKey))
      var earliest = result.entries.compactMap(\.clock?.start).min() ?? .distantFuture
      var latest = result.entries.compactMap(\.clock?.end).max() ?? .distantPast
      var refused = Set<TimeEntry>()
      for piece in offered where piece.isMorning || piece.isEvening {
        guard let clock = piece.entry.clock, !known.contains(piece.entry.sourceKey) else {
          continue
        }
        if piece.isMorning ? earliest < clock.end : latest > clock.start {
          refused.insert(piece.entry)
        } else {
          result.entries.append(piece.entry)
          known.insert(piece.entry.sourceKey)
          earliest = min(earliest, clock.start)
          latest = max(latest, clock.end)
        }
      }
      result.nightPiecesNotUsed = refused.count
      days[day] = result
      times[day] = holder?.modified
    }
    return TimeLogImport(
      days: days, beforeCutover: exports.first?.beforeCutover ?? 0,
      isComplete: snapshot.unread.isEmpty,
      exports: TimeLogExportDays(
        from: mapping.from, days: times, newest: exports.first?.modified,
        lastDay: exports.first?.days.keys.max(),
        problemDays: Set(days.filter { !$0.value.problems.isEmpty }.keys),
        recordDays: Set(days.filter { !$0.value.entries.isEmpty }.keys),
        running: exports.first.flatMap { newest in
          newest.running.flatMap { since in
            LocalDay(containing: since, timeZone: mapping.timeZone).map {
              TimeLogRunning(since: since, day: $0, notBackground: newest.runningNotBackground)
            }
          }
        }))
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
    /// The earliest start of a record still running, and of one that is no background.
    private(set) var running: Date?
    private(set) var runningNotBackground: Date?
    /// When the export was saved.
    let modified: Date
    /// Per problem, how many records' days begin on a day, less those that ended the day before.
    private var touched: [TimeLogProblem: [LocalDay: Int]] = [:]

    init(
      _ records: [TimeLogRecord], modified: Date, mapping: TimeLogMapping, lines: [LineKey: LineID]
    ) {
      self.modified = modified
      first = records.map(\.from.day).min()
      last = records.map(\.from.day).max()
      // Far enough before the cutover that no record of the longest length reaches it.
      let reach = mapping.from.adding(days: -9) ?? mapping.from
      let background = mapping.backgroundNames
      for record in records {
        guard let to = record.to else {
          // It runs on into the cutover, whenever it began.
          note(.running, max(record.from.day, mapping.from))
          // The earliest it can have begun: a start in the hour the zone skips is its day's start.
          let zone = mapping.timeZone
          guard
            let start = TimeLogClock.instants(record.from, in: zone).first
              ?? record.from.day.interval(in: zone)?.start
          else { continue }
          running = min(running ?? start, start)
          let name = record.activity.trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
          if !background.contains(name) {
            runningNotBackground = min(runningNotBackground ?? start, start)
          }
          continue
        }
        guard record.from.day >= reach || to.day >= mapping.from else {
          beforeCutover += 1
          continue
        }
        add(record, to: to, mapping: mapping, lines: lines)
      }
      markProblems()
    }

    private mutating func add(
      _ record: TimeLogRecord, to: WallMinute, mapping: TimeLogMapping, lines: [LineKey: LineID]
    ) {
      let from = record.from.day
      guard record.duration >= 0 else {
        problem(.entryRefused, from, from)
        return
      }
      let span: DateInterval
      switch TimeLogClock.span(record, to: to, in: mapping.timeZone) {
      case .failure(let problem):
        // The end may be any wall time: the duration says how far the record can reach.
        let furthest = from.adding(days: record.duration / 1440 + 2) ?? from
        self.problem(problem, from, min(to.day, furthest))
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
        let last = LocalDay(containing: span.end.addingTimeInterval(-1), timeZone: mapping.timeZone)
        problem(.tooLong, from, last ?? from)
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
          problem(.unknownLine, from, parts.last?.day ?? from)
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
          problem(.entryRefused, part.day, part.day)
          continue
        }
        days[part.day, default: ExportDay()].pieces.append(
          Piece(entry: entry, isMorning: index > 0, isEvening: index < parts.count - 1))
      }
    }

    private mutating func note(_ note: TimeLogNote, _ day: LocalDay) {
      days[day, default: ExportDay()].notes[note, default: 0] += 1
    }

    /// One record's problem on every day from `first` to `last`; one that ends on its first day
    /// makes the export cover it.
    private mutating func problem(_ problem: TimeLogProblem, _ first: LocalDay, _ last: LocalDay) {
      if last <= first { covered.insert(first) }
      touched[problem, default: [:]][first, default: 0] += 1
      if let after = max(first, last).adding(days: 1) {
        touched[problem, default: [:]][after, default: 0] -= 1
      }
    }

    /// The problems by day, in one walk over the days, however many records share them.
    private mutating func markProblems() {
      for (problem, changes) in touched {
        guard var day = changes.keys.min(), let end = changes.keys.max() else { continue }
        var open = 0
        while true {
          open += changes[day] ?? 0
          if open > 0 { days[day, default: ExportDay()].problems[problem] = open }
          guard day < end, let next = day.adding(days: 1) else { break }
          day = next
        }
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
