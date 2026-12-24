import Foundation

public typealias AddTimeRowID = EntityID<AddTimeRow>

/// Which line a row's time goes to.
public enum LineChoice: Hashable, Sendable, Redacted {
  /// The activity's own (`ActivityLines.line(for:)`).
  case fromActivity
  case chosen(TimeSubject)
  /// Typed in the Line field, matching no line or Life ops category.
  case unknown(String)
}

/// One row of the add-time window. Its ids are made with it and never change, so confirming the
/// same list twice stores it once (LT2b); the second entry id is used only by a row that splits at
/// midnight.
public struct AddTimeRow: Hashable, Sendable, Redacted {
  public let id: AddTimeRowID
  public let entryID: TimeEntryID
  public let nextDayEntryID: TimeEntryID
  public var activity: String
  public var line: LineChoice
  public var time: String

  public init(activity: String = "", line: LineChoice = .fromActivity, time: String = "") {
    id = .generate()
    entryID = .generate()
    nextDayEntryID = .generate()
    self.activity = activity
    self.line = line
    self.time = time
  }

  /// No activity text and no time text; a chosen line alone does not count.
  public var isEmpty: Bool {
    activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && time.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }
}

/// Why a row is not stored (`design/screens/add-time.md` § Confirm, undo, refusals): a kind and
/// clock times, never the text.
public enum AddTimeRefusal: Error, Hashable, Sendable, Redacted {
  case noTime
  case zero
  case unreadable
  case endBeforeStart(start: ClockTime, end: ClockTime)
  /// An end after now, or any row on a day after today.
  case inTheFuture
  case overADay
  /// A chained end past the next day's 04:00 (`+8h` at 22:00; PR #115 round 1).
  case endsAfterNextMorning
  /// A Sleep row, or a row below a sleep that crosses midnight, ending after 12:00 the next day
  /// (LT2c-3).
  case endsAfterNoon(sleep: Bool)
  case noActivity
  /// No line or category by that name, or a line the workspace no longer lists.
  case unknownLine
  /// A name `TimeEntry` does not store: a line break, a hidden control, over 200 scalars.
  case nameNotStorable
}

/// One entry that overlaps a typed row: both count (ADR-0016).
public struct AddTimeOverlap: Hashable, Sendable, Redacted {
  public let subject: TimeSubject
  public let span: DateInterval
  public let minutes: Int
  /// The same line, overlapping by at least half of the shorter entry (architect, 2026-12-21).
  public let sameEntry: Bool
}

/// What is said under a row that is stored as typed.
public enum AddTimeFact: Hashable, Sendable, Redacted {
  /// The start is the ghost start: a stored entry's end, or a row's above.
  case chained(from: ClockTime, stored: Bool)
  /// Counted as tracked, kept by its name.
  case notMapped
  case ignoredByMapping
  case mappingLineMissing
  case overlap(AddTimeOverlap)
  case splitsAtMidnight(before: Int, after: Int)
  /// A row stored on the next day: chained after midnight (owner, PR #115 round 1), or a plain
  /// range or a minutes row below a night (LT2c-3), or a bed after the evening (PR #121 round 1).
  case onTheNextDay
}

/// What the window reads besides the draft.
public struct AddTimeContext: Sendable, Redacted {
  /// The workspace's: days are read in it (owner, 2026-12-22).
  public let zone: TimeZone
  public let lines: [Line]
  public let activities: ActivityLines
  public let stored: AddTimeDay

  public init(zone: TimeZone, lines: [Line], activities: ActivityLines, stored: AddTimeDay) {
    self.zone = zone
    self.lines = lines
    self.activities = activities
    self.stored = stored
  }
}

/// The draft checked at one moment: each row's refusal or facts, and the command when nothing is
/// refused.
public struct AddTimeCheck: Sendable, Redacted {
  public struct Row: Hashable, Sendable, Redacted {
    public let id: AddTimeRowID
    public let isEmpty: Bool
    public let refusal: AddTimeRefusal?
    public let facts: [AddTimeFact]
    /// The line the row would be stored under; nil when it has none to show.
    public let subject: TimeSubject?
    /// The start a chained time begins at.
    public let ghost: ClockTime?
    /// Its clock times, for the strip.
    public let span: DateInterval?
    public let minutes: Int?
  }

  /// Why the list as a whole is not a command.
  public enum ListProblem: Hashable, Sendable {
    /// Every row is empty: nothing is stored and nothing is said.
    case nothingToStore
    case tooManyRows
    /// A rule of `LogEntries` the window never breaks; nothing is stored.
    case notAccepted
  }

  public let rows: [Row]
  public let command: LogEntries?
  public let listProblem: ListProblem?

  public var refusedCount: Int { rows.count { $0.refusal != nil } }
  /// Rows whose time reads, their minutes, and how many have clock times: a row still being typed
  /// with no time is not counted yet (the Typing artboard's `4 rows`; PR #115 round 1).
  public var rowCount: Int { rows.count { !$0.isEmpty && $0.minutes != nil } }
  public var minutes: Int { rows.compactMap(\.minutes).reduce(0, +) }
  public var withClockTimes: Int { rows.count { $0.span != nil } }
}

/// The rows the owner types before ⌘↩, in memory only (architect, 2026-12-21). Its command id and
/// rows' ids are made with it; `check` reads the clock when it runs, never when the draft was made.
public struct AddTimeDraft: Hashable, Sendable, Redacted {
  /// Until 04:00 the default day is yesterday (architect, 2026-12-21).
  public static let dayStartsAt = 4 * 60

  /// The default day when the draft was made: a later default day drops it.
  public let madeFor: LocalDay
  public var day: LocalDay
  public private(set) var commandID: CommandID
  public private(set) var rows: [AddTimeRow]

  public init(day: LocalDay) {
    madeFor = day
    self.day = day
    commandID = .generate()
    rows = [AddTimeRow()]
  }

  /// Today, or yesterday before 04:00, on the zone's clock.
  public static func defaultDay(now: Date, zone: TimeZone) -> LocalDay? {
    guard let today = LocalDay(containing: now, timeZone: zone) else { return nil }
    let parts = Calendar.iso8601(in: zone).dateComponents([.hour, .minute], from: now)
    let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    return minute < dayStartsAt ? today.previous : today
  }

  /// Made for another default day than `now`'s: the window drops it at its first opening.
  public func isStale(now: Date, zone: TimeZone) -> Bool {
    Self.defaultDay(now: now, zone: zone) != madeFor
  }

  public subscript(row id: AddTimeRowID) -> AddTimeRow? {
    rows.first { $0.id == id }
  }

  /// Changes a row's text or line. A change that replaces the row, and so its ids, is dropped:
  /// a row keeps its ids (LT2b).
  public mutating func update(_ id: AddTimeRowID, _ change: (inout AddTimeRow) -> Void) {
    guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
    let old = rows[index]
    var row = old
    change(&row)
    guard row.id == old.id, row.entryID == old.entryID, row.nextDayEntryID == old.nextDayEntryID
    else { return }
    rows[index] = row
  }

  /// A new empty row after `id`, or at the end.
  @discardableResult
  public mutating func insertRow(after id: AddTimeRowID? = nil) -> AddTimeRowID {
    let row = AddTimeRow()
    let index = id.flatMap { id in rows.firstIndex { $0.id == id } }.map { $0 + 1 } ?? rows.count
    rows.insert(row, at: index)
    return row.id
  }

  public mutating func removeRow(_ id: AddTimeRowID) {
    rows.removeAll { $0.id == id }
  }

  /// After the earlier list was undone: a new command id and new row ids, the same text (owner,
  /// 2026-12-22). A removed row's id is never used again (LT2b).
  public mutating func renewIDs() {
    commandID = .generate()
    rows = rows.map { AddTimeRow(activity: $0.activity, line: $0.line, time: $0.time) }
  }

  /// Every row checked at `now`, the overlaps among them and the day's stored entries, and the
  /// command when no row is refused. Every entry goes through `TimeEntry.validated`, and every
  /// way it or `LogEntries` refuses has its own outcome: nothing is dropped (critic finding 4).
  public func check(_ context: AddTimeContext, now: Date) -> AddTimeCheck {
    let known = Set(context.lines.map(\.id))
    // A read of another day is no read of this one: no ghost and no overlaps (PR #115 round 1).
    let stored = context.stored.day == day ? context.stored : nil
    // The ghost is an instant, never a clock time read back: an hour the clock repeats would make
    // that ambiguous (PR #115 round 1).
    // The latest end among the day's stored entries and the rows above whose time reads, so a row
    // typed out of order never pulls the chain back; it runs on into the next morning, up to
    // 04:00, or 12:00 below a night. A minutes row does not move it, nor do the next morning's
    // stored entries (owner, PR #115 round 1).
    var ghost = stored?.lastEnd
    var ghostStored = ghost != nil
    // Below a Sleep row that ends after the day, the list is the next morning (LT2c-3).
    var belowNight = false
    var checked: [Checked] = []
    for row in rows {
      let item =
        row.isEmpty
        ? Checked(row: row, ghost: ghost.flatMap { ClockTime(of: $0, in: context.zone) })
        : check(
          row, ghost: ghost, ghostStored: ghostStored, belowNight: belowNight, context: context,
          known: known, now: now)
      checked.append(item)
      if let end = item.span?.end, end > ghost ?? .distantPast {
        ghost = end
        ghostStored = false
      }
      if item.subject == Self.sleep, let end = item.span?.end,
        LocalDay(containing: end.addingTimeInterval(-1), timeZone: context.zone) != day
      {
        belowNight = true
      }
    }
    let overlaps = Self.overlaps(
      checked, stored: (stored?.blocks ?? []) + (stored?.nextMorning ?? []))
    let result = zip(checked, overlaps).map { item, overlap in
      AddTimeCheck.Row(
        id: item.row.id, isEmpty: item.row.isEmpty, refusal: item.refusal,
        facts: item.facts + (overlap.map { [.overlap($0)] } ?? []), subject: item.subject,
        ghost: item.ghost, span: item.span, minutes: item.minutes)
    }
    guard !checked.contains(where: { $0.refusal != nil }) else {
      return AddTimeCheck(rows: result, command: nil, listProblem: nil)
    }
    do throws(LogEntriesProblem) {
      let command = try LogEntries(
        id: commandID, entries: checked.flatMap(\.entries), boundaries: [])
      return AddTimeCheck(rows: result, command: command, listProblem: nil)
    } catch {
      return AddTimeCheck(rows: result, command: nil, listProblem: Self.listProblem(error))
    }
  }

  /// The subject that may run past the next morning (LT2c-3): never the activity's name.
  private static let sleep = TimeSubject.lifeOps(.sleep)
  /// A bed after midnight (PR #121 round 1): once the ghost reached 18:00 on the chosen day, a
  /// Sleep row's plain range starting before 06:00 is the next morning, as a bed before 06:00
  /// belongs to the day before (`DayBoundary.day`).
  private static let eveningFrom = 18 * 60
  private static let bedBefore = 6 * 60

  /// One row while the draft is checked.
  private struct Checked {
    let row: AddTimeRow
    var refusal: AddTimeRefusal?
    var facts: [AddTimeFact] = []
    var subject: TimeSubject?
    let ghost: ClockTime?
    var span: DateInterval?
    var minutes: Int?
    var entries: [Identified<TimeEntry>] = []

    init(row: AddTimeRow, ghost: ClockTime?) {
      self.row = row
      self.ghost = ghost
    }
  }

  private func check(
    _ row: AddTimeRow, ghost: Date?, ghostStored: Bool, belowNight: Bool, context: AddTimeContext,
    known: Set<LineID>, now: Date
  ) -> Checked {
    let ghostClock = ghost.flatMap { ClockTime(of: $0, in: context.zone) }
    var item = Checked(row: row, ghost: ghostClock)
    var facts: [AddTimeFact] = []
    let named = !row.activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    switch row.line {
    case .chosen(let subject): item.subject = subject
    case .unknown: item.subject = nil
    case .fromActivity where named:
      let resolved = context.activities.line(for: row.activity)
      item.subject = resolved.subject
      switch resolved.fact {
      case .ignored: facts.append(.ignoredByMapping)
      case .lineMissing: facts.append(.mappingLineMissing)
      case nil: break
      }
    case .fromActivity: item.subject = nil
    }
    if item.subject == .unmapped, !facts.contains(.ignoredByMapping) { facts.append(.notMapped) }
    // The subject decides the bound, so choosing Sleep after the time is typed checks it again.
    let sleep = item.subject == Self.sleep
    let noon = sleep || belowNight
    let bound = noon ? TypedTime.latestSleepEnd : TypedTime.latestNextDayEnd
    let parsed = TypedTime.parse(row.time, ghost: ghostClock, nextDayEnd: bound)
    item.minutes = try? parsed.get().minutes
    func refused(_ refusal: AddTimeRefusal) -> Checked {
      var refused = item
      refused.refusal = refusal
      return refused
    }
    // The time first: a row refused for another reason is still drawn and still overlaps
    // (PR #115 round 1).
    var timeRefusal: AddTimeRefusal?
    var time: TypedTime = .empty
    switch parsed {
    case .failure(.incomplete), .success(.empty): timeRefusal = .noTime
    case .failure(.zero): timeRefusal = .zero
    case .failure(.unreadable): timeRefusal = .unreadable
    case .failure(.endBeforeStart(let start, let end)):
      // An evening start with an end past 12:00: the night ran too long, not the wrong way round.
      timeRefusal =
        noon && start.minuteOfDay >= TypedTime.latestSleepEnd
        ? .endsAfterNoon(sleep: sleep) : .endBeforeStart(start: start, end: end)
    case .failure(.overADay): timeRefusal = .overADay
    case .success(let typed): time = typed
    }
    // Below a night, a plain range before 12:00 is the next morning; a bed after the evening, one
    // before 06:00 (PR #121 round 1).
    let nextMorningBefore =
      belowNight
      ? TypedTime.latestSleepEnd
      : sleep && reachedEvening(ghost, in: context.zone) ? Self.bedBefore : nil
    if timeRefusal == nil {
      switch span(
        of: time, ghost: ghost, until: bound, nextMorningBefore: nextMorningBefore, sleep: sleep,
        in: context.zone)
      {
      case .failure(let refusal):
        timeRefusal = refusal
        // A next-morning range the wrong way round has no length: the parse's wrap past midnight
        // is not what was meant (PR #121 round 1).
        if case .endBeforeStart = refusal { item.minutes = nil }
      case .success(let span?):
        item.span = span
        item.minutes = Int(span.duration / 60)
      case .success(nil): break
      }
    }
    guard named else { return refused(.noActivity) }
    if let timeRefusal { return refused(timeRefusal) }
    guard let subject = item.subject else { return refused(.unknownLine) }
    if case .line(let id) = subject, !known.contains(id) { return refused(.unknownLine) }
    // A minutes row below a night is the next morning's (PR #121 round 1); its own day decides
    // the future.
    guard let rowDay = belowNight ? day.adding(days: 1) : day else { return refused(.unreadable) }
    let today = LocalDay(containing: now, timeZone: context.zone)
    if let span = item.span {
      guard span.end <= now else { return refused(.inTheFuture) }
    } else if let today, rowDay > today {
      return refused(.inTheFuture)
    }
    do throws(TimeEntryProblem) {
      if case .minutes(let minutes) = time {
        item.entries = [
          Identified(
            try TimeEntry.validated(
              day: rowDay, clock: nil, minutes: minutes, subject: subject, source: .manual,
              activity: row.activity), id: row.entryID)
        ]
        if rowDay != day { facts.append(.onTheNextDay) }
      }
      if let span = item.span {
        let parts = TimeLogClock.days(of: span, in: context.zone)
        for (index, part) in parts.enumerated() {
          let entry = try TimeEntry.validated(
            day: part.day,
            clock: ClockSpan(start: part.span.start, end: part.span.end, timeZone: context.zone),
            minutes: Int(part.span.duration / 60), subject: subject, source: .manual,
            activity: row.activity)
          item.entries.append(
            Identified(entry, id: index == 0 ? row.entryID : row.nextDayEntryID))
        }
        // A plain range from the ghost's clock time is the chain only when it starts at the ghost's
        // own instant: after midnight, `00:20–00:50` is that day's early morning, and below a night
        // `07:05–07:20` after a sleep to 07:05 is the chain (PR #121 round 1).
        if let ghostClock, isChained(time, ghost: ghostClock, atGhost: span.start == ghost) {
          facts.append(.chained(from: ghostClock, stored: ghostStored))
        }
        if parts.count == 2 {
          facts.append(
            .splitsAtMidnight(
              before: Int(parts[0].span.duration / 60), after: Int(parts[1].span.duration / 60)))
        } else if parts.first.map({ $0.day != day }) ?? false {
          facts.append(.onTheNextDay)
        }
      }
    } catch {
      return refused(Self.refusal(error))
    }
    item.facts = facts
    return item
  }

  /// `-22:14`, `+40`, or a range that starts at the ghost's own instant.
  private func isChained(_ time: TypedTime, ghost: ClockTime, atGhost: Bool) -> Bool {
    switch time {
    case .after: true
    case .range(let from, _, let chained): chained || (atGhost && from == ghost)
    case .empty, .minutes: false
    }
  }

  /// The ghost at 18:00 or later on the chosen day, or past its midnight (PR #121 round 1).
  private func reachedEvening(_ ghost: Date?, in zone: TimeZone) -> Bool {
    let from = ClockTime(hour: Self.eveningFrom / 60, minute: Self.eveningFrom % 60)
    guard let ghost, let evening = instant(from, on: day, in: zone) else { return false }
    return ghost >= evening
  }

  /// A time's instants: nil for minutes. A chained row starts at the ghost's own instant, and `+N`
  /// ends N elapsed minutes later; every end is at the next day's `until` (04:00, or 12:00) at the
  /// latest. A plain range starting before `nextMorningBefore` is the next day's (below a night,
  /// or a bed after the evening), and an end before a next-day start is the wrong way round
  /// (LT2c-3).
  private func span(
    of time: TypedTime, ghost: Date?, until: Int, nextMorningBefore: Int?, sleep: Bool,
    in zone: TimeZone
  ) -> Result<DateInterval?, AddTimeRefusal> {
    guard
      let nextDay = day.adding(days: 1),
      let limit = instant(ClockTime(hour: until / 60, minute: until % 60), on: nextDay, in: zone)
    else { return .failure(.unreadable) }
    let start: Date
    let end: Date
    switch time {
    case .empty, .minutes: return .success(nil)
    case .after(let minutes):
      guard let ghost else { return .failure(.unreadable) }
      start = ghost
      end = ghost.addingTimeInterval(Double(minutes) * 60)
    case .range(let from, let to, let chained):
      if chained {
        guard let ghost else { return .failure(.unreadable) }
        start = ghost
      } else {
        let onDay = from.minuteOfDay < (nextMorningBefore ?? 0) ? nextDay : day
        guard let first = instant(from, on: onDay, in: zone) else { return .failure(.unreadable) }
        start = first
      }
      let startDay = LocalDay(containing: start, timeZone: zone) ?? day
      if to < from, startDay != day { return .failure(.endBeforeStart(start: from, end: to)) }
      guard let endDay = to > from ? startDay : startDay.adding(days: 1),
        let after = instant(to, on: endDay, in: zone, after: start)
      else { return .failure(.unreadable) }
      end = after
    }
    guard end <= limit else {
      return .failure(
        until > TypedTime.latestNextDayEnd ? .endsAfterNoon(sleep: sleep) : .endsAfterNextMorning)
    }
    return .success(DateInterval(start: start, end: end))
  }

  /// The first instant the zone's clock shows `time` on `day`, after `after` when given: none in an
  /// hour the clock skips.
  private func instant(
    _ time: ClockTime?, on day: LocalDay, in zone: TimeZone, after: Date? = nil
  ) -> Date? {
    guard let time, let wall = WallMinute(day: day, hour: time.hour, minute: time.minute) else {
      return nil
    }
    return TimeLogClock.instants(wall, in: zone).first { instant in
      after.map { instant > $0 } ?? true
    }
  }

  /// Each row's largest overlap with a stored block or another typed row.
  private static func overlaps(_ rows: [Checked], stored: [AddTimeDay.Block]) -> [AddTimeOverlap?] {
    let typed = rows.enumerated().compactMap { index, row in
      row.span.flatMap { span in row.subject.map { (index, span, $0) } }
    }
    return rows.indices.map { index -> AddTimeOverlap? in
      guard let (_, span, subject) = typed.first(where: { $0.0 == index }) else { return nil }
      let others =
        stored.map { ($0.span, $0.subject) }
        + typed.filter { $0.0 != index }.map { ($0.1, $0.2) }
      var best: AddTimeOverlap?
      for (other, otherSubject) in others {
        guard let shared = span.intersection(with: other), shared.duration >= 60 else { continue }
        let minutes = Int(shared.duration / 60)
        guard minutes > (best?.minutes ?? 0) else { continue }
        let shorter = Int(min(span.duration, other.duration) / 60)
        best = AddTimeOverlap(
          subject: otherSubject, span: other, minutes: minutes,
          sameEntry: subject == otherSubject && subject != .unmapped && minutes * 2 >= shorter)
      }
      return best
    }
  }

  /// Every way `TimeEntry` refuses a typed row, as the row's refusal. The window builds only typed
  /// entries with no key, so most kinds cannot happen; each is named, never dropped.
  static func refusal(_ problem: TimeEntryProblem) -> AddTimeRefusal {
    switch problem {
    case .minutesOutOfRange: .overADay
    case .activityMissing: .noActivity
    case .activityInvalid: .nameNotStorable
    case .uncategorisedLifeOpsForSource: .unknownLine
    case .clockNotWholeMinutes, .endNotAfterStart, .minutesDisagreeWithClock, .startNotOnDay,
      .crossesMidnight, .dayNotInZone, .clockOnWorkbookEntry, .workbookKeyMissing,
      .workbookKeyOnOtherSource, .sourceKeyDayDiffers, .timeLogWithoutClock, .timeLogKeyMissing,
      .timeLogKeyOnOtherSource, .timeLogKeyStartDiffers, .unmappedSubjectForSource,
      .activityOnOtherSource, .lifeOpsFromEstimate, .zoneWithoutIdentifier:
      .unreadable
    }
  }

  static func listProblem(_ problem: LogEntriesProblem) -> AddTimeCheck.ListProblem {
    switch problem {
    case .empty: .nothingToStore
    case .tooMany: .tooManyRows
    case .sourceNotAllowed, .boundaryOnOtherDay: .notAccepted
    }
  }
}
