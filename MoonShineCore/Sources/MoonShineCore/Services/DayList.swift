import Foundation

/// One entry of the day's list (⌘E, U-19a): a stored row, or the two a span split at midnight was
/// stored as (`design/screens/add-time.md` § The day's list).
public struct DayListItem: Hashable, Sendable, Redacted {
  /// Where it is from, in the list's words: typed and dictated are one.
  public enum From: Hashable, Sendable {
    case phone, typed, workbook
    /// A source the list names nothing for: a timer, a calendar, Health, an estimate.
    case other
  }

  /// What the list may do with it.
  public enum Use: Hashable, Sendable {
    /// Typed or dictated, with its name: changed and deleted.
    case changeable
    /// Typed or dictated with no name: code made it (Log by text's night, later the table's), so
    /// it is deleted, never changed (u19-decisions Q2).
    case madeByCode
    /// The phone's, the workbook's, any other source's.
    case readOnly
  }

  /// One, or two for a span split at midnight, in order.
  public let rows: [StoredRow<TimeEntry>]

  public var first: TimeEntry { rows[0].value }
  /// Its whole span: both parts of a pair.
  public var span: DateInterval? {
    guard let start = rows.first?.value.clock?.start, let end = rows.last?.value.clock?.end else {
      return nil
    }
    return DateInterval(start: start, end: end)
  }
  public var minutes: Int { rows.reduce(0) { $0 + $1.value.minutes } }
  public var from: From { Self.from(first.source) }
  public var use: Use {
    guard TimeEntrySource.typed.contains(first.source) else { return .readOnly }
    return first.activity == nil ? .madeByCode : .changeable
  }

  static func from(_ source: TimeEntrySource) -> From {
    switch source {
    case .atimelogger: .phone
    case .manual, .dictation: .typed
    case .excel: .workbook
    case .timer, .calendar, .health, .omnifocusEstimate: .other
    }
  }
}

/// The day's list: its entries in time order, the ones without clock times last.
public enum DayList {
  /// `rows` may hold other days: a pair split at midnight is found across them, and is an item
  /// on both of its days. Estimates are no entries of the day. Only the day and its neighbours
  /// are paired, so the cost follows the day, not the stored history (PR #145 round 1).
  public static func items(_ rows: [StoredRow<TimeEntry>], day: LocalDay) -> [DayListItem] {
    let near = Set([day.previous, day, day.adding(days: 1)].compactMap { $0 })
    let given = rows.filter { near.contains($0.value.day) && $0.value.source.side != .derived }
    var items: [DayListItem] = []
    for row in given where row.value.day == day {
      if let before = given.first(where: { meet($0, row) }) {
        items.append(DayListItem(rows: [before, row]))
      } else if let after = given.first(where: { meet(row, $0) }) {
        items.append(DayListItem(rows: [row, after]))
      } else {
        items.append(DayListItem(rows: [row]))
      }
    }
    // By start, the untimed last in their stored order.
    return items.enumerated().sorted { left, right in
      switch (left.element.span?.start, right.element.span?.start) {
      case (let a?, let b?): (a, left.offset) < (b, right.offset)
      case (.some, nil): true
      case (nil, .some): false
      case (nil, nil): left.offset < right.offset
      }
    }.map(\.element)
  }

  /// The day's tracked minutes, the figure Time's Tracked row shows for it (`TimeWeek`): the day's
  /// own rows through the hours ledger, so a pair counts only its part of the day, and typed
  /// minutes count over the workbook's on one line, never beside them; no estimate. Saturates
  /// (PR #145 round 1).
  public static func tracked(_ rows: [StoredRow<TimeEntry>], day: LocalDay) -> Int {
    let ledger = HoursLedger(entries: rows.map(\.value).filter { $0.day == day })
    return ledger.cells.values.reduce(0) { sum, cell in
      let (total, overflow) = sum.addingReportingOverflow(cell.shown ?? 0)
      return overflow ? .max : total
    }
  }

  /// `first` ends where `second` starts, at the next day's midnight, and both come from one
  /// confirmation: one span split at midnight (ADR-0016). The name is the phone's or the
  /// workbook's from the source key, where theirs is kept (PR #145 round 1).
  static func meet(_ first: StoredRow<TimeEntry>, _ second: StoredRow<TimeEntry>) -> Bool {
    guard let end = first.value.clock?.end, let start = second.value.clock?.start, end == start,
      first.value.day.adding(days: 1) == second.value.day,
      ClockTime(of: start, in: second.value.clock?.timeZone ?? .gmt)?.minuteOfDay == 0
    else { return false }
    return first.value.source == second.value.source
      && first.value.subject == second.value.subject
      && name(first.value) == name(second.value) && first.recordedAt == second.recordedAt
  }

  /// An entry's name: its own, or the one its source key keeps.
  public static func name(_ entry: TimeEntry) -> String? {
    entry.activity ?? entry.sourceKey?.item
  }
}

/// An entry of the list opened for a change (U-19a): its own fields, checked by the rows' rules
/// with the entry's own day, never the window's draft (u19-decisions F1, F4).
public struct DayListEdit: Hashable, Sendable, Redacted {
  public let item: DayListItem
  /// A new one for every action (F5): a change stored, then undone, is never the next one.
  public let commandID: CommandID
  public let entryID: TimeEntryID
  public let nextDayEntryID: TimeEntryID
  public var activity: String
  public var line: LineChoice
  public var time: String
  /// The time as the entry opened with it: while the field still holds it, the stored rows keep
  /// their spans and minutes, so a change of name or line never reads the time again (PR #145
  /// round 1: an hour the clock shows twice, a row that ends after 04:00 below a night).
  public let openedTime: String

  /// The item's own values in the fields: its name, its line, its time as a row types it.
  public init(item: DayListItem) {
    self.item = item
    commandID = .generate()
    entryID = .generate()
    nextDayEntryID = .generate()
    activity = item.first.activity ?? ""
    line = .chosen(item.first.subject)
    if let span = item.span, let zone = item.first.clock?.timeZone,
      let start = ClockTime(of: span.start, in: zone), let end = ClockTime(of: span.end, in: zone)
    {
      time = "\(Self.text(start))–\(Self.text(end))"
    } else {
      time = "\(item.minutes)"
    }
    openedTime = time
  }

  static func text(_ clock: ClockTime) -> String {
    String(format: "%02d:%02d", clock.hour, clock.minute)
  }

  /// The hour before which an entry's start may be read on the neighbour day (F1): the day's list
  /// day begins at 04:00, as the window's does.
  static let earlyBefore = 4 * 60

  /// What the list reads besides the fields.
  public struct Context: Sendable, Redacted {
    public let zone: TimeZone
    public let lines: [Line]
    public let activities: ActivityLines
    /// The stored rows around the item's days, for overlaps: the item's own are left out here.
    public let stored: [StoredRow<TimeEntry>]

    public init(
      zone: TimeZone, lines: [Line], activities: ActivityLines, stored: [StoredRow<TimeEntry>]
    ) {
      self.zone = zone
      self.lines = lines
      self.activities = activities
      self.stored = stored
    }
  }

  /// The fields checked at `now`: the row's refusal or facts, and the command when none refuses.
  public struct Check: Sendable, Redacted {
    public let refusal: AddTimeRefusal?
    public let facts: [AddTimeFact]
    public let subject: TimeSubject?
    public let span: DateInterval?
    public let minutes: Int?
    public let command: LogEntries?
  }

  /// The rows' refusals and facts, with the entry's own day (F1): the start is read on the day of
  /// the stored start, or the neighbour day nearer to it for a Sleep, a pair and an entry that
  /// starts before 04:00; the end is the first such time after it. No ghost, no evening rule.
  public func check(_ context: Context, now: Date) -> Check {
    let zone = item.first.clock?.timeZone ?? context.zone
    let named = !activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let (subject, nameFacts) = AddTimeDraft.subject(line, activity: activity, context.activities)
    let sleep = subject == .lifeOps(.sleep) || item.first.subject == .lifeOps(.sleep)
    let bound = sleep ? TypedTime.latestSleepEnd : TypedTime.latestNextDayEnd
    var refusal: AddTimeRefusal?
    var span: DateInterval?
    var minutes: Int?
    var facts = named ? nameFacts : []
    let kept = time == openedTime ? item.span : nil
    if let kept {
      span = kept
      minutes = item.minutes
    } else {
      switch TypedTime.parse(time, ghost: nil, nextDayEnd: bound) {
      case .failure(.incomplete), .success(.empty): refusal = .noTime
      case .failure(.zero): refusal = .zero
      case .failure(.unreadable), .success(.after): refusal = .unreadable
      case .failure(.endBeforeStart(let start, let end)):
        refusal = .endBeforeStart(start: start, end: end)
      case .failure(.overADay): refusal = .overADay
      case .success(.minutes(let typed)): minutes = typed
      case .success(.range(let from, let to, _)):
        if let read = read(from, to, zone: zone) {
          span = read
          minutes = Int(read.duration / 60)
        } else {
          refusal = .unreadable
        }
      }
    }
    func refused(_ reason: AddTimeRefusal) -> Check {
      Check(
        refusal: reason, facts: facts, subject: subject, span: span, minutes: minutes,
        command: nil)
    }
    guard named else { return refused(.noActivity) }
    if let refusal { return refused(refusal) }
    guard let subject else { return refused(.unknownLine) }
    if case .line(let id) = subject, !context.lines.contains(where: { $0.id == id }) {
      return refused(.unknownLine)
    }
    var entries: [Identified<TimeEntry>] = []
    do throws(TimeEntryProblem) {
      if let span {
        guard span.end <= now else { return refused(.inTheFuture) }
        let parts: [(day: LocalDay, clock: ClockSpan, minutes: Int)] =
          kept == nil
          ? TimeLogClock.days(of: span, in: zone).map { part in
            (
              part.day, ClockSpan(start: part.span.start, end: part.span.end, timeZone: zone),
              Int(part.span.duration / 60)
            )
          }
          : item.rows.compactMap { row in
            row.value.clock.map { (row.value.day, $0, row.value.minutes) }
          }
        for (index, part) in parts.enumerated() {
          let entry = try TimeEntry.validated(
            day: part.day, clock: part.clock, minutes: part.minutes, subject: subject,
            source: item.first.source, edited: true, activity: activity)
          entries.append(Identified(entry, id: index == 0 ? entryID : nextDayEntryID))
        }
        if parts.count == 2 {
          facts.append(.splitsAtMidnight(before: parts[0].minutes, after: parts[1].minutes))
        }
        if let storedStart = item.span?.start,
          let was = LocalDay(containing: storedStart, timeZone: zone),
          let now = LocalDay(containing: span.start, timeZone: zone), now != was
        {
          facts.append(.onDay(now))
        }
        let own = Set(item.rows.map(\.id))
        let others = context.stored.compactMap { row -> (DateInterval, TimeSubject)? in
          guard !own.contains(row.id), row.value.source.side != .derived,
            let clock = row.value.clock
          else { return nil }
          return (DateInterval(start: clock.start, end: clock.end), row.value.subject)
        }
        if let overlap = AddTimeOverlap.largest(of: span, subject: subject, among: others) {
          facts.append(.overlap(overlap))
        }
      } else if let minutes {
        let day = item.first.day
        if let today = LocalDay(containing: now, timeZone: zone), day > today {
          return refused(.inTheFuture)
        }
        entries = [
          Identified(
            try TimeEntry.validated(
              day: day, clock: nil, minutes: minutes, subject: subject, source: item.first.source,
              edited: true, activity: activity), id: entryID)
        ]
      }
    } catch {
      return refused(AddTimeDraft.refusal(error))
    }
    let command = try? LogEntries(
      id: commandID, entries: entries, boundaries: [], replacing: item.rows)
    return Check(
      refusal: nil, facts: facts, subject: subject, span: span, minutes: minutes, command: command)
  }

  /// The instants of a typed range by F1's rule.
  private func read(_ from: ClockTime, _ to: ClockTime, zone: TimeZone) -> DateInterval? {
    let storedStart = item.span?.start
    let day = storedStart.flatMap { LocalDay(containing: $0, timeZone: zone) } ?? item.first.day
    let early = storedStart.flatMap { ClockTime(of: $0, in: zone) }.map {
      $0.minuteOfDay < Self.earlyBefore
    }
    let neighbours =
      storedStart != nil
      && (item.first.subject == .lifeOps(.sleep) || item.rows.count == 2 || early == true)
    let days = [day] + (neighbours ? [day.previous, day.adding(days: 1)].compactMap { $0 } : [])
    let starts = days.compactMap { TypedTime.instant(from, on: $0, in: zone) }
    let start =
      storedStart.map { stored in
        starts.min { abs($0.timeIntervalSince(stored)) < abs($1.timeIntervalSince(stored)) }
      } ?? starts.first
    guard let start, let startDay = LocalDay(containing: start, timeZone: zone) else {
      return nil
    }
    let end =
      TypedTime.instant(to, on: startDay, in: zone, after: start)
      ?? startDay.adding(days: 1).flatMap { TypedTime.instant(to, on: $0, in: zone, after: start) }
    return end.map { DateInterval(start: start, end: $0) }
  }

  /// Deleting the item, with a new command id: nil for the phone's, the workbook's and any other
  /// source's, which the list never touches.
  public static func delete(_ item: DayListItem) -> LogEntries? {
    guard item.use != .readOnly else { return nil }
    return try? LogEntries(id: .generate(), entries: [], boundaries: [], replacing: item.rows)
  }
}
