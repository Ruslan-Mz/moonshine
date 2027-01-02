import Foundation
import Testing

@testable import MoonShineCore

/// `1 sentence gave no row` (LT4b-2; owner, 2027-01-01). Every text here is invented.
@Suite struct TextReadingSentencesTests {
  typealias R = TextReadingTests

  static func count(
    _ text: String, _ items: [ExtractedItem], day: Spoken<LocalDay>? = nil,
    _ change: (inout TextReading) -> Void = { _ in }
  ) -> Int {
    var reading = TextReading(
      text: text, extraction: .success(TextExtraction(items: items, day: day)),
      sent: AddTimeWorld.sentAll, capture: nil)
    change(&reading)
    return reading.sentencesWithoutRow
  }

  static let darning = R.activity("darning", start: "from 19:00", end: "to 19:30")
  static let darningTitled = R.activity("Darning", start: "from 19:00", end: "to 19:30")
  static let bed = ExtractedItem.bed(word: "Went to bed", at: R.clock("at 23:10"))

  @Test func aSentenceWithNoSpanOfAnyRowIsCounted() {
    let text = "I was darning from 19:00 to 19:30. The gutter dripped. Went to bed at 23:10."
    #expect(Self.count(text, [Self.darning, Self.bed]) == 1)
    #expect(Self.count(text, [Self.bed]) == 2)
    #expect(Self.count(text, []) == 3)
  }

  /// A sentence used only for the day is used; so is one that holds only a row's length.
  @Test func aDayOrALengthAloneUsesItsSentence() {
    let day = Spoken<LocalDay>(span: "March 2")
    let text = "March 2! Darning. It took 25 minutes."
    let item = R.activity("Darning", duration: "25 minutes")
    #expect(Self.count(text, [item], day: day) == 0)
    #expect(Self.count(text, [item]) == 1)
  }

  /// A point inside a time, a date or a shortened word ends no sentence, and a new line does.
  @Test func whatEndsASentence() {
    #expect(
      Self.count("darning from 19:00 to 19:30, approx. as on 2.3 before", [Self.darning]) == 0)
    #expect(Self.count("в 7 ч. утра слушал дождь", []) == 1)
    #expect(Self.count("rain on the roof\nwind in the gutter", []) == 2)
    #expect(Self.count("Rain… Wind?! “Hail.” Then sun", []) == 4)
  }

  /// The number of a list's line, a short form and an initial end none (PR #148 round 1).
  @Test func aNumberAShortFormOrAnInitialEndsNone() {
    #expect(
      Self.count(
        "1. Darning from 19:00 to 19:30.\n2. Went to bed at 23:10.", [Self.darningTitled, Self.bed])
        == 0)
    #expect(Self.count("Darning from 19:00 to 19:30 with Dr. Alder.", [Self.darningTitled]) == 0)
    #expect(Self.count("Darning from 19:00 to 19:30 with A. Alder.", [Self.darningTitled]) == 0)
    #expect(Self.count("Гулял по ул. Садовой, д. 5", []) == 1)
    // A number elsewhere, `I` and a longer word do.
    #expect(Self.count("The clock struck 7. Rain fell", []) == 2)
    #expect(Self.count("She sang and so did I. Rain fell", []) == 2)
    #expect(Self.count("Everybody slept. Rain fell", []) == 2)
  }

  /// A sentence may open with a digit, or hold nothing else.
  @Test func aDigitOpensASentence() {
    let text = "Darning from 19:00 to 19:30. 20:10 the gutter dripped."
    #expect(Self.count(text, [Self.darningTitled]) == 1)
    #expect(Self.count("Rain fell. 20:10.", []) == 2)
  }

  /// Nothing said is no sentence.
  @Test func signsAloneAreNone() {
    #expect(Self.count(" … \n\n - \n🙂 ", []) == 0)
    #expect(Self.count("", []) == 0)
  }

  /// His own deletion is no loss of the reading's: the count stays.
  @Test func aDeletedRowIsNotCounted() {
    let text = "I was darning from 19:00 to 19:30. Went to bed at 23:10."
    let count = Self.count(text, [Self.darning, Self.bed]) { reading in
      let rows = reading.recheck(
        TextReadingContext(
          zone: AddTimeWorld.zone, lines: .read([]),
          activities: ActivityLines(mapping: .absent, lines: [], typed: [], phone: []),
          stored: []), now: TextReadingWindowTests.morning
      ).rows
      for row in rows { reading.delete(row.id) }
    }
    #expect(count == 0)
  }

  /// Offsets count the text as given: letters written as two scalars and an emoji of several
  /// before the words used do not move them into another sentence.
  @Test func decomposedLettersAndEmojiDoNotShiftTheSpans() {
    let text = "Cafe\u{301} 👨‍👩‍👧 re\u{301}sume\u{301}. Darning from 19:00 to 19:30."
    let item = R.activity("Darning", start: "from 19:00", end: "to 19:30")
    #expect(Self.count(text, [item]) == 1)
  }

  @Test func aReplyThatCouldNotBeUsedCountsNothing() {
    let reading = TextReading(
      text: "Rain. Wind.", extraction: .failure(.notJSON), sent: AddTimeWorld.sentAll, capture: nil)
    #expect(reading.sentencesWithoutRow == 0)
  }
}
