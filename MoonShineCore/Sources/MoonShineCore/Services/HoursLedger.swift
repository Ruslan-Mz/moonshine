import Foundation

/// Minutes per day and subject under ADR-0016 § Two sources (spec slice X2).
public struct HoursLedger: Sendable {
  public static let defaultTolerance = 10

  /// What the ledger counts by: a day and a subject. Life ops counts per category, uncategorised
  /// apart (spec question 16).
  public struct Unit: Hashable, Sendable {
    public let day: LocalDay
    public let subject: TimeSubject
    /// Set for `.unmapped` only: unmapped minutes are never reconciled, so each side is a unit of
    /// its own (owner, 2026-11-29).
    public let side: TimeSide?

    public init(day: LocalDay, subject: TimeSubject, side: TimeSide? = nil) {
      self.day = day
      self.subject = subject
      self.side = side
    }
  }

  /// One unit's minutes per side; nil is absent, not zero.
  public struct Cell: Hashable, Sendable {
    public let native: Int?
    public let workbook: Int?
    public let derived: Int?
    /// Native and workbook minutes differ by more than the tolerance: both stay, native counts.
    public let twoSources: Bool

    /// The side the rule counts: native over the workbook, an estimate only alone.
    public var countedSide: TimeSide? {
      if native != nil {
        .native
      } else if workbook != nil {
        .workbook
      } else if derived != nil {
        .derived
      } else {
        nil
      }
    }

    /// The rule's figure, estimates included (the forecast's calibration).
    public var counted: Int? { native ?? workbook ?? derived }

    /// The figure for display: never an estimate (spec § Rules this phase adds, CLAUDE.md rule 8).
    public var shown: Int? { native ?? workbook }
  }

  /// In minutes, 0…1440.
  public let tolerance: Int
  public let cells: [Unit: Cell]

  /// Every entry is placed by its source's side; estimates come in the same list. Sums saturate at
  /// `Int.max`.
  public init(entries: [TimeEntry], tolerance: Int = HoursLedger.defaultTolerance) {
    let tolerance = min(max(tolerance, 0), 1440)
    var sums: [Unit: [TimeSide: Int]] = [:]
    for entry in entries {
      let side = entry.source.side
      let unit = Unit(
        day: entry.day, subject: entry.subject, side: entry.subject == .unmapped ? side : nil)
      let (sum, overflow) = (sums[unit]?[side] ?? 0).addingReportingOverflow(entry.minutes)
      sums[unit, default: [:]][side] = overflow ? .max : sum
    }
    self.tolerance = tolerance
    self.cells = sums.mapValues { sides in
      let native = sides[.native]
      let workbook = sides[.workbook]
      let differ = native.flatMap { native in workbook.map { abs(native - $0) > tolerance } }
      return Cell(
        native: native, workbook: workbook, derived: sides[.derived], twoSources: differ ?? false)
    }
  }

  /// A unit's cell. `side` names the side for `.unmapped` only, where each side is its own unit:
  /// `.unmapped` without a side, or any other subject with one, is nil.
  public func cell(_ day: LocalDay, _ subject: TimeSubject, side: TimeSide? = nil) -> Cell? {
    cells[Unit(day: day, subject: subject, side: side)]
  }
}

/// Derived entries from completed tasks (source `omnifocusEstimate`), computed when read and never
/// stored (spec slice X2, question 18).
public enum DerivedTime {
  /// One entry per completed task with an estimate above 0, on its completion's local day, its
  /// minutes capped at 1440. A task counts only when no descendant among `tasks` (open, completed
  /// or dropped) carries an estimate: a descendant outside the tasks given is not seen. A task on a
  /// parent cycle gives nothing, and so does a Life ops task: Life ops has no budget, and an
  /// estimate cannot know its category (owner, 2026-11-29, PR #80 round 1).
  public static func entries(tasks: [TaskItem], timeZone: TimeZone) -> [TimeEntry] {
    let byID = Dictionary(tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    var heldBack = Set<TaskItemID>()
    var onCycle = Set<TaskItemID>()
    for item in byID.values {
      let estimated = (item.estimateMinutes ?? 0) > 0
      var seen: Set<TaskItemID> = [item.id]
      var next = item.parentTaskID
      while let parent = next {
        if parent == item.id { onCycle.insert(item.id) }
        guard seen.insert(parent).inserted else { break }
        if estimated { heldBack.insert(parent) }
        next = byID[parent]?.parentTaskID
      }
    }
    var given = Set<TaskItemID>()
    return tasks.compactMap { item in
      guard item.status == .completed, let completedAt = item.completedAt,
        let estimate = item.estimateMinutes, estimate > 0, !heldBack.contains(item.id),
        !onCycle.contains(item.id), case .line(let line) = item.line,
        given.insert(item.id).inserted,
        let day = LocalDay(containing: completedAt, timeZone: timeZone)
      else { return nil }
      return try? TimeEntry.validated(
        day: day, clock: nil, minutes: min(estimate, 1440), subject: .line(line),
        project: item.projectID, task: item.id, source: .omnifocusEstimate)
    }
  }
}
