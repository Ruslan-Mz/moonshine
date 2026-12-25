import Foundation

public typealias CaptureID = EntityID<Capture>

/// The owner's text as he gave it to Log by text, stored before any model is called, so a failed
/// call loses nothing (ADR-0013 § Confirmation; spec LT3, plan revision 2 § 3.6). Local only: it is
/// never change-logged, synced or copied into a backup, and it is deleted, row, text and kept
/// reply, by the command its reading confirms or by the owner's Discard.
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
  public let reply: KeptReply?

  /// A text `TextExtraction.checkText` refuses, or an `interpretedAt` or a `reply` that does not
  /// match the state, is refused: an interpreted capture has both, a new one neither.
  public static func validated(
    id: CaptureID, text: String, state: State, recordedAt: Date, interpretedAt: Date?,
    reply: KeptReply?
  ) throws(CaptureProblem) -> Capture {
    guard TextExtraction.checkText(text) == nil else { throw .textInvalid }
    guard (state == .interpreted) == (interpretedAt != nil),
      (state == .interpreted) == (reply != nil)
    else { throw .stateMismatch }
    return Capture(
      id: id, text: text, state: state, recordedAt: recordedAt, interpretedAt: interpretedAt,
      reply: reply)
  }

  /// A capture as Read stores it.
  public static func new(id: CaptureID = .generate(), text: String, at now: Date)
    throws(CaptureProblem) -> Capture
  {
    try validated(
      id: id, text: text, state: .new, recordedAt: now, interpretedAt: nil, reply: nil)
  }

  private init(
    id: CaptureID, text: String, state: State, recordedAt: Date, interpretedAt: Date?,
    reply: KeptReply?
  ) {
    self.id = id
    self.text = text
    self.state = state
    self.recordedAt = recordedAt
    self.interpretedAt = interpretedAt
    self.reply = reply
  }
}

/// The reply a capture was read with, and what was sent besides the text (the owner's decision of
/// 2026-12-24 on LT4's design, § C): a kept reading is built again from it with no second call, and
/// a candidate counts only among the keys sent. Same rules as the text: local only, deleted with
/// it, emptied from every backup copy, never logged.
public struct KeptReply: Hashable, Sendable, Redacted {
  /// More keys than any budget note and Life ops categories hold.
  public static let maxKeys = 1000
  public static let maxKeyScalars = 200

  public let text: Data
  public let sent: SentToModel

  /// Refused (`replyInvalid`): an empty text, one over `TextExtraction.maxReplyBytes` or not
  /// UTF-8; more than `maxKeys` line and category keys together, or an empty one or one over
  /// `maxKeyScalars`; more than `LogByTextRequest.maxNames` names, or an empty one or one over
  /// `TimeEntry.maxActivityScalars`.
  public static func validated(text: Data, sent: SentToModel) throws(CaptureProblem) -> KeptReply {
    let keys = sent.lineKeys.map { $0 } + sent.categoryKeys.map { $0 }
    guard (1...TextExtraction.maxReplyBytes).contains(text.count),
      String(data: text, encoding: .utf8) != nil,
      keys.count <= maxKeys,
      keys.allSatisfy({ (1...maxKeyScalars).contains($0.unicodeScalars.count) }),
      sent.names.count <= LogByTextRequest.maxNames,
      sent.names.allSatisfy({
        (1...TimeEntry.maxActivityScalars).contains($0.unicodeScalars.count)
      })
    else { throw .replyInvalid }
    return KeptReply(text: text, sent: sent)
  }

  private init(text: Data, sent: SentToModel) {
    self.text = text
    self.sent = sent
  }
}

/// Why a capture is not a valid value: a kind, never its text.
public enum CaptureProblem: String, Error, Hashable, Sendable {
  case textInvalid
  case stateMismatch
  case replyInvalid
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
