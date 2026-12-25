import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import SQLiteStore

/// The `CaptureStore` contract (plan revision 2 § 3.6): every test runs against both stores.
/// Invented texts only (CLAUDE.md rule 5).
@Suite struct CaptureStoreContractTests {
  let now = Date(timeIntervalSince1970: 1_930_000_000)
  let day = LocalDay(year: 2031, month: 3, day: 4)!
  let line = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)

  func make(_ kind: StoreKind) throws -> any Store & CaptureStore {
    switch kind {
    case .inMemory: InMemoryStore(timeZone: .gmt)
    case .sqlite: try SQLiteStore(timeZone: .gmt)
    }
  }

  func capture(_ text: String, id: CaptureID = .generate(), at: Date? = nil) throws -> Capture {
    try Capture.new(id: id, text: text, at: at ?? now)
  }

  /// An invented reply, with an invented key and name sent.
  func reply(_ text: String = #"{"items":[],"day":null}"#) throws -> KeptReply {
    try KeptReply.validated(
      text: Data(text.utf8),
      sent: SentToModel(
        lineKeys: ["invented-line"], categoryKeys: ["sleep"], names: ["an invented name"]))
  }

  func ids(_ store: any CaptureStore) async throws -> [CaptureID] {
    try await store.openCaptures(limit: 20).items.map(\.id)
  }

  func command(capture: CaptureID?) throws -> LogEntries {
    let entry = try TimeEntry.validated(
      day: day, clock: nil, minutes: 30, subject: .line(line), source: .dictation,
      activity: "invented")
    return try LogEntries(
      id: .generate(), entries: [Identified(entry)], boundaries: [], capture: capture)
  }

  @Test(arguments: StoreKind.allCases)
  func aCaptureReadsBackAsStoredAndTheSameTextTwiceStoresOnce(kind: StoreKind) async throws {
    let store = try make(kind)
    let first = try capture("an invented evening")
    try await store.saveCapture(first, replacing: nil)
    try await store.saveCapture(first, replacing: nil)
    let open = try await store.openCaptures(limit: 20)
    #expect(open.items == [.read(first)])
    #expect(open.total == 1)
  }

  @Test(arguments: StoreKind.allCases)
  func theSameIdWithAnotherTextIsRefusedAndWritesNothing(kind: StoreKind) async throws {
    let store = try make(kind)
    let first = try capture("an invented evening")
    try await store.saveCapture(first, replacing: nil)
    await #expect(throws: CaptureRefused.otherText) {
      try await store.saveCapture(try capture("another text", id: first.id), replacing: nil)
    }
    #expect(try await store.openCaptures(limit: 20).items == [.read(first)])
  }

  /// A second Read of the same text saves a fresh `new` capture under the same id: the stored one,
  /// read and kept, is not touched (PR #123 round 1).
  @Test(arguments: StoreKind.allCases)
  func theSameIdAndTextAgainWritesNothing(kind: StoreKind) async throws {
    let store = try make(kind)
    let first = try capture("an invented evening")
    try await store.saveCapture(first, replacing: nil)
    try await store.markInterpreted(first.id, at: now.addingTimeInterval(3), reply: try reply())
    let before = try await store.openCaptures(limit: 20).items
    try await store.saveCapture(
      try capture("an invented evening", id: first.id, at: now.addingTimeInterval(60)),
      replacing: nil)
    #expect(try await store.openCaptures(limit: 20).items == before)
    guard case .read(let stored) = before.first else {
      Issue.record("no capture")
      return
    }
    #expect(stored.state == .interpreted)
    #expect(stored.recordedAt == now)
  }

  @Test(arguments: StoreKind.allCases)
  func aCorrectedTextReplacesItsCapture(kind: StoreKind) async throws {
    let store = try make(kind)
    let first = try capture("an invented evening")
    try await store.saveCapture(first, replacing: nil)
    let corrected = try capture("an invented evening, corrected", at: now.addingTimeInterval(5))
    try await store.saveCapture(corrected, replacing: first.id)
    #expect(try await ids(store) == [corrected.id])
  }

  @Test(arguments: StoreKind.allCases)
  func markingInterpretedKeepsTheTextAndItsReplyAndADeletedIdIsNoError(kind: StoreKind)
    async throws
  {
    let store = try make(kind)
    let first = try capture("an invented evening")
    let kept = try reply()
    try await store.saveCapture(first, replacing: nil)
    try await store.markInterpreted(first.id, at: now.addingTimeInterval(3), reply: kept)
    let read = try await store.openCaptures(limit: 20).items
    guard case .read(let stored) = read.first else {
      Issue.record("no capture")
      return
    }
    #expect(stored.state == .interpreted)
    #expect(stored.text == first.text)
    #expect(stored.interpretedAt == now.addingTimeInterval(3))
    #expect(stored.reply == kept)
    try await store.deleteCapture(first.id)
    try await store.markInterpreted(first.id, at: now, reply: kept)
    try await store.deleteCapture(first.id)
    #expect(try await store.openCaptures(limit: 20).total == 0)
  }

  @Test(arguments: StoreKind.allCases)
  func theOpenListIsNewestFirstHeldToItsLimitAndCountsAll(kind: StoreKind) async throws {
    let store = try make(kind)
    var stored: [CaptureID] = []
    for second in 0..<23 {
      let item = try capture("invented \(second)", at: now.addingTimeInterval(Double(second)))
      try await store.saveCapture(item, replacing: nil)
      stored.append(item.id)
    }
    let open = try await store.openCaptures(limit: 500)
    #expect(open.total == 23)
    #expect(open.items.map(\.id) == Array(stored.reversed().prefix(20)))
    #expect(try await store.openCaptures(limit: 0).items.map(\.id) == [stored.last!])
  }

  @Test(arguments: StoreKind.allCases)
  func thePurgeRemovesOnlyCapturesReadBeforeTheDate(kind: StoreKind) async throws {
    let store = try make(kind)
    let unread = try capture("never read")
    let old = try capture("read long ago")
    let recent = try capture("read lately")
    for item in [unread, old, recent] { try await store.saveCapture(item, replacing: nil) }
    try await store.markInterpreted(old.id, at: now, reply: try reply())
    try await store.markInterpreted(
      recent.id, at: now.addingTimeInterval(Capture.keptAfterReading), reply: try reply())
    let purged = try await store.purgeCaptures(
      interpretedBefore: now.addingTimeInterval(Capture.keptAfterReading))
    #expect(purged == 1)
    #expect(Set(try await ids(store)) == [unread.id, recent.id])
  }

  @Test(arguments: StoreKind.allCases)
  func aDoneCommandDeletesItsCaptureInItsTransaction(kind: StoreKind) async throws {
    let store = try make(kind)
    let read = try capture("the evening confirmed")
    let other = try capture("another evening")
    for item in [read, other] { try await store.saveCapture(item, replacing: nil) }
    let command = try command(capture: read.id)
    #expect(try await store.run(command.run, at: now) == .done)
    #expect(try await ids(store) == [other.id])
    // A replay finds none and stores nothing twice; an undo does not bring it back.
    #expect(try await store.run(command.run, at: now) == .alreadyDone)
    #expect(try await store.undo(command.id, at: now) == .undone)
    #expect(try await ids(store) == [other.id])
  }

  /// A replay names a capture the stored command never confirmed: it is not deleted (PR #123
  /// round 1).
  @Test(arguments: StoreKind.allCases)
  func aReplayDeletesNoOtherCapture(kind: StoreKind) async throws {
    let store = try make(kind)
    let open = try capture("an evening still open")
    try await store.saveCapture(open, replacing: nil)
    let command = try command(capture: nil)
    #expect(try await store.run(command.run, at: now) == .done)
    let replay = try LogEntries(
      id: command.id, entries: command.entries, boundaries: [], capture: open.id)
    #expect(try await store.run(replay.run, at: now) == .alreadyDone)
    #expect(try await ids(store) == [open.id])
  }

  @Test(arguments: StoreKind.allCases)
  func aRefusedCommandKeepsItsCapture(kind: StoreKind) async throws {
    let store = try make(kind)
    let read = try capture("the evening refused")
    try await store.saveCapture(read, replacing: nil)
    let first = try command(capture: nil)
    _ = try await store.run(first.run, at: now)
    // The same rows under another id: their ids are taken, so the command is refused.
    let taken = try LogEntries(
      id: .generate(), entries: first.entries, boundaries: [], capture: read.id)
    await #expect(throws: CommandRefused.self) { try await store.run(taken.run, at: now) }
    #expect(try await ids(store) == [read.id])
  }
}
