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

  /// A workbook item's label and minutes, or a native item's name: printed as its type only
  /// (PR #115 round 1).
  public struct Item: Hashable, Sendable, Redacted {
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

  /// A selected cell, or a row's week: both sides' totals and each side's items. A native item
  /// is an aTimeLogger activity or a typed or dictated name (spec AT); native entries' projects
  /// and tasks wait for LT4.
  public struct Detail: Hashable, Sendable {
    public let native: Int?
    public let workbook: Int?
    public let twoSources: Bool
    /// The native side's named items, most minutes first.
    public let nativeItems: [Item]
    /// One of them is an aTimeLogger activity, which `atimelogger-mapping.yaml` can map; a typed
    /// or dictated name gets its line elsewhere (owner, PR #113 round 1).
    public let hasTimeLogItems: Bool
    /// The workbook's items.
    public let groups: [ItemGroup]
    /// The items come from more than one section, so the view names them.
    public let manySections: Bool

    /// The two sides' difference, when both have minutes.
    public var difference: Int? { native.flatMap { native in workbook.map { abs(native - $0) } } }
  }

  /// One activity's minutes in a row (U-10; `design/screens/time.md` § Week, item 11): an
  /// aTimeLogger activity, a workbook item or a typed name. A row's parts always add up to it.
  /// Printed as its type only.
  public struct Part: Hashable, Sendable, Redacted {
    public enum Name: Hashable, Sendable, Redacted {
      case named(String)
      /// A native entry with no name, or a name that is blank once trimmed.
      case unnamed
    }

    public let name: Name
    /// One per day (per column in `parts(columns:…)`); nil is empty, as `Row.days`.
    public let days: [Int?]
    /// Nil when no day has minutes: such a part is never returned.
    public let week: Int?
  }

  /// Several rows' minutes added per day (U-15): nil is empty, not zero.
  public struct Totals: Hashable, Sendable {
    public let days: [Int?]
    public let week: Int?
  }

  /// An instant on an entry's clock, with the entry's day and the zone it was captured in. The
  /// end of that day is `isDayEnd`, written `24:00`, never the next day's `00:00` (U-15).
  public struct ClockPoint: Hashable, Sendable {
    public let day: LocalDay
    public let date: Date
    public let timeZone: TimeZone
    public let isDayEnd: Bool
  }

  /// Sleep entries with clock times, one item each, but a piece that ends at its day's end and
  /// the piece that starts at that instant are one night, under the first one's day (U-15,
  /// decision 6). Nothing else is joined: a waking in the night stays visible.
  public struct Night: Hashable, Sendable {
    public let start: ClockPoint
    public let end: ClockPoint
  }

  public struct Nights: Hashable, Sendable {
    /// By start.
    public let items: [Night]
    /// The days on which a counted Sleep entry has no clock times, whatever else the day has.
    public let daysWithoutClock: Int
  }

  /// Monday to Sunday.
  public let days: [LocalDay]
  public let tolerance: Int
  /// Foundation, active, maintenance, paused; empty groups left out.
  public let lineGroups: [Group]
  public let removedLines: Row?
  /// The nine defaults in their order, then other keys by key, then uncategorised; only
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

    lifeOps = Self.lifeOpsOrder(categories).map { category in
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
  /// With `part`, only that activity's entries on the side each day counts, so the detail equals
  /// the part's cell (U-10, decision 2), and no pair: the row carries it.
  public func detail(_ kind: Row.Kind, day: LocalDay?, part: Part.Name? = nil) -> Detail? {
    let chosen = entries.filter { entry in
      (day == nil || entry.day == day) && matches(entry.subject, kind)
        && part.map { Self.partName(entry) == $0 && Self.counts(entry, in: ledger) } ?? true
    }
    guard !chosen.isEmpty else { return nil }
    let nativeEntries = chosen.filter { $0.source.side == .native }
    let native = Self.sum(nativeEntries.map { Optional($0.minutes) })
    var named: [String: Int] = [:]
    for entry in nativeEntries {
      let name: String?
      if part == nil {
        name = entry.sourceKey?.item ?? entry.activity
      } else if case .named(let key) = Self.partName(entry) {
        name = key
      } else {
        name = nil
      }
      guard let name else { continue }
      named[name] = Self.add(named[name], entry.minutes)
    }
    let nativeItems = named.map { Item(name: $0.key, minutes: $0.value) }
      .sorted { ($1.minutes, $0.name) < ($0.minutes, $1.name) }
    let workbook = chosen.filter { $0.source.side == .workbook }
    // Every row's mark comes from the ledger's cells, Life ops and removed lines included.
    let twoSources =
      part == nil
      && day.map { day in
        ledger.cells.contains { unit, cell in
          unit.day == day && cell.twoSources && matches(unit.subject, kind)
        }
      } ?? false
    let groups = Self.groups(workbook)
    return Detail(
      native: native, workbook: Self.sum(workbook.map { Optional($0.minutes) }),
      twoSources: twoSources, nativeItems: nativeItems,
      hasTimeLogItems: nativeEntries.contains { $0.source == .atimelogger }, groups: groups,
      manySections: Set(groups.map(\.section)).count > 1)
  }

  // MARK: The copied week (U-15)

  /// The Life ops rows but `excluded`, added per day; uncategorised and keys beyond the defaults
  /// count. Nil when none has a minute.
  public func lifeOpsTotal(excluding excluded: Set<LifeCategoryKey>) -> Totals? {
    let rows = lifeOps.filter { row in
      guard case .lifeOps(let key?) = row.kind else { return true }
      return !excluded.contains(key)
    }
    let perDay = days.indices.map { index in Self.sum(rows.map { $0.days[index] }) }
    let week = Self.sum(perDay)
    return week == nil ? nil : Totals(days: perDay, week: week)
  }

  /// The week's counted Sleep entries: with clock times as nights, without as days. Only this
  /// week's entries: a piece at its edges stands alone. A piece joins the earliest-starting
  /// night that ends at its day's end at the piece's start, whatever overlaps it; pieces go by
  /// start, the longer first, so two overlapping nights join outer with outer in any input order
  /// (PR #137 round 1).
  public var nights: Nights {
    let sleep = entries.filter { $0.subject == .lifeOps(.sleep) && Self.counts($0, in: ledger) }
    let pieces = sleep.compactMap { entry in
      entry.clock.map { clock in
        Night(
          start: Self.point(entry.day, clock.start, clock.timeZone),
          end: Self.point(entry.day, clock.end, clock.timeZone))
      }
    }
    .sorted { ($0.start.date, $1.end.date) < ($1.start.date, $0.end.date) }
    var items: [Night] = []
    for piece in pieces {
      if let index = items.firstIndex(where: {
        $0.end.isDayEnd && $0.end.date == piece.start.date
      }) {
        items[index] = Night(start: items[index].start, end: piece.end)
      } else {
        items.append(piece)
      }
    }
    let unclocked = Set(sleep.filter { $0.clock == nil }.map(\.day))
    return Nights(items: items, daysWithoutClock: unclocked.count)
  }

  /// Where the latest end among the week's entries with clock times lies: how far the hours go
  /// (U-15, decision C). Nil when no entry has clock times.
  public var clockedUntil: ClockPoint? {
    let ends = entries.compactMap { entry in
      entry.clock.map { Self.point(entry.day, $0.end, $0.timeZone) }
    }
    return ends.max { ($0.date, $0.day) < ($1.date, $1.day) }
  }

  /// `date` on the entry's `day` in `zone`.
  private static func point(_ day: LocalDay, _ date: Date, _ zone: TimeZone) -> ClockPoint {
    ClockPoint(
      day: day, date: date, timeZone: zone, isDayEnd: day.interval(in: zone)?.end == date)
  }

  /// The row's activities, most minutes first, then by name, unnamed last (U-10). Removed lines
  /// mix lines, so they have none.
  public func parts(_ kind: Row.Kind) -> [Part] {
    if case .removedLines = kind { return [] }
    return Self.parts(
      columns: days.map { [$0] }, entries: entries, ledger: ledger
    ) { matches($0, kind) }
  }

  /// U-10's rule over columns of days (Line detail's weeks and month can give it ranges): per
  /// column, the matching entries whose side the ledger counts on their unit, summed by name. A
  /// line's or Life ops' parts so add up to its shown figure, and Not mapped's, each side its own
  /// unit, to both sides. A name with no counted minute is left out.
  static func parts(
    columns: [Set<LocalDay>], entries: [TimeEntry], ledger: HoursLedger,
    matching: (TimeSubject) -> Bool
  ) -> [Part] {
    var column: [LocalDay: Int] = [:]
    for (index, days) in columns.enumerated() {
      for day in days { column[day] = index }
    }
    let empty = Array(repeating: Int?.none, count: columns.count)
    var sums: [Part.Name: [Int?]] = [:]
    for entry in entries where matching(entry.subject) && counts(entry, in: ledger) {
      guard let index = column[entry.day] else { continue }
      let name = partName(entry)
      var values = sums[name] ?? empty
      values[index] = add(values[index], entry.minutes)
      sums[name] = values
    }
    let parts = sums.map { Part(name: $0.key, days: $0.value, week: sum($0.value)) }
      .filter { $0.week != nil }
    return parts.sorted { first, second in
      switch (first.name, second.name) {
      case (.unnamed, _): false
      case (_, .unnamed): true
      case (.named(let one), .named(let other)):
        (second.week ?? 0, one) < (first.week ?? 0, other)
      }
    }
  }

  /// The entry's side is the one its ledger unit counts.
  static func counts(_ entry: TimeEntry, in ledger: HoursLedger) -> Bool {
    let side = entry.source.side
    let unit = HoursLedger.Unit(
      day: entry.day, subject: entry.subject, side: entry.subject == .unmapped ? side : nil)
    return ledger.cells[unit]?.countedSide == side
  }

  /// The workbook's item or the native name, trimmed and in NFC: aTimeLogger keeps a trailing
  /// space, which would otherwise split one activity (`SourceKey.atimelogger`).
  static func partName(_ entry: TimeEntry) -> Part.Name {
    let name = (entry.sourceKey?.item ?? entry.activity)?
      .trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
    guard let name, !name.isEmpty else { return .unnamed }
    return .named(name)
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
  static func clockTotals(_ spans: [ClockSpan]) -> ClockTotals? {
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

  /// The nine defaults in their order, then other keys by key, then uncategorised.
  static func lifeOpsOrder(_ categories: Set<LifeCategoryKey?>) -> [LifeCategoryKey?] {
    let defaults = LifeCategoryKey.defaults
    let others = categories.compactMap { $0 }.filter { !defaults.contains($0) }
      .sorted { $0.rawValue < $1.rawValue }
    return defaults.filter { categories.contains($0) } + others
      + (categories.contains(nil) ? [nil] : [])
  }

  static func add(_ sum: Int?, _ minutes: Int?) -> Int? {
    guard let minutes else { return sum }
    guard let sum else { return minutes }
    let (total, overflow) = sum.addingReportingOverflow(minutes)
    return overflow ? .max : total
  }

  /// Nil when every value is nil.
  static func sum(_ values: [Int?]) -> Int? {
    values.reduce(nil) { add($0, $1) }
  }
}

/// Hours over columns of days (R1-Y, `design/screens/year-review.md` § 2: the months of a year;
/// R1c's weeks): Time's rows, each cell the sum of the hours ledger's shown figures on its days,
/// never an estimate. Built from the ledger, not a year-long `TimeWeek`: no clock totals.
public struct PeriodHours: Sendable {
  /// What a column can say (C1, O2): wholly before the read, not read; read but before the first day
  /// with hours, no data; holding today, so far; after today, nothing yet.
  public enum State: Hashable, Sendable { case notRead, noData, data, running, future }

  public struct Row: Hashable, Sendable {
    public let kind: TimeWeek.Row.Kind
    /// One per column; nil is empty, not zero.
    public let columns: [Int?]
    public let total: Int?
  }

  public struct Group: Hashable, Sendable {
    public let kind: LineTier.Kind
    public let rows: [Row]
  }

  /// A totals row (`Lines`, `Life ops`, `Tracked`).
  public struct Total: Hashable, Sendable {
    public let columns: [Int?]
    public let total: Int?
  }

  public let columns: [ClosedRange<LocalDay>]
  public let states: [State]
  /// Foundation, active, maintenance, paused (only with hours), as Time.
  public let lineGroups: [Group]
  public let removedLines: Row?
  /// Only categories with hours, in Time's order.
  public let lifeOps: [Row]
  /// Both sides added (owner, 2026-11-29).
  public let notMapped: Row?
  /// Every line row and removed lines; nil when none has minutes.
  public let lines: Total?
  public let lifeOpsTotal: Total?
  public let tracked: Total?
  /// The earliest day with a shown minute among the entries (O7); nil with none.
  public let firstDataDay: LocalDay?
  public let readDays: ClosedRange<LocalDay>?
  public let today: LocalDay
  /// The entries read, estimates left out, for a cell's detail (R1-Yb).
  private let entries: [TimeEntry]
  private let workspaceLines: [Line]
  /// Each day's sources whose minutes the shown figures hold, from the one ledger `init` builds
  /// (U-9; PR #118 round 1: never a ledger per caption).
  private let countedSources: [LocalDay: Set<TimeEntrySource>]

  private enum Key: Hashable {
    case line(LineID)
    case removed
    case lifeOps(LifeCategoryKey?)
    case unmapped
  }

  /// `entries` are the days read (estimates are left out here); `readDays` nil is nothing read.
  public init(
    columns: [ClosedRange<LocalDay>], entries: [TimeEntry], lines: [Line],
    readDays: ClosedRange<LocalDay>?, today: LocalDay
  ) {
    self.columns = columns
    self.readDays = readDays
    self.today = today
    let entries = entries.filter { $0.source.side != .derived }
    self.entries = entries
    workspaceLines = lines
    let ledger = HoursLedger(entries: entries)
    var column: [LocalDay: Int] = [:]
    for (index, range) in columns.enumerated() {
      var day: LocalDay? = range.lowerBound
      while let current = day, current <= range.upperBound {
        column[current] = index
        day = current.adding(days: 1)
      }
    }
    let lineIDs = Set(lines.map(\.id))
    let empty = [Int?](repeating: nil, count: columns.count)
    var cells: [Key: [Int?]] = [:]
    var first: LocalDay?
    for (unit, cell) in ledger.cells {
      guard let shown = cell.shown else { continue }
      first = first.map { Swift.min($0, unit.day) } ?? unit.day
      guard let index = column[unit.day] else { continue }
      let key: Key =
        switch unit.subject {
        case .line(let id): lineIDs.contains(id) ? .line(id) : .removed
        case .lifeOps(let category): .lifeOps(category)
        case .unmapped: .unmapped
        }
      var values = cells[key] ?? empty
      values[index] = TimeWeek.add(values[index], shown)
      cells[key] = values
    }
    firstDataDay = first
    var counted: [LocalDay: Set<TimeEntrySource>] = [:]
    for entry in entries where entry.minutes > 0 {
      let side = entry.source.side
      // Not mapped minutes are never reconciled: each side is its own unit.
      let unit = HoursLedger.Unit(
        day: entry.day, subject: entry.subject, side: entry.subject == .unmapped ? side : nil)
      guard let cell = ledger.cells[unit], cell.shown != nil, cell.countedSide == side else {
        continue
      }
      counted[entry.day, default: []].insert(entry.source)
    }
    countedSources = counted

    func row(_ kind: TimeWeek.Row.Kind, _ key: Key) -> Row {
      let values = cells[key] ?? empty
      return Row(kind: kind, columns: values, total: TimeWeek.sum(values))
    }
    let groups = Dictionary(grouping: lines) { LineTier.Kind($0) }
    let lineGroups = LineTier.Kind.allCases.compactMap { tier -> Group? in
      let rows = (groups[tier] ?? []).map { row(.line($0), .line($0.id)) }
        .filter { tier != .paused || $0.total != nil }
      return rows.isEmpty ? nil : Group(kind: tier, rows: rows)
    }
    self.lineGroups = lineGroups
    let removed = row(.removedLines, .removed)
    removedLines = removed.total == nil ? nil : removed
    var categories = Set<LifeCategoryKey?>()
    for key in cells.keys { if case .lifeOps(let category) = key { categories.insert(category) } }
    let lifeOps = TimeWeek.lifeOpsOrder(categories).map { row(.lifeOps($0), .lifeOps($0)) }
    self.lifeOps = lifeOps
    let unmapped = row(.notMapped, .unmapped)
    notMapped = unmapped.total == nil ? nil : unmapped

    func total(_ rows: [Row]) -> Total? {
      let values = columns.indices.map { index in TimeWeek.sum(rows.map { $0.columns[index] }) }
      let sum = TimeWeek.sum(values)
      return sum == nil ? nil : Total(columns: values, total: sum)
    }
    let lineRows = lineGroups.flatMap(\.rows) + [removedLines].compactMap { $0 }
    self.lines = total(lineRows)
    lifeOpsTotal = total(lifeOps)
    tracked = total(lineRows + lifeOps + [notMapped].compactMap { $0 })

    states = columns.map { range in
      if range.lowerBound > today { return .future }
      // Not read only when wholly before the read: a month the read starts inside of is data,
      // its cell what was read (owner, PR #102 round 1, fix (a)).
      guard let readDays, range.upperBound >= readDays.lowerBound else { return .notRead }
      guard let first, range.upperBound >= first else { return .noData }
      return range.contains(today) ? .running : .data
    }
  }

  /// The days of `range` from the first day with hours and the read's first day, to today:
  /// what Avg / week divides by (r1-decisions Q6). 0 with no hours or no read.
  public func dataDays(in range: ClosedRange<LocalDay>) -> Int {
    guard let firstDataDay, let readDays else { return 0 }
    let start = Swift.max(range.lowerBound, firstDataDay, readDays.lowerBound)
    let end = Swift.min(range.upperBound, today, readDays.upperBound)
    return start <= end ? start.days(to: end) + 1 : 0
  }

  /// The sources whose minutes the shown figures hold on the days of `range` (U-9; owner,
  /// 2026-12-22, decision 4): a source counts on a ledger unit only when its side is the one
  /// shown there, so the workbook is not named on a day the native side holds.
  public func sources(in range: ClosedRange<LocalDay>) -> Set<TimeEntrySource> {
    var found = Set<TimeEntrySource>()
    for (day, sources) in countedSources where range.contains(day) { found.formUnion(sources) }
    return found
  }

  /// `minutes` a week over `days`: minutes × 7 ÷ days, to the nearest minute; nil without
  /// minutes or days. Saturates at `Int.max`.
  public static func perWeek(_ minutes: Int?, days: Int) -> Int? {
    guard let minutes, days > 0 else { return nil }
    let (week, overflow) = minutes.multipliedReportingOverflow(by: 7)
    let (rounded, over) = week.addingReportingOverflow(days / 2)
    return overflow || over ? .max : rounded / days
  }

  /// The cell of `kind` in column `index`: both sides' totals and the workbook's items, as
  /// Time's week detail (`year-review.md` § Inspector; A4); nil when it has no minutes.
  public func detail(_ kind: TimeWeek.Row.Kind, column index: Int) -> TimeWeek.Detail? {
    guard columns.indices.contains(index) else { return nil }
    var days: [LocalDay] = []
    var day: LocalDay? = columns[index].lowerBound
    while let current = day, current <= columns[index].upperBound {
      days.append(current)
      day = current.adding(days: 1)
    }
    // Time's week rules over the column's days: one grouping, one matching, one sides rule.
    return TimeWeek(days: days, entries: entries, lines: workspaceLines).detail(kind, day: nil)
  }

  /// A row's Avg / week over `range` (`Avg / week · Q3`): the minutes of the columns that lie
  /// wholly inside it, ÷ its data days (`dataDays(in:)`, O7's first day); nil without either.
  public func perWeek(_ values: [Int?], in range: ClosedRange<LocalDay>) -> Int? {
    let inside = columns.indices.filter { index in
      values.indices.contains(index) && range.lowerBound <= columns[index].lowerBound
        && columns[index].upperBound <= range.upperBound
    }
    return Self.perWeek(TimeWeek.sum(inside.map { values[$0] }), days: dataDays(in: range))
  }
}
