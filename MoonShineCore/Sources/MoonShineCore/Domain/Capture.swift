import Foundation

public typealias CaptureID = EntityID<Capture>

/// The owner's text as he gave it to Log by text, stored before any model is called, so a failed
/// call loses nothing (ADR-0013 § Confirmation; spec LT3, plan revision 2 § 3.6). Local only: it is
/// never change-logged, synced or copied into a backup, and it is deleted, row and text, by the
/// command its reading confirms or by the owner's Discard.
public struct Capture: Hashable, Sendable, Redacted {
  public enum State: String, Hashable, Sendable {
    /// Stored, no reply read yet.
    case new
    /// A reply arrived and was read.
    case interpreted
  }

  /// How long a capture that was read and not confirmed is kept (owner, 2026-12-24).
  public static let keptAfterReading: TimeInterval = 7 * 24 * 60 * 60

  public let id: CaptureID
  public let text: String
  public let state: State
  public let recordedAt: Date
  public let interpretedAt: Date?

  /// A text `TextExtraction.checkText` refuses, or an `interpretedAt` that does not match the
  /// state, is refused.
  public static func validated(
    id: CaptureID, text: String, state: State, recordedAt: Date, interpretedAt: Date?
  ) throws(CaptureProblem) -> Capture {
    guard TextExtraction.checkText(text) == nil else { throw .textInvalid }
    guard (state == .interpreted) == (interpretedAt != nil) else { throw .stateMismatch }
    return Capture(
      id: id, text: text, state: state, recordedAt: recordedAt, interpretedAt: interpretedAt)
  }

  /// A capture as Read stores it.
  public static func new(id: CaptureID = .generate(), text: String, at now: Date)
    throws(CaptureProblem) -> Capture
  {
    try validated(id: id, text: text, state: .new, recordedAt: now, interpretedAt: nil)
  }

  private init(
    id: CaptureID, text: String, state: State, recordedAt: Date, interpretedAt: Date?
  ) {
    self.id = id
    self.text = text
    self.state = state
    self.recordedAt = recordedAt
    self.interpretedAt = interpretedAt
  }
}

/// Why a capture is not a valid value: a kind, never its text.
public enum CaptureProblem: String, Error, Hashable, Sendable {
  case textInvalid
  case stateMismatch
}

/// Why the store refuses a capture: a kind, never its text.
public enum CaptureRefused: String, Error, Hashable, Sendable {
  /// The id is stored with another text: a corrected text is a new capture (`replacing:`).
  case otherText
}

/// A stored capture, or the id of one whose row does not read, by kind (spec LT2a's rule).
public enum CaptureItem: Hashable, Sendable, Redacted {
  case read(Capture)
  case unreadable(CaptureID, TimeRowProblem)

  public var id: CaptureID {
    switch self {
    case .read(let capture): capture.id
    case .unreadable(let id, _): id
    }
  }
}

/// The newest captures still open, and how many there are in all, so a list is never cut without
/// a word (owner, 2026-12-24).
public struct OpenCaptures: Hashable, Sendable, Redacted {
  public static let maxListed = 20

  public let items: [CaptureItem]
  public let total: Int

  public init(items: [CaptureItem], total: Int) {
    self.items = items
    self.total = total
  }
}
