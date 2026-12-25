import Foundation
import Testing

@testable import MoonShineCore

/// What an import gives the commit for the record of the plan (BH): only a clean read of the
/// budget note carries one, with the lines as the import stores them (owner, 2026-12-25,
/// `bh-decisions.md` 1). Invented lines and numbers.
@Suite struct ImporterPlanTests {
  static let earlier = Date(timeIntervalSince1970: 1_798_000_000)
  static let now = Date(timeIntervalSince1970: 1_798_086_400)

  static func line(
    _ key: String, _ state: LineState = .active, budget: Double? = 4, floor: Double? = nil
  ) -> SourceLine {
    SourceLine(
      key: LineKey(key), name: key.capitalized, block: "Studio", state: state,
      budgetHoursPerWeek: budget, tags: [key], floorHoursPerDay: floor)
  }

  static let six = ["harp", "chess", "rowing", "pottery", "sailing", "fencing"].map { line($0) }

  static var source: TaskSourceSnapshot {
    TaskSourceSnapshot(
      provider: .omnifocus, generatedAt: now, timeZone: TestWorld.timeZone,
      defaultTimes: DefaultTimeSettings(), tags: [], projects: [], tasks: [])
  }

  static func vault(
    _ lines: VaultLines, budgetNote: String? = "budget.md", sleep: SleepRead = .hours(7)
  ) -> VaultSnapshot {
    VaultSnapshot(
      lines: lines, artifacts: [], notes: [], unread: .nothing, budgetNote: budgetNote,
      sleep: sleep)
  }

  struct World {
    var stored = StoredWorkspace(timeZone: TestWorld.timeZone)
    var identities = IdentityMap()

    init(_ lines: [SourceLine] = ImporterPlanTests.six) {
      read(ImporterPlanTests.vault(.read(lines, complete: true)), at: ImporterPlanTests.earlier)
    }

    @discardableResult
    mutating func read(
      _ vault: VaultSnapshot, approved: Set<LineKey> = [], at now: Date = ImporterPlanTests.now
    ) -> Workspace {
      let workspace = Importer(metaTagGroups: []).makeWorkspace(
        tasks: ImporterPlanTests.source, vault: vault, stored: stored.workspace,
        approvedLineRemovals: approved, identities: &identities, now: now)
      stored = stored.merging(workspace, at: now)
      return workspace
    }

    func id(_ key: String) -> LineID? {
      stored.lines.first { $0.entity.key.rawValue == key }?.entity.id
    }
  }

  static func keys(_ plan: PlanRead?, in world: World) -> [String] {
    (plan?.lines ?? []).compactMap { line in
      world.stored.lines.first { $0.entity.id == line.lineID }?.entity.key.rawValue
    }
  }

  // 16
  @Test func aReadThatIsNotCleanCarriesNoPlan() {
    let reads: [VaultSnapshot] = [
      .notRead(issues: [.vaultWide(VaultProblem(.vaultUnreadable))]),
      // Missing, rejected or ambiguous: the lines are unavailable and no note is named.
      Self.vault(.unavailable, budgetNote: nil),
      Self.vault(.read(Self.six, complete: false)),
      // Complete lines with no budget note named: the guard's own condition, alone (round 1).
      Self.vault(.read(Self.six, complete: true), budgetNote: nil),
    ]
    for vault in reads {
      var world = World()
      #expect(world.read(vault).planRead == nil)
    }
  }

  // 16a
  @Test func aHeldRemovalCarriesTheLinesAsStored() {
    var world = World()
    // Four lines leave, so their removal is held; harp's budget changes in the same read.
    let note = [Self.line("fencing"), Self.line("harp", budget: 9)]
    let held = world.read(Self.vault(.read(note, complete: true)))
    #expect(held.issues.contains(.lineRemovalHeld(["chess", "rowing", "pottery", "sailing"])))
    let plan = held.planRead
    #expect(
      Self.keys(plan, in: world) == ["harp", "chess", "rowing", "pottery", "sailing", "fencing"])
    #expect(plan?.lines.first?.budgetHoursPerWeek == 9)
    #expect(plan?.lines.dropFirst().allSatisfy { $0.budgetHoursPerWeek == 4 } == true)
    // The approval: the note's lines, in note order, without the held ones.
    let approved = world.read(
      Self.vault(.read(note, complete: true)),
      approved: ["chess", "rowing", "pottery", "sailing"])
    #expect(Self.keys(approved.planRead, in: world) == ["fencing", "harp"])
  }

  // 17
  @Test func aCleanReadCarriesEveryLineInNoteOrderAndTheSleep() throws {
    var world = World()
    let note = [
      Self.line("rowing", .paused, budget: nil, floor: 0.5), Self.line("harp", budget: 5),
      Self.line("chess", .maintenance, budget: 2),
    ]
    let workspace = world.read(Self.vault(.read(note, complete: true), sleep: .hours(7.5)))
    let plan = try #require(workspace.planRead)
    #expect(plan.sleep == .hours(7.5))
    #expect(
      plan.lines == [
        LinePlan(
          lineID: try #require(world.id("rowing")), state: .paused, budgetHoursPerWeek: nil,
          floorHoursPerDay: 0.5),
        LinePlan(
          lineID: try #require(world.id("harp")), state: .active, budgetHoursPerWeek: 5,
          floorHoursPerDay: nil),
        LinePlan(
          lineID: try #require(world.id("chess")), state: .maintenance, budgetHoursPerWeek: 2,
          floorHoursPerDay: nil),
      ])
    #expect(
      world.read(Self.vault(.read(note, complete: true), sleep: .kept)).planRead?.sleep == .kept)
    #expect(
      world.read(Self.vault(.read(note, complete: true), sleep: .none)).planRead?.sleep
        == SleepRead.none)
  }

  // 18
  @Test func aChangedKeyIsANewLineInThePlan() throws {
    var world = World([Self.line("harp"), Self.line("chess")])
    let harp = try #require(world.id("harp"))
    let renamed = [Self.line("lyre"), Self.line("chess")]
    let plan = world.read(Self.vault(.read(renamed, complete: true))).planRead
    let lyre = try #require(world.id("lyre"))
    #expect(lyre != harp)
    #expect(plan?.lines.map(\.lineID) == [lyre, try #require(world.id("chess"))])
  }
}
