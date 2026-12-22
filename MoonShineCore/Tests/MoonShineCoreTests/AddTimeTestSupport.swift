import Foundation
import Testing

@testable import MoonShineCore

/// The add-time window's invented evening (LT2c), after `design/demo-data.md` § Add time:
/// Wed 3 Feb 2027, 22:40, in the test world's zone. Every name here is invented.
struct AddTimeWorld {
  typealias W = TestWorld
  static let zone = W.timeZone
  static let day = LocalDay(year: 2027, month: 2, day: 3)!
  static let now = at(22, 40)

  var world = W()
  let core: Line
  let ai: Line
  let italian: Line

  init() {
    core = world.line("core", emoji: "🧘")
    ai = world.line("ai", emoji: "🤖")
    italian = world.line("italian", emoji: "🇮🇹")
  }

  var lines: [Line] { world.workspace.lines }

  static func at(_ h: Int, _ m: Int, day: LocalDay = day) -> Date {
    W.date(day.year, day.month, day.day, h, m)
  }

  static func clock(_ h: Int, _ m: Int) -> ClockTime { ClockTime(hour: h, minute: m)! }

  static func span(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int, day: LocalDay = day)
    -> DateInterval
  {
    DateInterval(start: at(h1, m1, day: day), end: at(h2, m2, day: day))
  }

  /// An aTimeLogger entry from `h:m` to `h2:m2` on `day`.
  static func phone(
    _ subject: TimeSubject, _ h: Int, _ m: Int, _ h2: Int, _ m2: Int, name: String = "Activity",
    day: LocalDay = day
  ) throws -> TimeEntry {
    let span = span(h, m, h2, m2, day: day)
    return try TimeEntry.validated(
      day: day, clock: ClockSpan(start: span.start, end: span.end, timeZone: zone),
      minutes: Int(span.duration / 60), subject: subject, source: .atimelogger,
      sourceKey: SourceKey.atimelogger(
        day: day, start: TimeLogClock.start(span.start, in: zone), activity: name))
  }

  /// A typed entry, with clock times when `h2` is given, else `minutes`.
  static func typed(
    _ subject: TimeSubject, name: String, _ h: Int = 0, _ m: Int = 0, _ h2: Int? = nil,
    _ m2: Int = 0, minutes: Int = 30, day: LocalDay = day
  ) throws -> TimeEntry {
    guard let h2 else {
      return try TimeEntry.validated(
        day: day, clock: nil, minutes: minutes, subject: subject, source: .manual,
        activity: name)
    }
    let span = span(h, m, h2, m2, day: day)
    return try TimeEntry.validated(
      day: day, clock: ClockSpan(start: span.start, end: span.end, timeZone: zone),
      minutes: Int(span.duration / 60), subject: subject, source: .manual, activity: name)
  }

  static func workbook(_ subject: TimeSubject, minutes: Int, day: LocalDay = day) throws
    -> TimeEntry
  {
    try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: "Group", item: "Item"))
  }

  /// The phone's evening: Food 19:20–19:45, no entry until 20:10, then a line until 21:34, and an
  /// entry in parallel in the morning.
  func storedEvening() throws -> [TimeEntry] {
    [
      try Self.phone(.lifeOps(.transport), 9, 0, 9, 40),
      try Self.phone(.line(core.id), 9, 5, 9, 35),
      try Self.phone(.lifeOps(.food), 19, 20, 19, 45, name: "Food"),
      try Self.phone(.line(ai.id), 20, 10, 21, 34),
    ]
  }

  func mapping(_ rules: [TimeLogRule]) throws -> TimeLogMapping {
    try TimeLogMapping.validated(
      from: LocalDay(year: 2027, month: 1, day: 1)!, timeZone: Self.zone, rules: rules)
  }

  func context(
    stored: [TimeEntry]? = nil, mapping: TimeLogMappingState = .absent,
    typed: [StoredRow<TimeEntry>] = [], day: LocalDay = day
  ) throws -> AddTimeContext {
    let entries = try stored ?? storedEvening()
    return AddTimeContext(
      zone: Self.zone, lines: lines,
      activities: ActivityLines(
        mapping: mapping, lines: lines, typed: typed,
        phone: entries.filter { $0.source == .atimelogger }),
      stored: AddTimeDay(day: day, zone: Self.zone, entries: entries, readState: .read))
  }
}

extension AddTimeDraft {
  /// A draft of these rows: (activity, line, time).
  init(day: LocalDay = AddTimeWorld.day, _ rows: [(String, LineChoice, String)]) {
    self.init(day: day)
    let first = self.rows[0].id
    for row in rows.reversed() {
      let id = insertRow(after: first)
      update(id) {
        $0.activity = row.0
        $0.line = row.1
        $0.time = row.2
      }
    }
    removeRow(first)
  }
}
