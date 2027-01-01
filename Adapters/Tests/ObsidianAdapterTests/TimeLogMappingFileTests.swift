import Foundation
import MoonShineCore
import Testing

@testable import ObsidianAdapter

/// aTimeLogger's mapping file (AT): the vault's bounded YAML, strict keys, and the whole file
/// valid or none of it used. Every name here is invented.
@Suite struct TimeLogMappingFileTests {
  let folder: URL

  init() throws {
    folder = FileManager.default.temporaryDirectory.appending(
      path: "timelog-mapping-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  var file: URL { folder.appending(path: "atimelogger-mapping.yaml") }

  /// The error `text` gives, or nil when it reads.
  func refusal(_ text: String) throws -> TimeLogMappingFileError? {
    try Data(text.utf8).write(to: file)
    do {
      _ = try TimeLogMappingFile.read(file: file)
      return nil
    } catch {
      return error
    }
  }

  @Test func theFixtureReads() throws {
    let url = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../../fixtures/timelog/mapping.yaml").standardized
    let mapping = try TimeLogMappingFile.read(file: url)
    #expect(mapping.from == LocalDay(year: 2031, month: 2, day: 1))
    #expect(mapping.timeZone.identifier == "Europe/Riga")
    #expect(mapping.target(for: "Scales") == .line("violin"))
    #expect(mapping.target(for: "Scales ") == .line("piano"))
    #expect(mapping.target(for: "Tram + walk") == .lifeOps(.transport))
    #expect(mapping.target(for: "Pause") == .ignore)
    #expect(mapping.target(for: "scales") == nil)
    #expect(mapping.target(for: "Clip feed") == .lifeOps(.leaks))
    #expect(mapping.alsoWords.map(\.activity) == ["Scales"])
    #expect(mapping.alsoWords.map(\.words) == [["arpeggios", "warm-up"]])
    #expect(mapping.backgroundNames == ["Tram + walk"])
  }

  /// TD: `background` is exactly `true` or `false`, and never on an ignored activity.
  @Test func aRulesBackgroundIsTrueOrFalse() throws {
    let head = "from: 2031-02-01\ntime_zone: Europe/Riga\nactivities:\n"
    func rule(_ value: String, to target: String = "lifeops/transport") -> String {
      head + "  - { activity: Tram, to: \(target), background: \(value) }\n"
    }
    try Data(rule("true").utf8).write(to: file)
    #expect(try TimeLogMappingFile.read(file: file).backgroundNames == ["Tram"])
    try Data(rule("false").utf8).write(to: file)
    #expect(try TimeLogMappingFile.read(file: file).backgroundNames.isEmpty)
    let block = "  - activity: Tram\n    to: lifeops/transport\n    background: true\n"
    try Data((head + block).utf8).write(to: file)
    #expect(try TimeLogMappingFile.read(file: file).backgroundNames == ["Tram"])
    let cases: [(String, TimeLogMappingFileError)] = [
      (rule("True"), .invalid(.invalidValue, key: .background)),
      (rule("yes"), .invalid(.invalidValue, key: .background)),
      (rule("1"), .invalid(.invalidValue, key: .background)),
      (rule("TRUE"), .invalid(.invalidValue, key: .background)),
      (rule("[true]"), .invalid(.invalidValue, key: .background)),
      (rule(""), .invalid(.invalidValue, key: .background)),
      (rule("true", to: "ignore"), .refused(.backgroundIgnored)),
    ]
    for (text, error) in cases { #expect(try refusal(text) == error, "\(text)") }
    // A file without the key reads as before: no background.
    try Data((head + "  - { activity: Tram, to: lifeops/transport }\n").utf8).write(to: file)
    #expect(try TimeLogMappingFile.read(file: file).backgroundNames.isEmpty)
  }

  /// LT2c-5: a rule's optional `also`, a list of labels; the bounds are Core's.
  @Test func aRulesAlsoIsAListOfLabels() throws {
    let head = "from: 2031-02-01\ntime_zone: Europe/Riga\nactivities:\n"
    func rule(_ also: String) -> String {
      head + "  - { activity: Scales, to: violin, also: \(also) }\n"
    }
    #expect(try refusal(rule("[drill, \"warm up\"]")) == nil)
    // A repeat is dropped, not refused (PR #126 round 1, owner).
    #expect(try refusal(rule("[drill, Drill]")) == nil)
    let block = "  - activity: Scales\n    to: violin\n    also:\n      - drill\n"
    #expect(try refusal(head + block) == nil)
    let cases: [(String, TimeLogMappingFileError)] = [
      (rule("[]"), .invalid(.invalidValue, key: .also)),
      (rule("drill"), .invalid(.invalidValue, key: .also)),
      (rule("[drill, [nested]]"), .invalid(.invalidValue, key: .also)),
      (rule("[\"\"]"), .invalid(.invalidValue, key: .also)),
      (rule("[\(String(repeating: "a", count: 121))]"), .invalid(.invalidValue, key: .also)),
      (rule("[{ word: drill }]"), .invalid(.invalidValue, key: .also)),
      (
        rule("[" + (0...20).map { "w\($0)" }.joined(separator: ", ") + "]"),
        .refused(.tooManyAlsoWords)
      ),
    ]
    for (text, error) in cases { #expect(try refusal(text) == error, "\(text)") }
  }

  /// The ninth default reads in both mapping files (LT2c-5).
  @Test func leaksIsADefaultTarget() {
    #expect(WorkbookMappingFile.target("lifeops/leaks") == .lifeOps(.leaks))
    #expect(WorkbookMappingFile.target("lifeops/leak") == nil)
  }

  @Test func theActivitiesAreOptional() throws {
    #expect(try refusal("from: 2031-02-01\ntime_zone: Europe/Riga\n") == nil)
  }

  @Test func eachKeyIsChecked() throws {
    let zone = "time_zone: Europe/Riga\n"
    let head = "from: 2031-02-01\n" + zone
    let cases: [(String, TimeLogMappingFileError)] = [
      (zone, .invalid(.invalidValue, key: .from)),
      ("from: 2031-02\n" + zone, .invalid(.invalidValue, key: .from)),
      ("from: 2031-02-30\n" + zone, .invalid(.invalidValue, key: .from)),
      ("from: 1931-02-01\n" + zone, .invalid(.invalidValue, key: .from)),
      ("from: 2031-02-01\n", .invalid(.invalidValue, key: .timeZone)),
      ("from: 2031-02-01\ntime_zone: Riga\n", .invalid(.invalidValue, key: .timeZone)),
      ("from: 2031-02-01\ntime_zone: GMT+2\n", .invalid(.invalidValue, key: .timeZone)),
      (head + "groups: []\n", .invalid(.invalidValue, key: .root)),
      (head + "activities: Scales\n", .invalid(.invalidValue, key: .activities)),
      (
        head + "activities:\n  - { activity: Scales, group: Music, to: violin }\n",
        .invalid(.invalidValue, key: .activities)
      ),
      (head + "activities:\n  - { to: violin }\n", .invalid(.invalidValue, key: .activity)),
      (head + "activities:\n  - { activity: Scales }\n", .invalid(.invalidValue, key: .to)),
      (
        head + "activities:\n  - { activity: Nap, to: lifeops/naps }\n",
        .invalid(.invalidValue, key: .to)
      ),
      (
        head + "activities:\n  - { activity: Nap, to: lifeops }\n",
        .refused(.uncategorisedLifeOps)
      ),
      (
        head + "activities:\n  - { activity: Nap, to: a }\n  - { activity: Nap, to: b }\n",
        .refused(.duplicateRule)
      ),
    ]
    for (text, error) in cases { #expect(try refusal(text) == error, "\(text)") }
  }

  @Test func theFileItselfIsChecked() throws {
    #expect(TimeLogMappingFile.forImport(file: file) == .failure(.mappingMissing))
    try Data([0xFF, 0xFE]).write(to: file)
    #expect(throws: TimeLogMappingFileError.invalid(.notUTF8, key: .root)) {
      try TimeLogMappingFile.read(file: file)
    }
    #expect(TimeLogMappingFile.forImport(file: file) == .failure(.mappingInvalid))
    #expect(try refusal(String(repeating: "# note\n", count: 20_000)) == .tooLarge)
    try FileManager.default.removeItem(at: file)
    try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
    #expect(throws: TimeLogMappingFileError.unreadable) {
      try TimeLogMappingFile.read(file: file)
    }
  }
}
