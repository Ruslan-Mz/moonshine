import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// The arrows and ⇥ on Horizons (`design/screens/horizons.md` § Keys; HZ-2): every line, goal
/// and phrase is reachable, an empty cell is passed over, and a choice from another page counts
/// as nothing chosen.
@Suite(.serialized) struct HorizonsMovesTests {
  let small = HorizonsSmall()

  var moves: HorizonsMoves { HorizonsMoves(small.screen()) }

  /// The small page's grid, as `HorizonsSmall` draws it.
  @Test func theGridHasALineColumnAndTwoGoalColumns() {
    let alder = HorizonsItem.line(small.alder.id)
    let cedar = HorizonsItem.line(small.cedar.id)
    #expect(
      moves.grid == [
        [alder, .goal(small.boat.id), .goal(small.hull.id)],
        [alder, .elsewhere(small.shed.id, row: small.alder.id), .goal(small.roof.id)],
        [.line(small.birch.id), .goal(small.kiln.id), .goal(small.stray.id)],
        [cedar, .goal(small.solo.id), .inFocus(small.solo.id)],
        [cedar, .elsewhere(small.kiln.id, row: small.cedar.id), .goal(small.glaze.id)],
        [.line(small.dune.id), nil, nil],
        [nil, .goal(small.shed.id), nil],
      ])
    #expect(
      moves.rungs == [
        .rung(small.quarterNote.id), .rung(small.year.id), .rung(small.corridor.id),
        .rung(small.lifetime.id),
      ])
  }

  @Test func withNothingChosenDownTakesTheFirstLine() {
    #expect(moves.moved(from: nil, .down) == .line(small.alder.id))
    #expect(moves.moved(from: nil, .right) == .line(small.alder.id))
    #expect(moves.moved(from: nil, .up) == .rung(small.quarterNote.id))
    #expect(moves.moved(from: nil, .left) == nil)
    // A choice from another page is nothing chosen (the critic's finding 2).
    #expect(moves.moved(from: .goal(.generate()), .down) == .line(small.alder.id))
  }

  @Test func downAndUpGoThroughAColumnOverEmptyCells() {
    let lines = [small.alder, small.birch, small.cedar, small.dune].map { HorizonsItem.line($0.id) }
    for (from, to) in zip(lines, lines.dropFirst()) {
      #expect(moves.moved(from: from, .down) == to)
      #expect(moves.moved(from: to, .up) == from)
    }
    // Nothing further in a column: the nearest item of the next row that has one (PR #140 round 1).
    #expect(moves.moved(from: lines[3], .down) == .goal(small.shed.id))
    let years: [HorizonsItem] = [
      .goal(small.boat.id), .elsewhere(small.shed.id, row: small.alder.id),
      .goal(small.kiln.id), .goal(small.solo.id), .elsewhere(small.kiln.id, row: small.cedar.id),
      .goal(small.shed.id),
    ]
    for (from, to) in zip(years, years.dropFirst()) {
      #expect(moves.moved(from: from, .down) == to, "\(from)")
    }
    let quarters: [HorizonsItem] = [
      .goal(small.hull.id), .goal(small.roof.id), .goal(small.stray.id), .inFocus(small.solo.id),
      .goal(small.glaze.id),
    ]
    for (from, to) in zip(quarters, quarters.dropFirst()) {
      #expect(moves.moved(from: from, .down) == to, "\(from)")
    }
    #expect(moves.moved(from: .goal(small.glaze.id), .down) == .line(small.dune.id))
    #expect(moves.moved(from: .goal(small.shed.id), .down) == .goal(small.shed.id))
  }

  /// Above a column's first item ↑ climbs the ladder from this quarter to a lifetime; ↓ from the
  /// lowest rung comes back to the first line.
  @Test func upFromTheTopClimbsTheLadder() {
    #expect(moves.moved(from: .line(small.alder.id), .up) == .rung(small.quarterNote.id))
    #expect(moves.moved(from: .goal(small.hull.id), .up) == .rung(small.quarterNote.id))
    #expect(moves.moved(from: .rung(small.quarterNote.id), .up) == .rung(small.year.id))
    #expect(moves.moved(from: .rung(small.year.id), .up) == .rung(small.corridor.id))
    #expect(moves.moved(from: .rung(small.corridor.id), .up) == .rung(small.lifetime.id))
    #expect(moves.moved(from: .rung(small.lifetime.id), .up) == .rung(small.lifetime.id))
    #expect(moves.moved(from: .rung(small.year.id), .down) == .rung(small.quarterNote.id))
    #expect(moves.moved(from: .rung(small.quarterNote.id), .down) == .line(small.alder.id))
    #expect(moves.moved(from: .rung(small.year.id), .left) == .rung(small.year.id))
    #expect(moves.moved(from: .rung(small.year.id), .right) == .rung(small.year.id))
  }

  @Test func rightAndLeftGoAlongTheRow() {
    let alder = HorizonsItem.line(small.alder.id)
    #expect(moves.moved(from: alder, .right) == .goal(small.boat.id))
    #expect(moves.moved(from: .goal(small.boat.id), .right) == .goal(small.hull.id))
    // At a pair's end, on through the line's next pair; at its last pair's end, nowhere.
    #expect(
      moves.moved(from: .goal(small.hull.id), .right)
        == .elsewhere(small.shed.id, row: small.alder.id))
    #expect(moves.moved(from: .goal(small.roof.id), .right) == .goal(small.roof.id))
    #expect(
      moves.moved(from: .inFocus(small.solo.id), .right)
        == .elsewhere(small.kiln.id, row: small.cedar.id))
    #expect(moves.moved(from: .goal(small.hull.id), .left) == .goal(small.boat.id))
    #expect(moves.moved(from: .goal(small.boat.id), .left) == alder)
    #expect(moves.moved(from: alder, .left) == alder)
    // From a second goal ← reaches its line.
    #expect(
      moves.moved(from: .elsewhere(small.shed.id, row: small.alder.id), .left) == alder)
    #expect(
      moves.moved(from: .goal(small.roof.id), .left)
        == .elsewhere(small.shed.id, row: small.alder.id))
    // The row of the goals without a line has no line to reach.
    #expect(moves.moved(from: .goal(small.shed.id), .left) == .goal(small.shed.id))
    #expect(moves.moved(from: .line(small.dune.id), .right) == .line(small.dune.id))
  }

  /// Sidebar, ladder, rows (§ Keys): from nothing chosen ⇥ takes the lowest rung (PR #140 round 1).
  @Test func tabGoesBetweenTheLadderAndTheRows() {
    #expect(moves.tabbed(from: nil, backward: false) == .rung(small.quarterNote.id))
    #expect(moves.tabbed(from: .rung(small.year.id), backward: false) == .line(small.alder.id))
    #expect(moves.tabbed(from: .goal(small.boat.id), backward: false) == nil)
    #expect(moves.tabbed(from: .goal(small.boat.id), backward: true) == .rung(small.quarterNote.id))
    #expect(moves.tabbed(from: nil, backward: true) == nil)
    #expect(moves.tabbed(from: .rung(small.year.id), backward: true) == nil)
  }

  /// From nothing chosen the arrows reach every rung, line and cell, and never an empty one.
  @MainActor @Test func everyItemIsReachable() async throws {
    let demo = try await demoOverview()
    let stress = HorizonsStress.overview
    let screens =
      [
        small.screen(),
        HorizonsScreen(
          demo, page: demo.horizons(of: demo.defaultHorizonsQuarter), locale: HorizonsWorld.en),
        HorizonsScreen(
          stress, page: stress.horizons(of: HorizonsStress.quarter), locale: HorizonsWorld.en),
      ] + Self.sparse()
    for (index, screen) in screens.enumerated() {
      let moves = HorizonsMoves(screen)
      var all = Set(screen.rungs.map(\.item))
      for line in screen.lines {
        if let item = line.line?.item { all.insert(item) }
        if let item = line.year?.item { all.insert(item) }
        if let item = line.quarter?.item { all.insert(item) }
      }
      var reached: Set<HorizonsItem> = []
      var queue: [HorizonsItem?] = [nil]
      while let next = queue.popLast() {
        for key in [HorizonsMoves.Key.up, .down, .left, .right] {
          guard let item = moves.moved(from: next, key), !reached.contains(item) else { continue }
          #expect(all.contains(item), "an arrow chose \(item), which stands nowhere")
          reached.insert(item)
          queue.append(item)
        }
      }
      #expect(reached == all, "page \(index): \(all.subtracting(reached).count) unreachable")
    }
  }

  /// Without lines, or without a year note, the page still moves: ↓ and → from nothing take the
  /// first goal, and a missing note has no head over its column (PR #140 round 1).
  @Test func aPageWithoutLinesOrAYearNoteStillMoves() throws {
    let pages = Self.sparse()
    let noLines = pages[pages.count - 2]
    let noYear = pages[pages.count - 1]
    let first = try #require(noLines.lines.compactMap(\.year).first?.item)
    #expect(noLines.lines.allSatisfy { $0.line == nil })
    #expect(HorizonsMoves(noLines).moved(from: nil, .down) == first)
    #expect(HorizonsMoves(noLines).moved(from: nil, .right) == first)
    #expect(noLines.yearHead != nil && noLines.quarterHead == nil)
    #expect(noYear.yearHead == nil && noYear.quarterHead != nil)
    #expect(noYear.lines.allSatisfy { $0.year == nil })
  }

  /// Invented pages on Q4 2031 (PR #140 round 1): a goal or a step with nothing above it in its
  /// column, the four the review found; then a page without lines and one without a year note.
  static func sparse() -> [HorizonsScreen] {
    func page(_ build: (inout HorizonsWorld) -> Void) -> HorizonsScreen {
      var world = HorizonsWorld()
      build(&world)
      let overview = world.overview(at: HorizonsWorld.date(2031, 11, 2))
      let page = overview.horizons(of: .quarter(year: 2031, quarter: 4))
      return HorizonsScreen(overview, page: page, locale: HorizonsWorld.en)
    }
    return [
      // Two lines without goals; a goal and its step without a line.
      page { world in
        world.line("Ash")
        world.line("Beech")
        let (year, quarter) = (world.yearNote(2031), world.quarterNote(4, 2031))
        world.goal("gate", "Gate hung", in: year)
        world.goal("hinge", "Hinges oiled", in: quarter, serves: "gate")
      },
      // The lines hold steps only; a goal without a line.
      page { world in
        let (ash, beech) = (world.line("Ash"), world.line("Beech"))
        let (year, quarter) = (world.yearNote(2031), world.quarterNote(4, 2031))
        world.goal("path", "Path swept", [ash], in: quarter)
        world.goal("bench", "Bench painted", [beech], in: quarter)
        world.goal("gate", "Gate hung", in: year)
      },
      // The lines hold goals only; a step without a line.
      page { world in
        let ash = world.line("Ash")
        let (year, quarter) = (world.yearNote(2031), world.quarterNote(4, 2031))
        world.goal("path", "Path swept", [ash], in: year)
        world.goal("hinge", "Hinges oiled", in: quarter)
      },
      // A line's own step on its second pair, its year cell empty: the first holds a goal of
      // another row that names this line too, so the step has no goal to stand beside.
      page { world in
        let (ash, beech) = (world.line("Ash"), world.line("Beech"))
        let (year, quarter) = (world.yearNote(2031), world.quarterNote(4, 2031))
        world.goal("gate", "Gate hung", [ash, beech], in: year)
        world.goal("hinge", "Hinges oiled", [beech], in: quarter)
      },
      // No lines: two goals of the year, no quarter note.
      page { world in
        let year = world.yearNote(2031)
        world.goal("path", "Path swept", in: year)
        world.goal("bench", "Bench painted", in: year)
      },
      // No year note: a line's step in the quarter.
      page { world in
        let (ash, quarter) = (world.line("Ash"), world.quarterNote(4, 2031))
        world.goal("hinge", "Hinges oiled", [ash], in: quarter)
      },
    ]
  }
}
