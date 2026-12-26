import Foundation

/// L-1: the plan over the average week, on one scale of 168 hours (`lines-2.md` § 1 The week,
/// PR #127; the owner's decisions of 2026-12-25). A pure function of the lines and the entries
/// read; the view only draws it.
public struct WeekAccount: Hashable, Sendable {
  /// The minutes of a week: the scale's wall.
  public static let weekMinutes = 10_080

  /// Sleep in the plan. Today only what he slept in the same weeks; BH adds his own number
  /// (`sleep_h_day`) as a second case.
  public enum Sleep: Hashable, Sendable {
    case asSlept(Int)

    public var minutes: Int {
      switch self {
      case .asSlept(let minutes): minutes
      }
    }
  }

  /// A line's week in the plan: `budget_h_week`, else seven floors.
  public struct Budget: Hashable, Sendable {
    public let line: LineID
    public let tier: LineTier.Kind
    public let minutes: Int
  }

  public struct Plan: Hashable, Sendable {
    /// Every line that is not paused and has a number, in the tiers' order, vault order inside.
    public let budgets: [Budget]
    /// Summed from minutes.
    public let total: Int
    /// Nil when no average holds sleep.
    public let sleep: Sleep?
    /// The week less sleep and the budgets; negative when the plan asks for more than a week.
    public var left: Int { WeekAccount.weekMinutes - (sleep?.minutes ?? 0) - total }
  }

  /// What the body stands on.
  public enum Mode: Hashable, Sendable {
    /// From seven data days in the window: its data days, per week.
    case average(ClosedRange<LocalDay>)
    /// Fewer: the days with hours so far, the running week's included, as raw sums.
    case soFar(ClosedRange<LocalDay>)
    /// No hours at all: the plan alone.
    case none
  }

  /// A line's piece of the body; `line` nil is the lines no longer in the budget note.
  public struct Piece: Hashable, Sendable {
    public let line: LineID?
    public let tier: LineTier.Kind?
    public let minutes: Int
  }

  /// The body's parts, in minutes.
  public struct Week: Hashable, Sendable {
    public let sleep: Int
    /// Tiers in order, paused last, then the lines no longer in the note.
    public let lines: [Piece]
    /// Life ops without Sleep and Leaks.
    public let lifeOps: Int
    public let leaks: Int
    /// Both sides.
    public let notMapped: Int
    public let notTracked: Int
    /// What the clock ran twice, and a clock past the days' minutes (owner, 2026-12-25, 1a).
    public let inParallel: Int

    public var linesTotal: Int { lines.reduce(0) { $0 + $1.minutes } }
    public var everythingElse: Int { lifeOps + leaks + notMapped + notTracked }
  }

  public let plan: Plan
  public let mode: Mode
  /// Per week for an average, raw for so far; nil with no hours.
  public let week: Week?
  /// The raw minutes over the mode's days, before any average: Σ parts − in parallel = `capacity`.
  let raw: Week?
  /// 1 440 a day, today only up to now.
  let capacity: Int

  /// The seven whole ISO weeks before the one holding `now`.
  public static func window(before now: Date, timeZone: TimeZone) -> ClosedRange<LocalDay>? {
    let calendar = Calendar.iso8601(in: timeZone)
    let running = ISOWeek(containing: now, calendar: calendar)
    func days(_ weeks: Int) -> [LocalDay] {
      TimeWeek.days(of: running.adding(weeks, calendar: calendar), calendar: calendar)
    }
    guard let first = days(-7).first, let last = days(-1).last, first <= last
    else { return nil }
    return first...last
  }

  /// A line's week: `budget_h_week` wherever the note gives one, else seven floors; nil for a
  /// paused line, a floor of 0 and a line with neither (owner, 2026-12-25). `parentLink` is not
  /// nesting: a line with one counts (`l1-decisions.md`, the correction).
  static func budgetMinutes(_ line: Line) -> Int? {
    guard line.state != .paused else { return nil }
    if let hours = line.budgetHoursPerWeek, hours.isFinite, hours >= 0 {
      return Int((min(hours, 168) * 60).rounded())
    }
    if let floor = line.floorHoursPerDay, floor.isFinite, floor > 0 {
      return 7 * Int((min(floor, 24) * 60).rounded())
    }
    return nil
  }

  /// `entries` are those read (estimates are left out); `readDays` nil is nothing read. Days are
  /// labelled in `timeZone`, the workspace's.
  public init(
    entries: [TimeEntry], lines: [Line], window: ClosedRange<LocalDay>,
    readDays: ClosedRange<LocalDay>?, now: Date, timeZone: TimeZone
  ) {
    let entries = entries.filter { $0.source.side != .derived }
    let ledger = HoursLedger(entries: entries)
    let today = LocalDay(containing: now, timeZone: timeZone)
    let firstDataDay = ledger.cells.compactMap { unit, cell in
      cell.shown != nil && today.map { unit.day <= $0 } ?? false ? unit.day : nil
    }.min()

    // The mode: an average from seven data days in the window, else so far, else none.
    var mode = Mode.none
    if let firstDataDay, let readDays, let today {
      let start = Swift.max(window.lowerBound, firstDataDay, readDays.lowerBound)
      let end = Swift.min(window.upperBound, today, readDays.upperBound)
      if start <= end, start.days(to: end) + 1 >= 7 {
        mode = .average(start...end)
      } else {
        let from = Swift.max(firstDataDay, readDays.lowerBound)
        let to = Swift.min(today, readDays.upperBound)
        if from <= to { mode = .soFar(from...to) }
      }
    }
    self.mode = mode

    let days: ClosedRange<LocalDay>?
    switch mode {
    case .average(let range), .soFar(let range): days = range
    case .none: days = nil
    }
    var raw: Week?
    var capacity = 0
    if let days {
      capacity = Self.capacity(days, today: today, now: now, timeZone: timeZone)
      raw = Self.week(ledger, entries: entries, lines: lines, days: days, capacity: capacity)
    }
    self.raw = raw
    self.capacity = capacity

    let count = days.map { $0.lowerBound.days(to: $0.upperBound) + 1 } ?? 0
    switch (mode, raw) {
    case (.average, let raw?):
      func perWeek(_ minutes: Int) -> Int { PeriodHours.perWeek(minutes, days: count) ?? 0 }
      week = Week(
        sleep: perWeek(raw.sleep),
        lines: raw.lines.map { Piece(line: $0.line, tier: $0.tier, minutes: perWeek($0.minutes)) },
        lifeOps: perWeek(raw.lifeOps), leaks: perWeek(raw.leaks),
        notMapped: perWeek(raw.notMapped), notTracked: perWeek(raw.notTracked),
        inParallel: perWeek(raw.inParallel))
    case (.soFar, let raw?): week = raw
    default: week = nil
    }

    let budgets = LineTier.Kind.allCases.flatMap { tier in
      lines.filter { LineTier.Kind($0) == tier }.compactMap { line in
        Self.budgetMinutes(line).map { Budget(line: line.id, tier: tier, minutes: $0) }
      }
    }
    // Sleep only from an average that holds some (owner, 2026-12-25, 2a).
    var sleep: Sleep?
    if case .average = mode, let slept = week?.sleep, slept > 0 { sleep = .asSlept(slept) }
    plan = Plan(budgets: budgets, total: budgets.reduce(0) { $0 + $1.minutes }, sleep: sleep)
  }

  /// 1 440 a day; today only up to `now`.
  private static func capacity(
    _ days: ClosedRange<LocalDay>, today: LocalDay?, now: Date, timeZone: TimeZone
  ) -> Int {
    var total = 0
    var day: LocalDay? = days.lowerBound
    while let current = day, current <= days.upperBound {
      if current == today, let start = current.interval(in: timeZone)?.start {
        total += Swift.min(Swift.max(Int(now.timeIntervalSince(start) / 60), 0), 1440)
      } else {
        total += 1440
      }
      day = current.adding(days: 1)
    }
    return total
  }

  /// The raw parts over `days`. Occupied is, per day, the union of the counted clocked entries
  /// plus the counted minutes without clock times; a counted entry is on the side its unit shows.
  private static func week(
    _ ledger: HoursLedger, entries: [TimeEntry], lines: [Line], days: ClosedRange<LocalDay>,
    capacity: Int
  ) -> Week {
    let tierByID = Dictionary(
      lines.map { ($0.id, LineTier.Kind($0)) }, uniquingKeysWith: { first, _ in first })
    var byLine: [LineID: Int] = [:]
    var removed = 0
    var sleep = 0
    var lifeOps = 0
    var leaks = 0
    var notMapped = 0
    for (unit, cell) in ledger.cells where days.contains(unit.day) {
      guard let shown = cell.shown else { continue }
      switch unit.subject {
      case .line(let id) where tierByID[id] != nil: byLine[id, default: 0] += shown
      case .line: removed += shown
      case .lifeOps(let category) where category == .sleep: sleep += shown
      case .lifeOps(let category) where category == .leaks: leaks += shown
      case .lifeOps: lifeOps += shown
      case .unmapped: notMapped += shown
      }
    }

    var spans: [LocalDay: [ClockSpan]] = [:]
    var unclocked = 0
    for entry in entries where days.contains(entry.day) {
      let side = entry.source.side
      let unit = HoursLedger.Unit(
        day: entry.day, subject: entry.subject, side: entry.subject == .unmapped ? side : nil)
      guard let cell = ledger.cells[unit], cell.shown != nil, cell.countedSide == side else {
        continue
      }
      if let clock = entry.clock {
        spans[entry.day, default: []].append(clock)
      } else {
        unclocked += entry.minutes
      }
    }
    let clocked = spans.values.reduce(0) { $0 + (TimeWeek.clockTotals($1)?.byTheClock ?? 0) }
    let occupied = clocked + unclocked

    let pieces =
      LineTier.Kind.allCases.flatMap { tier in
        lines.filter { tierByID[$0.id] == tier }.compactMap { line in
          byLine[line.id].map { Piece(line: line.id, tier: tier, minutes: $0) }
        }
      } + (removed > 0 ? [Piece(line: nil, tier: nil, minutes: removed)] : [])
    let logged = sleep + byLine.values.reduce(0, +) + removed + lifeOps + leaks + notMapped
    // A clock past the days' minutes (the autumn hour) is in parallel (owner, 2026-12-25, 1a).
    return Week(
      sleep: sleep, lines: pieces, lifeOps: lifeOps, leaks: leaks, notMapped: notMapped,
      notTracked: Swift.max(0, capacity - occupied),
      inParallel: logged - occupied + Swift.max(0, occupied - capacity))
  }
}
