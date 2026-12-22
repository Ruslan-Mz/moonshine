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
      TimeLogRule(activity: "Italian", target: .line("italian")),
      TimeLogRule(activity: "Dishes", target: .lifeOps(.house)),
      TimeLogRule(activity: "Idle", target: .ignore),
      TimeLogRule(activity: "Guitar", target: .line("guitar")),
      TimeLogRule(activity: "Reading ", target: .line("ai")),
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
    let completions = lines(.read(try rules()), typed: typed).completions(for: "Ital")
    #expect(completions.map(\.name) == ["Italian", "Italian podcast", "Italian grammar"])
    #expect(completions.map(\.fromPhone) == [true, false, false])
    #expect(completions.first?.subject == .line(world.italian.id))
  }

  @Test func aNameThatStartsWithTheTextComesBeforeAWordThatDoes() throws {
    let typed = [
      stored(try A.typed(.line(world.ai.id), name: "Paper reading"), at: 30),
      stored(try A.typed(.line(world.ai.id), name: "Reading list"), at: 0),
    ]
    let completions = lines(typed: typed).completions(for: "read")
    #expect(completions.map(\.name) == ["Reading list", "Paper reading"])
  }

  @Test func caseAndDiacriticsAreIgnoredWhenCompleting() throws {
    let typed = [stored(try A.typed(.line(world.ai.id), name: "Café"), at: 0)]
    #expect(lines(typed: typed).completions(for: "cafe").map(\.name) == ["Café"])
  }

  @Test func storedPhoneNamesAreCompletedOnce() throws {
    let phone = [
      try A.phone(.line(world.core.id), 7, 0, 7, 30, name: "Core practice"),
      try A.phone(.line(world.core.id), 8, 0, 8, 30, name: "Core practice"),
    ]
    let typed = [stored(try A.typed(.line(world.core.id), name: "Core practice"), at: 0)]
    let completions = lines(typed: typed, phone: phone).completions(for: "co")
    #expect(completions.map(\.name) == ["Core practice"])
    #expect(completions.map(\.fromPhone) == [true])
  }

  /// PR #115 round 1: a name a typed entry would refuse is never offered.
  @Test func aNameThatCannotBeStoredIsNotCompleted() throws {
    let mapping = try world.mapping([
      TimeLogRule(activity: "Ital\u{202E}ian", target: .line("italian")),
      TimeLogRule(activity: "Italian", target: .line("italian")),
    ])
    #expect(lines(.read(mapping)).completions(for: "ita").map(\.name) == ["Italian"])
  }

  @Test func completionsAreLimited() throws {
    let typed = try (0..<12).map {
      stored(try A.typed(.line(world.ai.id), name: "Talk \($0)"), at: Double($0))
    }
    #expect(lines(typed: typed).completions(for: "talk").count == ActivityLines.maxCompletions)
    #expect(lines(typed: typed).completions(for: "").isEmpty)
    #expect(lines(typed: typed).completions(for: "   ").isEmpty)
  }

  @Test func printedFormsHoldNoName() throws {
    let typed = [stored(try A.typed(.line(world.ai.id), name: "Secret-woodwork"), at: 0)]
    let lines = lines(typed: typed)
    let mapping = TimeLogMappingState.read(
      try world.mapping([TimeLogRule(activity: "Secret-rule", target: .ignore)]))
    let values: [Any] = [
      lines, lines.line(for: "Secret-woodwork"),
      try #require(lines.completions(for: "secret").first), mapping,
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
