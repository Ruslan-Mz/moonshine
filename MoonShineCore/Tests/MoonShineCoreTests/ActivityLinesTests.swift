import Foundation
import Testing

@testable import MoonShineCore

/// An activity's line and the names to complete (brief LT2c, Decided; plan revision 2, critic
/// findings 3, 5 and 9). Invented names only.
@Suite struct ActivityLinesTests {
  typealias A = AddTimeWorld

  let world = A()

  func rules() throws -> TimeLogMapping {
    try world.mapping([
      TimeLogRule(activity: "Italian", target: .line("italian"), also: [], background: false),
      TimeLogRule(activity: "Dishes", target: .lifeOps(.house), also: [], background: false),
      TimeLogRule(activity: "Idle", target: .ignore, also: [], background: false),
      TimeLogRule(activity: "Guitar", target: .line("guitar"), also: [], background: false),
      TimeLogRule(activity: "Reading ", target: .line("ai"), also: [], background: false),
    ])
  }

  /// A typed row stored at `second` seconds after the day's 22:00.
  func stored(_ entry: TimeEntry, at second: Double) -> StoredRow<TimeEntry> {
    StoredRow(id: .generate(), value: entry, recordedAt: A.at(22, 0).addingTimeInterval(second))
  }

  func lines(
    _ mapping: TimeLogMappingState = .absent, typed: [StoredRow<TimeEntry>] = [],
    phone: [TimeEntry] = []
  ) -> ActivityLines {
    ActivityLines(mapping: mapping, lines: world.lines, typed: typed, phone: phone)
  }

  @Test func thePhoneAppsRuleGivesTheLine() throws {
    let lines = lines(.read(try rules()))
    #expect(
      lines.line(for: "Italian")
        == ActivityLines.Resolution(subject: .line(world.italian.id), origin: .phone, fact: nil))
    #expect(lines.line(for: "Dishes").subject == .lifeOps(.house))
  }

  @Test func theRuleWinsOverWhatWasTypedBefore() throws {
    let typed = stored(try A.typed(.line(world.ai.id), name: "Italian"), at: 0)
    let lines = lines(.read(try rules()), typed: [typed])
    #expect(lines.line(for: "Italian").subject == .line(world.italian.id))
  }

  @Test func anIgnoredActivityIsNotMappedWithAFact() throws {
    let typed = stored(try A.typed(.line(world.ai.id), name: "Idle"), at: 0)
    let lines = lines(.read(try rules()), typed: [typed])
    #expect(
      lines.line(for: "Idle")
        == ActivityLines.Resolution(subject: .unmapped, origin: .phone, fact: .ignored))
  }

  @Test func aRulesMissingLineFallsThroughWithAFact() throws {
    let typed = stored(try A.typed(.line(world.ai.id), name: "Guitar"), at: 0)
    #expect(
      lines(.read(try rules()), typed: [typed]).line(for: "Guitar")
        == ActivityLines.Resolution(subject: .line(world.ai.id), origin: .typed, fact: .lineMissing)
    )
    #expect(
      lines(.read(try rules())).line(for: "Guitar")
        == ActivityLines.Resolution(subject: .unmapped, origin: .none, fact: .lineMissing))
  }

  @Test func theLineStoredMostRecentlyWinsWhateverItsDay() throws {
    let older = try #require(A.day.adding(days: -14))
    let rows = [
      stored(try A.typed(.line(world.ai.id), name: "Paper reading"), at: 0),
      stored(try A.typed(.line(world.italian.id), name: "Paper reading", day: older), at: 60),
      stored(try A.typed(.line(world.core.id), name: "Woodwork"), at: 10),
      stored(try A.typed(.line(world.ai.id), name: "Woodwork"), at: 10),
    ]
    let lines = lines(typed: rows)
    #expect(lines.line(for: "Paper reading").subject == .line(world.italian.id))
    #expect(lines.line(for: "Paper reading").origin == .typed)
    // The same time: the later in the read's order.
    #expect(lines.line(for: "Woodwork").subject == .line(world.ai.id))
  }

  @Test func onlyTypedEntriesAreHistory() throws {
    let phone = try A.phone(.line(world.ai.id), 9, 0, 9, 30, name: "Woodwork")
    let lines = lines(typed: [stored(phone, at: 0)])
    #expect(lines.line(for: "Woodwork").subject == .unmapped)
  }

  /// PR #115 round 1: the newest choice stands even when its line is gone, so the draft refuses it
  /// as an unknown line, never takes an older choice instead.
  @Test func theNewestLineStandsEvenWhenTheWorkspaceNoLongerHasIt() throws {
    let goneID = LineID.generate()
    let rows = [
      stored(try A.typed(.lifeOps(.house), name: "Woodwork"), at: 0),
      stored(try A.typed(.line(goneID), name: "Woodwork"), at: 10),
    ]
    #expect(
      lines(typed: rows).line(for: "Woodwork")
        == ActivityLines.Resolution(subject: .line(goneID), origin: .typed, fact: nil))
  }

  @Test func anUnknownNameIsNotMapped() throws {
    #expect(
      lines(.read(try rules())).line(for: "Woodwork")
        == ActivityLines.Resolution(subject: .unmapped, origin: .none, fact: nil))
  }

  /// The mapping matches names exactly, as the import does; the history by the stored form.
  @Test func namesMatchAsTheyAreStored() throws {
    let typed = stored(try A.typed(.line(world.ai.id), name: "Café"), at: 0)
    let lines = lines(.read(try rules()), typed: [typed])
    #expect(lines.line(for: "italian").subject == .unmapped)
    #expect(lines.line(for: "Italian ").subject == .line(world.italian.id))
    #expect(lines.line(for: "Reading ").subject == .line(world.ai.id))
    #expect(lines.line(for: "Reading").subject == .unmapped)
    #expect(lines.line(for: "Cafe\u{301}").subject == .line(world.ai.id))
    #expect(lines.line(for: "  Café ").subject == .line(world.ai.id))
  }

  @Test func theMappingsStateIsTold() {
    #expect(!lines(.absent).mappingUnreadable)
    #expect(lines(.invalid).mappingUnreadable)
    #expect(lines(.invalid).line(for: "Italian").subject == .unmapped)
  }

  @Test func completionsListThePhoneAppFirst() throws {
    let typed = [
      stored(try A.typed(.line(world.italian.id), name: "Italian grammar"), at: 0),
      stored(try A.typed(.line(world.italian.id), name: "Italian podcast"), at: 30),
    ]
    let completions = lines(.read(try rules()), typed: typed).completions(
      for: "Ital", categoryNames: [:])
    #expect(completions.map(\.name) == ["Italian", "Italian podcast", "Italian grammar"])
    #expect(completions.map(\.fromPhone) == [true, false, false])
    #expect(completions.first?.subject == .line(world.italian.id))
  }

  @Test func aNameThatStartsWithTheTextComesBeforeAWordThatDoes() throws {
    let typed = [
      stored(try A.typed(.line(world.ai.id), name: "Paper reading"), at: 30),
      stored(try A.typed(.line(world.ai.id), name: "Reading list"), at: 0),
    ]
    let completions = lines(typed: typed).completions(for: "read", categoryNames: [:])
    #expect(completions.map(\.name) == ["Reading list", "Paper reading"])
  }

  @Test func caseAndDiacriticsAreIgnoredWhenCompleting() throws {
    let typed = [stored(try A.typed(.line(world.ai.id), name: "Café"), at: 0)]
    #expect(names(lines(typed: typed), "cafe") == ["Café"])
  }

  @Test func storedPhoneNamesAreCompletedOnce() throws {
    let phone = [
      try A.phone(.line(world.core.id), 7, 0, 7, 30, name: "Core practice"),
      try A.phone(.line(world.core.id), 8, 0, 8, 30, name: "Core practice"),
    ]
    let typed = [stored(try A.typed(.line(world.core.id), name: "Core practice"), at: 0)]
    let completions = lines(typed: typed, phone: phone).completions(for: "co", categoryNames: [:])
    #expect(completions.map(\.name) == ["Core practice"])
    #expect(completions.map(\.fromPhone) == [true])
  }

  /// PR #115 round 1: a name a typed entry would refuse is never offered.
  @Test func aNameThatCannotBeStoredIsNotCompleted() throws {
    let mapping = try world.mapping([
      TimeLogRule(
        activity: "Ital\u{202E}ian", target: .line("italian"), also: [], background: false),
      TimeLogRule(activity: "Italian", target: .line("italian"), also: [], background: false),
    ])
    #expect(names(lines(.read(mapping)), "ita") == ["Italian"])
  }

  @Test func completionsAreLimited() throws {
    let typed = try (0..<12).map {
      stored(try A.typed(.line(world.ai.id), name: "Talk \($0)"), at: Double($0))
    }
    #expect(names(lines(typed: typed), "talk").count == ActivityLines.maxCompletions)
    #expect(lines(typed: typed).completions(for: "", categoryNames: [:]).isEmpty)
    #expect(lines(typed: typed).completions(for: "   ", categoryNames: [:]).isEmpty)
  }

  // MARK: Words that mean an activity (LT2c-5)

  static let categories: [LifeCategoryKey: String] = [
    .house: "Household", .leaks: "Утечки", .food: "Food",
  ]

  func names(_ lines: ActivityLines, _ text: String) -> [String] {
    lines.completions(for: text, categoryNames: Self.categories).map(\.name)
  }

  /// Name start, name word, `also`, a word group, then the line's name; Core returns the phone
  /// app's names first, then typed ones, each in that order (plan revision 2, author 1).
  @Test func theTiersComeInOrderInsideEachSource() throws {
    let mapping = try world.mapping([
      TimeLogRule(
        activity: "Walk the dog", target: .lifeOps(.house), also: ["walkies"], background: false),
      TimeLogRule(
        activity: "Evening stroll", target: .lifeOps(.house), also: [], background: false),
      TimeLogRule(
        activity: "Fresh air", target: .lifeOps(.house), also: ["walkabout"], background: false),
    ])
    let typed = [
      stored(try A.typed(.line(world.core.id), name: "Walking meditation"), at: 0),
      stored(try A.typed(.line(world.core.id), name: "Park walk"), at: 10),
      stored(try A.typed(.lifeOps(.house), name: "Прогулка"), at: 20),
    ]
    let completions = lines(.read(mapping), typed: typed).completions(
      for: "walk", categoryNames: Self.categories)
    #expect(
      completions.map(\.name) == [
        "Walk the dog", "Fresh air", "Evening stroll", "Walking meditation", "Park walk",
        "Прогулка",
      ])
    #expect(completions.map(\.fromPhone) == [true, true, true, false, false, false])
    #expect(
      completions.map(\.found) == [.byName, .byAlsoWord, .byGuess, .byName, .byName, .byGuess])
  }

  /// Names found by their own name are never cut for later tiers.
  @Test func theLimitKeepsNameMatchesFirst() throws {
    let mapping = try world.mapping(
      (0..<10).map {
        TimeLogRule(
          activity: "Rule \($0)", target: .lifeOps(.house), also: ["sketching"], background: false)
      })
    let typed = [stored(try A.typed(.line(world.ai.id), name: "Sketchbook"), at: 0)]
    let completions = lines(.read(mapping), typed: typed).completions(
      for: "sketch", categoryNames: Self.categories)
    #expect(completions.count == ActivityLines.maxCompletions)
    #expect(completions.last?.name == "Sketchbook")
    #expect(completions.last?.found == .byName)
  }

  /// A word of `also` matches from its first letter, as names do (decision 6).
  @Test func anAlsoWordMatchesFromItsFirstLetter() throws {
    let mapping = try world.mapping([
      TimeLogRule(
        activity: "Sitar", target: .line("italian"), also: ["Raga practice"], background: false)
    ])
    let lines = lines(.read(mapping))
    #expect(names(lines, "rag") == ["Sitar"])
    #expect(names(lines, "pract") == ["Sitar"])
    #expect(names(lines, "aga").isEmpty)
  }

  /// PR #115 round 1's class: the `also` tier offers only names a typed entry can store.
  @Test func anAlsoWordNeverOffersANameThatCannotBeStored() throws {
    let mapping = try world.mapping([
      TimeLogRule(
        activity: "Sit\u{202E}ar", target: .line("italian"), also: ["raga"], background: false)
    ])
    #expect(names(lines(.read(mapping)), "rag").isEmpty)
  }

  /// A word form finds its group: `чтение` and a name holding `Книга` mean reading.
  @Test func aWordFormFindsItsGroup() throws {
    let typed = [
      stored(try A.typed(.line(world.ai.id), name: "Книга вечером"), at: 0),
      stored(try A.typed(.line(world.ai.id), name: "Audiobook"), at: 10),
      stored(try A.typed(.line(world.ai.id), name: "Shopping"), at: 20),
    ]
    let lines = lines(typed: typed)
    #expect(names(lines, "чтение") == ["Audiobook", "Книга вечером"])
    #expect(names(lines, "reading") == ["Audiobook", "Книга вечером"])
    #expect(names(lines, "чи").isEmpty)
  }

  /// Owner, 2026-12-24: a short or English word matches only whole, so `run` is not `Runner`, and
  /// `workout` is sport and not work.
  @Test func shortAndEnglishWordsMatchOnlyWhole() throws {
    let typed = [
      stored(try A.typed(.line(world.ai.id), name: "Evening run"), at: 0),
      stored(try A.typed(.line(world.ai.id), name: "Runner beans"), at: 10),
      stored(try A.typed(.line(world.ai.id), name: "Gym"), at: 20),
      stored(try A.typed(.line(world.ai.id), name: "Team meeting"), at: 30),
      stored(try A.typed(.line(world.ai.id), name: "Calligraphy"), at: 40),
      stored(try A.typed(.line(world.ai.id), name: "Restaurant"), at: 50),
    ]
    let lines = lines(typed: typed)
    #expect(names(lines, "jogging") == ["Gym", "Evening run"])
    #expect(names(lines, "workout") == ["Gym", "Evening run"])
    #expect(names(lines, "work") == ["Team meeting"])
    #expect(names(lines, "relax").isEmpty)
    #expect(names(lines, "phone call").isEmpty)
  }

  /// Folded as names are: ё and й (plan revision 2, author 6).
  @Test func theTableIsFoldedAsNamesAre() throws {
    let typed = [
      stored(try A.typed(.line(world.ai.id), name: "Лекция онлайн"), at: 0),
      stored(try A.typed(.line(world.ai.id), name: "Испанский вечер"), at: 10),
    ]
    let lines = lines(typed: typed)
    #expect(names(lines, "учёба") == ["Лекция онлайн"])
    #expect(names(lines, "учеба") == ["Лекция онлайн"])
    #expect(names(lines, "английский") == ["Испанский вечер"])
  }

  /// PR #126 round 1: while a word is still being typed, a group with an entry that starts with it
  /// is meant; the name here has no line, category or `also` word that matches.
  @Test func aWordStillBeingTypedFindsItsGroup() throws {
    let typed = [stored(try A.typed(.unmapped, name: "Прогулка"), at: 0)]
    let lines = lines(typed: typed)
    #expect(names(lines, "walki") == ["Прогулка"])
    #expect(names(lines, "strol") == ["Прогулка"])
    #expect(names(lines, "wa").isEmpty)
  }

  /// PR #126 round 1: a word group comes before a line's name, in one source.
  @Test func aWordGroupComesBeforeALinesName() throws {
    let walk = Line(
      id: .generate(), refs: [], key: "walk", name: "Walk", emoji: nil, block: "Creative",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
    // Morning pages is newer, so only the tiers put Прогулка first.
    let typed = [
      stored(try A.typed(.line(walk.id), name: "Morning pages"), at: 10),
      stored(try A.typed(.unmapped, name: "Прогулка"), at: 0),
    ]
    let lines = ActivityLines(
      mapping: .absent, lines: world.lines + [walk], typed: typed, phone: [])
    // `walk` means the walk group (Прогулка) and names the line Walk (Morning pages').
    #expect(names(lines, "walk") == ["Прогулка", "Morning pages"])
  }

  /// PR #126 round 1: at the limit, a phone name keeps its place over a typed one of the same tier.
  @Test func aPhoneNameWinsATieAtTheLimit() throws {
    let mapping = try world.mapping(
      (0..<8).map {
        TimeLogRule(activity: "Talk \($0)", target: .lifeOps(.house), also: [], background: false)
      })
    let typed = [stored(try A.typed(.line(world.ai.id), name: "Talk typed"), at: 0)]
    let completions = lines(.read(mapping), typed: typed).completions(
      for: "talk", categoryNames: Self.categories)
    #expect(completions.count == ActivityLines.maxCompletions)
    #expect(completions.map(\.fromPhone) == Array(repeating: true, count: 8))
  }

  @Test func everyStemHasFourLettersAndTheGroupsAreSixteen() {
    #expect(ActivityWordGroups.table.count == 16)
    for group in ActivityWordGroups.table {
      #expect(group.stems.allSatisfy { $0.count >= 4 })
      #expect(!group.words.isEmpty || !group.stems.isEmpty)
    }
  }

  /// A line's name or a Life ops category's shown name lists the activities that go to it.
  @Test func aLineOrCategoryNameListsItsActivities() throws {
    let mapping = try world.mapping([
      TimeLogRule(activity: "Dishes", target: .lifeOps(.house), also: [], background: false),
      TimeLogRule(activity: "Doomscrolling", target: .lifeOps(.leaks), also: [], background: false),
      TimeLogRule(activity: "Sitar", target: .line("italian"), also: [], background: false),
    ])
    let typed = [stored(try A.typed(.line(world.italian.id), name: "Grammar drill"), at: 0)]
    let lines = lines(.read(mapping), typed: typed)
    #expect(names(lines, "househ") == ["Dishes"])
    #expect(names(lines, "утеч") == ["Doomscrolling"])
    #expect(names(lines, "ital") == ["Sitar", "Grammar drill"])
    #expect(lines.completions(for: "утеч", categoryNames: [:]).isEmpty)
  }

  @Test func printedFormsHoldNoName() throws {
    let typed = [stored(try A.typed(.line(world.ai.id), name: "Secret-woodwork"), at: 0)]
    let lines = lines(typed: typed)
    let mapping = TimeLogMappingState.read(
      try world.mapping([
        TimeLogRule(activity: "Secret-rule", target: .ignore, also: [], background: false)
      ]))
    let values: [Any] = [
      lines, lines.line(for: "Secret-woodwork"),
      try #require(lines.completions(for: "secret", categoryNames: [:]).first), mapping,
    ]
    for value in values {
      var dumped = ""
      dump(value, to: &dumped)
      for text in [String(describing: value), String(reflecting: value), dumped] {
        #expect(!text.contains("Secret"))
      }
    }
  }
}
