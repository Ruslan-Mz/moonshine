import Foundation

/// What a ⌘↩ did, from every answer `CommandBus.run` gives (LT2c plan, critic finding 4; owner,
/// 2026-12-22), so the window has one case for each.
public enum AddTimeStoreResult: Hashable, Sendable {
  /// Stored now, or by an earlier ⌘↩ with the same values.
  case stored
  /// An earlier ⌘↩ stored this list's ids with other values, or a row of it no longer reads: ⌘↩ is
  /// refused until the window undoes the earlier list.
  case earlierListStored
  /// The list's command was stored and undone before: the window stores it again under new ids.
  case earlierListUndone
  /// Nothing was stored; ⌘↩ tries again with the same ids.
  case notStored

  public init(_ result: Result<CommandOutcome, any Error>) {
    switch result {
    case .success(.done), .success(.alreadyDone): self = .stored
    // `run` never answers `undone`; if a store did, the command is undone all the same.
    case .success(.alreadyUndone), .success(.undone): self = .earlierListUndone
    case .failure(let error):
      switch error as? CommandRefused {
      case .contentDiffers, .idTaken, .unreadable: self = .earlierListStored
      // `notTyped` needs a removed row, which the window's ⌘↩ never has (U-19a).
      case .notFound, .change, .notTyped, nil: self = .notStored
      }
    }
  }
}

/// What an undo did, from every answer `CommandBus.undo` gives.
public enum AddTimeUndoResult: Hashable, Sendable {
  /// Undone now or before.
  case undone
  /// Nothing changed.
  case notUndone

  public init(_ result: Result<CommandOutcome, any Error>) {
    switch result {
    case .success(.undone), .success(.alreadyUndone): self = .undone
    case .success(.done), .success(.alreadyDone), .failure: self = .notUndone
    }
  }
}
