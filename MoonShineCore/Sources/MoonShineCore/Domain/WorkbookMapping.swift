import Foundation

/// Where a workbook row's minutes go (`docs/discovery/excel-contract.md` § Mapping file).
public enum WorkbookTarget: Hashable, Sendable {
  /// A line of the budget note, by its key.
  case line(LineKey)
  /// Life ops, with a category or uncategorised.
  case lifeOps(LifeCategoryKey?)
  /// Recognised and not imported, and not a skipped row.
  case ignore
}

/// The labels that give rows their kind. They are the owner's, so they come from the mapping
/// file, never from code.
public struct WorkbookMarkers: Equatable, Sendable {
  /// A label that starts with it is a context row.
  public let context: String
  /// A label that starts with it is a totals row.
  public let totals: String
  /// The first row with one of these labels starts the indicators: it and every row below it.
  public let indicators: [String]
  /// Header rows with one of these labels are sections; every other header is a group.
  public let sections: [String]

  public init(context: String, totals: String, indicators: [String], sections: [String] = []) {
    self.context = context
    self.totals = totals
    self.indicators = indicators
    self.sections = sections
  }
}

/// A group label to one target for all its item rows, optionally within one section.
public struct WorkbookGroupRule: Equatable, Sendable {
  public let group: String
  public let section: String?
  public let target: WorkbookTarget

  public init(group: String, section: String? = nil, target: WorkbookTarget) {
    self.group = group
    self.section = section
    self.target = target
  }
}

/// An item label to a target, optionally within one group or section; it overrides its group.
public struct WorkbookItemRule: Equatable, Sendable {
  public let item: String
  public let group: String?
  public let section: String?
  public let target: WorkbookTarget

  public init(item: String, group: String? = nil, section: String? = nil, target: WorkbookTarget) {
    self.item = item
    self.group = group
    self.section = section
    self.target = target
  }
}

/// The rules from one month on. A version inherits every rule of the one before it; its own
/// rule replaces an inherited one with the same scope and label.
public struct WorkbookMappingVersion: Equatable, Sendable {
  public let from: CalendarMonth
  public let groups: [WorkbookGroupRule]
  public let items: [WorkbookItemRule]

  public init(from: CalendarMonth, groups: [WorkbookGroupRule], items: [WorkbookItemRule]) {
    self.from = from
    self.groups = groups
    self.items = items
  }
}

/// Why a mapping was refused: a kind, never a label.
public enum WorkbookMappingProblem: String, Error, Equatable, Sendable, CaseIterable {
  case noVersions, tooManyVersions, versionsNotAscending, tooManyRules, duplicateRule
  /// A label or a marker that is empty once trimmed.
  case emptyLabel
  case tooManyMarkers
  /// The context and totals markers prefix each other, a label is both an indicator and a
  /// section, two markers repeat, a listed section or a rule's section or group label would be
  /// read as an indicator, context or totals row, or a rule's group label is a listed section.
  case markersOverlap
  /// A rule names a section the markers do not list: no row is read in it, so the rule would
  /// never match.
  case sectionNotListed
}

/// What a row's month and labels resolve to.
public enum WorkbookRule: Equatable, Sendable {
  /// The month is before the first version.
  case noVersion
  /// No rule names the row (spec question 15).
  case unmapped
  case target(WorkbookTarget)
}

/// The mapping's rules for one line in one month (U-4): what Line detail's Sources list.
public struct LineMappingRules: Equatable, Sendable {
  /// The first month of the version in force.
  public let from: CalendarMonth
  public let groups: [WorkbookGroupRule]
  public let items: [WorkbookItemRule]

  public init(from: CalendarMonth, groups: [WorkbookGroupRule], items: [WorkbookItemRule]) {
    self.from = from
    self.groups = groups
    self.items = items
  }
}

/// The owner's mapping of workbook labels to targets, versioned by first month. Built only
/// through `validated`.
public struct WorkbookMapping: Equatable, Sendable {
  public static let maxVersions = 50
  public static let maxRules = 500
  public static let maxIndicators = 50
  public static let maxSections = 100

  public let markers: WorkbookMarkers
  public let versions: [WorkbookMappingVersion]
  /// The last day the import reads (owner, 2026-12-21; spec AT): later days are counted, not
  /// imported, and their stored entries go. Nil: no end.
  public let until: LocalDay?
  /// The markers in match form.
  let matched: Matched
  /// Each version's own rules over the ones it inherits, by match form.
  private let tables: [Table]

  struct Matched: Equatable, Sendable {
    let context: String
    let totals: String
    let indicators: Set<String>
    let sections: Set<String>

    /// Whether a label in match form starts with the context or the totals marker.
    func marked(_ form: String) -> Bool {
      WorkbookText.starts(form, with: context) || WorkbookText.starts(form, with: totals)
    }

    /// Whether a header row with this label can be read as a header: the row kinds test the
    /// indicators and the two prefix markers first.
    func header(_ form: String) -> Bool { !marked(form) && !indicators.contains(form) }
  }

  /// A rule's labels in match form: a group rule has no `group`, its label is the group.
  private struct Scope: Hashable, Sendable {
    let section: String?
    let group: String?
    let label: String
  }

  private struct Table: Equatable, Sendable {
    let from: CalendarMonth
    var groups: [Scope: WorkbookTarget]
    var items: [Scope: WorkbookTarget]
  }

  public static func validated(
    markers: WorkbookMarkers, versions: [WorkbookMappingVersion], until: LocalDay? = nil
  ) throws(WorkbookMappingProblem) -> WorkbookMapping {
    let matched = try match(markers)
    guard !versions.isEmpty else { throw .noVersions }
    guard versions.count <= maxVersions else { throw .tooManyVersions }
    guard zip(versions, versions.dropFirst()).allSatisfy({ $0.from < $1.from }) else {
      throw .versionsNotAscending
    }
    var tables: [Table] = []
    var current = Table(from: versions[0].from, groups: [:], items: [:])
    for version in versions {
      guard version.groups.count + version.items.count <= maxRules else { throw .tooManyRules }
      var groups: [Scope: WorkbookTarget] = [:]
      var items: [Scope: WorkbookTarget] = [:]
      for rule in version.groups {
        let scope = Scope(
          section: try label(rule.section), group: nil, label: try required(rule.group))
        try headers(section: scope.section, group: scope.label, matched)
        guard groups.updateValue(rule.target, forKey: scope) == nil else { throw .duplicateRule }
      }
      for rule in version.items {
        let scope = Scope(
          section: try label(rule.section), group: try label(rule.group),
          label: try required(rule.item))
        try headers(section: scope.section, group: scope.group, matched)
        guard items.updateValue(rule.target, forKey: scope) == nil else { throw .duplicateRule }
      }
      current = Table(
        from: version.from, groups: current.groups.merging(groups) { $1 },
        items: current.items.merging(items) { $1 })
      tables.append(current)
    }
    return WorkbookMapping(
      markers: markers, versions: versions, until: until, matched: matched, tables: tables)
  }

  private static func match(_ markers: WorkbookMarkers) throws(WorkbookMappingProblem) -> Matched {
    guard markers.indicators.count <= maxIndicators, markers.sections.count <= maxSections else {
      throw .tooManyMarkers
    }
    guard !markers.indicators.isEmpty else { throw .emptyLabel }
    let context = try required(markers.context)
    let totals = try required(markers.totals)
    var indicators = Set<String>()
    for label in markers.indicators {
      guard indicators.insert(try required(label)).inserted else { throw .markersOverlap }
    }
    var sections = Set<String>()
    for label in markers.sections {
      guard sections.insert(try required(label)).inserted else { throw .markersOverlap }
    }
    guard !WorkbookText.starts(context, with: totals), !WorkbookText.starts(totals, with: context),
      indicators.isDisjoint(with: sections)
    else { throw .markersOverlap }
    let matched = Matched(
      context: context, totals: totals, indicators: indicators, sections: sections)
    guard sections.allSatisfy({ !matched.marked($0) }) else { throw .markersOverlap }
    return matched
  }

  /// A rule's section and group labels must be readable as headers: a label the row kinds take
  /// for an indicator, context or totals row would never match, and its rows would be dropped
  /// or keep the scope above them. A section must be listed: no other header is read as one. A
  /// group may not be a listed section: a row with that label is read as the section.
  private static func headers(
    section: String?, group: String?, _ matched: Matched
  ) throws(WorkbookMappingProblem) {
    for form in [section, group].compactMap({ $0 }) where !matched.header(form) {
      throw .markersOverlap
    }
    if let group, matched.sections.contains(group) { throw .markersOverlap }
    if let section, !matched.sections.contains(section) { throw .sectionNotListed }
  }

  private static func required(_ text: String) throws(WorkbookMappingProblem) -> String {
    let form = WorkbookText.matchForm(text)
    guard !form.isEmpty else { throw .emptyLabel }
    return form
  }

  /// An optional scope label: nil stays nil, but an empty one is refused.
  private static func label(_ text: String?) throws(WorkbookMappingProblem) -> String? {
    guard let text else { return nil }
    return try required(text)
  }

  /// The rules in force in `month` whose target is the line `key` (U-4): the month's version
  /// with every rule it inherits, a later rule of the same scope replacing an earlier one, as
  /// `validated` builds its tables; labels as the file holds them, in file order. Nil when no
  /// version applies to the month.
  public func rules(for key: LineKey, in month: CalendarMonth) -> LineMappingRules? {
    let applying = versions.filter { $0.from <= month }
    guard let current = applying.last else { return nil }
    // `validated` has checked every label, so the match forms here are the tables' keys.
    let form = { (text: String?) in text.map(WorkbookText.matchForm) }
    var groups: [(scope: Scope, rule: WorkbookGroupRule)] = []
    var items: [(scope: Scope, rule: WorkbookItemRule)] = []
    for version in applying {
      for rule in version.groups {
        let scope = Scope(
          section: form(rule.section), group: nil, label: WorkbookText.matchForm(rule.group))
        if let index = groups.firstIndex(where: { $0.scope == scope }) {
          groups[index].rule = rule
        } else {
          groups.append((scope, rule))
        }
      }
      for rule in version.items {
        let scope = Scope(
          section: form(rule.section), group: form(rule.group),
          label: WorkbookText.matchForm(rule.item))
        if let index = items.firstIndex(where: { $0.scope == scope }) {
          items[index].rule = rule
        } else {
          items.append((scope, rule))
        }
      }
    }
    let target = WorkbookTarget.line(key)
    return LineMappingRules(
      from: current.from, groups: groups.map(\.rule).filter { $0.target == target },
      items: items.map(\.rule).filter { $0.target == target })
  }

  /// Whether a version applies to `month`.
  public func hasVersion(for month: CalendarMonth) -> Bool {
    tables.contains { $0.from <= month }
  }

  /// The rule for an item row of `month` (labels as the sheet holds them), most specific first:
  /// the item within its section and group, within its group, within its section, alone; then
  /// its group within its section, alone. A rule with a section matches only rows in it.
  public func rule(
    in month: CalendarMonth, section: String?, group: String?, item: String
  ) -> WorkbookRule {
    guard let table = tables.last(where: { $0.from <= month }) else { return .noVersion }
    let section = section.map(WorkbookText.matchForm)
    let group = group.map(WorkbookText.matchForm)
    let item = WorkbookText.matchForm(item)
    var tried: [WorkbookTarget?] = []
    if let section, let group {
      tried.append(table.items[Scope(section: section, group: group, label: item)])
    }
    if let group { tried.append(table.items[Scope(section: nil, group: group, label: item)]) }
    if let section { tried.append(table.items[Scope(section: section, group: nil, label: item)]) }
    tried.append(table.items[Scope(section: nil, group: nil, label: item)])
    if let group {
      if let section {
        tried.append(table.groups[Scope(section: section, group: nil, label: group)])
      }
      tried.append(table.groups[Scope(section: nil, group: nil, label: group)])
    }
    return tried.lazy.compactMap { $0 }.first.map(WorkbookRule.target) ?? .unmapped
  }
}

/// The one form labels, markers and rules are compared in: whitespace trimmed, NFC, and the
/// variation selectors U+FE0E and U+FE0F dropped, so `📝` matches `📝️`; case is kept.
enum WorkbookText {
  static func matchForm(_ text: String) -> String {
    var scalars = String.UnicodeScalarView()
    for scalar in text.precomposedStringWithCanonicalMapping.unicodeScalars
    where scalar != "\u{FE0E}" && scalar != "\u{FE0F}" {
      scalars.append(scalar)
    }
    return String(scalars).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Whether `text` starts with `prefix`, whole character by whole character (grapheme
  /// clusters), both in match form: `🧑` does not start `🧑‍🍳 Cooking` nor `🧑🏽 Coach`, so a
  /// skin-tone variant needs its own marker.
  static func starts(_ text: String, with prefix: String) -> Bool {
    text.starts(with: prefix)
  }
}
