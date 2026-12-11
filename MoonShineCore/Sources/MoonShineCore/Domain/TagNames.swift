import Foundation

/// The default names of the tags a rule reads, in the app's language (U-5, owner 2026-12-09):
/// EN `milestone` and `deadline`, RU `веха` and `срок`. A Settings field overrides each.
public struct TagNames: Hashable, Sendable {
  public let milestone: String
  public let deadline: String

  public static let english = TagNames(milestone: "milestone", deadline: "deadline")
  public static let russian = TagNames(milestone: "веха", deadline: "срок")

  public init(milestone: String, deadline: String) {
    self.milestone = milestone
    self.deadline = deadline
  }

  /// By the language code of an identifier such as `ru`, `ru-RU` or `ru_LV`; English for any
  /// other language and for none.
  public static func defaults(language: String?) -> TagNames {
    let code = language?.split(whereSeparator: { $0 == "-" || $0 == "_" }).first
    return code?.lowercased() == "ru" ? .russian : .english
  }
}

/// Which tag makes a dated task, action group or project a milestone (U-5). Matched by leaf
/// name on the item's own tags (`Tag.matchesLeafName`), as the anchor tag is.
public struct MilestoneRule: Hashable, Sendable {
  /// English names, for tests and the overview's default.
  public static let english = MilestoneRule(tag: "", fallback: TagNames.english.milestone)

  /// The tag as typed, trimmed; empty means `fallback`. This is what is stored.
  public let typed: String
  public let fallback: String
  public var tag: String { typed.isEmpty ? fallback : typed }

  public init(tag: String, fallback: String) {
    typed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
    self.fallback = fallback.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Whether a tag of the workspace has the rule's leaf name; the Settings caption says so
  /// when none has.
  public func tagFound(in workspace: Workspace) -> Bool {
    workspace.tags.contains { $0.matchesLeafName(tag) }
  }
}
