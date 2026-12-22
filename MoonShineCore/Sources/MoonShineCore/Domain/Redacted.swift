import Foundation

/// A value that holds the owner's own words or times (an activity's name, a typed row, a time):
/// every printed form names its type only, so a failing test or a log never shows them (CLAUDE.md
/// rule 5; LT2b round 1).
public protocol Redacted: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
}

extension Redacted {
  public var description: String { String(describing: Self.self) }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: []) }
}
