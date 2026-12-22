import Foundation
import Testing

@testable import MoonShineCore

/// Every span is the owner's own words (ADR-0013 condition 1; plan LT1 revision 2, § 3.2). The
/// texts are invented.
@Suite struct TextSpansTests {
  /// The scalars a location covers in `text`.
  static func words(_ location: SpanLocation??, in text: String) -> String? {
    guard case .found(let span)?? = location else { return nil }
    let scalars = text.unicodeScalars.dropFirst(span.scalars.lowerBound).prefix(span.scalars.count)
    return String(String.UnicodeScalarView(scalars))
  }

  static func start(_ location: SpanLocation??) -> Int {
    guard case .found(let span)?? = location else { return -1 }
    return span.scalars.lowerBound
  }

  static let night =
    "Работал над проектом с 20:10 до 21:05, потом умывался 9 минут, потом читал 20 минут. "
    + "Проснулся в 6:40, лежал до 6:55, потом зарядка 10 минут."

  /// A1: the evening and the morning of § 2, each item's spans as a set.
  @Test func aNightIsLocatedInOrder() {
    let items: [[String?]] = [
      ["Работал над проектом", nil, nil, "с 20:10", "до 21:05", nil],
      ["умывался", "потом", nil, nil, nil, "9 минут"],
      ["читал", "потом", nil, nil, nil, "20 минут"],
      ["Проснулся в 6:40"],
      ["лежал", nil, nil, nil, "до 6:55", nil],
      ["зарядка", "потом", nil, nil, nil, "10 минут"],
    ]
    let located = TextSpans.locate(items, in: Self.night)
    #expect(located.allSatisfy { !$0.outOfOrder })
    for (item, spans) in zip(located, items) {
      for (location, span) in zip(item.spans, spans) {
        #expect(Self.words(location, in: Self.night) == span)
      }
    }
    // Each `потом` is the one before its own activity.
    #expect(Self.start(located[1].spans[1]) < Self.start(located[1].spans[0]))
    #expect(Self.start(located[1].spans[1]) > Self.start(located[0].spans[4]))
    #expect(Self.start(located[2].spans[1]) > Self.start(located[1].spans[5]))
    #expect(Self.start(located[5].spans[1]) > Self.start(located[4].spans[4]))
  }

  /// A1: a length said before the name binds to its own activity.
  @Test func aLengthBeforeItsNameBinds() {
    let text = "Потом 15 минут гулял, потом 30 минут читал."
    let items: [[String?]] = [
      ["гулял", "Потом", nil, nil, nil, "15 минут"],
      ["читал", "потом", nil, nil, nil, "30 минут"],
    ]
    let located = TextSpans.locate(items, in: text)
    #expect(located.allSatisfy { !$0.outOfOrder })
    #expect(Self.start(located[1].spans[5]) > Self.start(located[0].spans[0]))
    #expect(Self.start(located[1].spans[5]) < Self.start(located[1].spans[0]))
  }

  @Test func aRepeatedPhraseBindsToItsOwnItem() {
    let text = "читал 20 минут, потом писал 20 минут"
    let items: [[String?]] = [
      ["читал", nil, nil, nil, nil, "20 минут"],
      ["писал", "потом", nil, nil, nil, "20 минут"],
    ]
    let located = TextSpans.locate(items, in: text)
    #expect(Self.start(located[0].spans[5]) < Self.start(located[1].spans[0]))
    #expect(Self.start(located[1].spans[5]) > Self.start(located[1].spans[0]))
  }

  /// PR #117 round 1: a name said twice is the second item's at its second occurrence.
  @Test func aRepeatedNameMovesOn() {
    let text = "читал 10 минут, потом снова читал 20 минут"
    let items: [[String?]] = [
      ["читал", nil, nil, nil, nil, "10 минут"],
      ["читал", "потом", nil, nil, nil, "20 минут"],
    ]
    let located = TextSpans.locate(items, in: text)
    #expect(located.allSatisfy { !$0.outOfOrder })
    #expect(Self.start(located[1].spans[0]) > Self.start(located[1].spans[1]))
  }

  /// PR #117 round 1: an item's other spans start at the previous item's earliest, even when an
  /// earlier occurrence is nearer.
  @Test func anItemsOtherSpansDoNotReachBack() {
    let text = "читал 10 минут, писал, гулял очень долго 10 минут"
    let items: [[String?]] = [
      ["читал", nil, nil, nil, nil, "10 минут"],
      ["писал"],
      ["гулял", nil, nil, nil, nil, "10 минут"],
    ]
    let located = TextSpans.locate(items, in: text)
    #expect(located.allSatisfy { !$0.outOfOrder })
    #expect(Self.start(located[2].spans[5]) > Self.start(located[2].spans[0]))
  }

  /// PR #117 round 1: an item in order whose other span is only before the previous item.
  @Test func anItemsOtherSpanBeforeThePreviousItemIsOutOfOrder() {
    let text = "гулял 5 минут, писал, читал"
    let items: [[String?]] = [["писал"], ["читал", nil, nil, nil, nil, "5 минут"]]
    let located = TextSpans.locate(items, in: text)
    #expect(!located[0].outOfOrder)
    #expect(located[1].outOfOrder)
    #expect(Self.words(located[1].spans[5], in: text) == "5 минут")
  }

  @Test func anItemSaidBeforeThePreviousOneIsOutOfOrder() {
    let text = "читал 20 минут, потом писал 10 минут"
    let items: [[String?]] = [
      ["писал", nil, nil, nil, nil, "10 минут"],
      ["читал", nil, nil, nil, nil, "20 минут"],
    ]
    let located = TextSpans.locate(items, in: text)
    #expect(!located[0].outOfOrder)
    #expect(located[1].outOfOrder)
    #expect(Self.words(located[1].spans[0], in: text) == "читал")
  }

  @Test func aSpanNotInTheTextIsNotFound() {
    let located = TextSpans.locate([["спал", nil, nil, nil, nil, "8 минут"]], in: "читал 8 минут")
    #expect(located[0].spans[0] == .notInText)
    #expect(Self.words(located[0].spans[5], in: "читал 8 минут") == "8 минут")
  }

  /// A7: a span inside a word or a number is not the owner's words.
  @Test(arguments: [
    ("читал 25 минут", "5 минут"), ("до 21:25", "1:25"), ("перечитал книгу", "читал"),
    // PR #117 round 1: a span cut off inside a time or a date.
    ("работал до 21:05", "до 21"), ("вчера, 22.12, читал", "22"), ("до 21.05 читал", "05 читал"),
  ])
  func aSpanInsideAWordIsNotFound(_ text: String, _ span: String) {
    #expect(TextSpans.locate([[span]], in: text)[0].spans[0] == .notInText)
  }

  /// A7: offsets count the text as given, decomposed letters included.
  @Test func offsetsCountTheTextAsGiven() {
    let text = "Мой день: читал".decomposedStringWithCanonicalMapping
    let located = TextSpans.locate([["читал"]], in: text)
    guard case .found(let span)? = located[0].spans[0] else {
      Issue.record("not found")
      return
    }
    #expect(span.scalars.upperBound == text.unicodeScalars.count)
    #expect(Self.words(located[0].spans[0], in: text) == "читал")
    // The span given decomposed matches the composed text too.
    let composed = TextSpans.locate([["Мой".decomposedStringWithCanonicalMapping]], in: "Мой день")
    #expect(Self.words(composed[0].spans[0], in: "Мой день") == "Мой")
  }

  @Test func anAbsentSpanStaysAbsent() {
    let located = TextSpans.locate([["читал", nil]], in: "читал")
    #expect(located[0].spans[1] == nil)
  }
}
