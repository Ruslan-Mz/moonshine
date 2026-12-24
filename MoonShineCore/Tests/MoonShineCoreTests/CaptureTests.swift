import Foundation
import Testing

@testable import MoonShineCore

/// A capture's kept reply (the owner's decisions of 2026-12-24 on LT4's design, § C): the reply's
/// text with the keys and names that were sent, so a kept reading is built again without a second
/// call. Invented texts only.
@Suite struct CaptureTests {
  let now = Date(timeIntervalSince1970: 1_930_000_000)
  let sent = SentToModel(
    lineKeys: ["invented-line"], categoryKeys: ["sleep"], names: ["an invented name"])
  let replyText = Data(#"{"items":[],"day":null}"#.utf8)

  func reply() throws -> KeptReply { try KeptReply.validated(text: replyText, sent: sent) }

  func capture(state: Capture.State, interpretedAt: Date?, reply: KeptReply?) throws -> Capture {
    try Capture.validated(
      id: .generate(), text: "an invented evening", state: state, recordedAt: now,
      interpretedAt: interpretedAt, reply: reply)
  }

  @Test func anInterpretedCaptureHasItsReplyAndANewOneHasNone() throws {
    let kept = try capture(state: .interpreted, interpretedAt: now, reply: try reply())
    #expect(kept.reply?.text == replyText)
    #expect(kept.reply?.sent == sent)
    #expect(throws: CaptureProblem.stateMismatch) {
      try capture(state: .interpreted, interpretedAt: now, reply: nil)
    }
    #expect(throws: CaptureProblem.stateMismatch) {
      try capture(state: .new, interpretedAt: nil, reply: try reply())
    }
    // The other half of the rule: the date matches the state too (PR #123 round 1).
    #expect(throws: CaptureProblem.stateMismatch) {
      try capture(state: .interpreted, interpretedAt: nil, reply: try reply())
    }
    #expect(throws: CaptureProblem.stateMismatch) {
      try capture(state: .new, interpretedAt: now, reply: nil)
    }
    #expect(try Capture.new(text: "an invented evening", at: now).reply == nil)
  }

  @Test func aKeptReplyIsBounded() throws {
    func kept(_ text: Data, keys: Set<String>? = nil, names: [String]? = nil) throws -> KeptReply {
      try KeptReply.validated(
        text: text,
        sent: SentToModel(
          lineKeys: keys ?? sent.lineKeys, categoryKeys: sent.categoryKeys,
          names: names ?? sent.names))
    }
    #expect(throws: CaptureProblem.replyInvalid) { try kept(Data()) }
    #expect(throws: CaptureProblem.replyInvalid) {
      try kept(Data(repeating: 0x20, count: TextExtraction.maxReplyBytes + 1))
    }
    #expect(throws: CaptureProblem.replyInvalid) { try kept(Data([0xFF, 0xFE])) }
    #expect(throws: CaptureProblem.replyInvalid) { try kept(replyText, keys: [""]) }
    // Line and category keys together: the categories' one key and `maxKeys` lines is one over.
    #expect(throws: CaptureProblem.replyInvalid) {
      try kept(replyText, keys: Set((0..<KeptReply.maxKeys).map { "key-\($0)" }))
    }
    #expect(throws: CaptureProblem.replyInvalid) {
      try KeptReply.validated(
        text: replyText, sent: SentToModel(lineKeys: [], categoryKeys: [""], names: []))
    }
    #expect(throws: CaptureProblem.replyInvalid) {
      try kept(replyText, keys: [String(repeating: "k", count: KeptReply.maxKeyScalars + 1)])
    }
    #expect(throws: CaptureProblem.replyInvalid) { try kept(replyText, names: [""]) }
    #expect(throws: CaptureProblem.replyInvalid) {
      try kept(replyText, names: (0...LogByTextRequest.maxNames).map { "name \($0)" })
    }
    #expect(throws: CaptureProblem.replyInvalid) {
      try kept(replyText, names: [String(repeating: "n", count: TimeEntry.maxActivityScalars + 1)])
    }
    // Each bound is accepted at the limit itself (PR #123 round 1).
    _ = try kept(Data(repeating: 0x20, count: TextExtraction.maxReplyBytes))
    _ = try kept(replyText, keys: Set((0..<(KeptReply.maxKeys - 1)).map { "key-\($0)" }))
    _ = try kept(replyText, keys: [String(repeating: "k", count: KeptReply.maxKeyScalars)])
    _ = try kept(replyText, names: (0..<LogByTextRequest.maxNames).map { "name \($0)" })
    _ = try kept(replyText, names: [String(repeating: "n", count: TimeEntry.maxActivityScalars)])
    _ = try kept(replyText, keys: [], names: [])
  }
}
