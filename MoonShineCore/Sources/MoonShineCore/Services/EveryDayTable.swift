import Foundation

/// A cell of `Every day`: a chosen row on one day.
public struct EveryDayCellID: Hashable, Sendable {
  public let day: LocalDay
  public let row: EveryDayRowID

  public init(day: LocalDay, row: EveryDayRowID) {
    self.day = day
    self.row = row
  }
}

/// What stands in a cell before anything is typed, and the grey beside it.
public struct EveryDayCell: Hashable, Sendable, Redacted {
  public enum Value: Hashable, Sendable, Redacted {
    case empty
    /// Its day's rows did not read, so it is no empty field.
    case unread
    case time(Date)
    case span(DateInterval)
    case minutes(Int)
    /// More than one entry of the name: no field (§ A cell's looks).
    case several(count: Int, minutes: Int)
  }

  public enum Beside: Hashable, Sendable, Redacted {
    /// Sleep from going to bed the evening before.
    case night(minutes: Int)
    case beforeGettingUp(minutes: Int)
    /// What the phone has of the activity; the span when it is one entry.
    case phone(count: Int, minutes: Int, span: DateInterval?)
    /// The end or the start of a Sleep that came without the two times, beside an empty cell.
    case sleep(Date)
  }

  public let value: Value
  public let beside: Beside?
  /// The stored entries the value stands for, both parts of one split at midnight.
  public let entries: [StoredRow<TimeEntry>]
}

/// `Every day`'s rules over the stored rows (`design/screens/add-time.md` § Every day): what stands
/// in a cell, where the keyboard goes, and in `check` what the typed cells store.
public struct EveryDayTable: Sendable, Redacted {
  /// How the read of the boundaries and entries went.
  public enum ReadState: Hashable, Sendable {
    case notRead
    case read
    /// Some rows did not read: what is here stands, and the window says the rest.
    case partly
    case failed
  }

  /// A day's two times as the one rule for them gives them (only ones stored as such, never one
  /// taken from a Sleep or the day window), and the live stated boundaries of the day: the ones a
  /// typed time replaces (u19b1-decisions, 2).
  public struct Day: Hashable, Sendable, Redacted {
    public let wake: Date?
    public let bed: Date?
    let stated: [StoredRow<DayBoundary>]
    /// The times that are Health's: typed over, they stay the day's.
    let measured: Set<DayBoundary.Kind>

    /// `boundaries` are every live one of the day, Health's too.
    public init(wake: Date?, bed: Date?, boundaries: [StoredRow<DayBoundary>]) {
      self.wake = wake
      self.bed = bed
      stated = boundaries.filter { DayBoundary.Source.stated.contains($0.value.source) }
      var measured: Set<DayBoundary.Kind> = []
      for boundary in boundaries.map(\.value) where boundary.source == .health {
        let counts = boundary.kind == .wake ? wake : bed
        if boundary.at == counts { measured.insert(boundary.kind) }
      }
      self.measured = measured
    }
  }

  static let sleep = TimeSubject.lifeOps(.sleep)

  public let zone: TimeZone
  let lines: Set<LineID>
  /// The rows shown, in the day's order: waking, getting up, the activities, going to bed.
  public let rows: [EveryDayRow]
  /// Also while it is switched off: a waking typed over still moves the entry it made.
  let beforeGettingUp: EveryDayRow?
  /// The given ones: an estimate is no entry of the day.
  let entries: [StoredRow<TimeEntry>]
  let days: [LocalDay: Day]
  private let state: ReadState

  /// `rows` are all the chosen ones, switched off too. `entries` and `days` hold
  /// `daysNeeded(for:)` of the columns and the typed cells; a day missing from `days` did not read.
  public init(
    zone: TimeZone, lines: [Line], rows: [EveryDayRow], entries: [StoredRow<TimeEntry>],
    days: [LocalDay: Day], state: ReadState
  ) {
    self.zone = zone
    self.lines = Set(lines.map(\.id))
    let sorted = rows.sorted {
      ($0.order, $0.id.uuid.uuidString) < ($1.order, $1.id.uuid.uuidString)
    }
    func first(_ kind: EveryDayRow.Kind) -> EveryDayRow? { sorted.first { $0.kind == kind } }
    func shown(_ kind: EveryDayRow.Kind) -> [EveryDayRow] {
      [first(kind)].compactMap { $0 }.filter(\.isOn)
    }
    let woke = shown(.wokeUp)
    self.rows =
      woke + (woke.isEmpty ? [] : shown(.gotUp))
      + sorted.filter { $0.kind == .activity && $0.isOn }.prefix(EveryDayRow.maxActivities)
      + shown(.wentToBed)
    beforeGettingUp = first(.gotUp)
    self.entries = entries.filter { $0.value.source.side != .derived }
    self.days = days
    self.state = state
  }

  // MARK: - The columns

  /// The last three days, `today` last (the window's day, `AddTimeDraft.defaultDay`).
  public static func columns(today: LocalDay) -> [LocalDay] {
    [today.adding(days: -2), today.adding(days: -1), today].compactMap { $0 }
  }

  /// The columns stay while `chosen` is one of them, else move by as little as shows it.
  public static func columns(_ shown: [LocalDay], showing chosen: LocalDay) -> [LocalDay] {
    if let first = shown.first, chosen < first {
      return [chosen, chosen.adding(days: 1), chosen.adding(days: 2)].compactMap { $0 }
    }
    if let last = shown.last, chosen > last { return columns(today: chosen) }
    return shown
  }

  /// The days whose rows the cells of `days` look at: each with the day before and the day after.
  public static func daysNeeded(for days: some Sequence<LocalDay>) -> Set<LocalDay> {
    Set(days.flatMap { near($0) })
  }

  private static func near(_ day: LocalDay) -> [LocalDay] {
    [day.previous, day, day.adding(days: 1)].compactMap { $0 }
  }

  func isRead(_ day: LocalDay) -> Bool {
    (state == .read || state == .partly) && Self.near(day).allSatisfy { days[$0] != nil }
  }

  // MARK: - A cell

  public func cell(_ id: EveryDayCellID) -> EveryDayCell {
    guard let row = rows.first(where: { $0.id == id.row }), isRead(id.day) else {
      return EveryDayCell(value: .unread, beside: nil, entries: [])
    }
    switch row.kind {
    case .wokeUp:
      guard let wake = days[id.day]?.wake else {
        return EveryDayCell(
          value: .empty, beside: sleepEnd(on: id.day).map { .sleep($0) }, entries: [])
      }
      return EveryDayCell(
        value: .time(wake), beside: night(endingAt: wake, on: id.day), entries: [])
    case .wentToBed:
      let bed = days[id.day]?.bed
      return EveryDayCell(
        value: bed.map { .time($0) } ?? .empty,
        beside: bed == nil ? sleepStart(on: id.day).map { .sleep($0) } : nil, entries: [])
    case .gotUp:
      guard let item = morning(id.day), let up = item.span?.end else {
        return EveryDayCell(value: .empty, beside: nil, entries: [])
      }
      return EveryDayCell(
        value: .time(up), beside: .beforeGettingUp(minutes: item.minutes), entries: item.rows)
    case .activity:
      let own = items(of: row, on: id.day, phone: false)
      let phone = items(of: row, on: id.day, phone: true)
      let minutes = own.map(\.minutes).reduce(0, +)
      return EveryDayCell(
        value: own.isEmpty
          ? .empty
          : own.count > 1
            ? .several(count: own.count, minutes: minutes)
            : own[0].span.map { .span($0) } ?? .minutes(minutes),
        beside: phone.isEmpty
          ? nil
          : .phone(
            count: phone.count, minutes: phone.map(\.minutes).reduce(0, +),
            span: phone.count == 1 ? phone[0].span : nil),
        entries: own.flatMap(\.rows))
    }
  }

  private func night(endingAt wake: Date, on day: LocalDay) -> EveryDayCell.Beside? {
    guard let bed = day.previous.flatMap({ days[$0]?.bed }), bed < wake else { return nil }
    let minutes = SleepNight.minutes(
      of: sleeps(phone: true) + sleeps(phone: false), in: DateInterval(start: bed, end: wake))
    return minutes > 0 ? .night(minutes: minutes) : nil
  }

  /// A day as it was lived: from its waking to the next one, each at 04:00 while none is known.
  private func column(_ day: LocalDay) -> Range<Date>? {
    guard let next = day.adding(days: 1), let from = start(of: day, wake: days[day]?.wake),
      let to = start(of: next, wake: days[next]?.wake), from < to
    else { return nil }
    return from..<to
  }

  func start(of day: LocalDay, wake: Date?) -> Date? {
    let four = ClockTime(hour: AddTimeDraft.dayStartsAt / 60, minute: 0)
    return wake ?? TypedTime.instant(four, on: day, in: zone) ?? day.interval(in: zone)?.start
  }

  /// The row's entries that start in the day's column, one split at midnight as one, and those of
  /// the day without clock times.
  func items(of row: EveryDayRow, on day: LocalDay, phone: Bool) -> [DayListItem] {
    guard let column = column(day) else { return [] }
    return joined(
      entries.filter {
        (phone ? $0.value.source == .atimelogger : TimeEntrySource.typed.contains($0.value.source))
          && row.finds(DayList.name($0.value))
      }, by: DayList.meet
    ).filter { item in item.span.map { column.contains($0.start) } ?? (item.first.day == day) }
  }

  /// The time before getting up: the entry of its name that starts at the day's waking, or at a
  /// stated one that no longer counts, since a waking from Health or Log by text leaves it there.
  func morning(_ day: LocalDay) -> DayListItem? {
    guard let row = beforeGettingUp, let times = days[day], let wake = times.wake else {
      return nil
    }
    let wakings = Set(times.stated.map(\.value).filter { $0.kind == .wake }.map(\.at) + [wake])
    func distance(_ item: DayListItem) -> TimeInterval {
      item.span.map { abs($0.start.timeIntervalSince(wake)) } ?? .infinity
    }
    return joined(
      entries.filter {
        TimeEntrySource.typed.contains($0.value.source) && row.finds($0.value.activity)
      }, by: DayList.meet
    ).filter { $0.span.map { wakings.contains($0.start) } ?? false }
      .min { distance($0) < distance($1) }
  }

  /// Sleep with clock times as it was slept: parts that touch at midnight are one stretch, one with
  /// a name and one without never are.
  func stretches(phone: Bool) -> [DayListItem] {
    joined(
      entries.filter {
        $0.value.subject == Self.sleep && $0.value.clock != nil
          && (phone
            ? $0.value.source == .atimelogger : TimeEntrySource.typed.contains($0.value.source))
      }
    ) { first, second in
      first.value.clock?.end == second.value.clock?.start
        && first.value.day.adding(days: 1) == second.value.day
        && (first.value.activity == nil) == (second.value.activity == nil)
    }
  }

  func sleeps(phone: Bool) -> [DateInterval] { stretches(phone: phone).compactMap(\.span) }

  /// By start, the ones without clock times last in their stored order.
  private func joined(
    _ rows: [StoredRow<TimeEntry>],
    by meet: (StoredRow<TimeEntry>, StoredRow<TimeEntry>) -> Bool
  ) -> [DayListItem] {
    let timed = rows.filter { $0.value.clock != nil }
      .sorted { ($0.value.clock?.start ?? .distantPast) < ($1.value.clock?.start ?? .distantPast) }
    var groups: [[StoredRow<TimeEntry>]] = []
    for row in timed {
      if let index = groups.lastIndex(where: { $0.last.map { meet($0, row) } ?? false }) {
        groups[index].append(row)
      } else {
        groups.append([row])
      }
    }
    return (groups + rows.filter { $0.value.clock == nil }.map { [$0] }).map(DayListItem.init)
  }

  /// A night's Sleep starts before 06:00 and ends by noon.
  private func sleepEnd(on day: LocalDay) -> Date? {
    guard let midnight = day.interval(in: zone)?.start,
      let six = TypedTime.instant(ClockTime(hour: 6, minute: 0), on: day, in: zone),
      let noon = TypedTime.instant(ClockTime(hour: 12, minute: 0), on: day, in: zone)
    else { return nil }
    return (sleeps(phone: true) + sleeps(phone: false))
      .first { $0.start < six && $0.end > midnight && $0.end <= noon }?.end
  }

  /// It starts from 18:00 to 06:00 and is three hours long: a nap in the evening is no night.
  private func sleepStart(on day: LocalDay) -> Date? {
    guard let next = day.adding(days: 1),
      let evening = TypedTime.instant(ClockTime(hour: 18, minute: 0), on: day, in: zone),
      let six = TypedTime.instant(ClockTime(hour: 6, minute: 0), on: next, in: zone)
    else { return nil }
    return (sleeps(phone: true) + sleeps(phone: false))
      .first { $0.start >= evening && $0.start < six && $0.duration >= 3 * 3_600 }?.start
  }

  // MARK: - The keyboard

  /// Where ⌘L lands: the first empty cell after the last filled one, in the order things happened.
  /// With nothing filled, yesterday's first cell after getting up.
  public func caret(_ columns: [LocalDay], draft: EveryDayDraft) -> EveryDayCellID? {
    let order = order(columns)
    guard !order.isEmpty else { return nil }
    let yesterday = max(columns.count - 2, 0) * rows.count
    let mornings = rows.count { $0.kind == .wokeUp || $0.kind == .gotUp }
    let from = order.lastIndex { isFilled($0, draft) }.map { $0 + 1 } ?? yesterday + mornings
    return order.dropFirst(from).first { isEmpty($0, draft) }
  }

  /// Where Tab and ↩ go, or ⇧Tab with `back`: the next empty cell in time; nil past the last one.
  public func next(
    after id: EveryDayCellID, in columns: [LocalDay], draft: EveryDayDraft, back: Bool = false
  ) -> EveryDayCellID? {
    let order = order(columns)
    guard let index = order.firstIndex(of: id) else { return nil }
    return back
      ? order[..<index].last { isEmpty($0, draft) }
      : order[(index + 1)...].first { isEmpty($0, draft) }
  }

  private func order(_ columns: [LocalDay]) -> [EveryDayCellID] {
    columns.flatMap { day in rows.map { EveryDayCellID(day: day, row: $0.id) } }
  }

  /// Something typed or stored stands in it. A cleared one counts until ⌘↩: its value is beside it.
  private func isFilled(_ id: EveryDayCellID, _ draft: EveryDayDraft) -> Bool {
    if let text = draft[id], !EveryDayDraft.isBlank(text) { return true }
    return ![.empty, .unread].contains(cell(id).value)
  }

  private func isEmpty(_ id: EveryDayCellID, _ draft: EveryDayDraft) -> Bool {
    !isFilled(id, draft) && cell(id).value == .empty
  }
}
