import Foundation

/// Time's Day (TD; `design/screens/time.md` § Day): one day's stored records as the core column
/// shows them, read only. Pure. Times are instants: a record keeps its own zone, the day is the
/// workspace's.
public struct TimeDay: Sendable {
  /// What the phone's exports say of the day.
  public enum Phone: Hashable, Sendable {
    /// Read whole, the day from the cutover through the newest export's last day: the export that
    /// holds it, and how far the newest one knows the phone.
    case given(exported: Date, known: Known)
    /// After the newest export's last day, or without the phone's records after the day a record
    /// still running in it began; nil with no export.
    case notGivenYet(lastExport: Date?)
    /// Before the cutover, or no phone set up: nothing is said of it.
    case notThePhones
    /// An export or the mapping could not be read, the store did not take the read, or a record
    /// of the day was not imported.
    case unreadable
    /// Before the first import after a launch.
    case notKnownYet
  }

  /// How far the newest export knows the phone (PR #149 round 1).
  public struct Known: Hashable, Sendable {
    /// From it on, a gap is plain and in no part of the bar: the export's time, or the earliest
    /// start of a record still running in it.
    public let plainFrom: Date
    /// The time the page names: the earliest running record that is no background, else the
    /// export's time. It lies on an earlier day when a record has run since then.
    public let until: Date
  }

  public struct Record: Hashable, Sendable {
    public let row: StoredRow<TimeEntry>
    public let clock: ClockSpan
    public let isBackground: Bool
    /// 0, 1 or 2: its share of the column's width while others lie beside it.
    public let lane: Int
    /// The lanes its overlapping neighbours use, itself included: 1 alone.
    public let lanes: Int
    /// A background's stretches with nothing on it, where its line takes the column's width.
    public let open: [DateInterval]
  }

  /// The one fact beside a name.
  public enum Fact: Hashable, Sendable {
    case background
    /// The line's floor in minutes, reached in this record at `at`.
    case floorReached(minutes: Int, at: Date)
  }

  /// A row of the page, in order, and the instant it aims at.
  public struct Slot: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
      case record(Int)
      case notTracked(Int)
    }

    public let kind: Kind
    public let target: Date
  }

  /// The night's Sleep joined over midnight, or a piece before waking: a row pinned on top.
  public struct Pinned: Hashable, Sendable {
    public let row: StoredRow<TimeEntry>
    /// The night's is its piece's start the day before.
    public let start: Date
    public let end: Date
    /// False when the night's piece the day before may be among rows that did not read.
    public let startKnown: Bool
  }

  /// Each minute of the span once, to what lay on top (`time.md` § Inspector).
  public struct Bar: Hashable, Sendable {
    public let lines: Int
    public let lifeOps: Int
    public let notMapped: Int
    public let notTracked: Int
  }

  /// A line, a Life ops category or Not mapped, its records in full on the counted side.
  public struct Item: Hashable, Sendable {
    public let kind: TimeWeek.Row.Kind
    public let minutes: Int
    /// A background's minutes under others; nil with no background.
    public let underOthers: Int?
  }

  /// What the page may show of the day.
  public struct Shows: Hashable, Sendable {
    public let notTracked: Bool
    public let bar: Bool
    public let lines: Bool
    public let sums: Bool
    /// `Stored hours can't be read — totals may be short`.
    public let rowsUnreadable: Bool
  }

  public let day: LocalDay
  public let phone: Phone
  public let shows: Shows
  public let isToday: Bool
  public let night: Pinned?
  public let beforeWaking: [Pinned]
  /// From waking to the last record's end; nil with no record in the column.
  public let span: DateInterval?
  /// In the order: start, the longer first, typed before the phone, the stored id.
  public let records: [Record]
  public let facts: [TimeEntryID: Fact]
  /// `Not tracked`: the span's stretches that no record lies on; none when not shown.
  public let gaps: [DateInterval]
  /// `Known.until`, when a record lies after it: from `Known.plainFrom` on, what lies under no
  /// record is a plain gap.
  public let knownUntil: Date?
  public let slots: [Slot]
  /// Minutes without clock times, on the counted side, most minutes first.
  public let untimed: [StoredRow<TimeEntry>]
  public let bar: Bar?
  public let items: [Item]?
  /// `N records · by the clock · in parallel`: every record of the day, and its clock totals.
  public let recordCount: Int
  public let clock: TimeWeek.ClockTotals?
  public let untimedMinutes: Int

  /// `rows` are the stored rows read; those of `day` and, for the night, of the day before are
  /// used. `read` and `unreadDays` are the rows' read (`SourceFeed`). `background` is the mapping's
  /// names, nil when it did not read.
  public init(
    day: LocalDay, timeZone: TimeZone, rows: [StoredRow<TimeEntry>], read: HoursRead,
    unreadDays: [LocalDay?], boundaries: DayBoundariesRead, lines: [Line],
    background: Set<String>?, phone: Phone, now: Date
  ) {
    self.day = day
    isToday = LocalDay(containing: now, timeZone: timeZone) == day
    // Without the mapping no background is known, so nothing of the phone's is said whole.
    switch phone {
    case .given, .notGivenYet: self.phone = background == nil ? .unreadable : phone
    case .notThePhones, .unreadable, .notKnownYet: self.phone = phone
    }
    let whole =
      read == .read || read == .partly && !unreadDays.contains(nil) && !unreadDays.contains(day)
    shows = Self.shows(self.phone, read: read, whole: whole)

    let kept = rows.filter { $0.value.source.side != .derived }
    let mine = kept.filter { $0.value.day == day }
    let ledger = HoursLedger(entries: mine.map(\.value))
    untimed = mine.filter { $0.value.clock == nil && TimeWeek.counts($0.value, in: ledger) }
      .sorted { ($1.value.minutes, $0.id) < ($0.value.minutes, $1.id) }
    untimedMinutes = untimed.reduce(0) { $0 + $1.value.minutes }
    let clocked = mine.compactMap { row in row.value.clock.map { Timed(row: row, clock: $0) } }
      .sorted(by: Self.precedes)
    recordCount = clocked.count + untimed.count
    clock = TimeWeek.clockTotals(clocked.map(\.clock))

    // Waking: Health's, a typed or dictated one or a Sleep entry's end, never the day window's;
    // else the first record that is no night's piece.
    let resolved = DayBoundaries.resolve(
      day: day, boundaries: TimeRows(rows: boundaries.rows(of: day) ?? []),
      entries: TimeRows(rows: mine), window: .standard, timeZone: timeZone)
    let wake = resolved.wake.flatMap { $0.source == .dayWindow ? nil : Self.minute($0.at) }
    // Every stated source is a stored waking (#150).
    let stored = resolved.storedWake
    // The night: today's Sleep from midnight, joined to yesterday's that ends there, or one across
    // a stored wake (PR #149 round 1).
    func fromMidnight(_ timed: Timed) -> Bool {
      day.interval(in: timed.clock.timeZone)?.start == timed.clock.start
    }
    let sleep = clocked.first { timed in
      timed.row.value.subject == .lifeOps(.sleep)
        && (fromMidnight(timed)
          || stored.map { timed.clock.start < $0 && $0 < timed.clock.end } ?? false)
    }
    let before = day.adding(days: -1)
    let beforeRead =
      read == .read || read == .partly && !unreadDays.contains(nil) && !unreadDays.contains(before)
    night = sleep.map { sleep in
      let evening = kept.filter { $0.value.day == before && $0.value.subject == .lifeOps(.sleep) }
        .compactMap(\.value.clock).filter { $0.end == sleep.clock.start }.map(\.start).min()
      return Pinned(
        row: sleep.row, start: evening ?? sleep.clock.start, end: sleep.clock.end,
        startKnown: evening != nil || beforeRead)
    }
    let awake =
      [wake, night?.end].compactMap { $0 }.max()
      ?? clocked.first { !fromMidnight($0) }?.clock.start
    let pinned = Set(
      clocked.filter { timed in
        timed.row.id != sleep?.row.id && awake.map { timed.clock.end <= $0 } ?? false
      }.map(\.row.id))
    beforeWaking = clocked.filter { pinned.contains($0.row.id) }.map {
      Pinned(row: $0.row, start: $0.clock.start, end: $0.clock.end, startKnown: true)
    }
    let column = clocked.filter { $0.row.id != sleep?.row.id && !pinned.contains($0.row.id) }
    if let first = column.first, let end = column.map(\.clock.end).max() {
      span = DateInterval(start: min(awake ?? first.clock.start, first.clock.start), end: end)
    } else {
      span = nil
    }

    let names = background ?? []
    func isBackground(_ entry: TimeEntry) -> Bool {
      guard case .named(let name) = TimeWeek.partName(entry) else { return false }
      return names.contains(name)
    }
    let others = column.filter { !isBackground($0.row.value) }
    var plain: Date?
    var known: Date?
    if case .given(_, let reach) = self.phone {
      plain = Self.minute(reach.plainFrom)
      let minute = Self.minute(reach.until)
      if column.contains(where: { $0.clock.end > minute }) { known = minute }
    }
    knownUntil = known
    records = Self.lay(column, others: others, isBackground: isBackground)

    // Each stretch of the span goes to what lies on top; with nothing on it, to Not tracked, or
    // from what the newest export knows on to no part.
    var parts: [Part: TimeInterval] = [:]
    var gaps: [DateInterval] = []
    if let span {
      let cuts = Set(
        [span.start, span.end] + (plain.map { [$0] } ?? [])
          + column.flatMap { [$0.clock.start, $0.clock.end] }
      ).filter { span.start <= $0 && $0 <= span.end }.sorted()
      for (start, end) in zip(cuts, cuts.dropFirst()) {
        let covering = column.filter { $0.clock.start <= start && end <= $0.clock.end }
        let top = covering.last { !isBackground($0.row.value) } ?? covering.last
        if let top {
          parts[Part(top.row.value.subject), default: 0] += end.timeIntervalSince(start)
        } else if plain.map({ start < $0 }) ?? true {
          parts[.notTracked, default: 0] += end.timeIntervalSince(start)
          if let last = gaps.last, last.end == start {
            gaps[gaps.count - 1] = DateInterval(start: last.start, end: end)
          } else {
            gaps.append(DateInterval(start: start, end: end))
          }
        }
      }
    }
    self.gaps = shows.notTracked ? gaps : []
    func minutes(_ part: Part) -> Int { Int(((parts[part] ?? 0) / 60).rounded()) }
    bar =
      shows.bar && span != nil
      ? Bar(
        lines: minutes(.lines), lifeOps: minutes(.lifeOps), notMapped: minutes(.notMapped),
        notTracked: minutes(.notTracked)) : nil

    var slots = records.enumerated().map { index, record in
      let clock = record.clock
      let target =
        record.isBackground
        ? clock.start : clock.start.addingTimeInterval(clock.end.timeIntervalSince(clock.start) / 2)
      return (clock.start, Slot(kind: .record(index), target: target))
    }
    slots += self.gaps.enumerated().map { index, gap in
      (gap.start, Slot(kind: .notTracked(index), target: gap.start + gap.duration / 2))
    }
    self.slots = slots.enumerated().sorted { ($0.element.0, $0.offset) < ($1.element.0, $1.offset) }
      .map(\.element.1)

    facts = Self.facts(clocked, column: column, lines: lines, isBackground: isBackground)
    items =
      shows.lines
      ? Self.items(mine.map(\.value), day: day, records: records, lines: lines) : nil
  }

  /// The phone's state of `day` from the import's last step and the times it kept; `setUp` is
  /// false where there is no phone's source at all (Demo).
  public static func phone(
    day: LocalDay, status: TimeLogStatus?, exports: TimeLogExportDays?, setUp: Bool
  ) -> Phone {
    guard setUp else { return .notThePhones }
    // A day before the cutover is never the phone's, whatever the last step did.
    if let exports, day < exports.from { return .notThePhones }
    switch status {
    case nil: return .notKnownYet
    case .unavailable(.notChosen): return .notThePhones
    case .unavailable, .notStored: return .unreadable
    case .stored(let counts):
      guard counts.notRead == 0, let exports else { return .unreadable }
      guard let last = exports.lastDay, let newest = exports.newest, day <= last else {
        return .notGivenYet(lastExport: exports.newest)
      }
      guard !exports.problemDays.contains(day) else { return .unreadable }
      // Something running since an earlier day: a day after it without the phone's records is
      // not given yet (PR #149 round 1).
      if let running = exports.running, running.day < day, !exports.recordDays.contains(day) {
        return .notGivenYet(lastExport: newest)
      }
      let known = Known(
        plainFrom: min(newest, exports.running?.since ?? newest),
        until: min(newest, exports.running?.notBackground ?? newest))
      return .given(exported: exports.days[day] ?? newest, known: known)
    }
  }

  // MARK: Rules

  /// Not tracked and the bar need the phone's day given and the rows read whole; the sums and the
  /// lines need a day that is not the phone's to wait for.
  private static func shows(_ phone: Phone, read: HoursRead, whole: Bool) -> Shows {
    guard read != .notReadYet else {
      return Shows(notTracked: false, bar: false, lines: false, sums: false, rowsUnreadable: false)
    }
    let (sums, untracked): (Bool, Bool)
    switch phone {
    case .given: (sums, untracked) = (true, true)
    case .notThePhones, .unreadable: (sums, untracked) = (true, false)
    case .notGivenYet, .notKnownYet: (sums, untracked) = (false, false)
    }
    return Shows(
      notTracked: untracked && whole, bar: untracked && whole, lines: sums, sums: sums,
      rowsUnreadable: !whole)
  }

  private struct Timed {
    let row: StoredRow<TimeEntry>
    let clock: ClockSpan
  }

  private enum Part: Hashable {
    case lines, lifeOps, notMapped, notTracked

    init(_ subject: TimeSubject) {
      switch subject {
      case .line: self = .lines
      case .lifeOps: self = .lifeOps
      case .unmapped: self = .notMapped
      }
    }
  }

  /// The order: start, the longer first, typed before the phone, the stored id. Lanes, rows and
  /// what lies on top follow it, so no result hangs on the rows' order.
  private static func precedes(_ one: Timed, _ other: Timed) -> Bool {
    func rank(_ source: TimeEntrySource) -> Int {
      TimeEntrySource.typed.contains(source) ? 0 : source == .atimelogger ? 2 : 1
    }
    let (first, second) = (one.clock, other.clock)
    if first.start != second.start { return first.start < second.start }
    if first.end != second.end { return first.end > second.end }
    let (left, right) = (rank(one.row.value.source), rank(other.row.value.source))
    if left != right { return left < right }
    return one.row.id < other.row.id
  }

  /// `date` down to its minute: a record's times are whole minutes, so the day's parts are too.
  private static func minute(_ date: Date) -> Date {
    Date(
      timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60
    )
  }

  /// At most three lanes, the first free in the order; a fourth at once takes the last. A
  /// background takes none: its open stretches are those no other record lies on.
  private static func lay(
    _ column: [Timed], others: [Timed], isBackground: (TimeEntry) -> Bool
  ) -> [Record] {
    var lane: [TimeEntryID: Int] = [:]
    var group: [TimeEntryID: Int] = [:]
    var widths: [Int] = []
    var ends: [Date] = []
    var groupEnd = Date.distantPast
    for timed in others {
      if timed.clock.start >= groupEnd {
        widths.append(0)
        ends = []
      }
      let free = ends.firstIndex { $0 <= timed.clock.start } ?? min(ends.count, 2)
      if free == ends.count {
        ends.append(timed.clock.end)
      } else {
        ends[free] = max(ends[free], timed.clock.end)
      }
      groupEnd = max(groupEnd, timed.clock.end)
      lane[timed.row.id] = free
      group[timed.row.id] = widths.count - 1
      widths[widths.count - 1] = max(widths[widths.count - 1], free + 1)
    }
    return column.map { timed in
      let background = isBackground(timed.row.value)
      var open: [DateInterval] = []
      if background {
        var cursor = timed.clock.start
        for other in others where other.clock.end > cursor && other.clock.start < timed.clock.end {
          if other.clock.start > cursor {
            open.append(DateInterval(start: cursor, end: other.clock.start))
          }
          cursor = max(cursor, other.clock.end)
        }
        if cursor < timed.clock.end {
          open.append(DateInterval(start: cursor, end: timed.clock.end))
        }
      }
      return Record(
        row: timed.row, clock: timed.clock, isBackground: background,
        lane: lane[timed.row.id] ?? 0, lanes: group[timed.row.id].map { widths[$0] } ?? 1,
        open: open)
    }
  }

  /// A background's, and a floor reached: at the record in which the line's records of the day,
  /// in order, reach it (`floor_h_day`, as the week's account rounds it).
  private static func facts(
    _ clocked: [Timed], column: [Timed], lines: [Line], isBackground: (TimeEntry) -> Bool
  ) -> [TimeEntryID: Fact] {
    var facts: [TimeEntryID: Fact] = [:]
    for timed in column where isBackground(timed.row.value) { facts[timed.row.id] = .background }
    for line in lines {
      guard let floor = line.floorHoursPerDay, floor.isFinite, floor > 0 else { continue }
      let goal = Int((min(floor, 24) * 60).rounded())
      var sum = 0
      for timed in clocked where timed.row.value.subject == .line(line.id) && goal > 0 {
        let minutes = timed.row.value.minutes
        guard sum + minutes < goal else {
          let at = timed.clock.start.addingTimeInterval(Double(goal - sum) * 60)
          if facts[timed.row.id] == nil {
            facts[timed.row.id] = .floorReached(minutes: goal, at: at)
          }
          break
        }
        sum += minutes
      }
    }
    return facts
  }

  /// The Week's rows for the day, with minutes, most first; a background's line says how much of
  /// it lay under others.
  private static func items(
    _ entries: [TimeEntry], day: LocalDay, records: [Record], lines: [Line]
  ) -> [Item] {
    let week = TimeWeek(days: [day], entries: entries, lines: lines)
    let rows =
      week.lineGroups.flatMap(\.rows) + [week.removedLines].compactMap { $0 } + week.lifeOps
      + [week.notMapped].compactMap { $0 }
    let listed = Set(lines.map(\.id))
    func kind(_ subject: TimeSubject) -> TimeWeek.Row.Kind {
      switch subject {
      case .line(let id):
        listed.contains(id)
          ? lines.first { $0.id == id }.map(TimeWeek.Row.Kind.line) ?? .removedLines : .removedLines
      case .lifeOps(let category): .lifeOps(category)
      case .unmapped: .notMapped
      }
    }
    var under: [TimeWeek.Row.Kind: TimeInterval] = [:]
    for record in records where record.isBackground {
      let open = record.open.reduce(0) { $0 + $1.duration }
      under[kind(record.row.value.subject), default: 0] +=
        record.clock.end.timeIntervalSince(record.clock.start) - open
    }
    return rows.enumerated().compactMap { index, row -> (Int, Item)? in
      guard let minutes = row.days.first ?? nil, minutes > 0 else { return nil }
      let hidden = under[row.kind].map { Int(($0 / 60).rounded()) }
      return (index, Item(kind: row.kind, minutes: minutes, underOthers: hidden))
    }
    .sorted { ($1.1.minutes, $0.0) < ($0.1.minutes, $1.0) }.map(\.1)
  }
}
