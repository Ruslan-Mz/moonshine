import Foundation

/// An activity's name to a target (`docs/discovery/atimelogger-contract.md` § Mapping file), and
/// the owner's other words for it, which only the add-time window's completion reads (LT2c-5).
public struct TimeLogRule: Equatable, Sendable {
  public let activity: String
  public let target: WorkbookTarget
  public let also: [String]
  /// It runs under the others (TD): Time's Day draws it as a line beside them.
  public let background: Bool

  /// `also` and `background` have no default, so the file's reader cannot leave them out
  /// (plan-critic, LT2c-5 and TD).
  public init(activity: String, target: WorkbookTarget, also: [String], background: Bool) {
    self.activity = activity
    self.target = target
    self.also = also
    self.background = background
  }
}

/// Why a mapping was refused: a kind, never a name.
public enum TimeLogMappingProblem: String, Error, Equatable, Sendable, CaseIterable {
  case tooManyRules, emptyActivity, duplicateRule
  /// `lifeops` without a category: an entry on MoonShine's side carries one (ADR-0016 § Records).
  case uncategorisedLifeOps
  /// A rule's `also`: more than `maxAlsoWords` as written, or a word empty or over
  /// `maxAlsoCharacters` (LT2c-5). A repeated word is dropped, not refused (PR #126 round 1,
  /// owner).
  case tooManyAlsoWords, invalidAlsoWord
  /// `background` on an `ignore` rule: an ignored activity is stored nowhere (TD).
  case backgroundIgnored
}

/// The owner's mapping of aTimeLogger's activities. Names match exactly as written: Swift compares
/// them by canonical equivalence, and nothing is trimmed. Built only through `validated`.
public struct TimeLogMapping: Equatable, Sendable {
  public static let maxRules = 500
  public static let maxAlsoWords = 20
  public static let maxAlsoCharacters = 120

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
    var kept: [TimeLogRule] = []
    for rule in rules {
      guard !rule.activity.isEmpty else { throw .emptyActivity }
      guard rule.target != .lifeOps(nil) else { throw .uncategorisedLifeOps }
      guard !rule.background || rule.target != .ignore else { throw .backgroundIgnored }
      guard rule.also.count <= maxAlsoWords else { throw .tooManyAlsoWords }
      var seen = Set<String>()
      var also: [String] = []
      for word in rule.also {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, word.count <= maxAlsoCharacters else { throw .invalidAlsoWord }
        // Compared as completion compares them: a word that folds to an earlier one is dropped,
        // and the first stays as written (PR #126 round 1, owner).
        if seen.insert(ActivityLines.folded(trimmed)).inserted { also.append(word) }
      }
      guard targets.updateValue(rule.target, forKey: rule.activity) == nil else {
        throw .duplicateRule
      }
      kept.append(
        TimeLogRule(
          activity: rule.activity, target: rule.target, also: also, background: rule.background))
    }
    return TimeLogMapping(from: from, timeZone: timeZone, targets: targets, rules: kept)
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

  /// Each rule's activity with its `also` words, in the file's order; rules without any are left
  /// out. Completion only: the import and the line lookup never read them (LT2c-5).
  public var alsoWords: [(activity: String, words: [String])] {
    rules.filter { !$0.also.isEmpty }.map { ($0.activity, $0.also) }
  }

  /// The background activities' names as U-10 joins them, trimmed and in NFC (TD): a typed entry
  /// of the same name is a background too.
  public var backgroundNames: Set<String> {
    Set(
      rules.filter(\.background).map {
        $0.activity.trimmingCharacters(in: .whitespacesAndNewlines)
          .precomposedStringWithCanonicalMapping
      })
  }
}
