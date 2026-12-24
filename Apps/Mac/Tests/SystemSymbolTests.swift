import AppKit
import Foundation
import Testing

/// Every SF Symbol the app names gives an image on this Mac (LT2c-5 brief § 1: `clock.badge.plus`
/// drew nothing, an empty circle in the toolbar and a gap in the sheet's header). The names are
/// read from the app's own sources, tracked files (rule 5): the string after `systemImage:` or
/// `systemName:` (both branches of a `? :`), and every string a `static func glyph` returns. A
/// name built at run time would be missed: none is today, and `minimumNames` fails a scan that
/// silently finds fewer.
@Suite struct SystemSymbolTests {
  /// What the scan found at LT2c-5's head (the slice file records it).
  static let minimumNames = 29

  static let sources = URL(filePath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().appending(path: "Sources", directoryHint: .isDirectory)

  @Test func everySymbolNameGivesAnImage() throws {
    let names = try Self.names()
    #expect(names.count >= Self.minimumNames, "found \(names.count)")
    for name in names.sorted() {
      #expect(
        NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil,
        "no symbol \(name)")
    }
  }

  /// The scan reads what it should: the symbol, never the label beside it.
  @Test func theScanTakesOnlyTheSymbol() {
    #expect(
      Self.symbols(inLine: #"Label("Add time", systemImage: "plus.circle")"#) == ["plus.circle"])
    #expect(
      Self.symbols(inLine: #"Image(systemName: done ? "checkmark.circle" : "circle").font(.x)"#)
        == ["checkmark.circle", "circle"])
    #expect(Self.symbols(inLine: #"Image(systemName: Self.glyph(row.status))"#).isEmpty)
  }

  static func names() throws -> Set<String> {
    var names = Set<String>()
    let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)
    while let file = files?.nextObject() as? URL {
      guard file.pathExtension == "swift" else { continue }
      let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
      var inGlyph = false
      for line in lines {
        if line.contains("static func glyph(") {
          inGlyph = true
        } else if inGlyph, line.trimmingCharacters(in: .whitespaces) == "}",
          line.prefix(while: { $0 == " " }).count <= 2
        {
          inGlyph = false
        }
        if inGlyph {
          names.formUnion(literals(line))
        } else {
          names.formUnion(symbols(inLine: line))
        }
      }
    }
    return names
  }

  /// The string literals after each `systemImage:` or `systemName:` on the line, up to the
  /// argument's end.
  static func symbols(inLine line: String) -> [String] {
    var found: [String] = []
    for label in ["systemImage:", "systemName:"] {
      var rest = Substring(line)
      while let range = rest.range(of: label) {
        rest = rest[range.upperBound...]
        found += literals(String(argument(rest)))
      }
    }
    return found
  }

  /// The text up to the first `)` or `,` outside a string and outside nested parentheses.
  private static func argument(_ text: Substring) -> Substring {
    var depth = 0
    var inString = false
    for index in text.indices {
      let character = text[index]
      if inString {
        if character == "\"" { inString = false }
        continue
      }
      switch character {
      case "\"": inString = true
      case "(": depth += 1
      case ")" where depth == 0, "," where depth == 0: return text[..<index]
      case ")": depth -= 1
      default: break
      }
    }
    return text
  }

  /// Plain string literals, without interpolation.
  private static func literals(_ text: String) -> [String] {
    text.split(separator: "\"", omittingEmptySubsequences: false).enumerated()
      .filter { $0.offset % 2 == 1 && !$0.element.contains("\\") }.map { String($0.element) }
  }
}
