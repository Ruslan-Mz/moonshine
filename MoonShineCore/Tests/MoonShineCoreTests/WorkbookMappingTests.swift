import Foundation
import Testing

@testable import MoonShineCore

/// The mapping's rules (spec X3): validation, cumulative versions and the lookup order. Every
/// label here is invented.
@Suite struct WorkbookMappingTests {
  let markers = WorkbookMarkers(
    context: "📝", totals: "TOTAL", indicators: ["SIGNALS"], sections: ["🌳 CRAFT"])
  let january = CalendarMonth(year: 2031, month: 1)!
  let june = CalendarMonth(year: 2031, month: 6)!
  let july = CalendarMonth(year: 2031, month: 7)!

  func version(
    _ month: CalendarMonth, groups: [WorkbookGroupRule] = [], items: [WorkbookItemRule] = []
  ) -> WorkbookMappingVersion {
    WorkbookMappingVersion(from: month, groups: groups, items: items)
  }

  func refusal(
    markers: WorkbookMarkers? = nil, _ versions: [WorkbookMappingVersion]
  ) -> WorkbookMappingProblem? {
    do {
      _ = try WorkbookMapping.validated(markers: markers ?? self.markers, versions: versions)
      return nil
    } catch {
      return error
    }
  }

  // MARK: Validation

  @Test func aMappingNeedsAVersion() {
    #expect(refusal([]) == .noVersions)
  }

  @Test func fiftyOneVersionsAreTooMany() {
    let months = (0..<51).map { CalendarMonth(year: 2031 + $0 / 12, month: $0 % 12 + 1)! }
    #expect(refusal(months.map { version($0) }) == .tooManyVersions)
    #expect(refusal(months.prefix(50).map { version($0) }) == nil)
  }

  @Test func versionsMustAscendStrictly() {
    #expect(refusal([version(july), version(january)]) == .versionsNotAscending)
    #expect(refusal([version(july), version(july)]) == .versionsNotAscending)
  }

  @Test func fiveHundredAndOneRulesAreTooMany() {
    let groups = (0..<250).map { WorkbookGroupRule(group: "G\($0)", target: .ignore) }
    let items = (0..<251).map { WorkbookItemRule(item: "I\($0)", target: .ignore) }
    #expect(refusal([version(january, groups: groups, items: items)]) == .tooManyRules)
    #expect(refusal([version(january, groups: groups, items: Array(items.prefix(250)))]) == nil)
  }

  @Test func aRuleRepeatedInOneVersionIsRefused() {
    let item = WorkbookItemRule(item: "Scales", group: "🎻 Music", target: .ignore)
    let same = WorkbookItemRule(item: " Scales ", group: "🎻 Music", target: .line("violin"))
    #expect(refusal([version(january, items: [item, same])]) == .duplicateRule)
    let group = WorkbookGroupRule(group: "🎻 Music", target: .ignore)
    #expect(refusal([version(january, groups: [group, group])]) == .duplicateRule)
    // The same label in another scope is another rule.
    let elsewhere = WorkbookItemRule(item: "Scales", target: .ignore)
    #expect(refusal([version(january, items: [item, elsewhere])]) == nil)
  }

  @Test func emptyLabelsAndMarkersAreRefused() {
    #expect(
      refusal([version(january, items: [WorkbookItemRule(item: "  ", target: .ignore)])])
        == .emptyLabel)
    #expect(
      refusal([
        version(january, groups: [WorkbookGroupRule(group: "G", section: " ", target: .ignore)])
      ])
        == .emptyLabel)
    let noContext = WorkbookMarkers(context: " ", totals: "TOTAL", indicators: ["SIGNALS"])
    #expect(refusal(markers: noContext, [version(january)]) == .emptyLabel)
    let noIndicators = WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: [])
    #expect(refusal(markers: noIndicators, [version(january)]) == .emptyLabel)
  }

  @Test func markersMustNotOverlap() {
    let prefixed = WorkbookMarkers(context: "TOT", totals: "TOTAL", indicators: ["SIGNALS"])
    #expect(refusal(markers: prefixed, [version(january)]) == .markersOverlap)
    let both = WorkbookMarkers(
      context: "📝", totals: "TOTAL", indicators: ["SIGNALS"], sections: ["SIGNALS"])
    #expect(refusal(markers: both, [version(january)]) == .markersOverlap)
    // FE0F does not tell two markers apart.
    let selector = WorkbookMarkers(context: "📝\u{FE0F}", totals: "📝", indicators: ["SIGNALS"])
    #expect(refusal(markers: selector, [version(january)]) == .markersOverlap)
  }

  @Test func aHeaderLabelTheRowKindsReadAsAMarkerIsRefused() {
    let sections = WorkbookMarkers(
      context: "📝", totals: "TOTAL", indicators: ["SIGNALS"], sections: ["📝 WRITING"])
    #expect(refusal(markers: sections, [version(january)]) == .markersOverlap)
    let groups: [WorkbookGroupRule] = [
      WorkbookGroupRule(group: "SIGNALS", target: .ignore),
      WorkbookGroupRule(group: "📝\u{FE0F} Drafts", target: .ignore),
      WorkbookGroupRule(group: "TOTALS", target: .ignore),
      WorkbookGroupRule(group: "G", section: "TOTAL work", target: .ignore),
    ]
    for rule in groups {
      #expect(refusal([version(january, groups: [rule])]) == .markersOverlap, "\(rule)")
    }
    let items: [WorkbookItemRule] = [
      WorkbookItemRule(item: "I", group: "SIGNALS", target: .ignore),
      WorkbookItemRule(item: "I", section: "📝 WRITING", target: .ignore),
    ]
    for rule in items {
      #expect(refusal([version(january, items: [rule])]) == .markersOverlap, "\(rule)")
    }
    // A label that only contains a marker is a header.
    let inner = WorkbookGroupRule(group: "My TOTAL", section: "🌳 CRAFT", target: .ignore)
    #expect(refusal([version(january, groups: [inner])]) == nil)
  }

  @Test func aRuleScopedToASectionTheMarkersDoNotListIsRefused() {
    let group = WorkbookGroupRule(group: "G", section: "🏠 HOME", target: .ignore)
    #expect(refusal([version(january, groups: [group])]) == .sectionNotListed)
    let item = WorkbookItemRule(item: "I", group: "G", section: "🏠 HOME", target: .ignore)
    #expect(refusal([version(january, items: [item])]) == .sectionNotListed)
    // A listed section, in any of its forms, is a scope.
    let listed = WorkbookItemRule(item: "I", section: " 🌳\u{FE0F} CRAFT", target: .ignore)
    #expect(refusal([version(january, items: [listed])]) == nil)
  }

  @Test func aGroupRuleNamedForAListedSectionIsRefused() {
    let rules: [WorkbookGroupRule] = [
      WorkbookGroupRule(group: "🌳 CRAFT", target: .ignore),
      WorkbookGroupRule(group: "🌳\u{FE0F} CRAFT", section: "🌳 CRAFT", target: .ignore),
    ]
    for rule in rules {
      #expect(refusal([version(january, groups: [rule])]) == .markersOverlap, "\(rule)")
    }
  }

  @Test func anItemRuleWhoseGroupIsAListedSectionIsRefused() {
    let rules: [WorkbookItemRule] = [
      WorkbookItemRule(item: "I", group: "🌳 CRAFT", target: .ignore),
      WorkbookItemRule(item: "I", group: "🌳\u{FE0F} CRAFT", section: "🌳 CRAFT", target: .ignore),
    ]
    for rule in rules {
      #expect(refusal([version(january, items: [rule])]) == .markersOverlap, "\(rule)")
    }
  }

  @Test func aMarkerPrefixesWholeCharactersOnly() {
    let person = WorkbookMarkers(context: "🧑", totals: "TOTAL", indicators: ["SIGNALS"])
    // 🧑‍🍳 is one character that only begins with 🧑: a header, not a context row.
    let cooking = WorkbookGroupRule(group: "🧑\u{200D}🍳 Cooking", target: .ignore)
    #expect(refusal(markers: person, [version(january, groups: [cooking])]) == nil)
    let toned = WorkbookGroupRule(group: "🧑🏽 Coach", target: .ignore)
    #expect(refusal(markers: person, [version(january, groups: [toned])]) == nil)
    let plain = WorkbookGroupRule(group: "🧑 Coach", target: .ignore)
    #expect(refusal(markers: person, [version(january, groups: [plain])]) == .markersOverlap)
  }

  @Test func tooManyMarkersAreRefused() {
    let indicators = WorkbookMarkers(
      context: "📝", totals: "TOTAL", indicators: (0..<51).map { "S\($0)" })
    #expect(refusal(markers: indicators, [version(january)]) == .tooManyMarkers)
    let sections = WorkbookMarkers(
      context: "📝", totals: "TOTAL", indicators: ["SIGNALS"], sections: (0..<101).map { "S\($0)" })
    #expect(refusal(markers: sections, [version(january)]) == .tooManyMarkers)
  }

  // MARK: Versions and lookup

  @Test func aMonthBeforeTheFirstVersionHasNoRule() throws {
    let mapping = try WorkbookMapping.validated(markers: markers, versions: [version(june)])
    #expect(mapping.rule(in: january, section: nil, group: "G", item: "I") == .noVersion)
    #expect(mapping.rule(in: june, section: nil, group: "G", item: "I") == .unmapped)
  }

  @Test func aLaterVersionInheritsAndOverrides() throws {
    let mapping = try WorkbookMapping.validated(
      markers: markers,
      versions: [
        version(
          january, groups: [WorkbookGroupRule(group: "🎻 Music", target: .line("violin"))],
          items: [WorkbookItemRule(item: "Scales", target: .line("piano"))]),
        version(july, items: [WorkbookItemRule(item: "Scales", target: .line("violin"))]),
      ])
    #expect(
      mapping.rule(in: june, section: nil, group: nil, item: "Scales") == .target(.line("piano")))
    #expect(
      mapping.rule(in: july, section: nil, group: nil, item: "Scales") == .target(.line("violin")))
    // The group rule is inherited.
    #expect(
      mapping.rule(
        in: CalendarMonth(year: 2032, month: 3)!, section: nil, group: "🎻 Music", item: "Etude")
        == .target(.line("violin")))
  }

  @Test func theMostSpecificRuleWins() throws {
    let s = "🌳 CRAFT"
    let g = "🎻 Music"
    let rules: [WorkbookItemRule] = [
      WorkbookItemRule(item: "A", group: g, section: s, target: .line("one")),
      WorkbookItemRule(item: "A", group: g, target: .line("two")),
      WorkbookItemRule(item: "A", section: s, target: .line("three")),
      WorkbookItemRule(item: "A", target: .line("four")),
    ]
    let groups = [
      WorkbookGroupRule(group: g, section: s, target: .line("five")),
      WorkbookGroupRule(group: g, target: .line("six")),
    ]
    let mapping = try WorkbookMapping.validated(
      markers: markers, versions: [version(january, groups: groups, items: rules)])
    let rule = { (section: String?, group: String?, item: String) in
      mapping.rule(in: january, section: section, group: group, item: item)
    }
    #expect(rule(s, g, "A") == .target(.line("one")))
    #expect(rule(nil, g, "A") == .target(.line("two")))
    #expect(rule(s, "Other", "A") == .target(.line("three")))
    #expect(rule(nil, nil, "A") == .target(.line("four")))
    #expect(rule(s, g, "B") == .target(.line("five")))
    #expect(rule(nil, g, "B") == .target(.line("six")))
    // A section rule matches only rows in that section.
    #expect(rule("🏠 HOME", g, "B") == .target(.line("six")))
    #expect(rule("🏠 HOME", "Other", "B") == .unmapped)
  }

  @Test func labelsMatchInOneForm() throws {
    let mapping = try WorkbookMapping.validated(
      markers: markers,
      versions: [
        version(january, items: [WorkbookItemRule(item: "Caf\u{E9} ✍", target: .ignore)])
      ])
    // NFD, spaces and a variation selector do not keep a label from its rule.
    #expect(
      mapping.rule(in: january, section: nil, group: nil, item: "  Cafe\u{301} ✍\u{FE0F} ")
        == .target(.ignore))
    // Case does.
    #expect(mapping.rule(in: january, section: nil, group: nil, item: "CAF\u{C9} ✍") == .unmapped)
  }
}
