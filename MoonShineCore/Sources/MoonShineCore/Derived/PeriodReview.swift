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

  /// The days before its end from which the running quarter is the one reviewed.
  public static let reviewWindowDays = 21

  /// The current quarter once it ends within 21 days, measured from today to its exclusive end
  /// (11 Dec is the first day of Q4's review); otherwise the previous one (owner, 2026-12-13).
  public static func defaultQuarter(now: Date, calendar: Calendar) -> ReviewPeriod {
    let current = quarter(containing: now, calendar: calendar)
    guard let today = LocalDay(containing: now, timeZone: calendar.timeZone),
      let end = current.next.days?.lowerBound
    else { return current.previous }
    return today.days(to: end) <= reviewWindowDays ? current : current.previous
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
    /// Anything else, also while its quarter still runs (owner, 2026-12-13, Q10).
    case toDecide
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

public struct PeriodReview: Sendable {
  public let period: ReviewPeriod
  /// The reviewed period's note; nil when there is none.
  public let note: NoteRef?
  /// The next period's note, for the setup and the toolbar's button.
  public let nextNote: NoteRef?
  /// The note's artifacts in source order.
  public let outcomes: [ArtifactOutcome]
}

extension Overview {
  /// The review of `period`, read from the store only.
  public func review(of period: ReviewPeriod) -> PeriodReview {
    let reviewed = note(for: period)
    let yearArtifacts = note(for: .year(period.year)).map(artifacts(in:)) ?? []
    let end = period.days?.upperBound
    let outcomes = (reviewed.map(artifacts(in:)) ?? []).map { artifact in
      let line = artifact.lineIDs.first.flatMap { id in workspace.lines.first { $0.id == id } }
      let (outcome, evidence) = outcome(of: artifact, line: line, end: end)
      return ArtifactOutcome(
        artifact: artifact, outcome: outcome, evidence: evidence,
        serves: artifact.serves.flatMap { key in yearArtifacts.first { $0.key == key } },
        line: line)
    }
    return PeriodReview(
      period: period, note: reviewed, nextNote: note(for: period.next), outcomes: outcomes)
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
    if artifact.status == .done { return (.done, artifact.done.map { .doneOn($0) }) }
    if let key = artifact.carriedTo { return (.carried(to: key), carry(of: artifact, to: key)) }
    if artifact.status == .dropped { return (.dropped, nil) }
    return (.toDecide, line.flatMap { activity(of: $0, end: end) })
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
    let zone = workspace.timeZone
    guard let end else { return nil }
    let bound = LocalDay(containing: now, timeZone: zone).map { Swift.min($0, end) } ?? end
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
    guard let last else { return nil }
    let quiet =
      line.state == .active && !line.foundation
      && last.days(to: bound) >= Self.quietAfterDays
    return quiet ? .quietSince(last) : .lastActivity(last)
  }
}
