import Foundation

/// The Time view's week (spec X5; `design/screens/time.md` § Week): lines by days, grouped by
/// tier, Life ops by category and Not mapped, each cell the hours ledger's shown figure (native
/// over the workbook, never an estimate; ADR-0016 § Two sources). Every figure the view shows is
/// computed here; sums saturate at `Int.max`.
public struct TimeWeek: Sendable {
  /// One row of the table: its seven days' minutes (nil is empty, not zero) and their sum.
  public struct Row: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
      case line(Line)
      /// Entries on a line the workspace no longer has, so Tracked adds up.
      case removedLines
      case lifeOps(LifeCategoryKey?)
      /// Both sides added: unmapped minutes are never reconciled (owner, 2026-11-29).
      case notMapped
    }

    public let kind: Kind
    public let days: [Int?]
    /// The day's native and workbook minutes differ by more than the tolerance.
    public let twoSources: [Bool]
    /// Nil when no day has minutes.
    public let week: Int?
  }

  public struct Group: Hashable, Sendable {
    public let kind: LineTier.Kind
    /// Vault order.
    public let rows: [Row]
  }

  /// The totals that need clock times (ADR-0016): by the clock is the union of the intervals,
  /// overlaps once; in parallel is the intervals' minutes less that union.
  public struct ClockTotals: Hashable, Sendable {
    public let byTheClock: Int
    public let inParallel: Int
    public let intervals: Int

    public init(byTheClock: Int, inParallel: Int, intervals: Int) {
      self.byTheClock = byTheClock
      self.inParallel = inParallel
      self.intervals = intervals
    }
  }

  /// A workbook item's label and minutes.
  public struct Item: Hashable, Sendable {
    public let name: String
    public let minutes: Int

    public init(name: String, minutes: Int) {
      self.name = name
      self.minutes = minutes
    }
  }

  /// The items of one workbook (section, group), most minutes first.
  public struct ItemGroup: Hashable, Sendable {
    public let section: String?
    public let group: String?
    public let items: [Item]
    public let minutes: Int
  }

  /// A selected cell, or a row's week: both sides' totals and the workbook's items. Native
  /// entries' projects and tasks wait for LT4, when native entries first exist.
  public struct Detail: Hashable, Sendable {
    public let native: Int?
    public let workbook: Int?
    public let twoSources: Bool
    public let groups: [ItemGroup]
    /// The items come from more than one section, so the view names them.
    public let manySections: Bool

    /// The two sides' difference, when both have minutes.
    public var difference: Int? { native.flatMap { native in workbook.map { abs(native - $0) } } }
  }

  /// Monday to Sunday.
  public let days: [LocalDay]
  public let tolerance: Int
  /// Foundation, active, maintenance, paused; empty groups left out.
  public let lineGroups: [Group]
  public let removedLines: Row?
  /// The eight defaults in their order, then other keys by key, then uncategorised; only
  /// categories with time this week.
  public let lifeOps: [Row]
  public let notMapped: Row?
  /// Per day: every shown minute (Life ops and Not mapped included); nil when none.
  public let tracked: [Int?]
  public let trackedWeek: Int?
  /// Per day; nil for a day with no entry with clock times.
  public let clock: [ClockTotals?]
  /// Nil while no entry of the week has clock times: absent, not zero (spec X5).
  public let clockWeek: ClockTotals?
  public let hasEntries: Bool

  private let ledger: HoursLedger
  private let entries: [TimeEntry]
  private let lineIDs: Set<LineID>

  /// `days` are the week's, in order; estimates in `entries` are left out.
  public init(
    days: [LocalDay], entries: [TimeEntry], lines: [Line],
    tolerance: Int = HoursLedger.defaultTolerance
  ) {
    let inWeek = Set(days)
    let entries = entries.filter { inWeek.contains($0.day) && $0.source.side != .derived }
    let ledger = HoursLedger(entries: entries, tolerance: tolerance)
    let lineIDs = Set(lines.map(\.id))
    self.days = days
    self.ledger = ledger
    self.entries = entries
    self.lineIDs = lineIDs
    self.tolerance = ledger.tolerance
    self.hasEntries = !entries.isEmpty

    func row(_ kind: Row.Kind, _ cell: (LocalDay) -> HoursLedger.Cell?) -> Row {
      let cells = days.map(cell)
      let minutes = cells.map { $0?.shown }
      return Row(
        kind: kind, days: minutes, twoSources: cells.map { $0?.twoSources ?? false },
        week: Self.sum(minutes))
    }

    let groups = Dictionary(grouping: lines) { LineTier.Kind($0) }
    lineGroups = LineTier.Kind.allCases.compactMap { tier in
      let rows = (groups[tier] ?? []).map { line in
        row(.line(line)) { ledger.cell($0, .line(line.id)) }
      }
      .filter { tier != .paused || $0.week != nil }
      return rows.isEmpty ? nil : Group(kind: tier, rows: rows)
    }

    var removed: [LocalDay: Int] = [:]
    var removedPairs = Set<LocalDay>()
    var categories = Set<LifeCategoryKey?>()
    for (unit, cell) in ledger.cells {
      switch unit.subject {
      case .line(let id) where !lineIDs.contains(id):
        if let shown = cell.shown { removed[unit.day] = Self.add(removed[unit.day], shown) }
        if cell.twoSources { removedPairs.insert(unit.day) }
      case .lifeOps(let category): if cell.shown != nil { categories.insert(category) }
      default: break
      }
    }
    let removedRow = Row(
      kind: .removedLines, days: days.map { removed[$0] },
      twoSources: days.map(removedPairs.contains), week: Self.sum(days.map { removed[$0] }))
    removedLines = removedRow.week == nil ? nil : removedRow

    let defaults = LifeCategoryKey.defaults
    let others = categories.compactMap { $0 }.filter { !defaults.contains($0) }
      .sorted { $0.rawValue < $1.rawValue }
    let order: [LifeCategoryKey?] =
      defaults.filter { categories.contains($0) } + others
      + (categories.contains(nil) ? [nil] : [])
    lifeOps = order.map { category in
      row(.lifeOps(category)) { ledger.cell($0, .lifeOps(category)) }
    }

    let unmapped = days.map { day in
      Self.add(
        ledger.cell(day, .unmapped, side: .native)?.shown,
        ledger.cell(day, .unmapped, side: .workbook)?.shown)
    }
    notMapped =
      Self.sum(unmapped) == nil
      ? nil
      : Row(
        kind: .notMapped, days: unmapped, twoSources: days.map { _ in false },
        week: Self.sum(unmapped))

    var perDay: [LocalDay: Int] = [:]
    for (unit, cell) in ledger.cells {
      if let shown = cell.shown { perDay[unit.day] = Self.add(perDay[unit.day], shown) }
    }
    tracked = days.map { perDay[$0] }
    trackedWeek = Self.sum(tracked)

    let clock = days.map { day in
      Self.clockTotals(entries.filter { $0.day == day }.compactMap(\.clock))
    }
    self.clock = clock
    let clocked = clock.compactMap { $0 }
    clockWeek =
      clocked.isEmpty
      ? nil
      : ClockTotals(
        byTheClock: Self.sum(clocked.map(\.byTheClock)) ?? 0,
        inParallel: Self.sum(clocked.map(\.inParallel)) ?? 0,
        intervals: Self.sum(clocked.map(\.intervals)) ?? 0)
  }

  /// The cell of `kind` on `day`, or its week when `day` is nil; nil when it has no minutes.
  /// Two sources are a day's pair, so the week's detail never carries them: its sums mix days
  /// with one side and days with both (PR #97 round 1).
  public func detail(_ kind: Row.Kind, day: LocalDay?) -> Detail? {
    let chosen = entries.filter { entry in
      (day == nil || entry.day == day) && matches(entry.subject, kind)
    }
    guard !chosen.isEmpty else { return nil }
    let native = Self.sum(chosen.filter { $0.source.side == .native }.map { Optional($0.minutes) })
    let workbook = chosen.filter { $0.source.side == .workbook }
    // Every row's mark comes from the ledger's cells, Life ops and removed lines included.
    let twoSources =
      day.map { day in
        ledger.cells.contains { unit, cell in
          unit.day == day && cell.twoSources && matches(unit.subject, kind)
        }
      } ?? false
    let groups = Self.groups(workbook)
    return Detail(
      native: native, workbook: Self.sum(workbook.map { Optional($0.minutes) }),
      twoSources: twoSources, groups: groups,
      manySections: Set(groups.map(\.section)).count > 1)
  }

  private func matches(_ subject: TimeSubject, _ kind: Row.Kind) -> Bool {
    switch (kind, subject) {
    case (.line(let line), .line(let id)): line.id == id
    case (.removedLines, .line(let id)): !lineIDs.contains(id)
    case (.lifeOps(let category), .lifeOps(let key)): category == key
    case (.notMapped, .unmapped): true
    default: false
    }
  }

  /// Items summed per (section, group, item) label, grouped by (section, group); groups and
  /// items most minutes first, then by label.
  private static func groups(_ entries: [TimeEntry]) -> [ItemGroup] {
    struct Scope: Hashable {
      let section: String?
      let group: String?
    }
    var sums: [Scope: [String: Int]] = [:]
    for entry in entries {
      guard let key = entry.sourceKey else { continue }
      let scope = Scope(section: key.section, group: key.group)
      sums[scope, default: [:]][key.item] = add(sums[scope]?[key.item], entry.minutes)
    }
    let groups = sums.map { scope, items in
      let sorted = items.map { Item(name: $0.key, minutes: $0.value) }
        .sorted { ($1.minutes, $0.name) < ($0.minutes, $1.name) }
      return ItemGroup(
        section: scope.section, group: scope.group, items: sorted,
        minutes: sum(sorted.map { Optional($0.minutes) }) ?? 0)
    }
    return groups.sorted { first, second in
      (second.minutes, first.section ?? "", first.group ?? "")
        < (first.minutes, second.section ?? "", second.group ?? "")
    }
  }

  /// One day's clock totals; nil with no interval.
  private static func clockTotals(_ spans: [ClockSpan]) -> ClockTotals? {
    guard !spans.isEmpty else { return nil }
    var union: TimeInterval = 0
    var all: TimeInterval = 0
    var open: (start: Date, end: Date)?
    for span in spans.sorted(by: { $0.start < $1.start }) {
      all += span.end.timeIntervalSince(span.start)
      if let current = open, span.start <= current.end {
        open = (current.start, max(current.end, span.end))
      } else {
        if let current = open { union += current.end.timeIntervalSince(current.start) }
        open = (span.start, span.end)
      }
    }
    if let current = open { union += current.end.timeIntervalSince(current.start) }
    let byTheClock = Int(union / 60)
    return ClockTotals(
      byTheClock: byTheClock, inParallel: Int(all / 60) - byTheClock, intervals: spans.count)
  }

  /// The week's days, Monday first; empty when the calendar has no such week.
  public static func days(of week: ISOWeek, calendar: Calendar) -> [LocalDay] {
    guard let start = week.horizon(calendar: calendar)?.start,
      let monday = LocalDay(containing: start, timeZone: calendar.timeZone)
    else { return [] }
    return (0..<7).compactMap { monday.adding(days: $0) }
  }

  /// The first week whose seven days are all inside `readDays`, so no shown week is partly read;
  /// nil when the read holds no whole week.
  public static func firstWholeWeek(readDays: ClosedRange<LocalDay>, calendar: Calendar)
    -> ISOWeek?
  {
    guard let start = readDays.lowerBound.interval(in: calendar.timeZone)?.start else {
      return nil
    }
    var week = ISOWeek(containing: start, calendar: calendar)
    if days(of: week, calendar: calendar).first != readDays.lowerBound {
      week = week.adding(1, calendar: calendar)
    }
    guard let last = days(of: week, calendar: calendar).last, readDays.contains(last) else {
      return nil
    }
    return week
  }

  private static func add(_ sum: Int?, _ minutes: Int?) -> Int? {
    guard let minutes else { return sum }
    guard let sum else { return minutes }
    let (total, overflow) = sum.addingReportingOverflow(minutes)
    return overflow ? .max : total
  }

  /// Nil when every value is nil.
  private static func sum(_ values: [Int?]) -> Int? {
    values.reduce(nil) { add($0, $1) }
  }
}
