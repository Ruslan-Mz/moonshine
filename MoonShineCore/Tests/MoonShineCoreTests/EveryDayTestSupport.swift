import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// An invented week of `Every day` over the in-memory store, read back through the app's own rule
/// for a day's times. Day 0 is Tue 4 Mar 2031 in Riga; every name and time here is invented.
struct EveryDayWorld {
  static let zone = TimeZone(identifier: "Europe/Riga")!
  static let sleep = TimeSubject.lifeOps(.sleep)

  let store = InMemoryStore(timeZone: zone)
  var world = TestWorld()
  let music: Line
  var woke: EveryDayRow
  var up: EveryDayRow
  var bed: EveryDayRow
  let ukulele: EveryDayRow
  let juggling: EveryDayRow
  let start: LocalDay

  init(start: LocalDay = LocalDay(year: 2031, month: 3, day: 4)!) throws {
    self.start = start
    music = world.line("music")
    woke = try EveryDayRow.validated(kind: .wokeUp)
    up = try EveryDayRow.validated(kind: .gotUp, name: "Lying awake", line: .unmapped)
    bed = try EveryDayRow.validated(kind: .wentToBed)
    ukulele = try EveryDayRow.validated(
      kind: .activity, name: "Ukulele", line: .line(music.id), order: 0)
    juggling = try EveryDayRow.validated(
      kind: .activity, name: "Juggling", line: .unmapped, order: 1)
  }

  var rows: [EveryDayRow] { [bed, juggling, up, ukulele, woke] }

  func day(_ n: Int) -> LocalDay { start.adding(days: n)! }

  /// The first instant day `n`'s clock shows `h:m`.
  func at(_ n: Int, _ h: Int, _ m: Int = 0) -> Date {
    TypedTime.instant(ClockTime(hour: h, minute: m), on: day(n), in: Self.zone)!
  }

  func id(_ n: Int, _ row: EveryDayRow) -> EveryDayCellID {
    EveryDayCellID(day: day(n), row: row.id)
  }

  func typed(_ cells: [(Int, EveryDayRow, String)]) -> EveryDayDraft {
    var draft = EveryDayDraft()
    for (n, row, text) in cells { draft[id(n, row)] = text }
    return draft
  }

  func table(
    rows: [EveryDayRow]? = nil, days: ClosedRange<Int> = -3...9,
    state: EveryDayTable.ReadState = .read, zone: TimeZone = zone
  ) async -> EveryDayTable {
    let range = day(days.lowerBound)...day(days.upperBound)
    let entries = await store.timeEntries(in: range)
    let boundaries = await store.dayBoundaries(in: range)
    var read: [LocalDay: EveryDayTable.Day] = [:]
    for n in days {
      let found = DayBoundaries.resolve(
        day: day(n), boundaries: boundaries, entries: entries, window: .standard,
        timeZone: Self.zone)
      read[day(n)] = EveryDayTable.Day(
        wake: found.storedWake, bed: found.storedBed,
        boundaries: boundaries.rows.filter { $0.value.day == day(n) })
    }
    return EveryDayTable(
      zone: zone, lines: world.workspace.lines, rows: rows ?? self.rows,
      entries: entries.rows, days: read, state: state)
  }

  /// Checks the cells at `now` and runs what they store; the command's id, for its undo.
  @discardableResult
  func confirm(_ cells: [(Int, EveryDayRow, String)], now: Date, rows: [EveryDayRow]? = nil)
    async throws -> CommandID
  {
    let check = await table(rows: rows).check(typed(cells), now: now)
    #expect(check.cells.values.compactMap(\.refusal).isEmpty)
    let id = CommandID.generate()
    let command = try #require(try check.command(id: id, rows: Self.noRows))
    #expect(try await store.run(command.run, at: now) == .done)
    return id
  }

  static let noRows = AddTimeCheck(rows: [], command: nil, listProblem: .nothingToStore)

  /// Stores a span as its entries, split at midnight as every writer does.
  func put(
    _ from: Date, _ to: Date, _ subject: TimeSubject, name: String? = nil,
    source: TimeEntrySource = .manual, recorded: Date? = nil
  ) async throws {
    let entries = try TimeLogClock.days(
      of: DateInterval(start: from, end: to), in: Self.zone
    ).map { part in
      Identified(
        try TimeEntry.validated(
          day: part.day,
          clock: ClockSpan(start: part.span.start, end: part.span.end, timeZone: Self.zone),
          minutes: Int(part.span.duration / 60), subject: subject, source: source,
          sourceKey: source == .atimelogger
            ? .atimelogger(
              day: part.day, start: TimeLogClock.start(part.span.start, in: Self.zone),
              activity: name ?? "Phone") : nil,
          activity: source == .atimelogger ? nil : name))
    }
    try await store.apply(TimeChange(insertedEntries: entries), at: recorded ?? from)
  }

  func put(
    minutes: Int, on n: Int, _ subject: TimeSubject, name: String, recorded: Date? = nil
  ) async throws {
    let entry = try TimeEntry.validated(
      day: day(n), clock: nil, minutes: minutes, subject: subject, source: .manual,
      activity: name)
    try await store.apply(
      TimeChange(insertedEntries: [Identified(entry)]), at: recorded ?? at(n, 20))
  }

  func put(
    _ kind: DayBoundary.Kind, _ at: Date, on n: Int, source: DayBoundary.Source = .dictation,
    recorded: Date? = nil
  ) async throws {
    let boundary = try DayBoundary.validated(
      kind: kind, at: at, timeZone: Self.zone, day: day(n), source: source)
    try await store.apply(
      TimeChange(insertedBoundaries: [Identified(boundary)]), at: recorded ?? at)
  }

  /// Every live entry, with the days as numbers.
  func entries() async -> [StoredRow<TimeEntry>] {
    await store.timeEntries(in: day(-3)...day(60)).rows
  }

  /// Sleep's typed stretches, joined at midnight, by start.
  func nights() async -> [DateInterval] {
    await spans { $0.subject == Self.sleep && $0.source != .atimelogger }
  }

  func spans(_ which: (TimeEntry) -> Bool) async -> [DateInterval] {
    var out: [DateInterval] = []
    for clock in await entries().map(\.value).filter(which).compactMap(\.clock)
      .sorted(by: { $0.start < $1.start })
    {
      if let last = out.last, last.end == clock.start {
        out[out.count - 1] = DateInterval(start: last.start, end: clock.end)
      } else {
        out.append(DateInterval(start: clock.start, end: clock.end))
      }
    }
    return out
  }

  func span(_ from: Date, _ to: Date) -> DateInterval { DateInterval(start: from, end: to) }

  /// What is stored, to compare before and after an undo: ids and values.
  func state() async -> [AnyHashable] {
    let entries = await entries().map { AnyHashable([$0.id.uuid.uuidString: $0.value]) }
    let bounds = await store.dayBoundaries(in: day(-3)...day(60)).rows
      .map { AnyHashable([$0.id.uuid.uuidString: $0.value]) }
    return entries + bounds
  }
}

/// The same numbers for the same seed (SplitMix64).
struct SeededNumbers: RandomNumberGenerator {
  var state: UInt64

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
