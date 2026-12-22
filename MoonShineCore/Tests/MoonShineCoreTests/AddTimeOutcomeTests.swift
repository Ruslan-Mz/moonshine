import Foundation
import Testing

@testable import MoonShineCore

/// Every answer of `CommandBus.run` and `undo`, as the add-time window acts on it (LT2c plan
/// revision 2, critic finding 4; owner, 2026-12-22).
@Suite struct AddTimeOutcomeTests {
  struct StoreFailure: Error {}

  @Test func everyRunAnswerHasAResult() {
    let expected: [(Result<CommandOutcome, any Error>, AddTimeStoreResult)] = [
      (.success(.done), .stored), (.success(.alreadyDone), .stored),
      (.success(.alreadyUndone), .earlierListUndone), (.success(.undone), .earlierListUndone),
      (.failure(CommandRefused.contentDiffers), .earlierListStored),
      (.failure(CommandRefused.idTaken), .earlierListStored),
      // The id is stored: "⌘↩ tries again" would only loop.
      (.failure(CommandRefused.unreadable), .earlierListStored),
      (.failure(CommandRefused.notFound), .notStored),
      (.failure(CommandRefused.change(.notStored)), .notStored),
      (.failure(StoreFailure()), .notStored),
    ]
    for (answer, result) in expected {
      #expect(AddTimeStoreResult(answer) == result)
    }
  }

  @Test func everyUndoAnswerHasAResult() {
    let expected: [(Result<CommandOutcome, any Error>, AddTimeUndoResult)] = [
      (.success(.undone), .undone), (.success(.alreadyUndone), .undone),
      (.success(.done), .notUndone), (.success(.alreadyDone), .notUndone),
      (.failure(CommandRefused.notFound), .notUndone),
      (.failure(CommandRefused.unreadable), .notUndone),
      (.failure(CommandRefused.contentDiffers), .notUndone),
      (.failure(CommandRefused.idTaken), .notUndone),
      (.failure(CommandRefused.change(.notStored)), .notUndone),
      (.failure(StoreFailure()), .notUndone),
    ]
    for (answer, result) in expected {
      #expect(AddTimeUndoResult(answer) == result)
    }
  }
}
