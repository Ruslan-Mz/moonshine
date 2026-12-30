import Foundation
import Testing

@testable import MoonShineCore

/// Following a thread (`design/screens/horizons.md` § Following a thread): what stays lit when
/// something is chosen. Moscow time; invented keys.
///
/// The page: violin's goal `g-recital`, served by violin's `s-bow` and by math's `s-count` (a step
/// for another line's goal); math's goal `g-duet`, which names piano too and is in focus with no
/// step; core's goal `g-quiet`, with no step and not in focus; piano's `s-free`, which serves none;
/// `g-attic` and its step `s-attic`, with no line. Over them a lifetime, a range and a target year.
@Suite struct HorizonsStaysTests {
  let q4 = TestWorld.quarter(4, 2031)
  let now = TestWorld.date(2031, 11, 2)

  struct Page {
    let page: HorizonsPage
    let core, violin, math, piano: Line
    let recital, duet, quiet, bow, count, free, attic, atticStep: Artifact
    let quarter, year, far, range, target: NoteRef

    var rungs: Set<HorizonsItem> {
      [quarter, year, far, range, target].reduce(into: []) { $0.insert(.rung($1.id)) }
    }
    func lines(_ lines: Line...) -> Set<HorizonsItem> { Set(lines.map { .line($0.id) }) }
  }

  func make() -> Page {
    var world = TestWorld()
    let core = world.line("core", foundation: true)
    let violin = world.line("violin")
    let math = world.line("math")
    let piano = world.line("piano")
    let far = world.horizonNote("Far.md", type: "lifetime")
    let range = world.corridor("Range.md", from: (2030, 1), to: (2035, 12))
    let target = world.horizonNote("Target.md", type: "horizon_corridor", targetYears: [2040])
    let year = world.yearNote(2031, essence: nil)
    let quarter = world.quarterNote(4, 2031, focus: ["g-duet"])
    let recital = world.goal("g-recital", [violin], in: year)
    let duet = world.goal("g-duet", [math, piano], in: year)
    let quiet = world.goal("g-quiet", [core], in: year)
    let attic = world.goal("g-attic", [], in: year)
    let bow = world.goal("s-bow", [violin], in: quarter, serves: "g-recital")
    let count = world.goal("s-count", [math], in: quarter, serves: "g-recital")
    let free = world.goal("s-free", [piano], in: quarter)
    let atticStep = world.goal("s-attic", [], in: quarter, serves: "g-attic")
    return Page(
      page: world.overview(at: now).horizons(of: q4), core: core, violin: violin, math: math,
      piano: piano, recital: recital, duet: duet, quiet: quiet, bow: bow, count: count,
      free: free, attic: attic, atticStep: atticStep, quarter: quarter, year: year, far: far,
      range: range, target: target)
  }

  /// A goal and its step without a line keep each other and no line.
  @Test func aGoalWithoutALineKeepsItsStep() {
    let p = make()
    let expected = p.rungs.union([.goal(p.attic.id), .goal(p.atticStep.id)])
    #expect(p.page.stays(with: .goal(p.attic.id)) == expected)
    #expect(p.page.stays(with: .goal(p.atticStep.id)) == expected)
  }

  /// A goal of the year: its cells, its line, every step that serves it and their lines, from
  /// any of its cells.
  @Test func aGoalKeepsItsLineItsStepsAndTheirLines() {
    let p = make()
    let expected =
      p.rungs.union(p.lines(p.violin, p.math)).union([
        .goal(p.recital.id), .elsewhere(p.recital.id, row: p.math.id), .goal(p.bow.id),
        .goal(p.count.id),
      ])
    #expect(p.page.stays(with: .goal(p.recital.id)) == expected)
    #expect(p.page.stays(with: .elsewhere(p.recital.id, row: p.math.id)) == expected)
  }

  /// A goal in focus with two lines: every cell of it, both lines, from any of its cells.
  @Test func aGoalInFocusKeepsEveryCellOfItAndBothItsLines() {
    let p = make()
    let expected =
      p.rungs.union(p.lines(p.math, p.piano)).union([
        .goal(p.duet.id), .inFocus(p.duet.id), .elsewhere(p.duet.id, row: p.piano.id),
      ])
    #expect(p.page.stays(with: .goal(p.duet.id)) == expected)
    #expect(p.page.stays(with: .inFocus(p.duet.id)) == expected)
    #expect(p.page.stays(with: .elsewhere(p.duet.id, row: p.piano.id)) == expected)
  }

  /// A step: its line, the goal it serves and that goal's line, not the goal's other steps.
  @Test func aStepKeepsItsLineItsGoalAndThatGoalsLine() {
    let p = make()
    #expect(
      p.page.stays(with: .goal(p.count.id))
        == p.rungs.union(p.lines(p.math, p.violin)).union([
          .goal(p.count.id), .goal(p.recital.id), .elsewhere(p.recital.id, row: p.math.id),
        ]))
    #expect(
      p.page.stays(with: .goal(p.free.id))
        == p.rungs.union(p.lines(p.piano)).union([.goal(p.free.id)]))
  }

  /// A line keeps what stays with each of its goals and steps, so a step for another line's goal
  /// is followed both ways (`horizons.md:278`).
  @Test func aLineKeepsWhatStaysWithEachOfItsGoalsAndSteps() {
    let p = make()
    #expect(
      p.page.stays(with: .line(p.violin.id))
        == p.rungs.union(p.lines(p.violin, p.math)).union([
          .goal(p.recital.id), .elsewhere(p.recital.id, row: p.math.id), .goal(p.bow.id),
          .goal(p.count.id),
        ]))
    #expect(
      p.page.stays(with: .line(p.math.id))
        == p.rungs.union(p.lines(p.math, p.piano, p.violin)).union([
          .goal(p.duet.id), .inFocus(p.duet.id), .elsewhere(p.duet.id, row: p.piano.id),
          .goal(p.count.id), .goal(p.recital.id), .elsewhere(p.recital.id, row: p.math.id),
        ]))
    #expect(
      p.page.stays(with: .line(p.core.id))
        == p.rungs.union(p.lines(p.core)).union([.goal(p.quiet.id)]))
  }

  /// The quarter's phrase keeps what stays with its steps and with what is in focus; the year's
  /// with its goals; a farther one everything.
  @Test func eachRungKeepsWhatStaysWithItsOwn() {
    let p = make()
    let everything = p.page.allItems
    #expect(
      p.page.stays(with: .rung(p.quarter.id))
        == everything.subtracting([.goal(p.quiet.id), .line(p.core.id)]))
    #expect(p.page.stays(with: .rung(p.year.id)) == everything.subtracting([.goal(p.free.id)]))
    // Every far rung lights everything: a lifetime, a range, target years (round 1).
    for far in [p.far, p.range, p.target] {
      #expect(p.page.stays(with: .rung(far.id)) == everything, "\(far.path)")
    }
    #expect(everything.count == 5 + 4 + 11)
  }

  /// Something not on the page keeps the ladder only.
  @Test func anItemNotOnThePageKeepsTheLadder() {
    let p = make()
    #expect(p.page.stays(with: .goal(ArtifactID.generate())) == p.rungs)
    #expect(p.page.stays(with: .line(LineID.generate())) == p.rungs)
    #expect(p.page.stays(with: .rung(NoteID.generate())) == p.rungs)
  }
}
