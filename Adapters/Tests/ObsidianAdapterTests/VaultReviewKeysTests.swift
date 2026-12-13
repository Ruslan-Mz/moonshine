import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import ObsidianAdapter

/// The quarterly review's keys (R1, contract v0.8): `done`, `carried_to` and `serves` on
/// artifact items, `focus[].artifact`, and the budget note's `active_lines`. Invented data.
extension VaultArtifactsTests {
  func problemList(_ read: VaultRead) -> [String] {
    problems(
      read.issues.filter {
        guard case .vault(_, _, let problem) = $0, let key = problem.key else { return false }
        return key.hasPrefix("artifacts.") || key.hasPrefix("focus.")
          || problem.kind == .unresolvedArtifactLink
      })
  }

  static let year2026 = [
    "  - {id: a26-05, title: Recital, line: violin}",
    "  - {id: a26-07, line: italian}",
  ]

  @Test func theReviewKeysAreRead() throws {
    let read = try read([
      "Artifacts_2026.md": year(2026, Self.year2026[0]),
      "Q3_2026_focus.md": quarter(
        "2026-Q3",
        "  - {id: allemande, title: Allemande, status: done, done: 2026-09-18, serves: a26-05}",
        "  - {id: recital, title: Programme, carried_to: 2026-Q4, serves: a26-05}"),
    ])
    let done = try #require(LocalDay(year: 2026, month: 9, day: 18))
    let byKey = Dictionary(uniqueKeysWithValues: read.artifacts.map { ($0.key, $0) })
    #expect(byKey["allemande"]?.done == done)
    #expect(byKey["allemande"]?.serves == "a26-05")
    #expect(byKey["recital"]?.carriedTo == "2026-Q4")
    #expect(byKey["recital"]?.done == nil)
    #expect(problemList(read).isEmpty)
    #expect(read.unread == .nothing)
  }

  @Test func aCarryOnAYearItemNamesALaterYear() throws {
    let read = try read([
      "Artifacts_2026.md": year(2026, "  - {id: a26-05, title: Recital, carried_to: 2027}")
    ])
    #expect(read.artifacts.first?.carriedTo == "2027")
    #expect(problemList(read).isEmpty)
  }

  /// A bad R1 value skips its item, as every other bad value does (owner, 2026-12-13, Q3 (b)):
  /// the stored artifact stays whole and the list is not read in full.
  @Test func aBadReviewValueSkipsTheItem() throws {
    let quarterCases: [(value: String, key: String)] = [
      ("done: 2026-02-29", "artifacts.done"), ("done: 2026-09-31", "artifacts.done"),
      ("done: 2026-9-1", "artifacts.done"), ("done: 2026-09", "artifacts.done"),
      ("done: [x]", "artifacts.done"),
      ("carried_to: 2026-Q5", "artifacts.carried_to"),
      ("carried_to: 2026-q4", "artifacts.carried_to"),
      ("carried_to: 2026-Q3", "artifacts.carried_to"),
      ("carried_to: 2026-Q2", "artifacts.carried_to"),
      ("carried_to: 2027", "artifacts.carried_to"),
      ("carried_to: 2026-10-01", "artifacts.carried_to"),
      ("serves: A-1", "artifacts.serves"), ("serves: [a26-05]", "artifacts.serves"),
    ]
    for (value, key) in quarterCases {
      let read = try read([
        "Artifacts_2026.md": year(2026, Self.year2026[0]),
        "Q3_2026_focus.md": quarter("2026-Q3", "  - {id: q, title: T, \(value)}"),
      ])
      #expect(!read.artifacts.contains { $0.key == "q" }, "\(value)")
      #expect(problemList(read) == ["Q3_2026_focus.md:5:invalidValue (\(key))"], "\(value)")
      #expect(read.unread.artifactLists == ["Q3_2026_focus.md"], "\(value)")
    }
    let yearCases: [(value: String, key: String)] = [
      ("serves: a26-05", "artifacts.serves"), ("carried_to: 2026-Q4", "artifacts.carried_to"),
      ("carried_to: 2026", "artifacts.carried_to"), ("carried_to: 2025", "artifacts.carried_to"),
    ]
    for (value, key) in yearCases {
      let read = try read(["Artifacts_2026.md": year(2026, "  - {id: y, title: T, \(value)}")])
      #expect(read.artifacts.isEmpty, "\(value)")
      #expect(problemList(read) == ["Artifacts_2026.md:5:invalidValue (\(key))"], "\(value)")
    }
  }

  /// `serves` naming no item of the year note of the same year: a problem on the link, and the
  /// item is still read with the id as written. A skipped year item with a valid id counts.
  @Test func anUnresolvedServesIsAProblemAndTheItemIsRead() throws {
    let read = try read([
      "Artifacts_2026.md": year(2026, Self.year2026[0], Self.year2026[1]),
      "Q3_2026_focus.md": quarter(
        "2026-Q3", "  - {id: a, title: A, serves: a26-99}", "  - {id: b, title: B, serves: a26-07}"),
    ])
    #expect(read.artifacts.first { $0.key == "a" }?.serves == "a26-99")
    #expect(read.artifacts.contains { $0.key == "b" })
    #expect(
      problemList(read) == [
        "Artifacts_2026.md:6:missingKey (artifacts.title)",
        "Q3_2026_focus.md:5:unresolvedArtifactLink (artifacts.serves)",
      ])
    #expect(read.unread.artifactLists == ["Artifacts_2026.md"])
  }

  /// No year note read for that year (none, rejected, its list not read): nothing is checked,
  /// since "could not read" is not "names nothing".
  @Test func withoutAYearListReadNothingIsChecked() throws {
    // A `focus[].artifact` that names nothing goes unchecked too (round 1).
    let item =
      "type: quarter_focus\nperiod: 2026-Q3\nfocus:\n  - {title: X, artifact: a26-98}\n"
      + "artifacts:\n  - {id: a, title: A, serves: a26-99}"
    let years: [String: String] = [
      "none.md": "type: note",
      "rejected.md": "type: year_artifacts\nyear: 2026\nartifacts: [",
      "notAList.md": "type: year_artifacts\nyear: 2026\nartifacts: x",
      "otherYear.md": year(2027, "  - {id: a26-99, title: Next}"),
    ]
    for (path, yaml) in years {
      let read = try read([path: yaml, "Q3_2026_focus.md": item])
      #expect(!problemList(read).contains { $0.contains("unresolvedArtifactLink") }, "\(path)")
      #expect(read.artifacts.contains { $0.key == "a" }, "\(path)")
    }
  }

  /// The first year note by path is the one `serves` resolves against, as it is the one read.
  @Test func servesResolvesAgainstTheFirstYearNoteByPath() throws {
    let read = try read([
      "A_2026.md": year(2026, "  - {id: a26-01, title: One}"),
      "B_2026.md": year(2026, "  - {id: a26-05, title: Copy}"),
      "Q3_2026_focus.md": quarter("2026-Q3", "  - {id: a, title: A, serves: a26-05}"),
    ])
    #expect(
      problemList(read).contains("Q3_2026_focus.md:5:unresolvedArtifactLink (artifacts.serves)"))
  }

  /// `focus[].artifact` names a year artifact: checked like `serves`, never skipping anything
  /// and never leaving the list unread, so an item removed from the same note still leaves.
  @Test func focusArtifactIsCheckedAndSkipsNothing() throws {
    let read = try read([
      "Artifacts_2026.md": year(2026, Self.year2026[0]),
      "Q3_2026_focus.md": "type: quarter_focus\nperiod: 2026-Q3\nfocus:\n"
        + "  - {title: X, artifact: a26-99}\n  - {title: Y, artifact: a26-05}\n"
        + "  - {title: Z, artifact: Bad Id}\n  - {title: W}\n  - plain text\n"
        + "artifacts:\n  - {id: a, title: A}",
    ])
    #expect(
      problemList(read) == [
        "Q3_2026_focus.md:5:unresolvedArtifactLink (focus.artifact)",
        "Q3_2026_focus.md:7:invalidValue (focus.artifact)",
      ])
    #expect(read.artifacts.contains { $0.key == "a" })
    #expect(read.unread == .nothing)
  }

  @Test func aFocusOfAnotherShapeIsIgnored() throws {
    for focus in ["focus: Violin", "focus: [Violin, Math]", "focus: {artifact: a26-99}"] {
      let read = try read([
        "Artifacts_2026.md": year(2026, Self.year2026[0]),
        "Q3_2026_focus.md": "type: quarter_focus\nperiod: 2026-Q3\n\(focus)",
      ])
      #expect(problemList(read).isEmpty, "\(focus)")
    }
  }

  @Test func aQuarterOfTheNextYearResolvesAgainstThatYear() throws {
    let read = try read([
      "Artifacts_2026.md": year(2026, Self.year2026[0]),
      "Artifacts_2027.md": year(2027, "  - {id: a27-01, title: Next}"),
      "Q1_2027_focus.md": quarter(
        "2027-Q1", "  - {id: a, title: A, serves: a27-01}", "  - {id: b, title: B, serves: a26-05}"),
    ])
    #expect(problemList(read) == ["Q1_2027_focus.md:6:unresolvedArtifactLink (artifacts.serves)"])
  }

  @Test func theReportCountsTheReviewKeysAndNoValue() throws {
    let read = try read([
      "Artifacts_2026.md": year(2026, Self.year2026[0]),
      "Q3_2026_focus.md": quarter(
        "2026-Q3", "  - {id: a, title: A, done: 2026-09-18, serves: a26-05}",
        "  - {id: b, title: B, carried_to: 2026-Q4, serves: a26-99}"),
    ])
    let line =
      "artifacts with done: 1 · with carried_to: 1 · with serves: 2 · links that name nothing: 1"
    #expect(read.report.contains(line))
    // No value from a note in any line (round 1): the planted id, period and day.
    for planted in ["a26-99", "a26-05", "2026-Q4", "2026-09-18", "09-18"] {
      #expect(!read.report.contains { $0.contains(planted) }, "\(planted)")
    }
  }
}

/// The budget note's `active_lines` (R1).
@Suite struct ActiveLinesReadTests {
  func read(_ budget: String, more: [String: String] = [:]) throws -> VaultRead {
    let vault = try TemporaryVault()
    try vault.write("budget.md", note("moonshine: budget\n" + budget))
    for (path, text) in more { try vault.write(path, text) }
    return try ObsidianVault(root: vault.root, timeZone: moscow).read()
  }

  func activeLineProblems(_ read: VaultRead) -> [String] {
    problems(
      read.issues.filter {
        guard case .vault(_, _, let problem) = $0 else { return false }
        return problem.key == "active_lines"
      })
  }

  @Test func aValidRuleIsRead() throws {
    let rule = try #require(ActiveLines(min: 3, max: 5))
    for yaml in [
      "active_lines: {min: 3, max: 5}", "active_lines:\n  min: 3\n  max: 5",
      "active_lines: {max: 5, min: 3}",
      // A quoted number reads as the number, as for every number key (FrontNode keeps no quotes).
      "active_lines: {min: \"3\", max: 5}",
    ] {
      let read = try read(yaml)
      #expect(read.activeLines == .rule(rule), "\(yaml)")
      #expect(activeLineProblems(read).isEmpty, "\(yaml)")
    }
    // The accepting edges (round 1): 1 and 100, three digits, min equal to max.
    for (yaml, min, max) in [
      ("active_lines: {min: 1, max: 100}", 1, 100), ("active_lines: {min: 4, max: 4}", 4, 4),
      ("active_lines: {min: 007, max: 010}", 7, 10),
    ] {
      #expect(try read(yaml).activeLines == .rule(try #require(ActiveLines(min: min, max: max))))
    }
  }

  @Test func absentOrNullIsNoRule() throws {
    for yaml in ["lines: []", "active_lines: null", "active_lines:"] {
      #expect(try read(yaml).activeLines == ActiveLinesRead.none, "\(yaml)")
    }
  }

  @Test func anInvalidRuleIsAProblemAndKeepsTheStoredOne() throws {
    for value in [
      "{min: 3}", "{max: 5}", "{min: 3, max: 5, extra: 1}", "{min: 3.0, max: 5}",
      "{min: 0, max: 5}", "{min: 5, max: 3}", "{min: 3, max: 101}", "{min: -1, max: 5}",
      "{min: x, max: 5}", "{min: null, max: 5}", "3-5", "[3, 5]", "{min: [3], max: 5}",
    ] {
      let read = try read("active_lines: \(value)")
      #expect(read.activeLines == .kept, "\(value)")
      #expect(activeLineProblems(read) == ["budget.md:3:invalidValue (active_lines)"], "\(value)")
    }
  }

  /// Without the one budget note read, nothing is said about the rule: it stays as stored.
  @Test func noBudgetNoteReadKeepsTheRule() throws {
    let missing = try TemporaryVault()
    try missing.write("note.md", note("type: note"))
    #expect(try ObsidianVault(root: missing.root, timeZone: moscow).read().activeLines == .kept)

    let rejected = try TemporaryVault()
    try rejected.write("budget.md", note("moonshine: budget\nactive_lines: {min: 3, max: 5}\nx: ["))
    #expect(try ObsidianVault(root: rejected.root, timeZone: moscow).read().activeLines == .kept)

    let ambiguous = try read(
      "active_lines: {min: 3, max: 5}",
      more: ["other.md": note("moonshine: budget\nactive_lines: {min: 3, max: 5}")])
    #expect(ambiguous.activeLines == .kept)
  }

  @Test func theSnapshotCarriesTheRuleAndTheReportSaysOnlyWhetherItIsThere() async throws {
    let vault = try TemporaryVault()
    try vault.write("budget.md", note("moonshine: budget\nactive_lines: {min: 3, max: 5}"))
    let provider = ObsidianVault(root: vault.root, timeZone: moscow)
    let snapshot = await provider.vault(timeZone: moscow)
    #expect(snapshot.activeLines == .rule(try #require(ActiveLines(min: 3, max: 5))))
    #expect(try provider.read().report.contains("active_lines: present"))
    #expect(try read("lines: []").report.contains("active_lines: absent"))
    #expect(try read("active_lines: 3").report.contains("active_lines: invalid"))
    // Never the numbers (round 1): planted 37 and 41 appear in no line.
    let planted = try read("active_lines: {min: 37, max: 41}").report
    #expect(!planted.contains { $0.contains("37") || $0.contains("41") })
  }
}
