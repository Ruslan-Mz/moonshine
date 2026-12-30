import Foundation
import MoonShineCore
import Testing

@testable import ObsidianAdapter

/// HZ-1 (vault contract v0.10, §2.4): `essence` on lines and horizon notes, a corridor's target
/// years and a quarter note's focus ids. A bad phrase costs the phrase and nothing else. Every
/// phrase and key is invented.
@Suite struct VaultEssenceTests {
  /// Notes at their paths (frontmatter only), read once.
  func read(_ notes: [String: String]) throws -> VaultRead {
    let vault = try TemporaryVault()
    for (path, yaml) in notes { try vault.write(path, note(yaml)) }
    return try ObsidianVault(root: vault.root, timeZone: moscow).read()
  }

  func essenceProblems(_ read: VaultRead) -> [String] {
    problems(
      read.issues.filter {
        guard case .vault(_, _, let problem) = $0 else { return false }
        return problem.kind == .essenceInvalid
      })
  }

  /// A budget note with one line `walks` that has `essence: <value>`, on line 8 of the file.
  func budget(essence: String) -> String {
    "moonshine: budget\nlines:\n  - id: walks\n    name: Walks\n    block: Outside\n"
      + "    state: active\n    essence: \(essence)\n  - {id: tea, name: Tea, block: In, state: active}"
  }

  /// Values that break the rule: too long, a list, a separator libyaml breaks lines at, a tab,
  /// empty, blanks alone (round 1, O2).
  static let broken = [
    "\"\(String(repeating: "w", count: 121))\"", "[one, two]", "\"one\\u2028two\"",
    "\"one\\u0085two\"", "\"one\\ttwo\"", "\"\"", "{a: b}", "\" \"", "\"\\u00A0\\u200B\"",
  ]

  @Test func aLineCarriesItsPhrase() throws {
    let read = try read(["b.md": budget(essence: "\"Rain or shine: the long way round.\"")])
    #expect(read.lines.read.map(\.essence) == ["Rain or shine: the long way round.", nil])
    #expect(read.lines.isComplete)
    #expect(essenceProblems(read).isEmpty)
  }

  /// The line is read without its phrase, the read of `lines:` stays complete, and the problem
  /// names the key and line only.
  @Test func aBadPhraseCostsALineOnlyItsPhrase() throws {
    for bad in Self.broken {
      let read = try read(["b.md": budget(essence: bad)])
      #expect(read.lines.read.map(\.key) == ["walks", "tea"], "\(bad)")
      #expect(read.lines.read.map(\.essence) == [nil, nil], "\(bad)")
      #expect(read.lines.isComplete, "\(bad)")
      #expect(essenceProblems(read) == ["b.md:8:essenceInvalid (lines.essence)"], "\(bad)")
    }
  }

  @Test func theFourHorizonTypesCarryTheirPhrase() throws {
    for (type, keys) in [
      ("quarter_focus", "quarter: 2031-Q2"), ("year_artifacts", "year: 2031"),
      ("horizon_corridor", "horizons: [2040]"), ("lifetime", "title: Whole"),
    ] {
      let yaml = "type: \(type)\n\(keys)\nessence: Slow mornings, then the bench."
      let read = try read(["n.md": yaml])
      #expect(read.notes.map(\.essence) == ["Slow mornings, then the bench."], "\(type)")
      #expect(essenceProblems(read).isEmpty, "\(type)")
    }
  }

  /// `essence:` with no value and `essence: null` are no phrase, and no problem (round 1).
  @Test func anEmptyOrNullPhraseIsNoPhrase() throws {
    for empty in ["", " null", " ~"] {
      let read = try read([
        "n.md": "type: lifetime\nessence:\(empty)", "b.md": budget(essence: "null"),
      ])
      #expect(read.notes.first { $0.path == "n.md" }?.essence == nil, "\(empty)")
      #expect(read.lines.read.map(\.essence) == [nil, nil], "\(empty)")
      #expect(essenceProblems(read).isEmpty, "\(empty)")
    }
  }

  /// On any other note, the budget note of another type included, `essence` is an unknown key:
  /// not read and no problem, whatever its value.
  @Test func onAnyOtherNoteThePhraseIsNotRead() throws {
    let read = try read([
      "m.md": "type: month_plan\nmonth: 2031-05\nessence: [not, a, phrase]",
      "b.md": "moonshine: budget\ntype: strategic\nessence: A plan.\nlines:\n"
        + "  - {id: tea, name: Tea, block: In, state: active}",
    ])
    #expect(read.notes.count == 2)
    #expect(read.notes.allSatisfy { $0.essence == nil })
    #expect(essenceProblems(read).isEmpty)
  }

  /// The note is read without its phrase and is not skipped; the live check counts the key.
  @Test func aBadPhraseCostsANoteOnlyItsPhrase() throws {
    for bad in Self.broken {
      let read = try read(["n.md": "type: horizon_corridor\nhorizons: [2040]\nessence: \(bad)"])
      #expect(read.notes.map(\.targetYears) == [[2040]], "\(bad)")
      #expect(read.notes.map(\.essence) == [nil], "\(bad)")
      #expect(read.unread == .nothing, "\(bad)")
      #expect(essenceProblems(read) == ["n.md:4:essenceInvalid (notes.essence)"], "\(bad)")
      #expect(read.noteProblemKeys["notes.essence"] == 1, "\(bad)")
    }
  }

  /// From `horizons` or from a `period` list, sorted and each once; a corridor with a period
  /// keeps its target years beside it. No other note has any.
  @Test func aCorridorKeepsItsTargetYearsSortedOnce() throws {
    let read = try read([
      "a.md": "type: horizon_corridor\nhorizons: [2051, 2036, 2041, 2036]",
      "b.md": "type: horizon_corridor\nperiod: \"2045, 2035,2035\"",
      "c.md": "type: horizon_corridor\nperiod_start: 2030\nperiod_end: 2034\nhorizons: [2060]",
      "d.md": "type: year_artifacts\nyear: 2031",
      "e.md": "type: horizon_corridor\nperiod_start: 2030\nperiod_end: 2034",
    ])
    #expect(read.notes.map(\.targetYears) == [[2036, 2041, 2051], [2035, 2045], [2060], [], []])
    #expect(read.notes[2].scale == .years(5))
  }

  /// One year, however the corridor writes it, stands as one target year counted from the shown
  /// year (round 1, O1).
  @Test(arguments: ["horizons: [2037]", "period: 2037", "period_start: 2037\nperiod_end: 2037"])
  func oneYearIsOneTargetYearHoweverItIsWritten(_ keys: String) throws {
    let read = try read(["c.md": "type: horizon_corridor\n\(keys)"])
    let notes = read.notes.map {
      NoteRef(
        id: .generate(), refs: [], path: $0.path, title: $0.title, type: $0.type, scale: $0.scale,
        period: $0.period, parentLink: $0.parentLink, lineKey: $0.lineKey, status: $0.status,
        essence: $0.essence, targetYears: $0.targetYears, focusArtifacts: $0.focusArtifacts)
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = moscow
    let now = try #require(calendar.date(from: DateComponents(year: 2031, month: 11, day: 2)))
    let overview = Overview(workspace: Workspace(timeZone: moscow, notes: notes), now: now)
    #expect(
      overview.horizons(of: .quarter(year: 2031, quarter: 4)).rungs.map(\.place) == [
        .targetYears([2037], distance: 6)
      ])
  }

  /// `focus[].artifact` ids in order, each once, with no cap of their own; values that are no
  /// id, items without one and items that are not mappings are left out. Only a quarter note's.
  @Test func aQuarterNoteKeepsItsFocusIdsInOrderOnce() throws {
    let entries = (1...110).map { "  - {title: T, artifact: y-\($0)}" }.joined(separator: "\n")
    let read = try read([
      "a.md": "type: quarter_focus\nquarter: 2031-Q2\nfocus:\n  - {title: A, artifact: y-second}\n"
        + "  - {title: B, artifact: y-first}\n  - {title: C, artifact: Not An Id}\n"
        + "  - {title: D}\n  - plain text\n  - {title: E, artifact: y-second}",
      "b.md": "type: quarter_focus\nquarter: 2031-Q3\nfocus:\n\(entries)",
      "c.md": "type: year_artifacts\nyear: 2031\nfocus:\n  - {title: A, artifact: y-one}",
    ])
    #expect(read.notes[0].focusArtifacts == ["y-second", "y-first"])
    #expect(read.notes[1].focusArtifacts == (1...110).map { "y-\($0)" })
    #expect(read.notes[2].focusArtifacts.isEmpty)
  }

  /// A second note for the same quarter reports a value that is no id too, and checks no link.
  @Test func aSecondNoteForTheQuarterReportsAFocusValueThatIsNoId() throws {
    let quarter = "type: quarter_focus\nquarter: 2031-Q2\nfocus:\n"
    let read = try read([
      "A.md": quarter + "  - {title: X, artifact: Bad Id}",
      "B.md": quarter + "  - {title: Y, artifact: Also Bad}\n  - {title: Z, artifact: y-fine}",
      "Y.md": "type: year_artifacts\nyear: 2031\nartifacts:\n  - {id: y-one, title: One}",
    ])
    #expect(
      problems(
        read.issues.filter {
          guard case .vault(_, _, let problem) = $0 else { return false }
          return problem.key == "focus.artifact"
        }) == [
          "A.md:5:invalidValue (focus.artifact)", "B.md:5:invalidValue (focus.artifact)",
        ])
    #expect(read.notes.first { $0.path == "B.md" }?.focusArtifacts == ["y-fine"])
  }

  /// Counts only: the phrases by place, the invalid ones, and the notes that keep years and ids.
  @Test func theReportCountsPhrasesYearsAndFocusIds() throws {
    let one = try read([
      "b.md": budget(essence: "Near.") + "\n  - {id: gym, name: Gym, block: In, state: active,"
        + " essence: \"\(String(repeating: "w", count: 121))\"}",
      "q.md": "type: quarter_focus\nquarter: 2031-Q2\nessence: Bright.\n"
        + "focus:\n  - {title: A, artifact: y-one}",
      "y.md": "type: year_artifacts\nyear: 2031\nessence: Steady.",
      "c.md": "type: horizon_corridor\nhorizons: [2040]\nessence: Far.",
      "f.md": "type: lifetime\nessence: \"\"",
      "m.md": "type: month_plan\nmonth: 2031-05\nessence: Not read.",
    ])
    #expect(
      one.report.contains(
        "essence: lines 1 · notes 3 (quarter_focus 1 · year_artifacts 1 · horizon_corridor 1"
          + " · lifetime 0) · invalid 2"))
    #expect(one.report.contains("kept: notes with target years 1 · notes with focus ids 1"))
    let joined = one.report.joined()
    for phrase in ["Near", "Bright", "Steady", "Far.", "Not read"] {
      #expect(!joined.contains(phrase), "\(phrase)")
    }
  }
}
