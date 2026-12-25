import Foundation
import Testing

/// `design/principles.md` § Keyboard first (LT2c-5 brief § 6): a shortcut is declared by its
/// character or a named key, never a key code, and a letter or sign always comes with ⌘, so no
/// plain key is taken from a window with text. Read from the app's own sources, tracked files.
/// Which physical key macOS then uses under Dvorak or Russian is the system's, not the app's: the
/// owner's live check.
@Suite struct ShortcutDeclarationTests {
  /// Every `keyboardShortcut(` and `KeyboardShortcut(` argument list in the sources.
  static func declarations() throws -> [String] {
    var found: [String] = []
    let files = FileManager.default.enumerator(
      at: SystemSymbolTests.sources, includingPropertiesForKeys: nil)
    while let file = files?.nextObject() as? URL {
      guard file.pathExtension == "swift" else { continue }
      let text = try String(contentsOf: file, encoding: .utf8)
      #expect(!text.contains("keyCode"), "\(file.lastPathComponent) reads a key code")
      for line in text.components(separatedBy: "\n") {
        for call in ["keyboardShortcut(", "KeyboardShortcut("] {
          guard let range = line.range(of: call) else { continue }
          found.append(String(line[range.upperBound...]))
        }
      }
    }
    return found
  }

  @Test func everyShortcutIsACharacterOrANamedKeyWithCommand() throws {
    let declarations = try Self.declarations()
    #expect(declarations.count >= 20, "found \(declarations.count)")
    for arguments in declarations {
      #expect(Self.isAllowed(arguments), "\(arguments)")
    }
  }

  @Test func theRuleReadsDeclarationsAsMeant() {
    #expect(Self.isAllowed(#""l", modifiers: .command)"#))
    #expect(Self.isAllowed(#""f", modifiers: [.option, .command])"#))
    #expect(Self.isAllowed(".return, modifiers: .command)"))
    #expect(Self.isAllowed(".cancelAction)"))
    #expect(Self.isAllowed("OpenCommands.shortcut)"))
    #expect(!Self.isAllowed(#""l")"#))
    #expect(!Self.isAllowed(#""e", modifiers: [])"#))
    #expect(!Self.isAllowed(#""e", modifiers: .shift)"#))
    #expect(!Self.isAllowed("KeyEquivalent(Character(UnicodeScalar(14))), modifiers: .command)"))
  }

  /// A one-character literal with `.command` among its modifiers; a named key (`.return`, an
  /// arrow, `.defaultAction`); or a shortcut constant declared elsewhere, which is checked there.
  static func isAllowed(_ arguments: String) -> Bool {
    let trimmed = arguments.trimmingCharacters(in: .whitespaces)
    if trimmed.hasPrefix("\"") {
      let parts = trimmed.split(separator: "\"", maxSplits: 2, omittingEmptySubsequences: false)
      guard parts.count == 3, parts[1].count == 1 else { return false }
      return parts[2].contains("modifiers:") && parts[2].contains(".command")
    }
    if trimmed.hasPrefix(".") {
      let named = trimmed.dropFirst().prefix(while: { $0.isLetter })
      return [
        "return", "escape", "delete", "tab", "space", "leftArrow", "rightArrow", "upArrow",
        "downArrow", "defaultAction", "cancelAction",
      ].contains(String(named))
    }
    let name = trimmed.prefix(while: { $0.isLetter || $0.isNumber || $0 == "." })
    return !name.isEmpty && trimmed.dropFirst(name.count).hasPrefix(")")
  }
}
