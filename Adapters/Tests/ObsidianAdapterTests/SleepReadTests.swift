import Foundation
import MoonShineCore
import Testing

@testable import ObsidianAdapter

/// The budget note's `sleep_h_day` (BH, contract v0.9). Invented values.
@Suite struct SleepReadTests {
  func read(_ budget: String, more: [String: String] = [:]) throws -> VaultRead {
    let vault = try TemporaryVault()
    let lines = "lines:\n  - {id: harp, name: Harp, block: B, state: active}\n"
    try vault.write("budget.md", note("moonshine: budget\n" + lines + budget))
    for (path, text) in more { try vault.write(path, text) }
    return try ObsidianVault(root: vault.root, timeZone: moscow).read()
  }

  func sleepProblems(_ read: VaultRead) -> [String] {
    problems(
      read.issues.filter {
        guard case .vault(_, _, let problem) = $0 else { return false }
        return problem.key == "sleep_h_day"
      })
  }

  // 19
  @Test func sleepHoursReadsAPositiveNumberUpTo24() throws {
    for (yaml, hours) in [
      ("sleep_h_day: 7", 7.0), ("sleep_h_day: 7.5", 7.5), ("sleep_h_day: \"8\"", 8),
      ("sleep_h_day: 24", 24), ("sleep_h_day: 0.25", 0.25),
    ] {
      let read = try read(yaml)
      #expect(read.sleep == .hours(hours), "\(yaml)")
      #expect(sleepProblems(read).isEmpty, "\(yaml)")
    }
    for yaml in ["", "sleep_h_day: null", "sleep_h_day:"] {
      #expect(try read(yaml).sleep == SleepRead.none, "\(yaml)")
    }
  }

  // 20
  @Test func aBadSleepValueIsItsOwnProblemAndTheLinesAreRead() throws {
    for value in ["0", "0.0", "25", "24.5", "-1", "7,5", "1e1", "[7]", "{h: 7}", "seven"] {
      let read = try read("sleep_h_day: \(value)")
      #expect(read.sleep == .kept, "\(value)")
      #expect(sleepProblems(read) == ["budget.md:5:invalidValue (sleep_h_day)"], "\(value)")
      #expect(read.lines.isComplete, "\(value)")
      #expect(read.lines.read.map(\.key) == ["harp"], "\(value)")
    }
  }

  // 21
  @Test func sleepIsKeptWithoutABudgetNote() throws {
    let missing = try TemporaryVault()
    try missing.write("note.md", note("type: note"))
    #expect(try ObsidianVault(root: missing.root, timeZone: moscow).read().sleep == .kept)

    let rejected = try TemporaryVault()
    try rejected.write("budget.md", note("moonshine: budget\nsleep_h_day: 7\nx: ["))
    #expect(try ObsidianVault(root: rejected.root, timeZone: moscow).read().sleep == .kept)

    let ambiguous = try read(
      "sleep_h_day: 7", more: ["other.md": note("moonshine: budget\nsleep_h_day: 7")])
    #expect(ambiguous.sleep == .kept)
  }

  // 22
  @Test func theSnapshotCarriesTheSleepAndTheReportSaysOnlyWhetherItIsThere() async throws {
    let vault = try TemporaryVault()
    try vault.write("budget.md", note("moonshine: budget\nsleep_h_day: 7.5"))
    let provider = ObsidianVault(root: vault.root, timeZone: moscow)
    #expect(await provider.vault(timeZone: moscow).sleep == .hours(7.5))
    #expect(try provider.read().report.contains("sleep_h_day: present"))
    #expect(try read("").report.contains("sleep_h_day: absent"))
    #expect(try read("sleep_h_day: 0").report.contains("sleep_h_day: invalid"))
    let missing = try TemporaryVault()
    try missing.write("note.md", note("type: note"))
    #expect(
      try ObsidianVault(root: missing.root, timeZone: moscow).read().report.contains(
        "sleep_h_day: not read"))
    // Never the number: a planted 13.25 appears in no line.
    #expect(!(try read("sleep_h_day: 13.25").report.contains { $0.contains("13.25") }))
  }
}
