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

  public init(
    zone: TimeZone, lines: LinesRead, activities: ActivityLines,
    categoryNames: [LifeCategoryKey: String] = [:]
  ) {
    self.zone = zone
    self.lines = lines
    self.activities = activities
    self.categoryNames = categoryNames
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
}

/// Log by text's reading in Core (spec LT1b; plan revision 2 §4): the model's reply checked against
/// the owner's text, one or two days of rows, and the owner's corrections kept as state, which
/// `recheck` applies after reading. Ids are made with it and never change, so confirming twice
/// stores once; a deleted row's ids are never used again.
public struct TextReading: Hashable, Sendable, Redacted {
  /// The longest Sleep row derived (owner, 2026-12-22).
  public static let maxSleepMinutes = 14 * 60

  public let text: String
  public let extraction: Result<TextExtraction, ExtractionProblem>
  public let commandID: CommandID
  /// What the model was given: its candidates count only among these keys (plan revision 2 § 3.3).
  public let sent: SentToModel
  /// The capture the text came from, deleted with the command (§ 3.6).
  public let capture: CaptureID?
  let itemIDs: [RowIDs]
  /// Each wake's derived Sleep row's, parallel to `itemIDs` (PR #120 round 1, O5).
  let sleepIDs: [RowIDs]

  /// The owner's choice of D: replaces the text's.
  public var day: LocalDay?
  public private(set) var deleted: Set<TextRowID> = []
  public private(set) var pinned: [TextRowID: LocalDay] = [:]
  public private(set) var times: [TextRowID: String] = [:]
  public private(set) var picked: [TextRowID: TimeSubject] = [:]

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
    TextReadingCheck(day: nil, problems: [problem], rows: [], command: nil)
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
      let items = extraction.items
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
        guard !reading.deleted.contains(reading.itemIDs[index].row), inText(word),
          let said = SpokenReaders.boundary(word)
        else { continue }
        woke = said == .wake ? index : nil
      }
      let kept = items.indices.filter { !dropped.contains($0) }
      let located = TextSpans.locate(kept.map { items[$0].spans }, in: reading.text)
      var values = zip(kept, located).map { index, place in
        Self.values(items[index], place)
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
      let given = reading.day ?? textDay(today: today)
      // D and the first clock time's instant (spec LT1b, "One text spans two days" and "An open
      // first clock time"), among the rows the owner kept.
      let first = values.indices.first {
        values[$0].firstClock != nil && !reading.deleted.contains(reading.itemIDs[kept[$0]].row)
      }
      var firstInstant: Date?
      if let first, let clock = values[first].firstClock {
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
