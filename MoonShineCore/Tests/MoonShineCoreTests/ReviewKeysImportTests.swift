import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// The R1 keys from a read to the workspace and the store: `done`, `carried_to`, `serves` on an
/// artifact and the budget note's `active_lines`. Invented data.
extension VaultRetentionTests {
  func vault(
    activeLines: ActiveLinesRead, _ artifacts: [SourceArtifact] = []
  ) -> VaultSnapshot {
    let violin = SourceLine(
      key: "violin", name: "Violin", block: "Creative", state: .active, tags: ["violin"])
    return VaultSnapshot(
      lines: .read([violin], complete: true), artifacts: artifacts,
      notes: artifacts.isEmpty ? [] : [yearNote()], unread: .nothing, budgetNote: nil,
      activeLines: activeLines, sleep: .kept)
  }

  @Test func theReviewKeysReachTheArtifactAndTheStore() throws {
    let done = try #require(LocalDay(year: 2026, month: 9, day: 18))
    let read = SourceArtifact(
      key: "q3-allemande", periodKey: "2026", title: "Allemande", lineKeys: ["violin"],
      status: .inProgress, notePath: Self.year, done: done, carriedTo: "2027", serves: "a26-05")
    let (runs, stored) = importing(vault(activeLines: .kept, [read]))
    let artifact = try #require(runs[0].artifacts.first)
    #expect(artifact.done == done)
    #expect(artifact.carriedTo == "2027")
    #expect(artifact.serves == "a26-05")
    #expect(stored.workspace.artifacts == runs[0].artifacts)
  }

  @Test func activeLinesAreReplacedClearedOrKept() throws {
    let rule = try #require(ActiveLines(min: 3, max: 5))
    let other = try #require(ActiveLines(min: 2, max: 4))
    let (runs, stored) = importing(
      vault(activeLines: .rule(rule)), vault(activeLines: .kept), .notRead())
    #expect(runs.map(\.activeLines) == [rule, rule, rule])
    #expect(stored.workspace.activeLines == rule)

    let (replaced, _) = importing(vault(activeLines: .rule(rule)), vault(activeLines: .rule(other)))
    #expect(replaced[1].activeLines == other)

    let (cleared, clearedStore) = importing(
      vault(activeLines: .rule(rule)), vault(activeLines: .none))
    #expect(cleared[1].activeLines == nil)
    #expect(clearedStore.workspace.activeLines == nil)
  }

  @Test func aSnapshotThatReadNothingKeepsTheRule() {
    #expect(VaultSnapshot.notRead().activeLines == .kept)
  }

  @Test func activeLinesRefuseAnEmptyOrUpsideDownRange() {
    #expect(ActiveLines(min: 3, max: 5) != nil)
    #expect(ActiveLines(min: 1, max: 100) != nil)
    #expect(ActiveLines(min: 0, max: 5) == nil)
    #expect(ActiveLines(min: 5, max: 3) == nil)
    #expect(ActiveLines(min: 3, max: 101) == nil)
  }
}
