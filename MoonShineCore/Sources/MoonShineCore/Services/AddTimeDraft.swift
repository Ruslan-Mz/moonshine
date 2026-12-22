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
public enum AddTimeRefusal: Hashable, Sendable, Redacted {
  case noTime
  case zero
  case unreadable
  case endBeforeStart(start: ClockTime, end: ClockTime)
  case inTheFuture
  case overADay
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
  /// Rows with text, the minutes of those that read, and how many have clock times.
  public var rowCount: Int { rows.count { !$0.isEmpty } }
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
    let storedEnd = context.stored.lastEndClock(in: context.zone)
    var chainEnd: ClockTime?
    var checked: [Checked] = []
    for row in rows {
      // The end of the nearest row above with clock times, else of the last stored entry.
      let ghost = chainEnd ?? storedEnd
      let parsed = TypedTime.parse(row.time, ghost: ghost)
      checked.append(
        row.isEmpty
          ? Checked(row: row, ghost: ghost)
          : check(
            row, parsed, ghost: ghost, ghostStored: chainEnd == nil, context: context,
            known: known, now: now))
      // A minutes row, or one past midnight, does not move the chain.
      if case .success(.range(let start, let end, _)) = parsed, end > start { chainEnd = end }
    }
    let overlaps = Self.overlaps(checked, stored: context.stored.blocks)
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
    _ row: AddTimeRow, _ parsed: Result<TypedTime, TypedTime.Refusal>, ghost: ClockTime?,
    ghostStored: Bool, context: AddTimeContext, known: Set<LineID>, now: Date
  ) -> Checked {
    var item = Checked(row: row, ghost: ghost)
    item.minutes = try? parsed.get().minutes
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
    func refused(_ refusal: AddTimeRefusal) -> Checked {
      var refused = item
      refused.refusal = refusal
      return refused
    }
    guard named else { return refused(.noActivity) }
    let time: TypedTime
    switch parsed {
    case .failure(.incomplete): return refused(.noTime)
    case .failure(.zero): return refused(.zero)
    case .failure(.unreadable): return refused(.unreadable)
    case .failure(.endBeforeStart(let start, let end)):
      return refused(.endBeforeStart(start: start, end: end))
    case .failure(.overADay): return refused(.overADay)
    case .success(.empty): return refused(.noTime)
    case .success(let typed): time = typed
    }
    guard let subject = item.subject else { return refused(.unknownLine) }
    if case .line(let id) = subject, !known.contains(id) { return refused(.unknownLine) }
    do throws(TimeEntryProblem) {
      switch time {
      case .empty: return refused(.noTime)
      case .minutes(let minutes):
        item.entries = [
          Identified(
            try TimeEntry.validated(
              day: day, clock: nil, minutes: minutes, subject: subject, source: .manual,
              activity: row.activity), id: row.entryID)
        ]
      case .range(let from, let to, let chained):
        guard let start = instant(from, on: day, in: context.zone),
          let endDay = to > from ? day : day.adding(days: 1),
          let end = instant(to, on: endDay, in: context.zone), end > start
        else { return refused(.unreadable) }
        guard end <= now else { return refused(.inTheFuture) }
        let parts = TimeLogClock.days(of: DateInterval(start: start, end: end), in: context.zone)
        for (index, part) in parts.enumerated() {
          let entry = try TimeEntry.validated(
            day: part.day,
            clock: ClockSpan(start: part.span.start, end: part.span.end, timeZone: context.zone),
            minutes: Int(part.span.duration / 60), subject: subject, source: .manual,
            activity: row.activity)
          item.entries.append(
            Identified(entry, id: index == 0 ? row.entryID : row.nextDayEntryID))
        }
        item.span = DateInterval(start: start, end: end)
        item.minutes = Int(end.timeIntervalSince(start) / 60)
        if let ghost, chained || from == ghost {
          facts.append(.chained(from: ghost, stored: ghostStored))
        }
        if parts.count == 2 {
          facts.append(
            .splitsAtMidnight(
              before: Int(parts[0].span.duration / 60), after: Int(parts[1].span.duration / 60)))
        }
      }
    } catch {
      return refused(Self.refusal(error))
    }
    item.facts = facts
    return item
  }

  /// The first instant the zone's clock shows `time` on `day`: none in an hour the clock skips.
  private func instant(_ time: ClockTime, on day: LocalDay, in zone: TimeZone) -> Date? {
    WallMinute(day: day, hour: time.hour, minute: time.minute)
      .flatMap { TimeLogClock.instants($0, in: zone).first }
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
