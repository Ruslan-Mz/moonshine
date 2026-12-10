import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// U-2, the second batch of Today fixes (`design/screens/today.md`). Pure rules the views call.
@Suite struct TodayFixesTests {
  static let english = Locale(identifier: "en")
  static let russian = Locale(identifier: "ru")

  // MARK: The rail's scroll (item 1)

  /// The answers to a run of calls: `.appeared(n)` or `.changed(n)`.
  enum Call {
    case appeared(Int?)
    case changed(Int?)
  }

  static func scrolls(_ calls: [Call]) -> [Bool] {
    var scroll = RailScroll()
    return calls.map { call in
      switch call {
      case .appeared(let count): scroll.appeared(eventCount: count)
      case .changed(let count): scroll.eventsChanged(to: count)
      }
    }
  }

  @Test func theRailScrollsOnAppearAndNotWhenTheEventsChange() {
    #expect(Self.scrolls([.appeared(3), .changed(4), .changed(nil)]) == [true, false, false])
  }

  /// Live reads the calendar after the first draw: the first arrival scrolls, once.
  @Test func theFirstArrivalOfTheEventsScrollsOnce() {
    #expect(
      Self.scrolls([
        .appeared(nil), .changed(nil), .changed(2), .changed(5), .changed(nil), .changed(5),
      ]) == [true, false, true, false, false, false])
  }

  /// An appearance with the events stops waiting for them, also after one without them.
  @Test func appearingWithTheEventsStopsTheWait() {
    #expect(Self.scrolls([.appeared(nil), .appeared(3), .changed(4)]) == [true, true, false])
  }

  @Test func appearingAgainScrollsAndWaitsForTheEventsAgain() {
    #expect(
      Self.scrolls([.appeared(2), .changed(3), .appeared(nil), .changed(1)])
        == [true, false, true, true])
  }

  // MARK: The collapsed groups (item 4)

  @Test func trimmingKeepsOnlyTheRowsShown() {
    let stored = CollapsedGroups(text: "c\na\nb")
    #expect(stored.trimmed(to: ["a", "c", "d"]).text == "a\nc")
    #expect(stored.trimmed(to: []).text == "")
  }

  @Test func trimmingWithNothingToDropKeepsTheText() {
    let stored = CollapsedGroups(text: "a\nb")
    #expect(stored.trimmed(to: ["a", "b", "c"]) == stored)
    #expect(stored.trimmed(to: ["a", "b", "c"]).text == "a\nb")
  }

  @Test func collapsingAndExpandingARowRoundTrips() {
    let shown: Set<String> = ["a", "b"]
    let collapsed = CollapsedGroups(text: "gone").setting("a", expanded: false, shown: shown)
    #expect(collapsed.text == "a")
    #expect(collapsed.contains("a"))
    let expanded = collapsed.setting("a", expanded: true, shown: shown)
    #expect(expanded.text == "")
    #expect(!expanded.contains("a"))
  }

  // MARK: Fold earlier (item 5)

  @Test func theFoldRowFollowsTheDaysChoice() throws {
    let day = Date(timeIntervalSinceReferenceDate: 800_000_000)
    let today = day.timeIntervalSinceReferenceDate
    let yesterday = today - 86_400
    #expect(RailFoldRow(folded: 0, shownDay: 0, dayStart: day) == .none)
    #expect(RailFoldRow(folded: 0, shownDay: today, dayStart: day) == .none)
    #expect(RailFoldRow(folded: 3, shownDay: 0, dayStart: day) == .showAll)
    #expect(RailFoldRow(folded: 3, shownDay: yesterday, dayStart: day) == .showAll)
    #expect(RailFoldRow(folded: 3, shownDay: today, dayStart: day) == .foldEarlier)
  }

  @Test func foldEarlierReadsInBothLanguages() {
    #expect(TodayFormat.localized("Fold earlier", Self.english) == "Fold earlier")
    #expect(TodayFormat.localized("Fold earlier", Self.russian) == "Свернуть прошедшие")
  }

  // MARK: A line section's header (item 3)

  @Test func aSectionHeaderReadsItsCountAndEstimate() {
    func summary(_ count: Int, _ minutes: Int?, _ locale: Locale = Locale(identifier: "en"))
      -> String
    {
      TodayFormat.sectionSummary(count: count, estimateMinutes: minutes, locale: locale)
    }
    #expect(summary(4, 95) == "4 open · ≈ 1 h 35 min est.")
    #expect(summary(2, 60) == "2 open · ≈ 1 h est.")
    #expect(summary(1, 45) == "1 open · ≈ 45 min est.")
    #expect(summary(3, nil) == "3 open")
    #expect(summary(4, 95, Self.russian) == "открыто 4 · ≈ 1 ч 35 мин (оценка)")
    #expect(summary(3, nil, Self.russian) == "открыто 3")
  }
}
