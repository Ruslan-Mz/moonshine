import Foundation

public typealias EveryDayRowID = EntityID<EveryDayRow>

/// Why a chosen row was refused: a kind, never a value.
public enum EveryDayRowProblem: String, Error, Hashable, Sendable {
  /// Waking and going to bed have no name of their own, nor earlier ones.
  case nameOnTime
  /// An entry's row without a name, or with one `TimeEntry` would not store.
  case nameInvalid
  case lineOnTime
  /// An entry's row without a line, or with Life ops and no category.
  case lineInvalid
  case orderOutOfRange
  /// An activity has no rename: it is taken off and another is added (u19-decisions, 9).
  case activityRenamed
}

/// A row of `Every day` as the owner chose it (`design/screens/add-time.md` § Choosing the rows):
/// one of the three times, or an activity. Switched off it keeps its name and its line.
public struct EveryDayRow: Hashable, Sendable, Redacted {
  /// Written out: the store keeps the name.
  public enum Kind: String, Hashable, Sendable, CaseIterable {
    case wokeUp, gotUp, wentToBed, activity

    /// Its cells make entries under a name and a line: an activity's, and the time before getting
    /// up.
    var makesEntries: Bool { self == .gotUp || self == .activity }
  }

  /// Activities shown at most.
  public static let maxActivities = 6
  public static let maxOrder = 10_000

  public let id: EveryDayRowID
  public let kind: Kind
  /// The name its entries are stored under; nil for waking and going to bed.
  public let name: String?
  /// Names the time before getting up had before: its cell finds entries under any of them.
  public let earlierNames: [String]
  public let line: TimeSubject?
  /// The activities' order among themselves.
  public let order: Int
  public let isOn: Bool

  private init(
    id: EveryDayRowID, kind: Kind, name: String?, earlierNames: [String], line: TimeSubject?,
    order: Int, isOn: Bool
  ) {
    self.id = id
    self.kind = kind
    self.name = name
    self.earlierNames = earlierNames
    self.line = line
    self.order = order
    self.isOn = isOn
  }

  public static func validated(
    id: EveryDayRowID = .generate(), kind: Kind, name: String? = nil, earlierNames: [String] = [],
    line: TimeSubject? = nil, order: Int = 0, isOn: Bool = true
  ) throws(EveryDayRowProblem) -> EveryDayRow {
    guard (0...maxOrder).contains(order) else { throw .orderOutOfRange }
    var stored: String?
    var earlier: [String] = []
    if kind.makesEntries {
      stored = name.flatMap(TimeEntry.storedActivity)
      earlier = earlierNames.compactMap(TimeEntry.storedActivity)
      guard stored != nil, earlier.count == earlierNames.count else { throw .nameInvalid }
      guard let line, line != .lifeOps(nil) else { throw .lineInvalid }
      guard kind == .gotUp || earlier.isEmpty else { throw .activityRenamed }
    } else {
      guard name == nil, earlierNames.isEmpty else { throw .nameOnTime }
      guard line == nil else { throw .lineOnTime }
    }
    return EveryDayRow(
      id: id, kind: kind, name: stored, earlierNames: earlier, line: line, order: order,
      isOn: isOn)
  }

  /// The same row with another line, place or switch.
  public func with(line: TimeSubject? = nil, order: Int? = nil, isOn: Bool? = nil)
    throws(EveryDayRowProblem) -> EveryDayRow
  {
    try Self.validated(
      id: id, kind: kind, name: name, earlierNames: earlierNames, line: line ?? self.line,
      order: order ?? self.order, isOn: isOn ?? self.isOn)
  }

  /// A new name for the time before getting up; the one it had stays among the earlier ones.
  public func renamed(_ new: String) throws(EveryDayRowProblem) -> EveryDayRow {
    guard kind != .activity else { throw .activityRenamed }
    let folded = TimeEntry.foldedName(new)
    return try Self.validated(
      id: id, kind: kind, name: new,
      earlierNames: (earlierNames + [name].compactMap { $0 })
        .filter { TimeEntry.foldedName($0) != folded },
      line: line, order: order, isOn: isOn)
  }

  /// Whether an entry of this name is the row's.
  func finds(_ name: String?) -> Bool {
    guard let folded = name.map(TimeEntry.foldedName) else { return false }
    return ([self.name].compactMap { $0 } + earlierNames)
      .contains { TimeEntry.foldedName($0) == folded }
  }
}

/// The chosen rows as read: one that does not read back stays stored and is counted.
public struct EveryDayRows: Hashable, Sendable, Redacted {
  public let rows: [EveryDayRow]
  public let unreadable: Int

  public init(rows: [EveryDayRow], unreadable: Int = 0) {
    self.rows = rows
    self.unreadable = unreadable
  }
}

/// What the window knows of the chosen rows. Only a read that found none offers to choose: one that
/// failed, or left a row out, is no "nothing chosen" (u19-decisions, 6).
public enum EveryDayChoice: Hashable, Sendable, Redacted {
  case notRead
  case failed
  case read(EveryDayRows)

  public var offersChoosing: Bool { self == .read(EveryDayRows(rows: [])) }
}
