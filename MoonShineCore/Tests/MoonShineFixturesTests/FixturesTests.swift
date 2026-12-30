import Foundation
import MoonShineCore
import Testing

@testable import MoonShineFixtures

@Suite struct DemoVaultTests {
  let vault = DemoVault.snapshot

  /// U-4: Demo's Line detail shows its budget note.
  @Test func namesItsBudgetNote() {
    #expect(vault.budgetNote == "00_Strategy/Hours_budget_by_line.md")
    #expect(vault.notes.contains { $0.path == vault.budgetNote })
  }

  @Test func mirrorsTheFixtureBudgetNote() {
    #expect(
      vault.lines.read.map(\.key.rawValue) == [
        "core", "calisthenics", "ai", "research", "violin", "piano", "calligraphy", "italian",
        "japanese", "math", "family",
      ])
    let calligraphy = vault.lines.read.first { $0.key == "calligraphy" }
    #expect(calligraphy?.state == .paused)
    #expect(vault.lines.read.first { $0.key == "piano" }?.state == .maintenance)
    let core = vault.lines.read.first { $0.key == "core" }
    #expect(core?.foundation == true && core?.floorHoursPerDay == 3)
    #expect(core?.budgetHoursPerWeek == nil)
    #expect(vault.lines.read.first { $0.key == "ai" }?.taskRules.projects.count == 3)
    #expect(vault.lines.read.first { $0.key == "math" }?.taskRules.folders == ["Study"])
    #expect(vault.lines.read.first { $0.key == "research" }?.taskRules.tags == ["исследование"])
  }

  @Test func mirrorsTheFixtureArtifactsAndNotes() {
    // `design/demo-data.md` § Year review, `Год_2026`: five artifacts (R1-Yd).
    let year = vault.artifacts.filter { $0.periodKey == "2026" }
    #expect(
      year.map(\.key) == [
        "a26-eval-toolkit", "a26-recital-programme", "a26-drift-paper", "a26-pullups",
        "a26-linear-algebra",
      ])
    #expect(year.filter(\.priority).map(\.key) == ["a26-eval-toolkit", "a26-recital-programme"])
    #expect(year.map(\.status) == [.inProgress, .inProgress, .inProgress, .planned, .done])
    // Every quarter step's `serves`, as R1-Y's plan A5 listed them; the rest serve nothing.
    let serves = Dictionary(
      vault.artifacts.filter { $0.periodKey.hasPrefix("2026-Q") }.map {
        ("\($0.periodKey) \($0.key)", $0.serves ?? "-")
      }, uniquingKeysWith: { first, _ in first })
    #expect(
      serves == [
        "2026-Q3 q3-allemande": "-", "2026-Q3 q3-linear-algebra": "-",
        "2026-Q3 q3-harness": "a26-eval-toolkit",
        "2026-Q3 recital-programme": "a26-recital-programme", "2026-Q3 q3-italian-a2": "-",
        "2026-Q3 q3-pullups": "-", "2026-Q3 q3-related-work": "-",
        "2026-Q4 recital-programme": "a26-recital-programme",
        "2026-Q4 q4-02": "a26-eval-toolkit", "2026-Q4 q4-03": "a26-drift-paper",
        "2026-Q4 q4-04": "a26-linear-algebra", "2026-Q4 q4-05": "-",
      ])
    // No `serves` dangles, in either year.
    let ids = Set(vault.artifacts.filter { !$0.periodKey.contains("-") }.map(\.key))
    #expect(vault.artifacts.compactMap(\.serves).allSatisfy(ids.contains))
    // `design/demo-data.md` § Draft-2: the Q4 focus, two of five done.
    let quarter = vault.artifacts.filter { $0.periodKey == "2026-Q4" }
    #expect(quarter.map(\.key) == ["recital-programme", "q4-02", "q4-03", "q4-04", "q4-05"])
    #expect(quarter.filter { $0.status == .done }.count == 2)
    // The Q3 focus for the quarterly review (R1): seven artifacts, five done, one carried.
    let q3 = vault.artifacts.filter { $0.periodKey == "2026-Q3" }
    #expect(q3.count == 7)
    #expect(q3.filter { $0.status == .done }.count == 5)
    #expect(q3.compactMap(\.carriedTo) == ["2026-Q4"])
    #expect(vault.activeLines == .rule(ActiveLines(min: 3, max: 5)!))
    // With the clean 2027 notes of R1-Yc: a year note and its Q1 note.
    // With the far notes of Horizons (HZ-1): a lifetime and three with one target year each.
    #expect(vault.notes.count == 13)
    let month = vault.notes.first { $0.type == "month_plan" }
    #expect(month?.scale == .month)
    #expect(
      month?.period?.contains(
        DemoVault.calendar.date(from: DateComponents(year: 2026, month: 10, day: 15))!) == true)
  }
}

@Suite struct InMemoryStoreTests {
  struct OneTaskProvider: TaskProvider {
    func snapshot(modifiedSince: Date?) async throws -> TaskSourceSnapshot {
      TaskSourceSnapshot(
        provider: .omnifocus, generatedAt: Date(timeIntervalSince1970: 0),
        timeZone: DemoVault.calendar.timeZone, defaultTimes: DefaultTimeSettings(),
        tags: [SourceTag(externalId: "t", name: "violin")],
        projects: [SourceProject(externalId: "p", name: "Technique", tagExternalIds: ["t"])],
        tasks: [SourceTask(externalId: "x", name: "Scales", projectExternalId: "p")])
    }
  }

  @Test func reimportIsIdempotent() async throws {
    let store = InMemoryStore()
    let service = ImportService(
      tasks: OneTaskProvider(), notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: []), vaultTimeZone: { DemoVault.calendar.timeZone },
      workbook: nil)
    let first = try await service.run(ImportRequest(trigger: .manual))
    let second = try await service.run(ImportRequest(trigger: .manual))
    let stored = await store.workspace()

    #expect(first.tasks.map(\.id) == second.tasks.map(\.id))
    #expect(first.projects.map(\.id) == second.projects.map(\.id))
    #expect(first.lines.map(\.id) == second.lines.map(\.id))
    #expect(stored.tasks.count == 1)
    #expect(stored.lines.count == 11)
    let violin = try #require(stored.lines.first { $0.key == "violin" })
    #expect(stored.tasks.first?.line == .line(violin.id))
  }

  @Test func emptyStoreHasNoData() async {
    let workspace = await InMemoryStore().workspace()
    #expect(workspace.tasks.isEmpty)
    #expect(workspace.lines.isEmpty)
  }
}
