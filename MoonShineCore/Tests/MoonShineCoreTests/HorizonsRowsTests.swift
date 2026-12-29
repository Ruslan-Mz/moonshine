import Foundation
import Testing

@testable import MoonShineCore

/// Horizons' rows (`design/screens/horizons.md` § The rows): a row for each line, the goals of
/// the shown year and quarter in pairs, and the goals without a line. Moscow time; invented keys.
@Suite struct HorizonsRowsTests {
  let q4 = TestWorld.quarter(4, 2031)
  let now = TestWorld.date(2031, 11, 2)

  /// Foundation, Active, Maintenance, Paused, each in vault order; paused wins over foundation.
  @Test func everyLineHasARowByTierInVaultOrder() {
    var world = TestWorld()
    world.line("violin")
    world.line("core", foundation: true)
    world.line("piano", state: .maintenance)
    world.line("calligraphy", state: .paused)
    world.line("math")
    world.line("rest", state: .paused, foundation: true)
    let page = world.overview(at: now).horizons(of: q4)
    #expect(
      page.rows.map { $0.line?.key.rawValue } == [
        "core", "violin", "math", "piano", "calligraphy", "rest",
      ])
    #expect(
      page.rows.map(\.tier) == [.foundation, .active, .active, .maintenance, .paused, .paused])
    #expect(page.rows.allSatisfy { $0.pairs.isEmpty })
    #expect(!page.hasYear && !page.hasQuarter)
  }

  /// Priority first, then the note's order; dropped and carried goals are left out, done ones
  /// stay. A column stands when its note does.
  @Test func theGoalsStandPriorityFirstThenInNoteOrder() {
    var world = TestWorld()
    let violin = world.line("violin")
    let year = world.yearNote(2031, essence: nil)
    world.goal("y-first", [violin], in: year)
    world.goal("y-dropped", [violin], in: year, status: .dropped)
    world.goal("y-starred", [violin], in: year, priority: true)
    world.goal("y-carried", [violin], in: year, carriedTo: "2032")
    world.goal("y-done", [violin], in: year, status: .done)
    // Done wins over carried, as in the reviews' outcome (round 1).
    world.goal("y-done-carried", [violin], in: year, status: .done, carriedTo: "2032")
    world.goal("y-dropped-carried", [violin], in: year, status: .dropped, carriedTo: "2032")
    let yearOnly = world.overview(at: now).horizons(of: q4)
    #expect(
      yearOnly.row("violin")?.readable == [
        "y-starred | ·", "y-first | ·", "y-done | ·", "y-done-carried | ·",
      ])
    #expect(yearOnly.hasYear && !yearOnly.hasQuarter)

    var quarterOnly = TestWorld()
    let cello = quarterOnly.line("cello")
    let quarter = quarterOnly.quarterNote(4, 2031)
    quarterOnly.goal("q-plain", [cello], in: quarter)
    quarterOnly.goal("q-dropped", [cello], in: quarter, status: .dropped)
    quarterOnly.goal("q-star", [cello], in: quarter, priority: true)
    quarterOnly.goal("q-carried", [cello], in: quarter, carriedTo: "2032-Q1")
    let page = quarterOnly.overview(at: now).horizons(of: q4)
    #expect(page.row("cello")?.readable == ["· | q-star", "· | q-plain"])
    #expect(!page.hasYear && page.hasQuarter)
  }

  /// A step stands beside the goal it serves; a second step for the same goal stands under the
  /// first, with an empty year cell (the author's decision, 2026-12-29).
  @Test func aStepStandsBesideItsGoalAndASecondOneUnderIt() {
    var world = TestWorld()
    let violin = world.line("violin")
    let year = world.yearNote(2031, essence: nil)
    let quarter = world.quarterNote(4, 2031)
    world.goal("y-recital", [violin], in: year)
    world.goal("q-one", [violin], in: quarter, serves: "y-recital")
    world.goal("q-two", [violin], in: quarter, serves: "y-recital")
    let page = world.overview(at: now).horizons(of: q4)
    #expect(page.row("violin")?.readable == ["y-recital | q-one", "· | q-two"])
  }

  /// A step for another line's goal shows that goal, with its line, in its own year cell; a
  /// second such step stands under it.
  @Test func aStepForAnotherLinesGoalShowsThatGoalWithItsLine() {
    var world = TestWorld()
    let violin = world.line("violin")
    let math = world.line("math")
    let year = world.yearNote(2031, essence: nil)
    let quarter = world.quarterNote(4, 2031)
    world.goal("y-recital", [violin], in: year)
    world.goal("q-tuning", [math], in: quarter, serves: "y-recital")
    world.goal("q-scales", [math], in: quarter, serves: "y-recital")
    let page = world.overview(at: now).horizons(of: q4)
    #expect(page.row("violin")?.readable == ["y-recital | ·"])
    #expect(page.row("math")?.readable == ["y-recital→violin | q-tuning", "· | q-scales"])
  }

  /// A goal with several lines stands with the first the workspace has (`[ghost, piano]` with
  /// piano); its other lines show it with that line.
  @Test func aGoalWithSeveralLinesStandsWithTheFirstTheWorkspaceHas() {
    var world = TestWorld()
    let violin = world.line("violin")
    let math = world.line("math")
    let piano = world.line("piano")
    let ghost = Line(
      id: .generate(), refs: [], key: "ghost", name: "Ghost", emoji: nil, block: "B",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
    let year = world.yearNote(2031, essence: nil)
    let quarter = world.quarterNote(4, 2031)
    world.goal("y-duet", [math, violin], in: year)
    world.goal("y-ghost", [ghost, piano], in: year)
    world.goal("q-duet", [violin], in: quarter, serves: "y-duet")
    let page = world.overview(at: now).horizons(of: q4)
    #expect(page.row("violin")?.readable == ["y-duet→math | q-duet"])
    #expect(page.row("math")?.readable == ["y-duet | ·"])
    #expect(page.row("piano")?.readable == ["y-ghost | ·"])
    #expect(page.row(nil) == nil)
  }

  /// A step that serves no goal on the page takes the first free cell beside a goal of its own
  /// row, never beside another line's goal or `in focus`; with none free, a pair of its own.
  @Test func aStepThatServesNoneTakesTheFirstFreeCellBesideAnOwnGoal() {
    var world = TestWorld()
    let violin = world.line("violin")
    let math = world.line("math")
    let year = world.yearNote(2031, essence: nil)
    let quarter = world.quarterNote(4, 2031, focus: ["y-focus"])
    world.goal("y-focus", [violin], in: year)
    world.goal("y-open", [violin], in: year)
    world.goal("y-busy", [violin], in: year)
    world.goal("y-math", [math], in: year)
    world.goal("y-shared", [math, violin], in: year)
    world.goal("y-dropped", [violin], in: year, status: .dropped)
    world.goal("q-busy", [violin], in: quarter, serves: "y-busy")
    world.goal("q-for-math", [violin], in: quarter, serves: "y-math")
    world.goal("q-loose", [violin], in: quarter)
    world.goal("q-unknown", [violin], in: quarter, serves: "y-unknown")
    world.goal("q-for-dropped", [violin], in: quarter, serves: "y-dropped")
    let page = world.overview(at: now).horizons(of: q4)
    #expect(
      page.row("violin")?.readable == [
        "y-focus | focus y-focus", "y-open | q-loose", "y-busy | q-busy",
        "y-math→math | q-for-math", "y-shared→math | ·", "· | q-unknown", "· | q-for-dropped",
      ])
    #expect(page.row("math")?.readable == ["y-math | ·", "y-shared | ·"])
  }

  /// `in focus` stands beside a year goal the quarter's `focus` names, only while no step serves
  /// it, in any row.
  @Test func aGoalInFocusShowsItOnlyWhileNoStepServesIt() {
    var world = TestWorld()
    let violin = world.line("violin")
    let math = world.line("math")
    let year = world.yearNote(2031, essence: nil)
    let quarter = world.quarterNote(4, 2031, focus: ["y-a", "y-b", "y-unknown"])
    world.goal("y-a", [violin], in: year)
    world.goal("y-b", [violin], in: year)
    world.goal("y-c", [math], in: year)
    world.goal("q-b", [math], in: quarter, serves: "y-b")
    let page = world.overview(at: now).horizons(of: q4)
    #expect(page.row("violin")?.readable == ["y-a | focus y-a", "y-b | ·"])
    #expect(page.row("math")?.readable == ["y-c | ·", "y-b→violin | q-b"])
  }

  /// Goals with no line of the workspace are their own row at the end, paired by the same rules.
  @Test func goalsWithoutALineStandAtTheEndInARowOfTheirOwn() {
    var world = TestWorld()
    let violin = world.line("violin")
    let year = world.yearNote(2031, essence: nil)
    let quarter = world.quarterNote(4, 2031)
    world.goal("y-attic", [], in: year)
    world.goal("y-violin", [violin], in: year)
    world.goal("q-attic", [], in: quarter, serves: "y-attic")
    world.goal("q-nowhere", [], in: quarter, serves: "y-violin")
    world.goal("q-free", [], in: quarter)
    world.goal("q-violin", [violin], in: quarter, serves: "y-attic")
    let page = world.overview(at: now).horizons(of: q4)
    #expect(page.rows.map { $0.line?.key.rawValue } == ["violin", nil])
    #expect(page.rows.last?.tier == nil)
    #expect(page.row("violin")?.readable == ["y-violin | ·", "y-attic→none | q-violin"])
    #expect(
      page.row(nil)?.readable == ["y-attic | q-attic", "y-violin→violin | q-nowhere", "· | q-free"])
  }

  /// A goal's own cell, its cells in other rows and its `in focus` are each their own item.
  @Test func everyCellHasItsOwnItem() throws {
    var world = TestWorld()
    let violin = world.line("violin")
    let math = world.line("math")
    let year = world.yearNote(2031, essence: nil)
    let quarter = world.quarterNote(4, 2031, focus: ["y-shared"])
    let shared = world.goal("y-shared", [math, violin], in: year)
    let recital = world.goal("y-recital", [violin], in: year)
    let step = world.goal("q-step", [math], in: quarter, serves: "y-recital")
    let attic = world.goal("q-attic", [], in: quarter, serves: "y-recital")
    let page = world.overview(at: now).horizons(of: q4)
    let items = page.rows.flatMap { $0.pairs.flatMap { [$0.year, $0.quarter] } }.compactMap {
      $0?.item
    }
    #expect(items.count == Set(items).count)
    #expect(
      Set(items) == [
        .goal(shared.id), .inFocus(shared.id), .elsewhere(shared.id, row: violin.id),
        .goal(recital.id), .elsewhere(recital.id, row: math.id), .goal(step.id),
        .elsewhere(recital.id, row: nil), .goal(attic.id),
      ])
  }
}
