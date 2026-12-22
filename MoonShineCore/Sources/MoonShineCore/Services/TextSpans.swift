import Foundation

/// Where a span is: Unicode scalar offsets into the text as given, so a highlight lands on the
/// text `Capture` stores, decomposed or not (A7).
public struct TextSpan: Hashable, Sendable, Redacted {
  public let scalars: Range<Int>

  public init(scalars: Range<Int>) {
    self.scalars = scalars
  }
}

public enum SpanLocation: Hashable, Sendable, Redacted {
  case found(TextSpan)
  /// Not in the text, or only inside a word.
  case notInText
}

/// One item's spans, parallel to `ExtractedItem.spans`: nil where the item gives none.
public struct LocatedItem: Hashable, Sendable, Redacted {
  public let spans: [SpanLocation?]
  /// The item, or one of its spans, is found only before the item said before it.
  public let outOfOrder: Bool
}

/// ADR-0013's span check, for every value: each span is the owner's own words.
///
/// Each item's spans are located as a set (A1): its first span from after the previous item's
/// first, the others from the previous item's earliest span on, each at the occurrence nearest the
/// item's first, since words do not follow the schema's order (`потом` before the name, a length
/// before it). A span must start and end on a word boundary (A7). Characters compare by canonical
/// equivalence, so a decomposed text matches a composed span, and offsets count the text as given.
public enum TextSpans {
  public static func locate(_ items: [[String?]], in text: String) -> [LocatedItem] {
    let text = Text(text)
    var previousFirst = -1
    var previousEarliest = 0
    return items.map { spans in
      var outOfOrder = false
      var found: [Int: Range<Int>] = [:]
      let given = spans.indices.filter { spans[$0] != nil }
      // The item's own first span: its name, or a boundary's time.
      if let first = given.first, let span = spans[first] {
        let all = text.occurrences(of: span)
        if let after = all.first(where: { $0.lowerBound > previousFirst }) {
          found[first] = after
        } else if let before = all.first {
          found[first] = before
          outOfOrder = true
        }
      }
      let pivot = found.values.first?.lowerBound
      for index in given.dropFirst() {
        guard let span = spans[index] else { continue }
        let all = text.occurrences(of: span)
        let inOrder = all.filter { $0.lowerBound >= previousEarliest }
        let pool = inOrder.isEmpty ? all : inOrder
        if inOrder.isEmpty, !all.isEmpty { outOfOrder = true }
        found[index] = pool.min { a, b in
          guard let pivot else { return a.lowerBound < b.lowerBound }
          return (Self.distance(a, pivot), a.lowerBound) < (Self.distance(b, pivot), b.lowerBound)
        }
      }
      if let first = given.first, let at = found[first] { previousFirst = at.lowerBound }
      if let earliest = found.values.map(\.lowerBound).min() { previousEarliest = earliest }
      return LocatedItem(
        spans: spans.indices.map { index in
          guard spans[index] != nil else { return nil }
          return found[index].map { .found(text.span($0)) } ?? .notInText
        },
        outOfOrder: outOfOrder)
    }
  }

  /// Characters between a span and the pivot's start.
  private static func distance(_ range: Range<Int>, _ pivot: Int) -> Int {
    range.lowerBound > pivot ? range.lowerBound - pivot : max(0, pivot - range.upperBound)
  }

  /// The text as characters, with each character's first scalar offset.
  private struct Text {
    let characters: [Character]
    let offsets: [Int]

    init(_ text: String) {
      characters = Array(text)
      var offsets: [Int] = []
      var scalar = 0
      for character in characters {
        offsets.append(scalar)
        scalar += character.unicodeScalars.count
      }
      offsets.append(scalar)
      self.offsets = offsets
    }

    /// Character ranges where `span`, trimmed, stands on word boundaries.
    func occurrences(of span: String) -> [Range<Int>] {
      let needle = Array(span.trimmingCharacters(in: .whitespacesAndNewlines))
      guard !needle.isEmpty, needle.count <= characters.count else { return [] }
      return (0...(characters.count - needle.count)).compactMap { start in
        let end = start + needle.count
        guard characters[start..<end].elementsEqual(needle), boundary(start), boundary(end)
        else { return nil }
        return start..<end
      }
    }

    /// No boundary inside a word, nor inside a time or a date (`21:05`, `22.12`), which the
    /// readers take as one number: `до 21` is not the owner's words in `до 21:05` (PR #117
    /// round 1).
    private func boundary(_ index: Int) -> Bool {
      guard index > 0, index < characters.count else { return true }
      let (before, after) = (characters[index - 1], characters[index])
      if Self.isWord(before), Self.isWord(after) { return false }
      if Self.isDigit(before), Self.joins(after), index + 1 < characters.count,
        Self.isDigit(characters[index + 1])
      {
        return false
      }
      if Self.joins(before), Self.isDigit(after), index >= 2, Self.isDigit(characters[index - 2]) {
        return false
      }
      return true
    }

    private static func isDigit(_ character: Character) -> Bool {
      character.isASCII && character.isNumber
    }

    private static func joins(_ character: Character) -> Bool {
      character == ":" || character == "."
    }

    private static func isWord(_ character: Character) -> Bool {
      character.isLetter || character.isNumber
    }

    func span(_ range: Range<Int>) -> TextSpan {
      TextSpan(scalars: offsets[range.lowerBound]..<offsets[range.upperBound])
    }
  }
}
