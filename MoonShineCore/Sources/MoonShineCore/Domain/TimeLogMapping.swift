import Foundation

/// An activity's name to a target (`docs/discovery/atimelogger-contract.md` § Mapping file).
public struct TimeLogRule: Equatable, Sendable {
  public let activity: String
  public let target: WorkbookTarget

  public init(activity: String, target: WorkbookTarget) {
    self.activity = activity
    self.target = target
  }
}

/// Why a mapping was refused: a kind, never a name.
public enum TimeLogMappingProblem: String, Error, Equatable, Sendable, CaseIterable {
  case tooManyRules, emptyActivity, duplicateRule
  /// `lifeops` without a category: an entry on MoonShine's side carries one (ADR-0016 § Records).
  case uncategorisedLifeOps
}

/// The owner's mapping of aTimeLogger's activities. Names match exactly as written: Swift compares
/// them by canonical equivalence, and nothing is trimmed. Built only through `validated`.
public struct TimeLogMapping: Equatable, Sendable {
  public static let maxRules = 500

  /// The cutover: no day before it is imported.
  public let from: LocalDay
  /// The zone the exports' wall times are read in.
  public let timeZone: TimeZone
  private let targets: [String: WorkbookTarget]
  /// The rules as the file lists them, for `activities(for:)` (U-9); part of equality, so a
  /// reordered file is another mapping.
  private let rules: [TimeLogRule]

  public static func validated(from: LocalDay, timeZone: TimeZone, rules: [TimeLogRule])
    throws(TimeLogMappingProblem) -> TimeLogMapping
  {
    guard rules.count <= maxRules else { throw .tooManyRules }
    var targets: [String: WorkbookTarget] = [:]
    for rule in rules {
      guard !rule.activity.isEmpty else { throw .emptyActivity }
      guard rule.target != .lifeOps(nil) else { throw .uncategorisedLifeOps }
      guard targets.updateValue(rule.target, forKey: rule.activity) == nil else {
        throw .duplicateRule
      }
    }
    return TimeLogMapping(from: from, timeZone: timeZone, targets: targets, rules: rules)
  }

  /// Nil when no rule names the activity: its time is Not mapped.
  public func target(for activity: String) -> WorkbookTarget? { targets[activity] }

  /// The rules' activity names, sorted: the add-time window completes them (LT2c).
  public var names: [String] { targets.keys.sorted() }

  /// The activities mapped to the line `key`, in the file's order (U-9): Line detail's aTimeLogger
  /// section.
  public func activities(for key: LineKey) -> [String] {
    rules.filter { $0.target == .line(key) }.map(\.activity)
  }
}
