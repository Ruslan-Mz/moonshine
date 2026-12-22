import Foundation
import MoonShineCore
import Testing

@testable import ObsidianAdapter

/// The markers every file here starts with.
private let markers = """
  markers:
    context: "📝"
    totals: TOTAL
    indicators: [SIGNALS, "⏰ Wake"]
    sections: ["🌳 CRAFT", "🏠 HOME"]

  """

/// The workbook's mapping file (X3): bounded YAML with the vault's guards, strict keys, and the
/// whole file valid or none of it used. Every label here is invented.
@Suite struct WorkbookMappingFileTests {
  let folder: URL

  init() throws {
    folder = FileManager.default.temporaryDirectory.appending(
      path: "workbook-mapping-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  var file: URL { folder.appending(path: "workbook-mapping.yaml") }

  func write(_ text: String) throws {
    try Data(text.utf8).write(to: file)
  }

  func read() throws(WorkbookMappingFileError) -> WorkbookMapping {
    try WorkbookMappingFile.read(file: file)
  }

  /// The error `text` gives, or nil when it reads.
  func refusal(_ text: String) throws -> WorkbookMappingFileError? {
    try write(text)
    do {
      _ = try read()
      return nil
    } catch {
      return error
    }
  }

  @Test func theFixtureReads() throws {
    let url = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../../fixtures/workbook/mapping.yaml").standardized
    let mapping = try WorkbookMappingFile.read(file: url)
    #expect(mapping.versions.count == 2)
    #expect(mapping.markers.sections == ["🌳 CRAFT", "🏠 HOME"])
  }

  /// The optional last day (spec AT): absent is none; a day reads; anything else is invalid at
  /// `until`.
  @Test func untilIsAnOptionalDay() throws {
    let versions = """
      versions:
        - from: 2031-01
          groups: []

      """
    try write(markers + versions)
    #expect(try read().until == nil)
    try write(markers + versions + "until: 2031-01-31\n")
    #expect(try read().until == LocalDay(year: 2031, month: 1, day: 31))
    for wrong in ["2031-01", "2031-02-30", "31.01.2031", "1999-12-31", "[2031-01-31]"] {
      #expect(
        try refusal(markers + versions + "until: \(wrong)\n")
          == .invalid(.invalidValue, key: .until))
    }
  }

  @Test func aFileReadsItsMarkersVersionsAndRules() throws {
    try write(
      markers + """
        versions:
          - from: "2031-01"
            groups:
              - { group: "🎻 Music", to: violin }
              - { group: "🍳 Kitchen", section: "🏠 HOME", to: lifeops/cooking }
              - { group: "🧹 Chores", to: lifeops }
            items:
              - { item: Scales, to: piano }
              - { item: Warm-up, group: "🎻 Music", to: ignore }
              - { item: Probe, section: "🌳 CRAFT", group: Lab, to: lab-time }
          - from: "2031-07"
            items:
              - { item: Scales, to: violin }

        """)
    let mapping = try read()
    let january = CalendarMonth(year: 2031, month: 1)!
    #expect(
      mapping
        == (try WorkbookMapping.validated(
          markers: WorkbookMarkers(
            context: "📝", totals: "TOTAL", indicators: ["SIGNALS", "⏰ Wake"],
            sections: ["🌳 CRAFT", "🏠 HOME"]),
          versions: [
            WorkbookMappingVersion(
              from: january,
              groups: [
                WorkbookGroupRule(group: "🎻 Music", target: .line("violin")),
                WorkbookGroupRule(
                  group: "🍳 Kitchen", section: "🏠 HOME", target: .lifeOps("cooking")),
                WorkbookGroupRule(group: "🧹 Chores", target: .lifeOps(nil)),
              ],
              items: [
                WorkbookItemRule(item: "Scales", target: .line("piano")),
                WorkbookItemRule(item: "Warm-up", group: "🎻 Music", target: .ignore),
                WorkbookItemRule(
                  item: "Probe", group: "Lab", section: "🌳 CRAFT", target: .line("lab-time")),
              ]),
            WorkbookMappingVersion(
              from: CalendarMonth(year: 2031, month: 7)!, groups: [],
              items: [WorkbookItemRule(item: "Scales", target: .line("violin"))]),
          ])))
  }

  @Test func aMissingFileIsAnError() {
    #expect(throws: WorkbookMappingFileError.missing) { try read() }
  }

  @Test func aLinkAFolderAndAnUnreadableFileAreUnreadable() throws {
    let target = folder.appending(path: "elsewhere.yaml")
    try Data((markers + "versions: [{ from: \"2031-01\" }]\n").utf8).write(to: target)
    try FileManager.default.createSymbolicLink(at: file, withDestinationURL: target)
    #expect(throws: WorkbookMappingFileError.unreadable) { try read() }
    try FileManager.default.removeItem(at: file)
    try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
    #expect(throws: WorkbookMappingFileError.unreadable) { try read() }
  }

  /// For the import (X4): a missing file is its own kind, every other problem one more.
  @Test func theImportSeesAMissingFileAndAnyOtherProblemAsKinds() throws {
    #expect(WorkbookMappingFile.forImport(file: file) == .failure(.mappingMissing))
    try write("markers: [\n")
    #expect(WorkbookMappingFile.forImport(file: file) == .failure(.mappingInvalid))
    try write(markers + "versions: [{ from: \"2031-01\" }]\n")
    #expect(try WorkbookMappingFile.forImport(file: file).get() == read())
    try FileManager.default.removeItem(at: file)
    try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
    #expect(WorkbookMappingFile.forImport(file: file) == .failure(.mappingInvalid))
  }

  @Test func aFileOverSixtyFourKiBIsTooLarge() throws {
    #expect(try refusal("#" + String(repeating: "x", count: 64 * 1024) + "\n") == .tooLarge)
  }

  @Test func aFileThatIsNotUTF8IsInvalid() throws {
    try Data([0x6D, 0x3A, 0xFF, 0x0A]).write(to: file)
    #expect(throws: WorkbookMappingFileError.invalid(.notUTF8, key: .root)) { try read() }
  }

  @Test func anAnchorWithAnAliasIsRefusedBeforeParsing() throws {
    let text = markers + "versions:\n  - &v { from: \"2031-01\" }\n  - *v\n"
    #expect(try refusal(text) == .invalid(.yamlAnchor, key: .root))
  }

  @Test(arguments: invalidFiles)
  func eachInvalidFileIsRefusedWithItsKindAndKey(
    _ text: String, _ expected: WorkbookMappingFileError
  ) throws {
    #expect(try refusal(text) == expected)
  }

  static let invalidFiles: [(String, WorkbookMappingFileError)] = [
    // The root.
    ("versions: []\n", WorkbookMappingFileError.invalid(.invalidValue, key: .markers)),
    (
      markers + "versions: [{ from: \"2031-01\" }]\nextra: 1\n", .invalid(.invalidValue, key: .root)
    ),
    (markers, .invalid(.invalidValue, key: .versions)),
    ("- a\n", .invalid(.malformedYAML, key: .root)),
    // Markers.
    (
      "markers: { totals: T, indicators: [S] }\nversions: [{ from: \"2031-01\" }]\n",
      .invalid(.invalidValue, key: .markers)
    ),
    (
      "markers: { context: C, totals: T }\nversions: [{ from: \"2031-01\" }]\n",
      .invalid(.invalidValue, key: .markers)
    ),
    (
      "markers: { context: C, totals: T, indicators: S }\nversions: [{ from: \"2031-01\" }]\n",
      .invalid(.invalidValue, key: .markers)
    ),
    (
      "markers: { context: C, totals: T, indicators: [S], sections: S2 }\n"
        + "versions: [{ from: \"2031-01\" }]\n",
      .invalid(.invalidValue, key: .markers)
    ),
    (
      "markers: { context: C, totals: T, indicators: [S], colour: red }\n"
        + "versions: [{ from: \"2031-01\" }]\n",
      .invalid(.invalidValue, key: .markers)
    ),
    // Versions.
    (markers + "versions: [{ from: \"2031-1\" }]\n", .invalid(.invalidValue, key: .from)),
    (markers + "versions: [{ from: \"1999-01\" }]\n", .invalid(.invalidValue, key: .from)),
    (markers + "versions: [{ from: \"2031-13\" }]\n", .invalid(.invalidValue, key: .from)),
    (markers + "versions: [{ groups: [] }]\n", .invalid(.invalidValue, key: .from)),
    (
      markers + "versions: [{ from: \"2031-01\", notes: x }]\n",
      .invalid(.invalidValue, key: .versions)
    ),
    (markers + "versions: {}\n", .invalid(.invalidValue, key: .versions)),
    // Rules.
    (
      markers + "versions: [{ from: \"2031-01\", items: [{ to: x }] }]\n",
      .invalid(.invalidValue, key: .rule)
    ),
    (
      markers + "versions: [{ from: \"2031-01\", groups: [{ group: G, item: I, to: x }] }]\n",
      .invalid(.invalidValue, key: .rule)
    ),
    (
      markers + "versions: [{ from: \"2031-01\", items: [{ item: I, colour: red, to: x }] }]\n",
      .invalid(.invalidValue, key: .rule)
    ),
    (
      markers + "versions: [{ from: \"2031-01\", items: [{ item: [I], to: x }] }]\n",
      .invalid(.invalidValue, key: .rule)
    ),
    // Targets.
    (
      markers + "versions: [{ from: \"2031-01\", items: [{ item: I }] }]\n",
      .invalid(.invalidValue, key: .to)
    ),
    (
      markers + "versions: [{ from: \"2031-01\", items: [{ item: I, to: ~ }] }]\n",
      .invalid(.invalidValue, key: .to)
    ),
    (
      markers + "versions: [{ from: \"2031-01\", items: [{ item: I, to: Violin }] }]\n",
      .invalid(.invalidValue, key: .to)
    ),
    (
      markers + "versions: [{ from: \"2031-01\", items: [{ item: I, to: lifeops/garden }] }]\n",
      .invalid(.invalidValue, key: .to)
    ),
    (
      markers + "versions: [{ from: \"2031-01\", items: [{ item: I, to: \"lifeops/\" }] }]\n",
      .invalid(.invalidValue, key: .to)
    ),
    // The mapping's own rules.
    (
      markers
        + "versions: [{ from: \"2031-01\", items: [{ item: I, to: a }, { item: I, to: b }] }]\n",
      .refused(.duplicateRule)
    ),
    (
      markers + "versions: [{ from: \"2031-07\" }, { from: \"2031-01\" }]\n",
      .refused(.versionsNotAscending)
    ),
  ]

  @Test func aLabelFollowsTheLineNameRule() throws {
    let rule = { (item: String) in
      markers + "versions: [{ from: \"2031-01\", items: [{ item: \"\(item)\", to: ignore }] }]\n"
    }
    #expect(try refusal(rule(String(repeating: "é", count: 120))) == nil)
    #expect(
      try refusal(rule(String(repeating: "é", count: 121))) == .invalid(.invalidValue, key: .rule))
    #expect(try refusal(rule("A\u{7}B")) != nil)
  }

  @Test func fiftyOneVersionsAndFiveHundredAndOneRulesAreRefused() throws {
    let versions = (0..<51).map {
      "  - { from: \"\(2031 + $0 / 12)-\(String(format: "%02d", $0 % 12 + 1))\" }"
    }
    #expect(
      try refusal(markers + "versions:\n" + versions.joined(separator: "\n") + "\n")
        == .refused(.tooManyVersions))
    let items = (0..<501).map { "      - { item: I\($0), to: ignore }" }
    #expect(
      try refusal(
        markers + "versions:\n  - from: \"2031-01\"\n    items:\n" + items.joined(separator: "\n")
          + "\n") == .refused(.tooManyRules))
  }

  /// The owner's labels are his: an error names a kind and a fixed key only.
  @Test func noErrorNamesALabel() throws {
    for text in [
      "Secretlabel: 1\n" + markers + "versions: [{ from: \"2031-01\" }]\n",
      markers
        + "versions: [{ from: \"2031-01\", items: [{ item: Secretlabel, to: Secretlabel }] }]\n",
      markers + "versions: [{ from: \"2031-01\", items: "
        + "[{ item: Secretlabel, Secretlabel: x, to: a }] }]\n",
      markers + "versions: [{ from: \"Secretlabel\" }]\n",
    ] {
      let error = try refusal(text)
      #expect(error != nil)
      #expect(!String(describing: error).contains("Secretlabel"))
      #expect(!String(reflecting: error).contains("Secretlabel"))
    }
  }
}
