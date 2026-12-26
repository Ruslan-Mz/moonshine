import Foundation

/// One line in a record of the plan (BH): what the budget note said of it, by line id, the
/// store's own identity, so a renamed line keeps its history and a changed key is another line.
public struct LinePlan: Hashable, Sendable, Redacted {
  public let lineID: LineID
  public let state: LineState
  public let budgetHoursPerWeek: Double?
  public let floorHoursPerDay: Double?

  public init(
    lineID: LineID, state: LineState, budgetHoursPerWeek: Double?, floorHoursPerDay: Double?
  ) {
    self.lineID = lineID
    self.state = state
    self.budgetHoursPerWeek = budgetHoursPerWeek
    self.floorHoursPerDay = floorHoursPerDay
  }
}

/// What a record holds: the lines in their order and the sleep. No day, so `==` compares what
/// the note said, order included, and never when.
public struct PlanContent: Hashable, Sendable, Redacted {
  public let lines: [LinePlan]
  /// `sleep_h_day`; nil = as slept.
  public let sleepHoursPerDay: Double?

  public init(lines: [LinePlan], sleepHoursPerDay: Double?) {
    self.lines = lines
    self.sleepHoursPerDay = sleepHoursPerDay
  }

  /// Budget 0…168, floor 0…24, sleep above 0 and at most 24 (vault contract §1).
  var isInRange: Bool {
    func within(_ value: Double?, _ range: ClosedRange<Double>) -> Bool {
      value.map(range.contains) ?? true
    }
    return lines.allSatisfy {
      within($0.budgetHoursPerWeek, 0...168) && within($0.floorHoursPerDay, 0...24)
    } && within(sleepHoursPerDay, 0...24) && sleepHoursPerDay != 0
  }
}

/// The plan from `day` on, until the next record.
public struct PlanRecord: Hashable, Sendable, Redacted {
  public let day: LocalDay
  public let content: PlanContent

  public init(day: LocalDay, content: PlanContent) {
    self.day = day
    self.content = content
  }
}

/// What a clean read of the budget note gives the commit (`Workspace.planRead`): the lines as
/// the import stores them, and what the note said of sleep.
public struct PlanRead: Hashable, Sendable, Redacted {
  public let lines: [LinePlan]
  public let sleep: SleepRead

  public init(lines: [LinePlan], sleep: SleepRead) {
    self.lines = lines
    self.sleep = sleep
  }
}

/// The records a store holds, as it read them.
public struct StoredPlans: Sendable, Redacted {
  /// The days that read back, oldest first.
  public let records: [PlanRecord]
  /// The newest day stored, whether it read back or not.
  public let newestDay: LocalDay?
  /// Stored days left out of `records` because a row did not read back.
  public let unreadable: Int
  /// Those of them whose date reads, oldest first. A stored day whose date itself does not read
  /// is in `unreadable` only: nobody knows which days it covered (owner, PR #128 round 1).
  public let unreadableDays: [LocalDay]

  public static let empty = StoredPlans(
    records: [], newestDay: nil, unreadable: 0, unreadableDays: [])

  public init(
    records: [PlanRecord], newestDay: LocalDay?, unreadable: Int, unreadableDays: [LocalDay]
  ) {
    self.records = records
    self.newestDay = newestDay
    self.unreadable = unreadable
    self.unreadableDays = unreadableDays
  }
}

/// The plan on one day.
public enum PlanOnDay: Equatable, Sendable, Redacted {
  /// The day is before the first stored day, read back or not, which holds from `first`.
  case beforeFirst(first: LocalDay)
  case plan(PlanRecord)
  /// The newest stored day on or before it did not read back: the plan from `from` is unknown.
  case unknown(from: LocalDay)
  /// No day stored at all.
  case none
}

/// What a commit does to the stored records.
public enum PlanChange: Equatable, Sendable, Redacted {
  case nothing
  /// Replaces that day's record, if there is one.
  case record(PlanRecord)
  /// A change undone on its day: that day's record goes.
  case removeDay(LocalDay)
}

/// The record of what was planned (BH; `docs/specs/phase-2-plan.md`): a new record only when a
/// clean read finds a change, one a day.
public enum PlanHistory {
  /// What a commit on `today` writes for `read`; nothing when the day is not known.
  ///
  /// A clock behind the newest stored day writes into that day, so no record is ever written
  /// before one that exists. A stored day that did not read back counts as a day: it is
  /// rewritten, or followed by a new one, and never blocks a commit.
  public static func change(
    for read: PlanRead, on today: LocalDay?, stored: StoredPlans
  ) -> PlanChange {
    guard let today else { return .nothing }
    let last = stored.newestDay
    let day = max(today, last ?? today)
    let newest = stored.records.max { $0.day < $1.day }
    let sleep: Double? =
      switch read.sleep {
      case .kept: newest?.content.sleepHoursPerDay
      case .none: nil
      case .hours(let hours): hours
      }
    let content = PlanContent(lines: read.lines, sleepHoursPerDay: sleep)
    // The vault contract's ranges, which the store also enforces: a value outside them from any
    // reader writes nothing, so the import commits in both stores alike (round 1).
    guard content.isInRange else { return .nothing }
    if let newest, newest.day == last, newest.content == content { return .nothing }
    // An undo on its day only when the stored day before it read back: with a damaged one there,
    // removing today's record would leave today to the damaged one (PR #128 round 1).
    if last == day, case .plan(let record) = stored.newest({ $0 < day }),
      record.content == content
    {
      return .removeDay(day)
    }
    return .record(PlanRecord(day: day, content: content))
  }

  /// The plan that holds on `day`: the newest record on or before it, in any order given.
  /// A day covered by a stored day that did not read back is unknown; a day before the first
  /// stored day, read back or not, is before the plan.
  public static func plan(on day: LocalDay, in stored: StoredPlans) -> PlanOnDay {
    guard let first = (stored.records.map(\.day) + stored.unreadableDays).min() else {
      return .none
    }
    return stored.newest { $0 <= day } ?? .beforeFirst(first: first)
  }
}

extension StoredPlans {
  /// The newest stored day that `isIn` admits: its record, or `.unknown` when it did not read
  /// back; nil when there is none.
  func newest(_ isIn: (LocalDay) -> Bool) -> PlanOnDay? {
    let record = records.filter { isIn($0.day) }.max { $0.day < $1.day }
    if let damaged = unreadableDays.filter(isIn).max(),
      record.map({ damaged > $0.day }) ?? true
    {
      return .unknown(from: damaged)
    }
    return record.map(PlanOnDay.plan)
  }
}

/// The local store's records of the plan, beside `Store` (as `CaptureStore`): `Store.commit`
/// writes them in its transaction, and this reads them.
public protocol PlanStore: Sendable {
  func storedPlans() async throws -> StoredPlans
}
