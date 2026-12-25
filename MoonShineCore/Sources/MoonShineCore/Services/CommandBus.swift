import Foundation

/// Why a list cannot be a command: a kind, never a value.
public enum LogEntriesProblem: String, Error, Hashable, Sendable {
  case empty
  /// More than `LogEntries.maxRows` entries and boundaries together.
  case tooMany
  /// An entry neither typed nor dictated, or a boundary not dictated.
  case sourceNotAllowed
  /// A boundary's day is not the one `DayBoundary.day(for:at:in:)` gives it.
  case boundaryOnOtherDay
}

/// The list the owner confirmed, as one command (spec LT2b): its undo removes exactly these entries
/// and day boundaries. Its id and its rows' ids are made with the list, before it is confirmed, so
/// confirming twice stores it once.
///
/// Rows that overlap in clock time, an end after now and a line the workspace no longer has are
/// not refused: the window shows them.
public struct LogEntries: Hashable, Sendable {
  public static let maxRows = 200

  public let id: CommandID
  public let entries: [Identified<TimeEntry>]
  public let boundaries: [Identified<DayBoundary>]
  /// The capture a Log by text reading came from, deleted with the command (plan revision 2
  /// § 3.6); nil for typed rows.
  public let capture: CaptureID?

  public init(
    id: CommandID, entries: [Identified<TimeEntry>], boundaries: [Identified<DayBoundary>],
    capture: CaptureID? = nil
  ) throws(LogEntriesProblem) {
    guard !entries.isEmpty || !boundaries.isEmpty else { throw .empty }
    guard entries.count + boundaries.count <= Self.maxRows else { throw .tooMany }
    guard entries.allSatisfy({ [.manual, .dictation].contains($0.value.source) }),
      boundaries.allSatisfy({ $0.value.source == .dictation })
    else { throw .sourceNotAllowed }
    guard
      boundaries.map(\.value).allSatisfy({
        $0.day == DayBoundary.day(for: $0.kind, at: $0.at, in: $0.timeZone)
      })
    else { throw .boundaryOnOtherDay }
    self.id = id
    self.entries = entries
    self.boundaries = boundaries
    self.capture = capture
  }

  /// What the store runs. Always the owner's: the assistant's needs the spans of the utterance
  /// (ADR-0013), with LT4.
  public var run: CommandRun {
    CommandRun(
      id: id, kind: .logEntries, origin: .owner, autonomy: .confirm, entries: entries,
      boundaries: boundaries, capture: capture)
  }
}

/// The one write path for MoonShine's own data (ADR-0013). A refused or failed command writes
/// nothing, not even a row of the activity log: the caller keeps the list and shows the error.
public struct CommandBus: Sendable {
  private let store: any Store
  private let now: @Sendable () -> Date

  public init(store: any Store, now: @escaping @Sendable () -> Date) {
    self.store = store
    self.now = now
  }

  /// Throws `CommandRefused`, or the store's own error.
  public func run(_ command: LogEntries) async throws -> CommandOutcome {
    try await store.run(command.run, at: now())
  }

  public func undo(_ id: CommandID) async throws -> CommandOutcome {
    try await store.undo(id, at: now())
  }
}
