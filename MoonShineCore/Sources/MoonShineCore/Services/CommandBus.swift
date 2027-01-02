import Foundation

/// Why a list cannot be a command: a kind, never a value.
public enum LogEntriesProblem: String, Error, Hashable, Sendable {
  case empty
  /// More than `LogEntries.maxRows` entries and boundaries together.
  case tooMany
  /// An entry or a boundary neither typed nor dictated.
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
  /// The stored typed entries this list takes away, in the same command: the day's list changes
  /// or deletes one this way (U-19a). With no inserts, it deletes.
  public let replacing: [StoredRow<TimeEntry>]
  /// The stored boundaries it takes away: a time typed over or cleared in `Every day` (U-19b).
  public let replacingBoundaries: [StoredRow<DayBoundary>]
  /// The capture a Log by text reading came from, deleted with the command (plan revision 2
  /// § 3.6); nil for typed rows.
  public let capture: CaptureID?

  public init(
    id: CommandID, entries: [Identified<TimeEntry>], boundaries: [Identified<DayBoundary>],
    replacing: [StoredRow<TimeEntry>] = [], replacingBoundaries: [StoredRow<DayBoundary>] = [],
    capture: CaptureID? = nil
  ) throws(LogEntriesProblem) {
    let count =
      entries.count + boundaries.count + replacing.count + replacingBoundaries.count
    guard count > 0 else { throw .empty }
    guard count <= Self.maxRows else { throw .tooMany }
    // Only typed and dictated rows are stored here, or taken away: the phone's and the
    // workbook's never (U-19a; the store checks the rows it removes again).
    guard entries.allSatisfy({ TimeEntrySource.typed.contains($0.value.source) }),
      replacing.allSatisfy({ TimeEntrySource.typed.contains($0.value.source) }),
      boundaries.allSatisfy({ DayBoundary.Source.stated.contains($0.value.source) }),
      replacingBoundaries.allSatisfy({ DayBoundary.Source.stated.contains($0.value.source) })
    else { throw .sourceNotAllowed }
    guard
      boundaries.map(\.value).allSatisfy({
        $0.day == DayBoundary.day(for: $0.kind, at: $0.at, in: $0.timeZone)
      })
    else { throw .boundaryOnOtherDay }
    self.id = id
    self.entries = entries
    self.boundaries = boundaries
    self.replacing = replacing
    self.replacingBoundaries = replacingBoundaries
    self.capture = capture
  }

  /// Inserts alone log entries; removals alone delete; both change (U-19a).
  public var kind: CommandKind {
    guard !replacing.isEmpty || !replacingBoundaries.isEmpty else { return .logEntries }
    return entries.isEmpty && boundaries.isEmpty ? .deleteEntries : .editEntries
  }

  /// What the store runs. Always the owner's: the assistant's needs the spans of the utterance
  /// (ADR-0013), with LT4.
  public var run: CommandRun {
    CommandRun(
      id: id, kind: kind, origin: .owner, autonomy: .confirm, entries: entries,
      boundaries: boundaries, removed: replacing.map { Identified($0.value, id: $0.id) },
      removedBoundaries: replacingBoundaries.map { Identified($0.value, id: $0.id) },
      capture: capture)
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
