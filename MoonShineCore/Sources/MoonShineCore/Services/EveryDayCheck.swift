import Foundation

/// What is typed in the cells and not stored yet, in memory only. Each cell has its own day, so a
/// later day drops none (u19-additions, 2). The ids of what a cell stores come from its seed, so
/// confirming the same cells twice stores them once.
public struct EveryDayDraft: Hashable, Sendable, Redacted {
  struct Typed: Hashable, Sendable, Redacted {
    var text: String
    var seed = EveryDayRowID.generate().uuid
  }

  private(set) var cells: [EveryDayCellID: Typed] = [:]

  public init() {}

  public var isEmpty: Bool { cells.isEmpty }
  public var typed: Set<EveryDayCellID> { Set(cells.keys) }

  /// What is typed in a cell: an empty text takes the stored value away. Nil, when nothing is typed
  /// there, brings the stored one back.
  public subscript(id: EveryDayCellID) -> String? {
    get { cells[id]?.text }
    set {
      if let newValue {
        cells[id, default: Typed(text: "")].text = newValue
      } else {
        cells[id] = nil
      }
    }
  }

  /// New ids for the same text, as `AddTimeDraft.renewIDs`.
  public mutating func renewIDs() {
    cells = cells.mapValues { Typed(text: $0.text) }
  }

  static func isBlank(_ text: String) -> Bool {
    text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }
}

/// Why a cell is not stored (`design/screens/add-time.md` § Confirm, undo, refusals): a kind and
/// times, never the text.
public enum EveryDayRefusal: Hashable, Sendable, Redacted {
  /// The day's stored rows did not read, so what it would replace is not known.
  case notRead
  case notATime
  case afterNow
  /// Getting up with no waking that day.
  case needsWaking
  case upNotAfterWaking(up: Date, woke: Date)
  case wakingNotAfterBed(woke: Date, bed: Date)
  /// Going to bed before getting up, or before waking when there is no getting up.
  case bedNotAfterUp(bed: Date, up: Date)
  /// An activity that starts at the next day's waking or later: it is that day's.
  case afterNextWaking(Date)
  /// Several entries stand there: it is no field.
  case several
  /// An activity's, in the rows' words.
  case row(AddTimeRefusal)
}

/// What comes of a cell that is stored.
public enum EveryDayFact: Hashable, Sendable, Redacted {
  case night(from: Date, minutes: Int)
  /// No Sleep kept: more than 14 hours.
  case nightTooLong(minutes: Int)
  /// No Sleep kept: the phone has it.
  case nightOnPhone(DateInterval)
  /// Sleep typed in minutes alone on either day of a stored night: it may be the night or a nap,
  /// so both stay and count (PR #150 round 1, owner).
  case sleepWithoutTime(minutes: Int)
  case beforeGettingUp(DateInterval)
  /// An activity's, in the rows' words.
  case row(AddTimeFact)
}

/// The typed cells checked at one moment, and what they store.
public struct EveryDayCheck: Sendable, Redacted {
  public struct Cell: Hashable, Sendable, Redacted {
    public var refusal: EveryDayRefusal?
    public var facts: [EveryDayFact] = []
    /// A time's instant, so the window can name its day.
    public var at: Date?
    public var span: DateInterval?
    public var minutes: Int?
  }

  public internal(set) var cells: [EveryDayCellID: Cell] = [:]
  public internal(set) var entries: [Identified<TimeEntry>] = []
  public internal(set) var boundaries: [Identified<DayBoundary>] = []
  public internal(set) var replacing: [StoredRow<TimeEntry>] = []
  public internal(set) var replacingBoundaries: [StoredRow<DayBoundary>] = []

  public var refusedCount: Int { cells.values.count { $0.refusal != nil } }

  /// The cells and the window's rows as one command, so one ⌘Z takes both back; nil while a cell or
  /// a row is refused.
  public func command(id: CommandID, rows: AddTimeCheck) throws(LogEntriesProblem) -> LogEntries? {
    guard refusedCount == 0 else { return nil }
    if rows.command == nil {
      switch rows.listProblem {
      case .nothingToStore: break
      case .tooManyRows: throw .tooMany
      case .notAccepted: throw .sourceNotAllowed
      case nil: return nil
      }
    }
    return try LogEntries(
      id: id, entries: (rows.command?.entries ?? []) + entries, boundaries: boundaries,
      replacing: replacing, replacingBoundaries: replacingBoundaries)
  }
}

extension EveryDayTable {
  /// Every typed cell checked at `now`, and what they store together. A cell of a row that is not
  /// shown is left out.
  public func check(_ draft: EveryDayDraft, now: Date) -> EveryDayCheck {
    var checker = Checker(table: self, now: now)
    // By day, then in the day's order: a waking is read before its getting up.
    for (index, row) in rows.enumerated() {
      for (id, typed) in draft.cells where id.row == row.id {
        checker.cells.append(Checker.Cell(id: id, row: row, place: index, typed: typed))
      }
    }
    checker.cells.sort { ($0.id.day, $0.place) < ($1.id.day, $1.place) }
    return checker.run()
  }

  private struct Checker {
    struct Cell {
      let id: EveryDayCellID
      let row: EveryDayRow
      let place: Int
      let typed: EveryDayDraft.Typed
      var text: String { typed.text.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    /// What a typed time's cell holds once stored.
    private enum NewTime {
      case cleared
      case at(Date)
    }

    /// A span to be stored, for the overlaps.
    private struct Made {
      let cell: EveryDayCellID?
      let span: DateInterval
      let subject: TimeSubject
    }

    let table: EveryDayTable
    let now: Date
    var cells: [Cell] = []
    private var out = EveryDayCheck()
    private var newTimes: [EveryDayCellID: NewTime] = [:]
    private var made: [Made] = []
    /// The nights to be stored, with the cells that say so.
    private var nights: [(days: [LocalDay], cells: [EveryDayCellID])] = []

    init(table: EveryDayTable, now: Date) {
      self.table = table
      self.now = now
    }

    mutating func run() -> EveryDayCheck {
      for cell in cells {
        out.cells[cell.id] = EveryDayCheck.Cell()
        if !table.isRead(cell.id.day) {
          refuse(cell.id, .notRead)
        } else if cell.row.kind != .activity {
          read(cell)
        }
      }
      let times = cells.filter { $0.row.kind != .activity && table.isRead($0.id.day) }
      let evenings = Set(
        times.compactMap { cell -> LocalDay? in
          switch cell.row.kind {
          case .wentToBed: cell.id.day
          case .wokeUp: cell.id.day.previous
          case .gotUp, .activity: nil
          }
        }
      ).sorted()
      let days = Set(times.map(\.id.day)).sorted()
      for day in days { relate(day) }
      for day in evenings { relateNight(day) }

      for cell in times where cell.row.kind != .gotUp && !isRefused(cell.id) { bound(cell) }
      for day in evenings { night(day) }
      for day in days { morning(day) }
      for cell in cells where cell.row.kind == .activity && !isRefused(cell.id) { activity(cell) }
      overlaps()
      sleepWithoutTime()
      // Two cells may take the same row away: a Sleep typed as an activity, moved by the night.
      var seen: Set<TimeEntryID> = []
      out.replacing = out.replacing.filter { seen.insert($0.id).inserted }
      return out
    }

    private mutating func refuse(_ id: EveryDayCellID, _ refusal: EveryDayRefusal) {
      if out.cells[id]?.refusal == nil { out.cells[id]?.refusal = refusal }
    }

    private func isRefused(_ id: EveryDayCellID) -> Bool { out.cells[id]?.refusal != nil }

    private func typed(_ kind: EveryDayRow.Kind, _ day: LocalDay) -> Cell? {
      cells.first { $0.row.kind == kind && $0.id.day == day }
    }

    // MARK: The three times

    private func standing(_ kind: EveryDayRow.Kind, _ day: LocalDay) -> Date? {
      switch kind {
      case .wokeUp: table.days[day]?.wake
      case .wentToBed: table.days[day]?.bed
      case .gotUp: table.morning(day)?.span?.end
      case .activity: nil
      }
    }

    /// Health's time stands there: a typed one is stored under it and moves nothing.
    private func isMeasured(_ kind: EveryDayRow.Kind, _ day: LocalDay) -> Bool {
      switch kind {
      case .wokeUp: table.days[day]?.measured.contains(.wake) ?? false
      case .wentToBed: table.days[day]?.measured.contains(.bed) ?? false
      case .gotUp, .activity: false
      }
    }

    /// The typed cell of a time that what follows depends on.
    private func moving(_ kind: EveryDayRow.Kind, _ day: LocalDay) -> Cell? {
      isMeasured(kind, day) ? nil : typed(kind, day)
    }

    /// The day's time once this is stored. No getting up without its waking.
    private func time(_ kind: EveryDayRow.Kind, _ day: LocalDay) -> Date? {
      if isMeasured(kind, day) { return standing(kind, day) }
      if kind == .gotUp, time(.wokeUp, day) == nil { return nil }
      switch typed(kind, day).flatMap({ newTimes[$0.id] }) {
      case .cleared: return nil
      case .at(let at): return at
      case nil: return standing(kind, day)
      }
    }

    private func stated(_ kind: EveryDayRow.Kind, _ day: LocalDay) -> [StoredRow<DayBoundary>] {
      let boundary: DayBoundary.Kind = kind == .wentToBed ? .bed : .wake
      return table.days[day]?.stated.filter { $0.value.kind == boundary } ?? []
    }

    private mutating func read(_ cell: Cell) {
      let (kind, day) = (cell.row.kind, cell.id.day)
      if cell.text.isEmpty {
        if standing(kind, day) != nil { newTimes[cell.id] = .cleared }
        return
      }
      guard let clock = TypedTime.clock(cell.text), let at = instant(clock, kind, on: day) else {
        return refuse(cell.id, .notATime)
      }
      newTimes[cell.id] = .at(at)
      out.cells[cell.id]?.at = at
      if at > now { refuse(cell.id, .afterNow) }
    }

    /// A bed before 06:00 is the night after its day. The time that stands there, typed again, is
    /// that same instant, whichever pass of a repeated hour it is.
    private func instant(_ clock: ClockTime, _ kind: EveryDayRow.Kind, on day: LocalDay) -> Date? {
      if let at = standing(kind, day), ClockTime(of: at, in: table.zone) == clock { return at }
      let isNextDay = kind == .wentToBed && clock.hour < 6
      guard let on = isNextDay ? day.adding(days: 1) : day else { return nil }
      if kind == .gotUp {
        let after = TypedTime.instant(clock, on: on, in: table.zone, after: time(.wokeUp, day))
        return after ?? TypedTime.instant(clock, on: on, in: table.zone)
      }
      guard let at = TypedTime.instant(clock, on: on, in: table.zone),
        DayBoundary.day(for: kind == .wentToBed ? .bed : .wake, at: at, in: table.zone) == day
      else { return nil }
      return at
    }

    /// The reason goes to the first of `cells` with a time typed in it; to none while one of them is
    /// refused already, since its time is not known.
    private mutating func flag(_ cells: [Cell?], _ refusal: EveryDayRefusal) {
      let cells = cells.compactMap { $0 }
      guard !cells.contains(where: { isRefused($0.id) }) else { return }
      if let cell = cells.first(where: { !$0.text.isEmpty }) { refuse(cell.id, refusal) }
    }

    private mutating func relate(_ day: LocalDay) {
      let (woke, up, bed) = (moving(.wokeUp, day), typed(.gotUp, day), moving(.wentToBed, day))
      let (wokeAt, bedAt) = (time(.wokeUp, day), time(.wentToBed, day))
      if let up, !up.text.isEmpty, wokeAt == nil {
        if woke.map({ isRefused($0.id) }) != true { refuse(up.id, .needsWaking) }
        return
      }
      let upAt = time(.gotUp, day)
      if let wokeAt, let upAt, upAt <= wokeAt {
        flag([up, woke], .upNotAfterWaking(up: upAt, woke: wokeAt))
      }
      if let bedAt, let first = upAt ?? wokeAt, bedAt <= first {
        flag([bed, up, woke], .bedNotAfterUp(bed: bedAt, up: first))
      }
    }

    private mutating func relateNight(_ evening: LocalDay) {
      guard let next = evening.adding(days: 1), let bed = time(.wentToBed, evening),
        let woke = time(.wokeUp, next), woke <= bed
      else { return }
      flag(
        [moving(.wokeUp, next), moving(.wentToBed, evening)],
        .wakingNotAfterBed(woke: woke, bed: bed))
    }

    // MARK: What the times store

    /// The boundary of a waking or a bed: every stated one of its day goes, so none comes back from
    /// under it; Health's stays.
    private mutating func bound(_ cell: Cell) {
      let (kind, day) = (cell.row.kind, cell.id.day)
      let old = stated(kind, day)
      guard !cell.text.isEmpty else {
        out.replacingBoundaries += old
        return
      }
      guard case .at(let at) = newTimes[cell.id], at != standing(kind, day) else { return }
      do throws(DayBoundaryProblem) {
        let boundary = try DayBoundary.validated(
          kind: kind == .wentToBed ? .bed : .wake, at: at, timeZone: table.zone, day: day,
          source: .manual)
        out.boundaries.append(Identified(boundary, id: DayBoundaryID(uuid: cell.typed.seed)))
        out.replacingBoundaries += old
      } catch {
        refuse(cell.id, .notATime)
      }
    }

    /// The night after `evening`. What stands there moves with the time that was typed: a bed moves
    /// the first stretch's start, a waking the last one's end.
    private mutating func night(_ evening: LocalDay) {
      guard let next = evening.adding(days: 1) else { return }
      let typed = [moving(.wentToBed, evening), moving(.wokeUp, next)].compactMap { $0 }
      guard let seed = typed.first?.typed.seed, !typed.contains(where: { isRefused($0.id) })
      else { return }
      let (oldBed, oldWoke) = (standing(.wentToBed, evening), standing(.wokeUp, next))
      let (bed, woke) = (time(.wentToBed, evening), time(.wokeUp, next))
      guard bed != oldBed || woke != oldWoke else { return }

      let stretches = table.stretches(phone: false)
      // The night that stands there: without a name, at one of its two times, and what lies between
      // them. Log by text stores a sleep in the day without a name too, and that one is no part.
      let unnamed = stretches.filter { $0.first.activity == nil }
      let atATime = unnamed.filter { $0.span?.start == oldBed || $0.span?.end == oldWoke }
      var stored = atATime
      if let oldBed, let oldWoke, !atATime.isEmpty {
        stored += unnamed.filter { item in
          guard let span = item.span, !atATime.contains(item) else { return false }
          return oldBed <= span.start && span.end <= oldWoke
        }
      }
      let from: Date
      let to: Date
      var old: [DayListItem]
      if let bed, let woke {
        (from, to) = (bed, woke)
        // Any other Sleep is this night when they share half of either; an evening's nap is not.
        old = stretches.filter { item in
          guard let span = item.span else { return false }
          let half = min(span.duration, woke.timeIntervalSince(bed)) / 2
          return stored.contains(item) || Self.shared(span, bed, woke) >= half
        }
      } else {
        // One of the times is not known: a stretch whose own time was cleared goes, and one whose
        // own time was typed moves, each by itself.
        let atBed = oldBed == bed ? [] : atATime.filter { $0.span?.start == oldBed }
        let atWaking = oldWoke == woke ? [] : atATime.filter { $0.span?.end == oldWoke }
        let gone = (bed == nil ? atBed : []) + (woke == nil ? atWaking : [])
        out.replacing += gone.flatMap(\.rows)
        old = ((bed == nil ? [] : atBed) + (woke == nil ? [] : atWaking))
          .filter { !gone.contains($0) }
        guard let span = old.first?.span else { return }
        from = span.start == oldBed ? bed ?? span.start : span.start
        to = span.end == oldWoke ? woke ?? span.end : span.end
      }
      old.sort { ($0.span?.start ?? from) < ($1.span?.start ?? from) }
      let fact: EveryDayFact
      var spans: [DateInterval] = []
      switch SleepNight.judge(from: from, to: to, phone: table.sleeps(phone: true)) {
      case .kept(let night):
        spans = Self.moved(old.compactMap(\.span), to: night)
        fact = .night(from: night.start, minutes: Int(spans.map(\.duration).reduce(0, +) / 60))
      case .tooLong(let minutes): fact = .nightTooLong(minutes: minutes)
      case .phoneHas(let span): fact = .nightOnPhone(span)
      // A stretch whose other end is past the new time: it goes with it.
      case .wakingNotAfterBed:
        out.replacing += old.flatMap(\.rows)
        return
      }
      let shown = typed.filter { !$0.text.isEmpty }.map(\.id)
      for id in shown { out.cells[id]?.facts.append(fact) }
      if !spans.isEmpty { nights.append((days: [evening, next], cells: shown)) }
      if spans.isEmpty {
        out.replacing += stored.flatMap(\.rows)
      } else if spans != old.compactMap(\.span) {
        out.replacing += old.flatMap(\.rows)
        for (index, span) in spans.enumerated() {
          store(
            span, name: nil, subject: EveryDayTable.sleep, edited: !old.isEmpty, seed: seed,
            slot: 0x100 + 2 * index, for: typed[0].id, isOwn: false)
        }
      }
    }

    /// Seconds of `span` between two times; none when one of them is not known.
    private static func shared(_ span: DateInterval, _ from: Date?, _ to: Date?) -> TimeInterval {
      guard let from, let to else { return 0 }
      return max(0, min(span.end, to).timeIntervalSince(max(span.start, from)))
    }

    /// The stretches with the night's own start and end, a gap between them kept; the night in one
    /// where they would no longer follow each other.
    private static func moved(_ old: [DateInterval], to night: DateInterval) -> [DateInterval] {
      guard !old.isEmpty else { return [night] }
      var ends = old.map { (start: $0.start, end: $0.end) }
      ends[0].start = night.start
      ends[ends.count - 1].end = night.end
      guard ends.allSatisfy({ $0.start < $0.end }),
        zip(ends, ends.dropFirst()).allSatisfy({ $0.end <= $1.start })
      else { return [night] }
      return ends.map { DateInterval(start: $0.start, end: $0.end) }
    }

    /// The time before getting up, from the waking to it. Moved by the waking alone, it keeps its
    /// own name and line.
    private mutating func morning(_ day: LocalDay) {
      let (woke, up) = (moving(.wokeUp, day), typed(.gotUp, day))
      let typed = [up, woke].compactMap { $0 }
      guard let cell = typed.first, let row = table.beforeGettingUp,
        !typed.contains(where: { isRefused($0.id) })
      else { return }
      let old = table.morning(day)
      let isNamedAnew = up != nil && time(.gotUp, day) != standing(.gotUp, day)
      guard let from = time(.wokeUp, day), let to = time(.gotUp, day) else {
        out.replacing += old?.rows ?? []
        return
      }
      let span = DateInterval(start: from, end: to)
      let shown = typed.first { !$0.text.isEmpty } ?? cell
      out.cells[shown.id]?.facts.append(.beforeGettingUp(span))
      guard span != old?.span else { return }
      let isKept = old != nil && !isNamedAnew
      let subject = isKept ? old?.first.subject : row.line
      if !isKept, let refusal = unknownLine(subject) { return refuse(cell.id, refusal) }
      out.replacing += old?.rows ?? []
      store(
        span, name: isKept ? old?.first.activity : row.name, subject: subject ?? .unmapped,
        edited: old != nil, seed: cell.typed.seed, slot: 0x200, for: cell.id, isOwn: false)
    }

    private func unknownLine(_ subject: TimeSubject?) -> EveryDayRefusal? {
      if case .line(let id) = subject, !table.lines.contains(id) { return .row(.unknownLine) }
      return nil
    }

    // MARK: The activities

    private mutating func activity(_ cell: Cell) {
      let (id, row) = (cell.id, cell.row)
      let old = table.items(of: row, on: id.day, phone: false)
      guard old.count <= 1 else { return refuse(id, .several) }
      guard !cell.text.isEmpty else {
        out.replacing += old.flatMap(\.rows)
        return
      }
      let next = id.day.adding(days: 1)
      let starts = table.start(of: id.day, wake: self.time(.wokeUp, id.day))
      let ends = next.flatMap { table.start(of: $0, wake: self.time(.wokeUp, $0)) }
      let time: TypedTime
      switch TypedTime.parse(cell.text, ghost: nil, nextDayEnd: TypedTime.latestNextDayEnd) {
      case .success(let typed): time = typed
      case .failure(let problem): return refuse(id, .row(Self.refusal(problem)))
      }
      var span: DateInterval?
      if case .range(let start, let end, _) = time {
        if let stands = old.first?.span, ClockTime(of: stands.start, in: table.zone) == start,
          ClockTime(of: stands.end, in: table.zone) == end
        {
          span = stands
        } else {
          switch read(time, on: id.day, after: starts) {
          case .success(let read):
            // Past the next waking it would stand in that day's column, not in this cell.
            if let read, let ends, read.start >= ends { return refuse(id, .afterNextWaking(ends)) }
            span = read
          case .failure(.unreadable): return refuse(id, .row(.unreadable))
          case .failure(.endsAfterNextMorning): return refuse(id, .row(.endsAfterNextMorning))
          case .failure(.endBeforeStart(let start, let end)):
            return refuse(id, .row(.endBeforeStart(start: start, end: end)))
          }
        }
      }
      let minutes = span.map { Int($0.duration / 60) } ?? time.minutes ?? 0
      out.cells[id]?.span = span
      out.cells[id]?.minutes = minutes
      if let refusal = unknownLine(row.line) { return refuse(id, refusal) }
      let today = LocalDay(containing: now, timeZone: table.zone)
      guard span.map({ $0.end <= now }) ?? (today.map { id.day <= $0 } ?? false) else {
        return refuse(id, .row(.inTheFuture))
      }
      if let old = old.first, old.span == span, old.minutes == minutes { return }
      out.replacing += old.flatMap(\.rows)
      let subject = row.line ?? .unmapped
      guard let span else {
        do throws(TimeEntryProblem) {
          let entry = try TimeEntry.validated(
            day: id.day, clock: nil, minutes: minutes, subject: subject, source: .manual,
            edited: !old.isEmpty, activity: row.name)
          out.entries.append(Identified(entry, id: Self.entryID(cell.typed.seed, 0)))
        } catch {
          refuse(id, .row(AddTimeDraft.refusal(error)))
        }
        return
      }
      store(
        span, name: row.name, subject: subject, edited: !old.isEmpty, seed: cell.typed.seed,
        slot: 0, for: id, isOwn: true)
    }

    /// A start before the day's waking, or 04:00 where none is known, is after midnight. Compared as
    /// instants: a waking stored in another zone may be another day's clock time here. A time the
    /// clock skips has none, so its minute is compared.
    private func read(
      _ time: TypedTime, on day: LocalDay, after starts: Date?
    ) -> Result<DateInterval?, TypedTime.SpanProblem> {
      var isNextDay = false
      if case .range(let from, _, _) = time, let starts {
        let first = ClockTime(of: starts, in: table.zone)?.minuteOfDay ?? 0
        isNextDay =
          TypedTime.instant(from, on: day, in: table.zone) == nil
          ? from.minuteOfDay < first
          : TypedTime.instant(
            from, on: day, in: table.zone, after: starts.addingTimeInterval(-1)) == nil
      }
      return TypedTime.span(
        time, on: day, ghost: nil, until: TypedTime.latestNextDayEnd,
        nextMorningBefore: isNextDay ? 24 * 60 : nil, in: table.zone)
    }

    private static func refusal(_ problem: TypedTime.Refusal) -> AddTimeRefusal {
      switch problem {
      case .incomplete: .noTime
      case .zero: .zero
      case .unreadable: .unreadable
      case .endBeforeStart(let start, let end): .endBeforeStart(start: start, end: end)
      case .overADay: .overADay
      }
    }

    // MARK: What is stored

    /// A span as its entries, split at midnight. `isOwn`: an activity's, whose facts are the rows'.
    private mutating func store(
      _ span: DateInterval, name: String?, subject: TimeSubject, edited: Bool, seed: UUID,
      slot: Int, for id: EveryDayCellID, isOwn: Bool
    ) {
      let parts = TimeLogClock.days(of: span, in: table.zone)
      do throws(TimeEntryProblem) {
        for (index, part) in parts.enumerated() {
          let entry = try TimeEntry.validated(
            day: part.day,
            clock: ClockSpan(start: part.span.start, end: part.span.end, timeZone: table.zone),
            minutes: Int(part.span.duration / 60), subject: subject, source: .manual,
            edited: edited, activity: name)
          out.entries.append(Identified(entry, id: Self.entryID(seed, slot + index)))
        }
      } catch {
        return refuse(id, .row(AddTimeDraft.refusal(error)))
      }
      made.append(Made(cell: isOwn ? id : nil, span: span, subject: subject))
      guard isOwn else { return }
      if parts.count == 2 {
        out.cells[id]?.facts.append(
          .row(
            .splitsAtMidnight(
              before: Int(parts[0].span.duration / 60), after: Int(parts[1].span.duration / 60))))
      } else if parts.first?.day != id.day {
        out.cells[id]?.facts.append(.row(.onTheNextDay))
      }
    }

    /// Each typed activity's largest overlap with what stays stored and what else is typed.
    private mutating func overlaps() {
      let gone = Set(out.replacing.map(\.id))
      let stays = table.entries.filter { !gone.contains($0.id) }.compactMap { row in
        row.value.clock.map { (DateInterval(start: $0.start, end: $0.end), row.value.subject) }
      }
      for (index, own) in made.enumerated() {
        guard let cell = own.cell else { continue }
        let others = made.enumerated().filter { $0.offset != index }
          .map { ($0.element.span, $0.element.subject) }
        if let overlap = AddTimeOverlap.largest(
          of: own.span, subject: own.subject, among: stays + others)
        {
          out.cells[cell]?.facts.append(.row(.overlap(overlap)))
        }
      }
    }

    /// Sleep in minutes alone beside a night, as it will stand: read after the activities.
    private mutating func sleepWithoutTime() {
      let gone = Set(out.replacing.map(\.id))
      let stays = table.entries.filter { !gone.contains($0.id) }.map(\.value)
      let untimed = (stays + out.entries.map(\.value)).filter {
        $0.subject == EveryDayTable.sleep && $0.clock == nil
          && TimeEntrySource.typed.contains($0.source)
      }
      for night in nights {
        let minutes = untimed.filter { night.days.contains($0.day) }.map(\.minutes).reduce(0, +)
        guard minutes > 0 else { continue }
        for id in night.cells { out.cells[id]?.facts.append(.sleepWithoutTime(minutes: minutes)) }
      }
    }

    /// The same seed and slot give the same id, and no two slots of a cell one.
    private static func entryID(_ seed: UUID, _ slot: Int) -> TimeEntryID {
      var bytes = seed.uuid
      bytes.14 ^= UInt8(truncatingIfNeeded: slot >> 8)
      bytes.15 ^= UInt8(truncatingIfNeeded: slot)
      return TimeEntryID(uuid: UUID(uuid: bytes))
    }
  }
}
