import Foundation
import MoonShineCore

@testable import MoonShineMac

/// Invented pages for the Horizons tests (HZ-2): every line, note, phrase and title here is made
/// up for these tests.
struct HorizonsWorld {
  static let zone = TimeZone(identifier: "Europe/Berlin")!
  static var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    return calendar
  }
  static let en = Locale(identifier: "en_GB")
  static let ru = Locale(identifier: "ru_RU")

  var workspace = Workspace(timeZone: zone)

  static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
  }

  @discardableResult
  mutating func line(
    _ name: String, emoji: String? = nil, state: LineState = .active, foundation: Bool = false,
    essence: String? = nil
  ) -> Line {
    let line = Line(
      id: .generate(), refs: [], key: LineKey(name.lowercased()), name: name, emoji: emoji,
      block: "Days", state: state, budgetHoursPerWeek: nil, parentLink: nil,
      taskRules: LineTaskRules(), foundation: foundation, essence: essence)
    workspace.lines.append(line)
    return line
  }

  @discardableResult
  mutating func note(
    _ title: String, type: String, scale: Scale? = nil, period: Horizon? = nil,
    essence: String? = nil, targetYears: [Int] = [], focus: [String] = []
  ) -> NoteRef {
    let note = NoteRef(
      id: .generate(), refs: [], path: "Notes/\(title).md", title: title, type: type,
      scale: scale, period: period, parentLink: nil, lineKey: nil, status: nil, essence: essence,
      targetYears: targetYears, focusArtifacts: focus)
    workspace.notes.append(note)
    return note
  }

  @discardableResult
  mutating func yearNote(_ year: Int, essence: String? = nil) -> NoteRef {
    note(
      "Year \(year)", type: "year_artifacts", scale: .year,
      period: ReviewPeriod.year(year).horizon(Self.calendar), essence: essence)
  }

  @discardableResult
  mutating func quarterNote(
    _ quarter: Int, _ year: Int, essence: String? = nil, focus: [String] = []
  ) -> NoteRef {
    note(
      "Q\(quarter) \(year) focus", type: "quarter_focus", scale: .quarter,
      period: ReviewPeriod.quarter(year: year, quarter: quarter).horizon(Self.calendar),
      essence: essence, focus: focus)
  }

  @discardableResult
  mutating func corridor(_ title: String, from: Int, to: Int, essence: String? = nil) -> NoteRef {
    let start = Self.calendar.date(from: DateComponents(year: from, month: 1, day: 1))!
    let end = Self.calendar.date(from: DateComponents(year: to + 1, month: 1, day: 1))!
    let count = to - from + 1
    return note(
      title, type: "horizon_corridor", scale: .years(count),
      period: Horizon(scale: .years(count), start: start, end: end), essence: essence)
  }

  @discardableResult
  mutating func goal(
    _ key: String, _ title: String, _ lines: [Line] = [], in note: NoteRef, priority: Bool = false,
    serves: String? = nil
  ) -> Artifact {
    let artifact = Artifact(
      id: .generate(), refs: [], key: key, title: title, lineIDs: lines.map(\.id),
      status: .inProgress, priority: priority, noteID: note.id, serves: serves)
    workspace.artifacts.append(artifact)
    return artifact
  }

  func overview(at now: Date) -> Overview { Overview(workspace: workspace, now: now) }
}

/// The small page, shown on Q4 2031 from 2 November 2031: four rungs, four lines and a row of
/// a goal without a line, with every kind of cell.
///
///     Alder 🌲     | Boat built ★          | Hull sealed
///                  | •  (Shed raised)       | Roof on
///     Birch        | Kiln fired            | Stray sketch (serves none)
///     Cedar 🍂     | Solo evening          | in focus
///                  | Birch (Kiln fired)    | Glaze mixed
///     Dune (paused)
///     (no line)    | Shed raised           |
struct HorizonsSmall {
  let overview: Overview
  let quarter = ReviewPeriod.quarter(year: 2031, quarter: 4)
  let alder: Line, birch: Line, cedar: Line, dune: Line
  let boat: Artifact, shed: Artifact, kiln: Artifact, solo: Artifact
  let hull: Artifact, roof: Artifact, glaze: Artifact, stray: Artifact
  let lifetime: NoteRef, corridor: NoteRef, year: NoteRef, quarterNote: NoteRef
  let budget: NoteRef

  init(now: Date = HorizonsWorld.date(2031, 11, 2)) {
    var world = HorizonsWorld()
    alder = world.line("Alder", emoji: "🌲", foundation: true, essence: "Roots first.")
    birch = world.line("Birch")
    cedar = world.line("Cedar", emoji: "🍂", essence: "For the long winters.")
    dune = world.line("Dune", state: .paused, essence: "Sand later.")
    lifetime = world.note(
      "Whole", type: "lifetime", scale: .lifetime, essence: "Rooms with windows.")
    corridor = world.corridor("Corridor", from: 2030, to: 2034)
    year = world.yearNote(2031, essence: "A tidy year.")
    quarterNote = world.quarterNote(4, 2031, essence: "Bright mornings.", focus: ["solo"])
    budget = world.note("Budget", type: "budget")
    world.workspace.budgetNoteID = budget.id
    boat = world.goal("boat", "Boat built", [alder], in: year, priority: true)
    kiln = world.goal("kiln", "Kiln fired", [birch], in: year)
    solo = world.goal("solo", "Solo evening", [cedar], in: year)
    shed = world.goal("shed", "Shed raised", in: year)
    hull = world.goal("hull", "Hull sealed", [alder], in: quarterNote, serves: "boat")
    roof = world.goal("roof", "Roof on", [alder], in: quarterNote, serves: "shed")
    glaze = world.goal("glaze", "Glaze mixed", [cedar], in: quarterNote, serves: "kiln")
    stray = world.goal("stray", "Stray sketch", [birch], in: quarterNote)
    overview = world.overview(at: now)
  }

  var page: HorizonsPage { overview.horizons(of: quarter) }

  func screen(_ locale: Locale = HorizonsWorld.en) -> HorizonsScreen {
    HorizonsScreen(overview, page: page, locale: locale)
  }
}

/// The stress page, shown on Q2 2031 from 3 May 2031: nine rungs with phrases of 100 to 120
/// characters, 30 lines in four tiers, 35 goals and steps with long titles.
enum HorizonsStress {
  static let now = HorizonsWorld.date(2031, 5, 3)
  static let quarter = ReviewPeriod.quarter(year: 2031, quarter: 2)

  static let words = [
    "quiet", "harbour", "lantern", "orchard", "copper", "meadow", "river", "stone", "kettle",
    "willow", "ember", "garden", "ladder", "window", "thread", "winter", "sail", "bridge",
  ]

  /// An invented phrase of about `length` characters, different for each `seed`.
  static func phrase(_ seed: Int, length: Int) -> String {
    var text = ""
    var index = seed
    while text.count < length - 8 {
      text += (text.isEmpty ? "" : " ") + words[index % words.count]
      index += 7
    }
    return text.prefix(1).uppercased() + text.dropFirst() + "."
  }

  static var overview: Overview {
    var world = HorizonsWorld()
    var lines: [Line] = []
    for index in 0..<30 {
      let state: LineState = index >= 27 ? .paused : index >= 22 ? .maintenance : .active
      lines.append(
        world.line(
          "Line \(words[index % words.count]) \(index)", emoji: index % 9 == 8 ? nil : "🪨",
          state: state, foundation: index < 4,
          essence: index % 5 == 4 ? nil : phrase(index, length: 40)))
    }
    world.note("Whole", type: "lifetime", scale: .lifetime, essence: phrase(1, length: 118))
    for (offset, year) in [2081, 2066, 2051, 2041, 2036].enumerated() {
      world.note(
        "Far \(year)", type: "horizon_corridor", essence: phrase(offset + 2, length: 104),
        targetYears: [year])
    }
    world.corridor("Run", from: 2029, to: 2033, essence: phrase(9, length: 110))
    let year = world.yearNote(2031, essence: phrase(11, length: 100))
    let quarter = world.quarterNote(2, 2031, essence: phrase(13, length: 112), focus: ["g3"])
    for index in 0..<20 {
      world.goal(
        "g\(index)", phrase(index + 20, length: 70), [lines[(index * 3) % 30]], in: year,
        priority: index % 4 == 0)
    }
    for index in 0..<15 {
      world.goal(
        "s\(index)", phrase(index + 40, length: 60), [lines[(index * 5 + 1) % 30]], in: quarter,
        serves: index % 3 == 2 ? nil : "g\(index)")
    }
    return world.overview(at: now)
  }
}
