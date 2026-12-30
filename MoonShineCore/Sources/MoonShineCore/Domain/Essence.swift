import Foundation

/// The phrase rule of the vault key `essence` (vault contract §2.4, HZ-1): one place for the
/// reader, which reports a phrase that breaks it, and for the store.
public enum Essence {
  /// Grapheme clusters: what the limit means to a reader.
  public static let maxCharacters = 120
  /// UTF-8 bytes: a cluster can hold any number of combining marks.
  public static let maxBytes = 1024

  /// The reader's rule: `isStorable`, 1–120 characters, and one scalar that is neither white
  /// space nor default-ignorable, so that the phrase shows something (round 1, O2).
  public static func isValid(_ text: String) -> Bool {
    isStorable(text) && text.count <= maxCharacters
      && text.unicodeScalars.contains {
        !$0.properties.isWhitespace && !$0.properties.isDefaultIgnorableCodePoint
      }
  }

  /// What no Unicode version can change: not empty, at most 1 KiB, and no C0 control, DEL,
  /// U+0085, U+2028 or U+2029, the line breaks libyaml knows besides LF and CR. The store refuses
  /// only this on read, so a system that counts characters otherwise never locks it.
  public static func isStorable(_ text: String) -> Bool {
    !text.isEmpty && text.utf8.count <= maxBytes
      && !text.unicodeScalars.contains { breaksALine($0.value) }
  }

  private static func breaksALine(_ value: UInt32) -> Bool {
    value < 0x20 || value == 0x7F || value == 0x85 || value == 0x2028 || value == 0x2029
  }
}
