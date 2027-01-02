import Foundation

public typealias CommandID = EntityID<LoggedCommand>

/// What a command does. Written out: the store keeps the name.
public enum CommandKind: String, Hashable, Sendable {
  case logEntries
  /// Typed rows changed in the day's list: removed and stored again in one command (U-19a).
  case editEntries
  /// Typed rows deleted in the day's list (U-19a).
  case deleteEntries
}

/// Who asked: the owner through the UI, or the assistant from an utterance (ADR-0013).
public enum CommandOrigin: String, Hashable, Sendable {
  case owner, assistant
}

/// ADR-0013 § Autonomy classes.
public enum CommandAutonomy: String, Hashable, Sendable {
  case auto, confirm
}

/// A native command runs in one transaction, so it is only ever seen done or undone. The queue's
/// states (ADR-0013 § Entities) come with the first provider command.
public enum CommandState: String, Hashable, Sendable {
  case done, undone
}

/// What undoing a command needs: the ids of the rows it inserted and of the rows it removed, never
/// their values.
public struct CommandUndo: Hashable, Sendable {
  public let entries: [TimeEntryID]
  public let boundaries: [DayBoundaryID]
  /// The entries the command removed, which its undo brings back by id (U-19a).
  public let restoredEntries: [TimeEntryID]
  /// The boundaries it removed (U-19b).
  public let restoredBoundaries: [DayBoundaryID]

  public init(
    entries: [TimeEntryID], boundaries: [DayBoundaryID], restoredEntries: [TimeEntryID] = [],
    restoredBoundaries: [DayBoundaryID] = []
  ) {
    self.entries = entries
    self.boundaries = boundaries
    self.restoredEntries = restoredEntries
    self.restoredBoundaries = restoredBoundaries
  }

  /// Removes exactly the rows the command inserted, and restores the ones it removed.
  public var change: TimeChange {
    TimeChange(
      removedEntries: entries, removedBoundaries: boundaries, restoredEntries: restoredEntries,
      restoredBoundaries: restoredBoundaries)
  }
}

/// A command as the store runs it. The rows it removes and inserts are its only effect, so the
/// change and what undoes it both come from them and cannot disagree. The id is the idempotency
/// key. Only a command's own type makes one (`LogEntries.run`), so no store is given rows its
/// rules refuse.
public struct CommandRun: Hashable, Sendable {
  public let id: CommandID
  public let kind: CommandKind
  public let origin: CommandOrigin
  public let autonomy: CommandAutonomy
  public let entries: [Identified<TimeEntry>]
  public let boundaries: [Identified<DayBoundary>]
  /// The typed entries it removes, with the values they are removed as: the store refuses the
  /// command unless each is live with exactly that value and typed (U-19a).
  public let removed: [Identified<TimeEntry>]
  /// The stated boundaries it removes, by the same rule (U-19b).
  public let removedBoundaries: [Identified<DayBoundary>]
  /// The capture this command confirms: the store deletes it in the command's transaction, so a
  /// done command leaves none to offer again (plan revision 2 § 3.6). Not part of the undo.
  public let capture: CaptureID?

  init(
    id: CommandID, kind: CommandKind, origin: CommandOrigin, autonomy: CommandAutonomy,
    entries: [Identified<TimeEntry>], boundaries: [Identified<DayBoundary>],
    removed: [Identified<TimeEntry>] = [], removedBoundaries: [Identified<DayBoundary>] = [],
    capture: CaptureID?
  ) {
    self.id = id
    self.kind = kind
    self.origin = origin
    self.autonomy = autonomy
    self.entries = entries
    self.boundaries = boundaries
    self.removed = removed
    self.removedBoundaries = removedBoundaries
    self.capture = capture
  }

  public var change: TimeChange {
    TimeChange(
      removedEntries: removed.map(\.id), removedBoundaries: removedBoundaries.map(\.id),
      insertedEntries: entries, insertedBoundaries: boundaries)
  }

  public var undo: CommandUndo {
    CommandUndo(
      entries: entries.map(\.id), boundaries: boundaries.map(\.id),
      restoredEntries: removed.map(\.id), restoredBoundaries: removedBoundaries.map(\.id))
  }
}

/// A row of the activity log (ADR-0013): ids, kinds and times only. What was logged is in the time
/// rows themselves, which a removal keeps.
public struct LoggedCommand: Hashable, Sendable {
  public let id: CommandID
  public let kind: CommandKind
  public let origin: CommandOrigin
  public let autonomy: CommandAutonomy
  public let undo: CommandUndo
  public let recordedAt: Date
  /// Nil until it is undone.
  public let undoneAt: Date?

  public var state: CommandState { undoneAt == nil ? .done : .undone }

  public init(
    id: CommandID, kind: CommandKind, origin: CommandOrigin, autonomy: CommandAutonomy,
    undo: CommandUndo, recordedAt: Date, undoneAt: Date?
  ) {
    self.id = id
    self.kind = kind
    self.origin = origin
    self.autonomy = autonomy
    self.undo = undo
    self.recordedAt = recordedAt
    self.undoneAt = undoneAt
  }
}

/// One place in the activity log. A row that does not read keeps its place, so the newest command is
/// never mistaken for the one before it.
public enum CommandLogItem: Hashable, Sendable {
  case read(LoggedCommand)
  case unreadable(CommandID, TimeRowProblem)
}

public enum CommandOutcome: Hashable, Sendable {
  case done
  /// The same command is stored already: nothing was written.
  case alreadyDone
  case undone
  /// Undone before, whatever values it is given now: nothing was written. Storing the list again
  /// takes a new command id and new row ids: a removed row's id is never used again.
  case alreadyUndone
}

/// Why a command was refused: a kind, never an id or a value. Nothing was written, not even a row
/// of the activity log.
public enum CommandRefused: Error, Hashable, Sendable {
  /// The id is stored for a command of another kind or with other rows.
  case idTaken
  /// The same command and row ids are stored with other values, or a row is no longer there.
  case contentDiffers
  /// An undo names no stored command.
  case notFound
  /// The stored command, or a row of it, does not read back.
  case unreadable
  /// Its time rows were refused.
  case change(TimeChangeRefused)
  /// A row it removes is not typed or dictated: the phone's, the workbook's and Health's are never
  /// touched (U-19a, U-19b).
  case notTyped
}
