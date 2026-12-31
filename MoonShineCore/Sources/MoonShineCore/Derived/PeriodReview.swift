import Foundation

/// The period a review looks back on (R1, `design/screens/quarterly-review.md`): a quarter now;
/// the year mode (R1-Y) builds `.year`.
public enum ReviewPeriod: Hashable, Sendable {
  case quarter(year: Int, quarter: Int)
  case year(Int)

  /// `YYYY-Qn` or `YYYY`, the vault reader's period key, so `carried_to` matches as written.
  public init?(key: String) {
    let bytes = Array(key.utf8)
    let digit = UInt8(ascii: "0")...UInt8(ascii: "9")
    guard bytes.count >= 4, bytes[..<4].allSatisfy(digit.contains), let year = Int(key.prefix(4))
    else { return nil }
    switch bytes.count {
    case 4: self = .year(year)
    case 7 where bytes[4] == UInt8(ascii: "-") && bytes[5] == UInt8(ascii: "Q"):
      guard (UInt8(ascii: "1")...UInt8(ascii: "4")).contains(bytes[6]) else { return nil }
      self = .quarter(year: year, quarter: Int(bytes[6] - digit.lowerBound))
    default: return nil
    }
  }

  public var key: String {
    switch self {
    case .quarter(let year, let quarter): String(format: "%04d-Q%d", year, quarter)
    case .year(let year): String(format: "%04d", year)
    }
  }

  public var year: Int {
    switch self {
    case .quarter(let year, _), .year(let year): year
    }
  }

  public var previous: ReviewPeriod {
    switch self {
    case .quarter(let year, let quarter):
      quarter == 1
        ? .quarter(year: year - 1, quarter: 4) : .quarter(year: year, quarter: quarter - 1)
    case .year(let year): .year(year - 1)
    }
  }

  public var next: ReviewPeriod {
    switch self {
    case .quarter(let year, let quarter):
      quarter == 4
        ? .quarter(year: year + 1, quarter: 1) : .quarter(year: year, quarter: quarter + 1)
    case .year(let year): .year(year + 1)
    }
  }

  /// Its first and its last calendar day; nil outside year 1…9999 and for a quarter outside
  /// 1…4, which no reader builds.
  public var days: ClosedRange<LocalDay>? {
    var (first, last) = (1, 12)
    if case .quarter(_, let quarter) = self {
      guard (1...4).contains(quarter) else { return nil }
      (first, last) = ((quarter - 1) * 3 + 1, quarter * 3)
    }
    guard let start = LocalDay(year: year, month: first, day: 1),
      let end = CalendarMonth(year: year, month: last)?.days.last
    else { return nil }
    return start...end
  }

  /// The last quarter of `year` whose last day is before `today`; nil while none has ended
  /// (`year-review.md` § 2, Avg / week · Q<n>; A2): tied to the year shown, never the year before.
  public static func lastEndedQuarter(of year: Int, today: LocalDay) -> ReviewPeriod? {
    (1...4).reversed().map { ReviewPeriod.quarter(year: year, quarter: $0) }
      .first { $0.days.map { $0.upperBound < today } ?? false }
  }

  /// From its first day's start to the next period's, in the calendar's zone.
  public func horizon(_ calendar: Calendar) -> Horizon? {
    guard let days, let start = days.lowerBound.interval(in: calendar.timeZone)?.start else {
      return nil
    }
    let scale: Scale = if case .quarter = self { .quarter } else { .year }
    return Horizon.containing(start, scale: scale, calendar: calendar)
  }

  /// Every ISO week that meets it, in order, each with its days inside it: a boundary week
  /// shared with the period before or after is partial.
  public func weeks(_ calendar: Calendar) -> [ReviewWeek] {
    guard let days else { return [] }
    var weeks: [ReviewWeek] = []
    var day: LocalDay? = days.lowerBound
    while let current = day, current <= days.upperBound {
      if let start = current.interval(in: calendar.timeZone)?.start {
        let week = ISOWeek(containing: start, calendar: calendar)
        if let last = weeks.last, last.week == week {
          weeks[weeks.count - 1] = ReviewWeek(week: week, days: last.days + 1)
        } else {
          weeks.append(ReviewWeek(week: week, days: 1))
        }
      }
      day = current.adding(days: 1)
    }
    return weeks
  }

  public static func quarter(containing date: Date, calendar: Calendar) -> ReviewPeriod {
    let parts = calendar.dateComponents([.year, .month], from: date)
    return .quarter(year: parts.year ?? 0, quarter: ((parts.month ?? 1) - 1) / 3 + 1)
  }

  /// The days before its end in which Today offers the running quarter's review (Q7).
  public static let reviewWindowDays = 21

  /// The days from a quarter's start in which Today offers the previous quarter's review (Q7),
  /// and in which the previous one is the default.
  public static let inviteAfterStartDays = 14

  /// A quarter's first day in review: `reviewWindowDays` before its exclusive end, the day
  /// Today's invite starts from (11 Dec for Q4, 11 Mar for Q1); nil for a year (U-16).
  public var reviewFrom: LocalDay? {
    guard case .quarter = self else { return nil }
    return next.days?.lowerBound.adding(days: -Self.reviewWindowDays)
  }

  /// A quarter that holds `today` before its `reviewFrom`: the review says where it goes and
  /// asks for nothing (U-16). An ended quarter and a year are in review.
  public func isUnderWay(today: LocalDay) -> Bool {
    guard let days, let from = reviewFrom else { return false }
    return days.lowerBound <= today && today < from
  }

  /// The previous quarter in the current one's first 14 days, else the current one (owner,
  /// 2026-12-26, U-13: the review is also a view of where the quarter goes; it replaces "the
  /// current one only in its last 21 days" of 2026-12-13).
  public static func defaultQuarter(now: Date, calendar: Calendar) -> ReviewPeriod {
    let current = quarter(containing: now, calendar: calendar)
    return isInFirstDays(of: current, now: now, calendar: calendar) ? current.previous : current
  }

  /// Today is within the quarter's first 14 days.
  private static func isInFirstDays(of quarter: ReviewPeriod, now: Date, calendar: Calendar)
    -> Bool
  {
    guard let today = LocalDay(containing: now, timeZone: calendar.timeZone),
      let start = quarter.days?.lowerBound
    else { return false }
    return start.days(to: today) < inviteAfterStartDays
  }

  /// The quarter Today offers to review (owner, 2026-12-13, Q7): the previous one in the
  /// current quarter's first 14 days, the current one once it ends within 21, measured from
  /// today to its exclusive end (11 Dec is the first day of Q4's); nil in between, though the
  /// current one is the default there (U-13), and when the stepper's `bounds` would not reach it.
  public static func invite(
    now: Date, calendar: Calendar, bounds: ClosedRange<ReviewPeriod>
  ) -> ReviewPeriod? {
    let current = quarter(containing: now, calendar: calendar)
    var invited: ReviewPeriod? = nil
    if isInFirstDays(of: current, now: now, calendar: calendar) {
      invited = current.previous
    } else if let today = LocalDay(containing: now, timeZone: calendar.timeZone),
      let end = current.next.days?.lowerBound, today.days(to: end) <= reviewWindowDays
    {
      invited = current
    }
    return invited.flatMap { bounds.contains($0) ? $0 : nil }
  }
}

extension ReviewPeriod {
  /// The year reviewed by default (R1-Y): the previous one in January, else the current one
  /// (`design/screens/year-review.md` § Mode and period).
  public static func defaultYear(now: Date, calendar: Calendar) -> Int {
    let parts = calendar.dateComponents([.year, .month], from: now)
    let year = parts.year ?? 0
    return parts.month == 1 ? year - 1 : year
  }

  /// The ISO weeks of the ISO year `year`: the week number of 28 December, always its last.
  public static func isoWeekCount(year: Int, calendar: Calendar) -> Int? {
    guard let date = calendar.date(from: DateComponents(year: year, month: 12, day: 28, hour: 12))
    else { return nil }
    return ISOWeek(containing: date, calendar: calendar).week
  }
}

/// A quarter step of a year artifact (R1-Y): one quarter artifact that serves it, or one carry
/// drawn once over the quarters it appears in, with its last appearance.
public struct YearStep: Hashable, Sendable {
  public enum Outcome: Hashable, Sendable {
    case done
    case carried(to: String)
    case dropped
    /// Anything else in a quarter that has ended.
    case toDecide
    /// Anything else in a quarter that has not ended (owner, 2026-12-13, Q10; C4).
    case inFocus
  }

  /// The last appearance.
  public let artifact: Artifact
  /// The first and last quarter it appears in, 1…4.
  public let first: Int
  public let last: Int
  public let outcome: Outcome
}

/// A year artifact with its steps, in quarter and source order.
public struct YearArtifact: Hashable, Sendable {
  public let artifact: Artifact
  /// The artifact's first line.
  public let line: Line?
  public let steps: [YearStep]
}

public struct YearReview: Sendable {
  public let year: Int
  public let note: NoteRef?
  public let nextNote: NoteRef?
  public let artifacts: [YearArtifact]
}

extension Overview {
  /// The review of `year`, read from the store only.
  public func yearReview(of year: Int) -> YearReview {
    let reviewed = note(for: .year(year))
    let today = LocalDay(containing: now, timeZone: workspace.timeZone)
    var appearances: [(quarter: Int, artifact: Artifact)] = []
    for quarter in 1...4 {
      guard let note = note(for: .quarter(year: year, quarter: quarter)) else { continue }
      appearances += artifacts(in: note).map { (quarter, $0) }
    }
    let rows = (reviewed.map(artifacts(in:)) ?? []).map { item in
      // A carry is drawn once (contract §2.2): the same key continues a step only where the
      // step's last appearance has `carried_to` naming this quarter; a key used again without
      // a carry is a step of its own (PR #102 round 1).
      var chains: [(first: Int, last: Int, artifact: Artifact)] = []
      var open: [String: Int] = [:]
      for (quarter, artifact) in appearances where artifact.serves == item.key {
        let here = ReviewPeriod.quarter(year: year, quarter: quarter).key
        if let index = open[artifact.key], chains[index].artifact.carriedTo == here {
          chains[index] = (chains[index].first, quarter, artifact)
        } else {
          open[artifact.key] = chains.count
          chains.append((quarter, quarter, artifact))
        }
      }
      let steps = chains.map { chain in
        YearStep(
          artifact: chain.artifact, first: chain.first, last: chain.last,
          outcome: stepOutcome(
            chain.artifact, ended: Self.ended(.quarter(year: year, quarter: chain.last), today)))
      }
      let line = item.lineIDs.first.flatMap { id in workspace.lines.first { $0.id == id } }
      return YearArtifact(artifact: item, line: line, steps: steps)
    }
    return YearReview(
      year: year, note: reviewed, nextNote: note(for: .year(year + 1)), artifacts: rows)
  }

  /// From the year of the earliest year note or of `knownSince`, whichever is earlier, to the
  /// current year, always holding the default year.
  public var reviewableYears: ClosedRange<Int> {
    let current = calendar.component(.year, from: now)
    let starts =
      workspace.notes.compactMap { note in
        note.type == "year_artifacts" && note.period?.scale == .year ? note.period?.start : nil
      } + [knownSince].compactMap { $0 }
    let first = starts.min().map { calendar.component(.year, from: $0) } ?? current
    let lower = Swift.min(first, ReviewPeriod.defaultYear(now: now, calendar: calendar), current)
    return lower...current
  }

  /// A period has ended once its last day is before today.
  private static func ended(_ period: ReviewPeriod, _ today: LocalDay?) -> Bool {
    guard let end = period.days?.upperBound, let today else { return false }
    return end < today
  }

  private func stepOutcome(_ artifact: Artifact, ended: Bool) -> YearStep.Outcome {
    switch Self.outcome(of: artifact) {
    case .done: .done
    case .carried(let key): .carried(to: key)
    case .dropped: .dropped
    case .toDecide, .inFocus: ended ? .toDecide : .inFocus
    }
  }
}

/// A problem of the next year's notes the setup names (R1-Yc; `year-review.md` § 3, question 4),
/// in the note where it is fixed. Values only where the store keeps them: a stored problem holds
/// a path and a line, never a value from the note.
public enum NoteProblem: Hashable, Sendable {
  /// The last read rejected this stored note whole: what is shown was read before (owner,
  /// 2026-12-17, PR #106 round 1).
  case notRead
  /// The same artifact id more than once, at the lines the reader reported (owner, 2026-12-17).
  case duplicateID(lines: [Int])
  /// A quarter artifact's `serves`, as written, names no artifact of the year note.
  case unresolvedServes(String)
  /// A `focus[].artifact` names no year artifact; only its line is stored (owner, 2026-12-17).
  case unresolvedFocus(line: Int?)
  /// An artifact names a line the budget note does not have.
  case unknownLine(LineKey)
}

/// One of the year review's "Questions for this review" (`year-review.md` § 3).
public struct YearQuestion: Hashable, Sendable {
  public enum Kind: Hashable, Sendable {
    /// (1) A year artifact neither done, dropped nor carried to the next year (owner,
    /// 2026-12-17: a dropped one is already decided).
    case notCarried(Artifact)
    /// (2) A line with a weekly budget and no hours in the year's Q4, by the quarterly rule.
    case noHours(Line)
    /// (3) The Active tier above `active_lines.max`.
    case tooManyActive(ActiveAbove)
    /// (4) A problem of the next year note or of its Q1 note.
    case problem(NoteProblem, in: NoteRef)
  }

  public let kind: Kind
  /// The note the question is answered in; nil when it is not known (no budget note).
  public let note: NoteID?
}

/// The next year's setup (R1-Yc): today's tiers, the next year note's artifacts, the questions.
public struct YearSetup: Sendable {
  public let note: NoteRef?
  /// With no next year note, the vault paths of the whole notes the last read rejected, once
  /// each: any of them may be it (C3; owner, 2026-12-17). Empty with a next year note.
  public let rejected: [String]
  public let tiers: [SetupTier]
  public let artifacts: [Artifact]
  public let questions: [YearQuestion]
}

extension Overview {
  /// The setup of the year after `year`, read from the store only. Tiers, active lines and the
  /// no-hours rule are the quarterly review's of `year`'s Q4, so both screens ask alike.
  public func yearSetup(of year: Int) -> YearSetup {
    let q4 = review(of: .quarter(year: year, quarter: 4))
    let reviewed = note(for: .year(year))
    let next = note(for: .year(year + 1))
    let nextArtifacts = next.map(artifacts(in:)) ?? []
    let nextKeys = Set(nextArtifacts.map(\.key))
    var questions = (reviewed.map(artifacts(in:)) ?? []).filter {
      $0.status != .done && $0.status != .dropped && $0.carriedTo == nil
        && !nextKeys.contains($0.key)
    }.map { YearQuestion(kind: .notCarried($0), note: reviewed?.id) }
    for question in q4.questions {
      if case .noHours(let line) = question.kind {
        questions.append(YearQuestion(kind: .noHours(line), note: question.note))
      }
    }
    if let above = q4.activeAbove {
      questions.append(YearQuestion(kind: .tooManyActive(above), note: workspace.budgetNoteID))
    }
    let firstQuarter = note(for: .quarter(year: year + 1, quarter: 1))
    for note in [next, firstQuarter].compactMap({ $0 }) {
      questions += problems(in: note, yearKeys: nextKeys).map {
        YearQuestion(kind: .problem($0, in: note), note: note.id)
      }
    }
    var rejected: [String] = []
    for issue in workspace.issues where next == nil {
      if case .vault(let path, _, let problem) = issue, Self.rejectsNote.contains(problem.kind),
        !rejected.contains(path)
      {
        rejected.append(path)
      }
    }
    return YearSetup(
      note: next, rejected: rejected, tiers: q4.setup, artifacts: nextArtifacts,
      questions: questions)
  }

  /// The kinds that reject a whole note, so its type and period are never known.
  private static let rejectsNote: Set<VaultProblem.Kind> = [
    .unreadable, .notUTF8, .frontmatterTooLarge, .malformedYAML, .yamlTooComplex, .yamlAnchor,
    .yamlDirective,
  ]

  /// Duplicate ids and focus links from the stored problems of this note's path; dangling
  /// `serves` from its stored artifacts, which keep the value; unknown lines from the problems
  /// whose artifact key this note holds and no other stored note does (A8; PR #106 round 1).
  /// First, when the last read rejected this stored note whole, that it was not read. One row
  /// per value.
  private func problems(in note: NoteRef, yearKeys: Set<String>) -> [NoteProblem] {
    let here = artifacts(in: note)
    let elsewhere = Set(workspace.artifacts.filter { $0.noteID != note.id }.map(\.key))
    var notRead = false
    // nil: no duplicate reported; a reported one without a line still makes the row.
    var duplicates: [Int]? = nil
    var focus: [NoteProblem] = []
    var unknown: [NoteProblem] = []
    // The reader reported a dangling `serves` in this note: only then are its stored values
    // named, as it checks nothing when the year list was not read (PR #106 round 1).
    var servesReported = false
    for issue in workspace.issues {
      switch issue {
      case .vault(let path, let line, let problem) where path == note.path:
        if Self.rejectsNote.contains(problem.kind) {
          notRead = true
        } else if problem.kind == .duplicateArtifactId {
          duplicates = (duplicates ?? []) + [line].compactMap { $0 }
        } else if problem.kind == .unresolvedArtifactLink, problem.key == "focus.artifact" {
          focus.append(.unresolvedFocus(line: line))
        } else if problem.kind == .unresolvedArtifactLink, problem.key == "artifacts.serves" {
          servesReported = true
        }
      case .unknownLineKey(let key, let artifact)
      where here.contains(where: { $0.key == artifact }) && !elsewhere.contains(artifact):
        if !unknown.contains(.unknownLine(key)) { unknown.append(.unknownLine(key)) }
      default: break
      }
    }
    var serves: [NoteProblem] = []
    if note.type == "quarter_focus", servesReported {
      for key in here.compactMap(\.serves) where !yearKeys.contains(key) {
        if !serves.contains(.unresolvedServes(key)) { serves.append(.unresolvedServes(key)) }
      }
    }
    let duplicate = duplicates.map { [NoteProblem.duplicateID(lines: $0.sorted())] } ?? []
    return (notRead ? [.notRead] : []) + duplicate + serves + focus + unknown
  }
}

extension ReviewPeriod: Comparable {
  /// By year, a year before its quarters.
  public static func < (lhs: ReviewPeriod, rhs: ReviewPeriod) -> Bool {
    func order(_ period: ReviewPeriod) -> (Int, Int) {
      switch period {
      case .quarter(let year, let quarter): (year, quarter)
      case .year(let year): (year, 0)
      }
    }
    return order(lhs) < order(rhs)
  }
}

/// An ISO week that meets a period, with how many of its days lie inside it.
public struct ReviewWeek: Hashable, Sendable {
  public let week: ISOWeek
  public let days: Int
  public var isPartial: Bool { days < 7 }

  public init(week: ISOWeek, days: Int) {
    self.week = week
    self.days = days
  }
}

/// What became of one artifact of the reviewed note, with one plain fact (design § Layout 1).
public struct ArtifactOutcome: Hashable, Sendable {
  public enum Outcome: Hashable, Sendable {
    case done
    /// `carried_to`, as written: a later period's key.
    case carried(to: String)
    case dropped
    /// Anything else, in a quarter that is in review (owner, 2026-12-13, Q10; U-16).
    case toDecide
    /// Anything else, in a quarter that is under way: the Year review's word (U-16, replacing
    /// Q10 there).
    case inFocus
  }

  public enum Evidence: Hashable, Sendable {
    case doneOn(LocalDay)
    /// The carry's period lists the same id under another title.
    case continuesAs(title: String, period: String)
    /// The carry's period lists the same id and title.
    case inNote(period: String)
    case notInNote(period: String)
    /// The carry's period has no note.
    case noNote(period: String)
    case lastActivity(LocalDay)
    case quietSince(LocalDay)
    /// The line is paused now; the store does not know since when.
    case paused
  }

  public let artifact: Artifact
  public let outcome: Outcome
  public let evidence: Evidence?
  /// The year artifact named by `serves`, in the year note of the same year.
  public let serves: Artifact?
  /// The artifact's first line.
  public let line: Line?
}

/// A tier of the setup (R1b): today's lines of one kind, in vault order, as the budget note says
/// now; the store keeps no earlier tiers.
public struct SetupTier: Hashable, Sendable {
  public let kind: LineTier.Kind
  public let lines: [Line]
}

/// The Active tier above the budget note's `active_lines.max` (owner, 2026-12-13, Q4).
public struct ActiveAbove: Hashable, Sendable {
  public let count: Int
  public let rule: ActiveLines

  public init(count: Int, rule: ActiveLines) {
    self.count = count
    self.rule = rule
  }
}

/// An artifact of the next period's note, for the setup.
public struct NextArtifact: Hashable, Sendable {
  public let artifact: Artifact
  /// The year artifact named by `serves`, in the year note of the next period's year.
  public let serves: Artifact?
  /// The reviewed period's key when its note carried an artifact of this key here.
  public let carriedFrom: String?
}

/// One of "Questions for this review" (owner, 2026-12-13, Q5; 2026-12-14, R1b decisions).
public struct ReviewQuestion: Hashable, Sendable {
  public enum Kind: Hashable, Sendable {
    /// (a) A `to decide` artifact: carry, reshape or drop?
    case decide(Artifact)
    /// (b) The Active tier above `max`.
    case tooManyActive(ActiveAbove)
    /// (c) A priority year artifact, neither done nor dropped, that no artifact of `next` serves.
    case yearStep(Artifact, next: ReviewPeriod)
    /// (d) The weekly budgets for `next`.
    case budgets(next: ReviewPeriod)
    /// (e) A line with a weekly budget and no hours in the reviewed period.
    case noHours(Line)
  }

  public let kind: Kind
  /// The note the question is answered in; nil when it is not known (no budget note).
  public let note: NoteID?
  /// (f) On a no-hours row: the line's first available next action in source order (owner,
  /// 2026-10-24); nil when it has none.
  public let nextAction: TaskItem?
}

/// A line over the reviewed quarter (R1c, `design/screens/quarterly-review.md` § Layout 2): its
/// weeks, sessions and tasks inside the quarter, and at most one fact.
public struct QuarterLine: Hashable, Sendable {
  /// One fact, never a judgement (CLAUDE.md rule 8), in this order of precedence.
  public enum Fact: Hashable, Sendable {
    /// Paused now, with its last activity on or before the bound, if any.
    case paused(last: LocalDay?)
    /// No completion and no logged day on or before the bound: said of the quarter, never of
    /// today (owner, 2026-12-17, PR #105 round 1).
    case noActivity
    case quietSince(LocalDay)
    /// Two or more whole, known, past weeks with sessions below half the line's median;
    /// `back` is the first later such week at or above it (owner, 2026-12-17, R1c decision 1).
    case fewerSessions(from: ISOWeek, to: ISOWeek, back: ISOWeek?)
  }

  /// An ISO week meeting the quarter: its counts inside the quarter.
  public struct Week: Hashable, Sendable {
    public let week: ISOWeek
    public let counts: WeekCounts
    /// Shared with the quarter before or after.
    public let isPartial: Bool
    /// Starts on or after the Monday of `knownSince`'s week.
    public let isKnown: Bool
    /// Starts after today.
    public let isFuture: Bool
  }

  public let line: Line
  public let kind: LineTier.Kind
  public let weeks: [Week]
  /// Sessions and tasks completed inside the quarter.
  public let sessions: Int
  public let tasks: Int
  /// The quarter's days the sessions are known on: from the Monday of `knownSince`'s week to
  /// the earlier of the quarter's end and today; 0 with none (owner, 2026-12-17, R1c decision 2).
  public let sessionDays: Int
  public let fact: Fact?
}

public struct PeriodReview: Sendable {
  public let period: ReviewPeriod
  /// The reviewed period's note; nil when there is none.
  public let note: NoteRef?
  /// The next period's note, for the setup and the toolbar's button.
  public let nextNote: NoteRef?
  /// The note's artifacts in source order.
  public let outcomes: [ArtifactOutcome]
  /// Today's lines by tier, empty tiers left out.
  public let setup: [SetupTier]
  public let activeAbove: ActiveAbove?
  /// The next note's artifacts in source order.
  public let nextArtifacts: [NextArtifact]
  public let questions: [ReviewQuestion]
  /// Today's lines by tier, as the setup, over the reviewed quarter (R1c).
  public let lines: [QuarterLine]
  /// The quarter is under way (`ReviewPeriod.isUnderWay`): its unfinished artifacts are in focus
  /// and none is asked about (U-16).
  public let underWay: Bool
}

extension Overview {
  /// The review of `period`, read from the store only.
  public func review(of period: ReviewPeriod) -> PeriodReview {
    let reviewed = note(for: period)
    let yearArtifacts = note(for: .year(period.year)).map(artifacts(in:)) ?? []
    let end = period.days?.upperBound
    let underWay =
      LocalDay(containing: now, timeZone: workspace.timeZone).map(period.isUnderWay) ?? false
    let outcomes = (reviewed.map(artifacts(in:)) ?? []).map { artifact in
      let line = artifact.lineIDs.first.flatMap { id in workspace.lines.first { $0.id == id } }
      let (found, evidence) = outcome(of: artifact, line: line, end: end)
      // Under way, what is not done, carried or dropped is in focus, not to decide (U-16).
      let outcome = underWay && found == .toDecide ? .inFocus : found
      return ArtifactOutcome(
        artifact: artifact, outcome: outcome, evidence: evidence,
        serves: artifact.serves.flatMap { key in yearArtifacts.first { $0.key == key } },
        line: line)
    }
    let next = period.next
    let nextNote = note(for: next)
    let nextYear = note(for: .year(next.year))
    let nextYearArtifacts = nextYear.map(artifacts(in:)) ?? []
    let carried = Set(
      (reviewed.map(artifacts(in:)) ?? []).filter { $0.carriedTo == next.key }.map(\.key))
    let nextArtifacts = (nextNote.map(artifacts(in:)) ?? []).map { artifact in
      NextArtifact(
        artifact: artifact,
        serves: artifact.serves.flatMap { key in nextYearArtifacts.first { $0.key == key } },
        carriedFrom: carried.contains(artifact.key) ? period.key : nil)
    }
    let groups = Dictionary(grouping: workspace.lines) { LineTier.Kind($0) }
    let setup = LineTier.Kind.allCases.compactMap { kind in
      groups[kind].map { SetupTier(kind: kind, lines: $0) }
    }
    let active = groups[.active]?.count ?? 0
    let activeAbove = workspace.activeLines.flatMap { rule in
      active > rule.max ? ActiveAbove(count: active, rule: rule) : nil
    }

    let budget = workspace.budgetNoteID
    func ask(
      _ kind: ReviewQuestion.Kind, _ note: NoteID?, _ next: TaskItem? = nil
    ) -> ReviewQuestion {
      ReviewQuestion(kind: kind, note: note, nextAction: next)
    }
    var questions = outcomes.filter { $0.outcome == .toDecide }.map {
      ask(.decide($0.artifact), reviewed?.id)
    }
    if let activeAbove { questions.append(ask(.tooManyActive(activeAbove), budget)) }
    let served = Set(nextArtifacts.compactMap(\.artifact.serves))
    questions += nextYearArtifacts.filter {
      $0.priority && $0.status != .done && $0.status != .dropped && !served.contains($0.key)
    }.map { ask(.yearStep($0, next: next), nextYear?.id) }
    if let budget { questions.append(ask(.budgets(next: next), budget)) }
    let firstNext = Dictionary(
      nextActions.map { ($0.line, $0) }, uniquingKeysWith: { first, _ in first })
    questions += linesWithoutHours(in: period).map {
      ask(.noHours($0), budget, firstNext[.line($0.id)])
    }
    return PeriodReview(
      period: period, note: reviewed, nextNote: nextNote, outcomes: outcomes, setup: setup,
      activeAbove: activeAbove, nextArtifacts: nextArtifacts, questions: questions,
      lines: quarterLines(period, tiers: setup), underWay: underWay)
  }

  /// Section 2's rows (R1c), one per line of the setup's tiers.
  private func quarterLines(_ period: ReviewPeriod, tiers: [SetupTier]) -> [QuarterLine] {
    let zone = workspace.timeZone
    guard let days = period.days, let today = LocalDay(containing: now, timeZone: zone) else {
      return []
    }
    // Each week's first and last day inside the quarter, in order.
    var spans: [(week: ISOWeek, first: LocalDay, last: LocalDay)] = []
    var day: LocalDay? = days.lowerBound
    while let current = day, current <= days.upperBound {
      if let start = current.interval(in: zone)?.start {
        let week = ISOWeek(containing: start, calendar: calendar)
        if spans.last?.week == week {
          spans[spans.count - 1].last = current
        } else {
          spans.append((week, current, current))
        }
      }
      day = current.adding(days: 1)
    }
    let knownWeek = knownSince.map { ISOWeek(containing: $0, calendar: calendar) }
    let knownDay = knownSince.flatMap { date in
      ISOWeek(containing: date, calendar: calendar).horizon(calendar: calendar)
        .flatMap { LocalDay(containing: $0.start, timeZone: zone) }
    }
    let first = Swift.max(days.lowerBound, knownDay ?? days.lowerBound)
    let last = Swift.min(days.upperBound, today)
    let sessionDays = first <= last ? first.days(to: last) + 1 : 0
    // A day of the quarter is known, as a week is (owner, 2026-12-17, PR #105 round 2).
    let known = knownDay.map { $0 <= days.upperBound } ?? true
    let bound = bound(days.upperBound)
    func interval(_ from: LocalDay, _ to: LocalDay) -> DateInterval? {
      guard let start = from.interval(in: zone)?.start, let end = to.interval(in: zone)?.end
      else { return nil }
      return DateInterval(start: start, end: end)
    }
    let quarter = interval(days.lowerBound, days.upperBound)

    return tiers.flatMap { tier in
      tier.lines.map { line in
        let assignment = LineAssignment.line(line.id)
        let weeks = spans.map { span in
          QuarterLine.Week(
            week: span.week,
            counts: interval(span.first, span.last).map { stats.counts(assignment, in: $0) }
              ?? .zero,
            isPartial: span.first.days(to: span.last) < 6,
            isKnown: knownWeek.map { span.week >= $0 } ?? true,
            isFuture: span.first > today)
        }
        let total = quarter.map { stats.counts(assignment, in: $0) } ?? .zero
        // Whole, known weeks that ended before today count for the dip.
        let past = weeks.indices.map { index in
          let week = weeks[index]
          return week.isKnown && !week.isPartial && spans[index].last < today
        }
        return QuarterLine(
          line: line, kind: tier.kind, weeks: weeks, sessions: total.rhythm,
          tasks: total.progress, sessionDays: sessionDays,
          fact: fact(of: line, bound: bound, known: known, weeks: weeks, past: past))
      }
    }
  }

  /// At most one fact: paused, no activity, quiet, fewer sessions (R1c). No activity needs a
  /// known day in the quarter (owner, 2026-12-17, PR #105 round 2).
  private func fact(
    of line: Line, bound: LocalDay, known: Bool, weeks: [QuarterLine.Week], past: [Bool]
  ) -> QuarterLine.Fact? {
    let last = lastActivity(of: line, onOrBefore: bound)
    if line.state == .paused { return .paused(last: last) }
    guard let last else { return known ? .noActivity : nil }
    if isQuiet(line, last: last, bound: bound) { return .quietSince(last) }
    // Sessions only (owner, 2026-12-17, R1c decision 1): the latest run of two or more past
    // weeks below half the median of the past weeks; any other week breaks a run.
    let counted = weeks.indices.filter { past[$0] }.map { weeks[$0].counts.rhythm }.sorted()
    guard !counted.isEmpty else { return nil }
    let middle = counted.count / 2
    let median =
      counted.count.isMultiple(of: 2)
      ? Double(counted[middle - 1] + counted[middle]) / 2 : Double(counted[middle])
    guard median > 0 else { return nil }
    let low = { (index: Int) in past[index] && Double(weeks[index].counts.rhythm) < median / 2 }
    var latest: (from: Int, to: Int)?
    var start: Int?
    for index in weeks.indices {
      if low(index) {
        start = start ?? index
        if let from = start, index - from >= 1 { latest = (from, index) }
      } else {
        start = nil
      }
    }
    guard let run = latest else { return nil }
    let back = weeks.indices.first { $0 > run.to && past[$0] && !low($0) }
    return .fewerSessions(
      from: weeks[run.from].week, to: weeks[run.to].week, back: back.map { weeks[$0].week })
  }

  /// (e) Lines with a weekly budget, not paused on purpose, with no hours in the ledger over the
  /// period's data days, asked only when those days start on its first day: the workbook's first
  /// day and the first day the app reads lie on or before it (design § 2; owner, 2026-12-14, R1b
  /// decisions 1 (b)). The data days end at the earlier of its last day and today. Hours are the
  /// ledger's, any source.
  private func linesWithoutHours(in period: ReviewPeriod) -> [Line] {
    let workbook = logged.entries.filter { $0.source.side == .workbook }
    guard let days = period.days, let first = workbook.map(\.day).min(),
      let read = LoggedTime.readDays(workspace: workspace, now: now),
      first <= days.lowerBound, read.lowerBound <= days.lowerBound
    else { return [] }
    let end = Swift.min(days.upperBound, read.upperBound)
    guard days.lowerBound <= end else { return [] }
    return workspace.lines.filter { line in
      (line.budgetHoursPerWeek ?? 0) > 0 && line.state != .paused
        && logged.total(line.id, in: days.lowerBound...end).minutes == 0
    }
  }

  /// One rule for every lookup of the review (the reviewed, next, carry and year notes), among
  /// the notes of the period's type whose period has its scale and holds its middle: the first
  /// by path that holds any artifact, else the first by path (owner, 2026-12-14, PR #98 round 1,
  /// fix (a)). A sync conflict copy the reader read holds the artifacts and wins; a stored copy
  /// rejected on a later import holds none, since the importer gave them to the note it read.
  public func note(for period: ReviewPeriod) -> NoteRef? {
    guard let horizon = period.horizon(calendar) else { return nil }
    let type = if case .quarter = period { "quarter_focus" } else { "year_artifacts" }
    let middle = horizon.start.addingTimeInterval(horizon.end.timeIntervalSince(horizon.start) / 2)
    let notes = workspace.notes.filter {
      $0.type == type && $0.period?.scale == horizon.scale && $0.period?.contains(middle) == true
    }.sorted { $0.path < $1.path }
    let holding = Set(workspace.artifacts.compactMap(\.noteID))
    return notes.first { holding.contains($0.id) } ?? notes.first
  }

  /// From the quarter of the earliest quarter note or of `knownSince`, whichever is earlier,
  /// to the current quarter.
  public var reviewableQuarters: ClosedRange<ReviewPeriod> {
    let current = ReviewPeriod.quarter(containing: now, calendar: calendar)
    let starts =
      workspace.notes.compactMap { note in
        note.type == "quarter_focus" && note.period?.scale == .quarter ? note.period?.start : nil
      } + [knownSince].compactMap { $0 }
    let first = starts.min().map { ReviewPeriod.quarter(containing: $0, calendar: calendar) }
    return min(first ?? current, current)...current
  }

  private func artifacts(in note: NoteRef) -> [Artifact] {
    workspace.artifacts.filter { $0.noteID == note.id }
  }

  /// `status: done` → done; else `carried_to` → carried; else `status: dropped` → dropped on
  /// purpose; else to decide (design § Data and contract).
  private func outcome(
    of artifact: Artifact, line: Line?, end: LocalDay?
  ) -> (ArtifactOutcome.Outcome, ArtifactOutcome.Evidence?) {
    let outcome = Self.outcome(of: artifact)
    switch outcome {
    case .done: return (outcome, artifact.done.map { .doneOn($0) })
    case .carried(let key): return (outcome, carry(of: artifact, to: key))
    case .dropped: return (outcome, nil)
    case .toDecide, .inFocus: return (outcome, line.flatMap { activity(of: $0, end: end) })
    }
  }

  /// The rule alone, without its fact.
  fileprivate static func outcome(of artifact: Artifact) -> ArtifactOutcome.Outcome {
    if artifact.status == .done { return .done }
    if let key = artifact.carriedTo { return .carried(to: key) }
    if artifact.status == .dropped { return .dropped }
    return .toDecide
  }

  /// Looked up in the note of the carry's own period, which need not be the next one.
  private func carry(of artifact: Artifact, to key: String) -> ArtifactOutcome.Evidence? {
    guard let period = ReviewPeriod(key: key) else { return nil }
    guard let later = note(for: period) else { return .noNote(period: key) }
    guard let same = artifacts(in: later).first(where: { $0.key == artifact.key }) else {
      return .notInNote(period: key)
    }
    return same.title == artifact.title
      ? .inNote(period: key) : .continuesAs(title: same.title, period: key)
  }

  /// The line's last activity on or before the period's last day, or today while it runs: its
  /// last completion, or its last logged day when that day lies within the days the app reads
  /// (U-3), the later of the two. Quiet as Lines says it, counted to that day.
  private func activity(of line: Line, end: LocalDay?) -> ArtifactOutcome.Evidence? {
    if line.state == .paused { return .paused }
    guard let end else { return nil }
    let bound = bound(end)
    guard let last = lastActivity(of: line, onOrBefore: bound) else { return nil }
    return isQuiet(line, last: last, bound: bound) ? .quietSince(last) : .lastActivity(last)
  }

  /// The earlier of `end` and today.
  private func bound(_ end: LocalDay) -> LocalDay {
    LocalDay(containing: now, timeZone: workspace.timeZone).map { Swift.min($0, end) } ?? end
  }

  /// The line's last completion, or its last logged day when that day lies within the days the
  /// app reads (U-3), the later of the two, on or before `bound`.
  private func lastActivity(of line: Line, onOrBefore bound: LocalDay) -> LocalDay? {
    let zone = workspace.timeZone
    var last = workspace.tasks.compactMap { task -> LocalDay? in
      guard task.status == .completed, task.line == .line(line.id), let done = task.completedAt
      else { return nil }
      return LocalDay(containing: done, timeZone: zone)
    }.filter { $0 <= bound }.max()
    if let read = LoggedTime.readDays(workspace: workspace, now: now),
      let logged = logged.last(line.id, onOrBefore: bound)?.day, logged >= read.lowerBound
    {
      last = Swift.max(last ?? logged, logged)
    }
    return last
  }

  /// Quiet as Lines says it: an active line that is not foundation, idle 14 days or more.
  private func isQuiet(_ line: Line, last: LocalDay, bound: LocalDay) -> Bool {
    line.state == .active && !line.foundation && last.days(to: bound) >= Self.quietAfterDays
  }
}
