import Foundation
import MoonShineCore

/// For a test's store that keeps no captures: every call about one throws, so a test that reaches
/// one by mistake sees a store that does not answer, never an empty list (LT4b).
protocol NoCaptures: CaptureStore {}

struct NoCapturesHere: Error {}

extension NoCaptures {
  func saveCapture(_ capture: Capture, replacing replaced: CaptureID?) async throws {
    throw NoCapturesHere()
  }
  func markInterpreted(_ id: CaptureID, at now: Date, reply: KeptReply) async throws {
    throw NoCapturesHere()
  }
  func openCaptures(limit: Int) async throws -> OpenCaptures { throw NoCapturesHere() }
  func deleteCapture(_ id: CaptureID) async throws { throw NoCapturesHere() }
  func purgeCaptures(interpretedBefore date: Date) async throws -> Int { throw NoCapturesHere() }
}
