import Foundation

extension TextReading {
  /// How many of the text's sentences gave no row: the rows can show a wrong value but never a
  /// forgotten one, this count can (`design/screens/log-by-text.md` § Where a row came from).
  /// Every item of the reply counts, a row the owner deleted too, and so does the text's day.
  public var sentencesWithoutRow: Int {
    guard case .success(let read) = extraction else { return 0 }
    let items = TextSpans.locate(read.items.map(\.spans), in: text)
    let day = read.day.map { TextSpans.locate([[$0.span]], in: text) } ?? []
    let used = (items + day).flatMap(\.spans).compactMap { place -> Range<Int>? in
      if case .found(let span)? = place { span.scalars } else { nil }
    }
    return Self.sentences(of: text).count { sentence in
      !used.contains { $0.overlaps(sentence) }
    }
  }

  /// The text's sentences, in scalar offsets, as its spans are. A new line ends one; so does
  /// `.`, `!`, `?` or `…` with a space after it, unless a small letter follows, as after a
  /// shortened word, and unless the point belongs to its word. One without a letter or a digit is
  /// none. Foundation's own sentences are not the same on Linux, where Core is tested too.
  static func sentences(of text: String) -> [Range<Int>] {
    let scalars = Array(text.unicodeScalars)
    var found: [Range<Int>] = []
    var start = 0
    func close(at end: Int) {
      if scalars[start..<end].contains(where: { $0.properties.isAlphabetic || isDigit($0) }) {
        found.append(start..<end)
      }
      start = end
    }
    func isDigit(_ scalar: Unicode.Scalar) -> Bool { scalar.properties.numericType != nil }
    var ended = false
    for (index, scalar) in scalars.enumerated() {
      if CharacterSet.newlines.contains(scalar) {
        close(at: index)
        ended = false
      } else if ".!?…".unicodeScalars.contains(scalar) {
        ended = true
      } else if scalar.properties.isWhitespace {
        guard ended else { continue }
        let next = scalars[index...].first { $0.properties.isAlphabetic || isDigit($0) }
        if next.map({ !$0.properties.isLowercase }) ?? true, !isPointOfAWord(scalars[..<index]) {
          close(at: index)
        }
        ended = false
      } else if !"\"'”’»)".unicodeScalars.contains(scalar) {
        // A closing quote or bracket still belongs to the sentence's end.
        ended = false
      }
    }
    close(at: scalars.count)
    return found
  }

  /// Forms that stand before a name or a number, so a capital after them begins no sentence. Those
  /// that also end one (`min.`, `ч.`, `г.`) are not here.
  private static let shortForms: Set<String> = [
    "mr", "mrs", "ms", "dr", "prof", "st", "vs", "approx",
    "ул", "пр", "пер", "пл", "д", "кв", "им", "тов", "гр", "проф", "св",
  ]

  /// Whether the text ends in a point that is its last word's own: the number of a list's line, an
  /// initial, a short form.
  private static func isPointOfAWord(_ text: ArraySlice<Unicode.Scalar>) -> Bool {
    guard text.last == "." else { return false }
    let before = text.dropLast()
    let gap = before.lastIndex {
      !$0.properties.isAlphabetic && $0.properties.numericType == nil
    }
    let word = before[(gap.map { $0 + 1 } ?? before.startIndex)...]
    guard let first = word.first else { return false }
    if word.allSatisfy({ $0.properties.numericType != nil }) {
      let lead = before[..<word.startIndex].last {
        CharacterSet.newlines.contains($0)
          || !($0.properties.isWhitespace || "-–—•*".unicodeScalars.contains($0))
      }
      return lead.map(CharacterSet.newlines.contains) ?? true
    }
    // `I` and `Я` are words, which end a sentence far more often than they shorten a name.
    if word.count == 1, first.properties.isUppercase { return first != "I" && first != "Я" }
    return shortForms.contains(String(String.UnicodeScalarView(word)).lowercased())
  }
}
