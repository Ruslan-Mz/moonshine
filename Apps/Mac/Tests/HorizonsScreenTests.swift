import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// What Horizons shows of a page (`design/screens/horizons.md`, `design/copy.md` § Horizons):
/// the rungs' names, the subtitle, the cells and the VoiceOver texts, in English and Russian
/// (HZ-2). Invented pages and Demo only.
@Suite(.serialized) struct HorizonsScreenTests {
  let small = HorizonsSmall()

  @Test func theRungsAreNamedAsTheTableSays() {
    let screen = small.screen()
    #expect(screen.rungs.map(\.name) == ["A lifetime", "2030–2034", "2031", "Q4 2031"])
    #expect(screen.rungs.map(\.words) == [nil, "5 years", "this year", "this quarter"])
    #expect(
      screen.rungs.map(\.phrase) == [
        "Rooms with windows.", "Corridor", "A tidy year.", "Bright mornings.",
      ])
    #expect(screen.rungs.map(\.hasPhrase) == [true, false, true, true])
    #expect(screen.rungs.map(\.isFar) == [true, true, false, false])
    #expect(
      screen.rungs.map(\.voiceOver) == [
        "A lifetime: Rooms with windows.", "2030–2034, 5 years: Corridor",
        "2031, this year: A tidy year.", "Q4 2031, this quarter: Bright mornings.",
      ])
    #expect(screen.subtitle == "Q4 2031 – a lifetime")
    #expect(screen.yearHead == "2031")
    #expect(screen.quarterHead == "Q4 2031")
    #expect(screen.empty == nil)
  }

  @Test func theRungsReadInRussian() {
    let screen = small.screen(HorizonsWorld.ru)
    #expect(screen.rungs.map(\.name) == ["Вся жизнь", "2030–2034", "2031", "Q4 2031"])
    #expect(screen.rungs.map(\.words) == [nil, "5 лет", "этот год", "этот квартал"])
    #expect(screen.subtitle == "Q4 2031 – вся жизнь")
  }

  /// Distances and lengths come from the system's formatters by the app's language; one year in
  /// Russian is `через 1 год` (owner, 2026-12-30, `hz2-decisions.md` 4).
  @Test func distancesAndLengthsComeFromTheFormatters() {
    let en = HorizonsWorld.en
    let ru = HorizonsWorld.ru
    #expect(HorizonsScreen.distance(1, locale: en) == "in 1 year")
    #expect(HorizonsScreen.distance(10, locale: en) == "in 10 years")
    #expect(HorizonsScreen.distance(1, locale: ru) == "через 1 год")
    #expect(HorizonsScreen.distance(2, locale: ru) == "через 2 года")
    #expect(HorizonsScreen.distance(5, locale: ru) == "через 5 лет")
    #expect(HorizonsScreen.distance(21, locale: ru) == "через 21 год")
    #expect(HorizonsScreen.length(1, locale: en) == "1 year")
    #expect(HorizonsScreen.length(4, locale: en) == "4 years")
    #expect(HorizonsScreen.length(4, locale: ru) == "4 года")
    #expect(HorizonsScreen.length(5, locale: ru) == "5 лет")
  }

  /// Every line one row; the row's pairs as grid lines, the line on its first; a little air
  /// where a tier begins; the tones of § The rows.
  @Test func theRowsStandAsThePageHasThem() {
    let screen = small.screen()
    #expect(screen.lines.count == 7)
    #expect(
      screen.lines.map { $0.line?.name } == ["Alder", nil, "Birch", "Cedar", nil, "Dune", nil])
    #expect(
      screen.lines.map(\.rowLine) == [
        small.alder.id, small.alder.id, small.birch.id, small.cedar.id, small.cedar.id,
        small.dune.id, nil,
      ])
    #expect(screen.lines.map(\.tierAbove) == [false, false, true, false, false, true, true])
    #expect(screen.lines.map(\.rowHasCells) == [true, true, true, true, true, false, true])
    let names = screen.lines.compactMap(\.line)
    #expect(names.map(\.tone) == [.text, .text, .text, .paused])
    #expect(names.map(\.emoji) == ["🌲", nil, "🍂", nil])
    #expect(names.map(\.reason) == ["Roots first.", nil, "For the long winters.", "Sand later."])
    #expect(
      names.map(\.voiceOver) == [
        "Alder: Roots first.", "Birch", "Cedar: For the long winters.", "Dune: Sand later.",
      ])
  }

  /// A goal, a step, `in focus`, and another row's goal: its line's emoji, else its name, and
  /// `•` for a goal without a line, never blank (owner, 2026-12-30, decision 2).
  @Test func eachCellHasItsTextToneAndWords() throws {
    let screen = small.screen()
    let lines = screen.lines
    try #require(lines.count == 7)
    let boat = try #require(lines[0].year)
    #expect(boat.text == "Boat built")
    #expect(boat.tone == .text)
    #expect(boat.item == .goal(small.boat.id))
    #expect(boat.voiceOver == "Boat built, goal of 2031, Alder")
    #expect(boat.custom == HorizonsScreen.Custom(label: "Steps", value: "Hull sealed"))
    #expect(boat.note == small.year.id)
    let hull = try #require(lines[0].quarter)
    #expect(hull.tone == .secondary)
    #expect(hull.voiceOver == "Hull sealed, goal of Q4 2031, Alder")
    #expect(hull.custom == HorizonsScreen.Custom(label: "For", value: "Boat built"))
    let shed = try #require(lines[1].year)
    #expect(shed.text == "•")
    #expect(shed.tone == .tertiary)
    #expect(shed.help == "For: Shed raised")
    #expect(shed.voiceOver == "For: Shed raised")
    #expect(shed.item == .elsewhere(small.shed.id, row: small.alder.id))
    let kiln = try #require(lines[4].year)
    #expect(kiln.text == "Birch")
    #expect(kiln.tone == .tertiary)
    #expect(kiln.help == "For: Kiln fired")
    let focus = try #require(lines[3].quarter)
    #expect(focus.text == "in focus")
    #expect(focus.tone == .tertiary)
    #expect(focus.item == .inFocus(small.solo.id))
    #expect(lines[2].quarter?.text == "Stray sketch")
    #expect(lines[2].quarter?.custom == nil)
    let loose = try #require(lines[6].year)
    #expect(loose.voiceOver == "Shed raised, goal of 2031")
    #expect(loose.custom == HorizonsScreen.Custom(label: "Steps", value: "Roof on"))
  }

  @Test func theCellsReadInRussian() throws {
    let lines = small.screen(HorizonsWorld.ru).lines
    try #require(lines.count == 7)
    #expect(lines[0].year?.voiceOver == "Boat built, цель 2031 года, Alder")
    #expect(lines[0].quarter?.voiceOver == "Hull sealed, цель Q4 2031, Alder")
    #expect(lines[0].quarter?.custom == HorizonsScreen.Custom(label: "Ради", value: "Boat built"))
    #expect(lines[0].year?.custom?.label == "Шаги")
    #expect(lines[1].year?.help == "Ради: Shed raised")
    #expect(lines[3].quarter?.text == "в фокусе")
  }

  /// Below 1180 pt a reason with no place of its own goes into the name's tooltip.
  @Test func aReasonWithoutAColumnIsInTheNamesTooltip() throws {
    let screen = small.screen()
    let alder = try #require(screen.lines.first?.line)
    #expect(screen.nameHelp(alder, reasonsHaveColumn: false) == "Alder: Roots first.")
    #expect(screen.nameHelp(alder, reasonsHaveColumn: true) == "Alder")
  }

  /// A choice made on another page counts as nothing chosen; the ladder always stays.
  @Test func onlyAChoiceOnThePageLightsAThread() throws {
    let screen = small.screen()
    let boat = HorizonsItem.goal(small.boat.id)
    #expect(screen.onPage(boat) == boat)
    #expect(screen.onPage(.line(small.dune.id)) == .line(small.dune.id))
    #expect(screen.onPage(.rung(small.lifetime.id)) == .rung(small.lifetime.id))
    let elsewhere = HorizonsItem.goal(.generate())
    #expect(screen.onPage(elsewhere) == nil)
    #expect(screen.onPage(nil) == nil)
    #expect(screen.lit(nil) == nil)
    #expect(screen.lit(elsewhere) == nil)
    let lit = try #require(screen.lit(boat))
    #expect(lit.contains(.goal(small.hull.id)))
    #expect(lit.contains(.line(small.alder.id)))
    #expect(!lit.contains(.line(small.birch.id)))
    #expect(screen.rungs.allSatisfy { lit.contains($0.item) })
  }

  /// What a choice lights stays at full strength and the rest steps back, to 30 %, or 50 % with
  /// Increase Contrast; with nothing chosen everything is lit (PR #140 round 1).
  @Test func theRestStepsBackByTheContrast() {
    let screen = small.screen()
    let boat = HorizonsItem.goal(small.boat.id)
    for increased in [false, true] {
      let look = HorizonsLook(
        chosen: boat, lit: screen.lit(boat), faint: HorizonsLook.faint(increased: increased),
        plain: increased, choose: { _ in }, open: { _ in })
      #expect(look.opacity(.goal(small.hull.id)) == 1)
      #expect(look.opacity(.line(small.birch.id)) == (increased ? 0.5 : 0.3), "\(increased)")
    }
    #expect(HorizonsLook.none.opacity(.line(small.birch.id)) == 1)
  }

  /// A goal of another row shows its own line's emoji, in `text`; the name and `•` are above
  /// (PR #140 round 1).
  @Test func aGoalOfAnotherRowShowsItsLinesEmoji() throws {
    var world = HorizonsWorld()
    let (oak, pine) = (world.line("Oak", emoji: "🌳"), world.line("Pine"))
    let (year, quarter) = (world.yearNote(2031), world.quarterNote(4, 2031))
    let deck = world.goal("deck", "Deck laid", [oak], in: year)
    world.goal("plank", "Planks cut", [pine], in: quarter, serves: "deck")
    let overview = world.overview(at: HorizonsWorld.date(2031, 11, 2))
    let screen = HorizonsScreen(
      overview, page: overview.horizons(of: .quarter(year: 2031, quarter: 4)),
      locale: HorizonsWorld.en)
    let cell = try #require(screen.lines.first { $0.rowLine == pine.id }?.year)
    #expect(cell.item == .elsewhere(deck.id, row: pine.id))
    #expect(cell.text == "🌳")
    #expect(cell.tone == .text)
    #expect(cell.help == "For: Deck laid")
    #expect(cell.voiceOver == "For: Deck laid")
  }

  /// ⌘0 resets the window it is pressed in: two windows' values differ (PR #140 round 1).
  @Test func eachWindowHasItsOwnHome() {
    let (one, other) = (UUID(), UUID())
    #expect(HorizonsHome(window: one) {} == HorizonsHome(window: one) {})
    #expect(HorizonsHome(window: one) {} != HorizonsHome(window: other) {})
  }

  @Test func eachItemOpensItsNoteOrItsLine() {
    let screen = small.screen()
    #expect(screen.note(of: .rung(small.corridor.id)) == small.corridor.id)
    #expect(screen.note(of: .goal(small.boat.id)) == small.year.id)
    #expect(screen.note(of: .inFocus(small.solo.id)) == small.year.id)
    #expect(screen.note(of: .goal(small.hull.id)) == small.quarterNote.id)
    #expect(screen.note(of: .line(small.alder.id)) == small.budget.id)
    #expect(screen.note(of: nil) == nil)
    #expect(screen.line(of: .line(small.alder.id)) == small.alder.id)
    #expect(screen.line(of: .goal(small.boat.id)) == nil)
  }

  /// No horizon note: one line in the ladder's place, and the shown quarter as the subtitle
  /// (decision 6); with the vault not read and nothing stored, the review's sentence.
  @Test func withNoRungThePageSaysWhereAPhraseGoes() {
    var world = HorizonsWorld()
    world.line("Alder")
    let now = HorizonsWorld.date(2031, 11, 2)
    let quarter = ReviewPeriod.quarter(year: 2031, quarter: 4)
    let empty = world.overview(at: now)
    let screen = HorizonsScreen(empty, page: empty.horizons(of: quarter), locale: HorizonsWorld.en)
    #expect(screen.rungs.isEmpty)
    #expect(screen.empty == .noHorizon)
    #expect(screen.subtitle == "Q4 2031")
    world.workspace.issues = [.vaultWide(VaultProblem(.vaultNotChosen))]
    let unread = world.overview(at: now)
    let notRead = HorizonsScreen(
      unread, page: unread.horizons(of: quarter), locale: HorizonsWorld.en)
    #expect(notRead.empty == .vaultNotRead)
    let text = HorizonsScreen.emptyText(locale: HorizonsWorld.en)
    #expect(
      String(text.characters)
        == "Put type: lifetime and essence: \"…\" at the top of a note, and your phrase stands here."
    )
    #expect(text.runs.contains { $0.inlinePresentationIntent?.contains(.code) == true })
    #expect(
      String(HorizonsScreen.emptyText(locale: HorizonsWorld.ru).characters).hasPrefix(
        "Впишите type: lifetime"))
  }

  /// One rung alone is the subtitle; a corridor of one year is counted in years from the shown one.
  @Test func oneRungIsTheSubtitleAndAYearAheadIsOneYear() {
    var world = HorizonsWorld()
    world.quarterNote(4, 2031, essence: "Bright mornings.")
    let now = HorizonsWorld.date(2031, 11, 2)
    let quarter = ReviewPeriod.quarter(year: 2031, quarter: 4)
    let alone = world.overview(at: now)
    #expect(
      HorizonsScreen(alone, page: alone.horizons(of: quarter), locale: HorizonsWorld.en).subtitle
        == "Q4 2031")
    world.note("Next", type: "horizon_corridor", essence: "Soon.", targetYears: [2032])
    world.note("Many", type: "horizon_corridor", targetYears: [2040, 2050])
    let two = world.overview(at: now)
    let screen = HorizonsScreen(two, page: two.horizons(of: quarter), locale: HorizonsWorld.en)
    #expect(screen.rungs.map(\.name) == ["2040, 2050", "2032", "Q4 2031"])
    #expect(screen.rungs.map(\.words) == [nil, "in 1 year", "this quarter"])
    #expect(screen.subtitle == "Q4 2031 – 2050")
  }

  /// Demo on its default quarter: eight rungs, eleven lines.
  @MainActor @Test func demoStandsWithEightRungsAndElevenLines() async throws {
    let overview = try await demoOverview()
    let page = overview.horizons(of: overview.defaultHorizonsQuarter)
    let screen = HorizonsScreen(overview, page: page, locale: HorizonsWorld.en)
    #expect(
      screen.rungs.map(\.name) == [
        "A lifetime", "2077", "2052", "2036, 2041, 2051", "2037", "2026–2030", "2026", "Q4 2026",
      ])
    #expect(
      screen.rungs.map(\.words) == [
        nil, "in 51 years", "in 26 years", nil, "in 11 years", "5 years", "this year",
        "this quarter",
      ])
    #expect(screen.rungs.filter { !$0.hasPhrase }.map(\.phrase) == ["Long horizons"])
    #expect(screen.subtitle == "Q4 2026 – a lifetime")
    #expect(screen.lines.count == 11)
    #expect(screen.lines.compactMap(\.line).count == 11)
    #expect(
      screen.lines.compactMap(\.line).map(\.tone) == [
        .secondary, .text, .text, .text, .text, .secondary, .secondary, .text, .secondary,
        .secondary, .paused,
      ])
    #expect(screen.lines.filter(\.tierAbove).count == 3)
  }
}
