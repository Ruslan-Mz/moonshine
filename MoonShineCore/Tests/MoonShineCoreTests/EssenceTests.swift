import Foundation
import Testing

@testable import MoonShineCore

/// The phrase rule of `essence` (vault contract §2.4), a note's current status, and where a
/// phrase never goes (HZ-1). Invented text.
@Suite struct EssenceTests {
  /// 1–120 grapheme clusters, what the limit means to a reader.
  @Test func aPhraseIsOneToOneHundredTwentyCharacters() {
    #expect(Essence.isValid("x"))
    #expect(Essence.isValid(String(repeating: "w", count: 120)))
    #expect(!Essence.isValid(String(repeating: "w", count: 121)))
    #expect(!Essence.isValid(""))
    // A flag is one character of eight bytes: 120 of them are 960 bytes.
    #expect(Essence.isValid(String(repeating: "🇨🇭", count: 120)))
    #expect(!Essence.isValid(String(repeating: "🇨🇭", count: 121)))
  }

  /// At most 1 KiB of UTF-8 too: a cluster can hold any number of combining marks.
  @Test func aPhraseIsAtMostOneKibibyte() {
    let marks = String(repeating: "\u{301}", count: 511)
    let atLimit = "o" + marks + "k"
    #expect(atLimit.count == 2 && atLimit.utf8.count == 1024)
    #expect(Essence.isValid(atLimit))
    #expect(Essence.isStorable(atLimit))
    let over = "o" + marks + "ke"
    #expect(over.utf8.count == 1025)
    #expect(!Essence.isValid(over))
    #expect(!Essence.isStorable(over))
  }

  /// One line: no C0 control, no DEL, and none of the line breaks libyaml knows besides them.
  @Test func aPhraseHoldsNoControlAndNoLineBreak() {
    for broken in [
      "quiet\u{0}room", "quiet\nroom", "quiet\rroom", "quiet\troom", "quiet\u{1B}room",
      "quiet\u{7F}room", "quiet\u{85}room", "quiet\u{2028}room", "quiet\u{2029}room",
    ] {
      #expect(!Essence.isValid(broken), "\(broken.unicodeScalars.map(\.value))")
      #expect(!Essence.isStorable(broken), "\(broken.unicodeScalars.map(\.value))")
    }
    #expect(Essence.isValid("Tea: then the long walk — #3, \"slowly\""))
  }

  /// A phrase shows something: blanks and invisible characters alone are no phrase, and the
  /// title stands. The store takes them, as it takes 121 characters (round 1, O2).
  @Test func aPhraseHoldsOneVisibleCharacter() {
    for blank in [
      " ", "   ", "\u{A0}", "\u{200B}", "\u{3000}\u{2009}", "\u{FEFF}", "\u{AD}\u{2060}",
    ] {
      #expect(!Essence.isValid(blank), "\(blank.unicodeScalars.map(\.value))")
      #expect(Essence.isStorable(blank), "\(blank.unicodeScalars.map(\.value))")
    }
    for shown in [" x ", "\u{200B}·", "\u{A0}—"] {
      #expect(Essence.isValid(shown), "\(shown.unicodeScalars.map(\.value))")
    }
  }

  /// The store refuses only what no Unicode version can change: 121 characters still load.
  @Test func theStoreTakesWhatCannotDrift() {
    #expect(Essence.isStorable(String(repeating: "w", count: 121)))
    #expect(!Essence.isStorable(""))
  }

  /// `archived`, `closed` and `superseded`, trimmed and in any case, are past; anything else is
  /// current, no status included (vault contract §2).
  @Test func aNoteIsPastOnlyWhenArchivedClosedOrSuperseded() {
    func note(_ status: String?) -> NoteRef {
      NoteRef(
        id: .generate(), refs: [], path: "n.md", title: "n", type: "horizon_corridor",
        scale: nil, period: nil, parentLink: nil, lineKey: nil, status: status)
    }
    for past in ["archived", "closed", "superseded", " Archived ", "CLOSED", "Superseded\t"] {
      #expect(!note(past).isCurrent, "\(past)")
    }
    for current in [nil, "active", "draft", "living", "archive", "closed off", "past"] {
      #expect(note(current).isCurrent, "\(current ?? "nil")")
    }
  }

  /// A line's phrase is in no byte of what Log by text sends (`LogByTextRequest.build`, in
  /// `Services/LogByTextRequest.swift`); it takes no note, so no note's phrase can be sent.
  @Test func aPhraseIsNeverSentToTheAssistant() throws {
    let phrase = "Lanterns along the quiet canal, every evening."
    let line = Line(
      id: .generate(), refs: [], key: "walks", name: "Walks", emoji: nil, block: "Outside",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules(),
      essence: phrase)
    let built = LogByTextRequest.build(
      text: "walked for an hour", lines: .read([line]), leftOut: .absent, categoryNames: [:],
      names: [], effort: .low)
    let request = try built.get().request
    for part in [request.system, request.user] {
      #expect(!part.contains("Lanterns"))
      #expect(!part.contains(phrase))
    }
    #expect(request.user.contains("walks"))
  }

  /// A problem names its kind and key, and a page its type, never a phrase.
  @Test func noPrintedFormHoldsAPhrase() {
    #expect(
      VaultProblem(.essenceInvalid, key: "lines.essence").description
        == "essenceInvalid (lines.essence)")
    var world = TestWorld()
    world.quarterNote(4, 2031, essence: "Lanterns along the quiet canal.")
    let page = world.overview(at: TestWorld.date(2031, 11, 2)).horizons(
      of: .quarter(year: 2031, quarter: 4))
    #expect(String(describing: page) == "HorizonsPage")
    #expect(!String(reflecting: page).contains("Lanterns"))
  }

  /// A cell's kind names no line: an `elsewhere` cell holds its goal's whole line (round 1).
  @Test func aCellsKindPrintsNoPhrase() throws {
    var world = TestWorld()
    let ponds = Line(
      id: .generate(), refs: [], key: "ponds", name: "Ponds", emoji: nil, block: "Outside",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules(),
      essence: "Herons at dawn, frogs at dusk.")
    world.workspace.lines.append(ponds)
    let reeds = world.line("reeds")
    let year = world.yearNote(2031, essence: nil)
    world.goal("y-shared", [ponds, reeds], in: year)
    let page = world.overview(at: TestWorld.date(2031, 11, 2)).horizons(
      of: .quarter(year: 2031, quarter: 4))
    let cell = try #require(page.row("reeds")?.pairs.first?.year)
    #expect(cell.kind == .elsewhere(ponds))
    for printed in [
      String(describing: cell.kind), String(reflecting: cell.kind), String(describing: cell),
    ] {
      #expect(!printed.contains("Herons"))
      #expect(!printed.contains("Ponds"))
    }
  }
}
