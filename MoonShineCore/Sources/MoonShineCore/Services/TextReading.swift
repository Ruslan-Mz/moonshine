import Foundation

public typealias TextRowID = EntityID<TextRow>

/// What the reading reads besides the text and the reply.
public struct TextReadingContext: Sendable, Redacted {
  /// The workspace's: days are read in it.
  public let zone: TimeZone
  public let lines: LinesRead
  /// aTimeLogger's name lookup with its read state, and history; no other names file (owner,
  /// 2026-12-24).
  public let activities: ActivityLines
  /// Life ops category names by key, as the workspace names them.
  public let categoryNames: [LifeCategoryKey: String]
  /// The stored time of the days the window has read, each with its read state; rows are compared
  /// with their blocks (LT4a). No default: a caller that has none says so (owner, 2026-12-26).
  public let stored: [AddTimeDay]

  public init(
    zone: TimeZone, lines: LinesRead, activities: ActivityLines,
    categoryNames: [LifeCategoryKey: String] = [:], stored: [AddTimeDay]
  ) {
    self.zone = zone
    self.lines = lines
    self.activities = activities
    self.categoryNames = categoryNames
    self.stored = stored
  }
}

/// One row of the reading: an activity, the derived Sleep, a wake or a bed.
public struct TextRow: Hashable, Sendable, Redacted {
  public enum Kind: Hashable, Sendable {
    case activity, sleep, wake, bed
  }

  public let id: TextRowID
  public let kind: Kind
  /// Its item in the reply; nil for the derived Sleep.
  public let item: Int?
  /// Where its spans are, parallel to `ExtractedItem.spans`.
  public let spans: [SpanLocation?]
  public let day: LocalDay?
  public let span: DateInterval?
  /// A boundary's instant.
  public let at: Date?
  public let minutes: Int?
  public let subject: TimeSubject?
  /// The name an activity is stored with: the owner's words, or the name of his the model chose
  /// for them (`proposedName`); nil for every other row.
  public let activity: String?
  /// The model's candidates the owner picks from (`subjectAmbiguous`).
  public let candidates: [TimeSubject]
  public let problems: [TextRowProblem]
  public internal(set) var facts: [TextRowFact]
}

/// The text read at one moment: its day, its rows, and the command when nothing blocks.
public struct TextReadingCheck: Sendable, Redacted {
  /// D, the evening's day (spec LT1b).
  public let day: LocalDay?
  public let problems: [TextReadingProblem]
  public let rows: [TextRow]
  public let command: LogEntries?
  /// The days its timed rows touch: the window reads their stored time and rechecks (LT4a).
  public let days: Set<LocalDay>
  /// The days among `days` whose stored time was not given, or did not read in full: their rows
  /// were compared with nothing, and the window says so (owner, 2026-12-26).
  public let unchecked: Set<LocalDay>
}

/// Log by text's reading in Core (spec LT1b; plan revision 2 §4): the model's reply checked against
/// the owner's text, one or two days of rows, and the owner's corrections kept as state, which
/// `recheck` applies after reading. Ids are made with it and stay the same across rechecks, so
/// confirming twice stores once; they change only through `renewIDs()`, after ⌘Z (LT4a). A deleted
/// row's ids are never used again.
public struct TextReading: Hashable, Sendable, Redacted {
  /// The longest Sleep row derived (owner, 2026-12-22).
  public static let maxSleepMinutes = 14 * 60

  public let text: String
  public let extraction: Result<TextExtraction, ExtractionProblem>
  public private(set) var commandID: CommandID
  /// What the model was given: its candidates count only among these keys (plan revision 2 § 3.3).
  public let sent: SentToModel
  /// The capture the text came from, deleted with the command (§ 3.6).
  public private(set) var capture: CaptureID?
  private(set) var itemIDs: [RowIDs]
  /// Each wake's derived Sleep row's, parallel to `itemIDs` (PR #120 round 1, O5).
  private(set) var sleepIDs: [RowIDs]

  /// The owner's choice of D: replaces the text's.
  public var day: LocalDay?
  public private(set) var deleted: Set<TextRowID> = []
  public private(set) var pinned: [TextRowID: LocalDay] = [:]
  public private(set) var times: [TextRowID: String] = [:]
  public private(set) var picked: [TextRowID: TimeSubject] = [:]
  /// The owner's answers to `valuesDisagree`, by row and field (LT4a).
  public private(set) var settled: [TextRowID: [TextValueField: TextValueChoice]] = [:]
  /// The owner's bedtime-or-waking answers (LT4a).
  public private(set) var answered: [TextRowID: SpokenBoundary] = [:]
  /// The rows whose words the owner keeps over the name the model chose (question 40).
  public private(set) var wordsKept: Set<TextRowID> = []

  /// A kept reading opened again from its stored reply, with what was sent then, and no call
  /// (LT4a). Nil for a capture that was never read. A reply that no longer decodes is the
  /// reading's `extraction` problem; the text stays.
  public init?(kept capture: Capture) {
    guard let reply = capture.reply else { return nil }
    self.init(
      text: capture.text, extraction: TextExtraction.decode(reply.text), sent: reply.sent,
      capture: capture.id)
  }

  public init(
    text: String, extraction: Result<TextExtraction, ExtractionProblem>, sent: SentToModel,
    capture: CaptureID?
  ) {
    self.text = text
    self.extraction = extraction
    self.sent = sent
    self.capture = capture
    commandID = .generate()
    let count = (try? extraction.get().items.count) ?? 0
    itemIDs = (0..<count).map { _ in RowIDs() }
    sleepIDs = (0..<count).map { _ in RowIDs() }
  }

  public mutating func delete(_ id: TextRowID) { deleted.insert(id) }
  /// The day of a row without clock times; a row with them moves by its time.
  public mutating func pin(_ id: TextRowID, day: LocalDay) { pinned[id] = day }
  /// An activity's time as the add-time window reads it (`TypedTime.parse`); a wake's or bed's as
  /// one exact 24-hour clock time. A derived Sleep row's time is not edited: it follows the
  /// evening's last row, a bed or the wake (owner, PR #120 round 1).
  public mutating func edit(_ id: TextRowID, time: String) { times[id] = time }
  public mutating func pick(_ id: TextRowID, subject: TimeSubject) { picked[id] = subject }
  /// One of the two values a `valuesDisagree` offers; any other value changes nothing (LT4a, C2).
  public mutating func settle(_ id: TextRowID, _ field: TextValueField, to value: TextValueChoice) {
    settled[id, default: [:]][field] = value
  }
  /// Whether a wake's or bed's word says a bedtime or a waking, when code's table reads it
  /// otherwise or not at all (LT4a; owner, 2026-12-26).
  public mutating func answer(_ id: TextRowID, boundary: SpokenBoundary) { answered[id] = boundary }

  /// The entry is stored with the owner's own words, on the line the chosen name gave.
  public mutating func keepWords(_ id: TextRowID) { wordsKept.insert(id) }

  /// The capture the store holds for this text now, which the command deletes. It is another one
  /// than the reading's when a Read of the corrected text stored that text and brought no reply:
  /// the earlier rows stay, and confirming them leaves nothing to offer again (owner, 2027-01-01).
  public mutating func confirms(_ capture: CaptureID?) { self.capture = capture }

  /// New command, row and entry ids and no capture, so a list undone after ⌘Z can be stored again
  /// (LT2b's rule); every correction stays on its row (owner, 2026-12-26). Returns each row's new id by its old one.
  @discardableResult public mutating func renewIDs() -> [TextRowID: TextRowID] {
    let old = itemIDs + sleepIDs
    commandID = .generate()
    capture = nil
    itemIDs = itemIDs.map { _ in RowIDs() }
    sleepIDs = sleepIDs.map { _ in RowIDs() }
    let moved = Dictionary(
      uniqueKeysWithValues: zip(old, itemIDs + sleepIDs).map { ($0.row, $1.row) })
    func move<Value>(_ corrections: [TextRowID: Value]) -> [TextRowID: Value] {
      Dictionary(
        uniqueKeysWithValues: corrections.compactMap { id, value in moved[id].map { ($0, value) } })
    }
    deleted = Set(deleted.compactMap { moved[$0] })
    wordsKept = Set(wordsKept.compactMap { moved[$0] })
    pinned = move(pinned)
    times = move(times)
    picked = move(picked)
    settled = move(settled)
    answered = move(answered)
    return moved
  }

  struct RowIDs: Hashable, Sendable {
    let row: TextRowID = .generate()
    let entry: TimeEntryID = .generate()
    let nextDay: TimeEntryID = .generate()
    let boundary: DayBoundaryID = .generate()
  }

  public func recheck(_ context: TextReadingContext, now: Date) -> TextReadingCheck {
    let extraction: TextExtraction
    switch self.extraction {
    case .failure(let problem): return Self.refused(.extraction(problem))
    case .success(let read): extraction = read
    }
    if let problem = TextExtraction.checkText(text) { return Self.refused(.extraction(problem)) }
    var walk = Walk(reading: self, extraction: extraction, context: context, now: now)
    walk.run()
    return walk.result()
  }

  private static func refused(_ problem: TextReadingProblem) -> TextReadingCheck {
    TextReadingCheck(
      day: nil, problems: [problem], rows: [], command: nil, days: [], unchecked: [])
  }

  /// One row's values, before its time is resolved.
  struct Values: Redacted {
    var problems: [TextRowProblem] = []
    var facts: [TextRowFact] = []
    var timeProblems: [TextRowProblem] = []
    var timeFacts: [TextRowFact] = []
    var start: SpokenClock?
    var end: SpokenClock?
    var duration: Int?
    var at: SpokenClock?
    /// The part of the day the row's first clock took, its own or the text's (WD).
    var firstPart: DayPart?
    /// Code's half a part offered while the owner has not picked (WD-2).
    var offered: [TextValueField: ClockTime] = [:]
  }

  /// One row's place on the clock.
  struct Placed: Redacted {
    var span: DateInterval?
    var minutes: Int?
    var problems: [TextRowProblem] = []
    var facts: [TextRowFact] = []
  }

  /// The reading's pass over the items, in the order the text says them.
  struct Walk: Redacted {
    let reading: TextReading
    let extraction: TextExtraction
    let context: TextReadingContext
    let now: Date
    var zone: TimeZone { context.zone }

    var problems: [TextReadingProblem] = []
    var rows: [TextRow] = []
    var entries: [Identified<TimeEntry>] = []
    var boundaries: [Identified<DayBoundary>] = []
    var day: LocalDay?
    var today: LocalDay?
    /// Boundaries by their row, until `nights` decides which stay.
    var pending: [Int: Identified<DayBoundary>] = [:]
    var stretches: [Stretch] = []
    /// The wakes a dropped «встал» follows, by item (PR #120 round 2, C).
    var risen = Set<Int>()
    var night: Night?

    /// The night of a named day before today, read from the text's first item that says a clock,
    /// deleted or corrected or not; it runs into the next morning (owner, PR #143; WD-2).
    struct Night: Redacted {
      /// The named day, D.
      let named: LocalDay
      /// The item, in the chain's order.
      let item: Int
      /// Where the night's row stands, judged on the start the owner typed, else on the spoken
      /// clock: the morning after `named` for a clock before 06:00.
      let stands: LocalDay
      /// Where the text puts the night, judged on the spoken clock: the rows after the night's row
      /// count from here, whatever the owner does to that row (owner, PR #147 round 1).
      let follows: LocalDay
      /// The spoken clock's instant on `follows`, where the rows after it go on from; none in an
      /// hour the zone skips.
      let start: Date?
      let assumed: Bool
      /// Judged on the half the part offers, not yet picked: the row says nothing (owner, WD-2).
      let waiting: Bool
      var onMorning: Bool { stands != named }
      var followsOnMorning: Bool { follows != named }
    }

    /// A stretch of sleep: its start S, its wake's instant, and the rows of its wake and of the
    /// beds since the wake before.
    struct Stretch: Redacted {
      let start: Date?
      let at: Date
      let wake: Int
      let beds: [Int]
    }

    init(reading: TextReading, extraction: TextExtraction, context: TextReadingContext, now: Date) {
      self.reading = reading
      self.extraction = extraction
      self.context = context
      self.now = now
    }

    mutating func run() {
      if context.activities.mappingUnreadable { problems.append(.mappingUnreadable) }
      if case .unreadable = context.lines { problems.append(.linesUnreadable) }
      guard let today = LocalDay(containing: now, timeZone: zone) else {
        problems.append(.dayUnread)
        return
      }
      // A wake or bed the owner answered is the kind he said, from here on (LT4a).
      let items = extraction.items.enumerated().map { index, item -> ExtractedItem in
        guard let kind = reading.answered[reading.itemIDs[index].row] else { return item }
        switch item {
        case .activity: return item
        case .wake(let word, let at), .bed(let word, let at):
          return kind == .wake ? .wake(word: word, at: at) : .bed(word: word, at: at)
        }
      }
      // A «встал» after a «проснулся» with no bed between them is no second boundary: dropped
      // before any check. Only a wake or bed the owner kept, whose word is in the text and in
      // code's table, counts (PR #120 round 1).
      var woke: Int?
      var dropped = Set<Int>()
      for index in items.indices {
        let word: String
        switch items[index] {
        case .activity: continue
        case .wake(let said, _), .bed(let said, _): word = said
        }
        if case .wake = items[index], SpokenReaders.isRise(word) {
          if let woke {
            dropped.insert(index)
            risen.insert(woke)
          }
          continue
        }
        let answer = reading.answered[reading.itemIDs[index].row]
        guard !reading.deleted.contains(reading.itemIDs[index].row),
          inText(word) || (answer != nil && word.isEmpty),
          let said = answer ?? SpokenReaders.boundary(word)
        else { continue }
        woke = said == .wake ? index : nil
      }
      let kept = items.indices.filter { !dropped.contains($0) }
      let located = TextSpans.locate(kept.map { items[$0].spans }, in: reading.text)
      // The text's day span where the text says it: a part of the day alone is no day (WD).
      let daySpan = extraction.day.flatMap { inText($0.span) ? $0.span : nil }
      let alone = daySpan.flatMap(SpokenReaders.partOnly)
      let said = firstSaid(items: items, kept: kept)
      let dayPart = textPart(
        daySpan, alone: alone, said: said, items: items, kept: kept, located: located)
      var values = zip(kept, located).map { index, place in
        let row = reading.itemIDs[index].row
        return Self.values(
          items[index], place, settled: reading.settled[row] ?? [:],
          answered: reading.answered[row] != nil,
          textPart: index == dayPart?.item ? dayPart?.part : nil)
      }
      // A wake's or bed's time the owner corrected: one exact clock time, before D is chosen, so
      // D, the chain and Sleep follow it. Word problems stay (PR #120 round 1, O4).
      for (k, index) in kept.enumerated() {
        if case .activity = items[index] { continue }
        guard let text = reading.times[reading.itemIDs[index].row] else { continue }
        values[k].problems.removeAll { $0 == .boundaryWithoutTime }
        values[k].timeProblems = []
        values[k].timeFacts = [.edited]
        values[k].at = TypedTime.clock(text.trimmingCharacters(in: .whitespaces)).map {
          SpokenClock($0)
        }
        if values[k].at == nil { values[k].blockTime(.valueUnread) }
      }
      let given = reading.day ?? (alone == nil ? textDay(today: today) : nil)
      // A deleted row's typed time is gone with it (PR #147 round 1).
      let typed = said.flatMap { k -> String? in
        let row = reading.itemIDs[kept[k]].row
        return reading.deleted.contains(row) ? nil : reading.times[row]
      }
      night = Self.night(
        given: given, today: today, said: said, items: items, kept: kept, values: values,
        typed: typed, now: now, zone: zone)
      // D and the first clock time's instant (spec LT1b, "One text spans two days" and "An open
      // first clock time"), among the rows the owner kept; in the night, the night's item, kept or
      // not (WD-2).
      var first = values.indices.first {
        values[$0].firstClock != nil && !reading.deleted.contains(reading.itemIDs[kept[$0]].row)
      }
      var firstInstant: Date?
      if let night {
        first = night.item
        day = night.named
        firstInstant = night.start
        if night.assumed { values[night.item].timeFacts.append(.halfAssumed) }
      } else if let first, let clock = values[first].firstClock {
        if let resolved = Self.first(clock, given: given, today: today, now: now, zone: zone) {
          day = resolved.day
          firstInstant = resolved.instant
          if resolved.assumed { values[first].timeFacts.append(.halfAssumed) }
        } else {
          values[first].blockTime(.clockNotOnDay)
        }
      }
      if day == nil { day = given ?? AddTimeDraft.defaultDay(now: now, zone: zone) }
      self.today = today
      guard let day else { return }
      chain(
        items: kept.map { items[$0] }, indices: kept, located: located, values: values,
        first: first, firstInstant: firstInstant, day: day, today: today)
      nights()
    }

    /// The day the text names, read by code; a span code cannot read blocks (owner, 2026-12-22).
    private mutating func textDay(today: LocalDay) -> LocalDay? {
      guard let spoken = extraction.day else { return nil }
      let place = TextSpans.locate([[spoken.span]], in: reading.text).first?.spans.first
      guard case .found = place, let read = SpokenReaders.read(spoken, today: today).value else {
        problems.append(.dayUnread)
        return nil
      }
      return read
    }

    /// The item the text's day span gives its part to, alone or beside a day, and never a problem
    /// (WD): the first kept item that says a clock, when it is an activity and the span stands
    /// before that clock; a wake's and a bed's clock take no part (owner, 2027-01-01). Deleted or
    /// not, so deleting it gives the part to no other row, whose pick it would undo (PR #143
    /// round 1).
    private func textPart(
      _ span: String?, alone: DayPart?, said: Int?, items: [ExtractedItem], kept: [Int],
      located: [LocatedItem]
    ) -> (item: Int, part: DayPart)? {
      guard let span, let part = alone ?? SpokenReaders.part(span), let k = said,
        case .activity(let activity) = items[kept[k]],
        case .found(let day)? = TextSpans.locate([[span]], in: reading.text).first?.spans.first,
        case .found(let clock)? = located[k].spans[activity.start != nil ? 3 : 4],
        day.scalars.upperBound <= clock.scalars.lowerBound
      else { return nil }
      return (kept[k], part)
    }

    /// The first kept item that says a clock, deleted or not; a wake's or bed's typed time counts.
    private func firstSaid(items: [ExtractedItem], kept: [Int]) -> Int? {
      kept.indices.first { k in
        let ids = reading.itemIDs[kept[k]]
        switch items[kept[k]] {
        case .activity(let activity): return activity.start != nil || activity.end != nil
        case .wake(_, let at), .bed(_, let at): return at != nil || reading.times[ids.row] != nil
        }
      }
    }

    /// The night, when the first item that says a clock is an activity whose part is the night, on
    /// a named day before today. Judged on the start the owner typed, else on the clock the part
    /// settled, or offers while he has not picked: its start when it says one, else its end. None
    /// when neither is there; a clock in an hour the zone skips has no start (owner, WD-2; PR #147
    /// round 1).
    static func night(
      given: LocalDay?, today: LocalDay, said: Int?, items: [ExtractedItem], kept: [Int],
      values: [Values], typed: String?, now: Date, zone: TimeZone
    ) -> Night? {
      guard let named = given, named < today, let k = said,
        case .activity(let activity) = items[kept[k]], values[k].firstPart == .night
      else { return nil }
      var typedStart: ClockTime?
      if let typed,
        case .success(.range(let start, _, false)) = TypedTime.parse(
          typed, ghost: nil, nextDayEnd: TypedTime.latestNextDayEnd)
      {
        typedStart = start
      }
      let field: TextValueField = activity.start != nil ? .start : .end
      let settled = field == .start ? values[k].start : values[k].end
      let offered = values[k].offered[field].map { SpokenClock($0) }
      guard let clock = settled ?? offered ?? typedStart.map({ SpokenClock($0) }) else {
        return nil
      }
      let morning = named.adding(days: 1) ?? named
      let follows = clock.time.hour < 6 ? morning : named
      let stands = typedStart.map { $0.hour < 6 ? morning : named } ?? follows
      let resolved = first(clock, given: follows, today: today, now: now, zone: zone)
      return Night(
        named: named, item: k, stands: stands, follows: follows, start: resolved?.instant,
        assumed: resolved?.assumed ?? false,
        waiting: settled == nil && offered != nil && typed == nil)
    }

    private func inText(_ span: String) -> Bool {
      guard !span.isEmpty,
        case .found? = TextSpans.locate([[span]], in: reading.text).first?.spans.first
      else { return false }
      return true
    }

    /// The first clock time's instant (spec LT1b, "An open first clock time"). A clock not open, or settled by a marker or
    /// a part of the day, is on the given day, else on the latest day it is not after now. An open
    /// one takes, with no day given, the latest instant not after now among both halves; with a
    /// day, the later half on it not after now, else the later half.
    static func first(
      _ clock: SpokenClock, given: LocalDay?, today: LocalDay, now: Date, zone: TimeZone
    ) -> (day: LocalDay, instant: Date, assumed: Bool)? {
      let days = given.map { [$0] } ?? [today, today.previous].compactMap { $0 }
      let instants = days.flatMap { day in
        clock.halves.compactMap { half in WallTime.on(half, day: day, in: zone).map { (day, $0) } }
      }
      let past = instants.filter { $0.1 <= now }
      let pick =
        given == nil
        ? past.max { $0.1 < $1.1 } : (past.max { $0.1 < $1.1 } ?? instants.max { $0.1 < $1.1 })
      return pick.map { ($0.0, $0.1, clock.twelveHour) }
    }
  }
}

extension TextReading.Values {
  /// The first clock time the item says.
  var firstClock: SpokenClock? { start ?? end ?? at }
}
