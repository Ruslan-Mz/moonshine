import Foundation
import MoonShineCore
import Testing

@testable import SQLiteStore

/// A deleted capture's text is gone from the files, not only from the table: the store's file, its
/// WAL and every backup copy (plan revision 2 § 3.6). Invented marker texts, temporary folders.
@Suite final class CaptureStoreSQLiteTests: Sendable {
  let root: URL
  let dataFolder: URL
  let backups: URL
  let store: SQLiteStore
  let now = Date(timeIntervalSince1970: 1_930_000_000)

  init() throws {
    root = FileManager.default.temporaryDirectory.appending(path: "captures-\(UUID().uuidString)")
    dataFolder = root.appending(path: "Data")
    backups = root.appending(path: "Backups")
    for folder in [dataFolder, backups] {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    store = try SQLiteStore(path: DataFolder.appStorePath(in: dataFolder))
  }

  deinit {
    try? store.close()
    try? FileManager.default.removeItem(at: root)
  }

  /// A text no page holds by chance.
  func marker(_ tag: String) -> String { "qzx-\(tag)-invented-marker-\(UUID().uuidString)" }

  /// The bytes of the store's files: the database, its WAL and its shared memory.
  func storeFilesHold(_ text: String) throws -> Bool {
    let path = DataFolder.appStorePath(in: dataFolder)
    return try [path, path + "-wal", path + "-shm"].contains { file in
      guard FileManager.default.fileExists(atPath: file) else { return false }
      return try Self.holds(URL(filePath: file), text)
    }
  }

  static func holds(_ file: URL, _ text: String) throws -> Bool {
    let bytes = try #require(FileManager.default.contents(atPath: file.path(percentEncoded: false)))
    return bytes.range(of: Data(text.utf8)) != nil
  }

  /// A kept reply whose text, sent key and sent name each hold `marker`.
  func reply(_ marker: String) throws -> KeptReply {
    try KeptReply.validated(
      text: Data(#"{"items":[],"day":null,"note":"\#(marker)-reply"}"#.utf8),
      sent: SentToModel(
        lineKeys: ["\(marker)-key"], categoryKeys: ["sleep"], names: ["\(marker)-name"]))
  }

  /// Neither the text nor any part of its kept reply.
  func storeFilesHoldAny(_ marker: String) throws -> Bool {
    try [marker, "\(marker)-reply", "\(marker)-key", "\(marker)-name"].contains {
      try storeFilesHold($0)
    }
  }

  @Test func aDiscardedCaptureLeavesNoTextInTheStoreFiles() async throws {
    let text = marker("discard")
    let capture = try Capture.new(text: text, at: now)
    try await store.saveCapture(capture, replacing: nil)
    try await store.markInterpreted(capture.id, at: now, reply: try reply(text))
    #expect(try storeFilesHold(text))
    #expect(try storeFilesHold("\(text)-reply"))
    try await store.deleteCapture(capture.id)
    #expect(try !storeFilesHoldAny(text))
  }

  /// A read in flight would make the checkpoint busy: the delete waits for it, so the text still
  /// leaves the WAL (PR #123 round 1).
  @Test func aDeleteDuringAReadStillLeavesNoText() async throws {
    let text = marker("busy")
    let capture = try Capture.new(text: text, at: now)
    try await store.saveCapture(capture, replacing: nil)
    let started = AsyncStream<Void>.makeStream()
    let store = self.store
    let reading = Task.detached {
      try await store.writer.read { db in
        _ = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM capture")
        started.continuation.yield()
        Thread.sleep(forTimeInterval: 0.3)
      }
    }
    var events = started.stream.makeAsyncIterator()
    await events.next()
    try await store.deleteCapture(capture.id)
    try await reading.value
    #expect(try !storeFilesHoldAny(text))
  }

  @Test func aReplacedOrPurgedCaptureLeavesNoText() async throws {
    let replaced = marker("replaced")
    let purged = marker("purged")
    let first = try Capture.new(text: replaced, at: now)
    try await store.saveCapture(first, replacing: nil)
    try await store.saveCapture(try Capture.new(text: purged, at: now), replacing: first.id)
    #expect(try !storeFilesHold(replaced))
    let open = try await store.openCaptures(limit: 1).items.map(\.id)
    try await store.markInterpreted(try #require(open.first), at: now, reply: try reply(purged))
    #expect(try storeFilesHold("\(purged)-reply"))
    _ = try await store.purgeCaptures(interpretedBefore: now.addingTimeInterval(1))
    #expect(try !storeFilesHoldAny(purged))
  }

  @Test func aConfirmedCaptureLeavesNoText() async throws {
    let text = marker("confirmed")
    let capture = try Capture.new(text: text, at: now)
    try await store.saveCapture(capture, replacing: nil)
    try await store.markInterpreted(capture.id, at: now, reply: try reply(text))
    let entry = try TimeEntry.validated(
      day: LocalDay(year: 2031, month: 3, day: 4)!, clock: nil, minutes: 30, subject: .unmapped,
      source: .dictation, activity: "invented")
    let command = try LogEntries(
      id: .generate(), entries: [Identified(entry)], boundaries: [], capture: capture.id)
    #expect(try await store.run(command.run, at: now) == .done)
    #expect(try !storeFilesHoldAny(text))
  }

  @Test func noBackupCopyHoldsACapture() async throws {
    let text = marker("backup")
    let capture = try Capture.new(text: text, at: now)
    try await store.saveCapture(capture, replacing: nil)
    try await store.markInterpreted(capture.id, at: now, reply: try reply(text))
    let report = try StoreCopier(store: store, dataFolder: dataFolder)
      .copy(into: backups, vault: nil, asked: true, now: now, timeZone: .gmt)
    let name = try #require(report.latest)
    let copy = backups.appending(path: name.fileName)
    for part in [text, "\(text)-reply", "\(text)-key", "\(text)-name"] {
      #expect(try !Self.holds(copy, part))
    }
    #expect(try storeFilesHold("\(text)-reply"))
    // The live store keeps it.
    #expect(try await store.openCaptures(limit: 20).total == 1)
  }

  /// The live check's copy holds no capture either (PR #123 round 1).
  @Test func theLiveChecksCopyHoldsNoCapture() async throws {
    let text = marker("live")
    let capture = try Capture.new(text: text, at: now)
    try await store.saveCapture(capture, replacing: nil)
    try await store.markInterpreted(capture.id, at: now, reply: try reply(text))
    let copy = root.appending(path: "live-copy.sqlite")
    try SQLiteStore.copy(
      readOnlyFrom: DataFolder.appStorePath(in: dataFolder),
      to: copy.path(percentEncoded: false))
    for part in [text, "\(text)-reply", "\(text)-key", "\(text)-name"] {
      #expect(try !Self.holds(copy, part))
    }
    #expect(try await store.openCaptures(limit: 20).total == 1)
  }

  /// A row whose text, state or date does not read names its column (spec LT2a's rule).
  @Test func aColumnThatDoesNotReadIsNamed() async throws {
    let damaged: [(column: String, sql: String)] = [
      ("capture.text", "UPDATE capture SET text = '' WHERE id = ?"),
      ("capture.state", "UPDATE capture SET state = 'closed' WHERE id = ?"),
      ("capture.interpreted_at", "UPDATE capture SET interpreted_at = NULL WHERE id = ?"),
    ]
    for (column, sql) in damaged {
      let capture = try Capture.new(text: marker("column"), at: now)
      try await store.saveCapture(capture, replacing: nil)
      try await store.markInterpreted(capture.id, at: now, reply: try reply("column"))
      try await store.writer.write { db in
        try db.execute(sql: sql, arguments: [capture.id.uuid])
      }
      let item = try await store.openCaptures(limit: 20).items.first { $0.id == capture.id }
      #expect(item == .unreadable(capture.id, .unreadable(column: column)))
      try await store.deleteCapture(capture.id)
    }
  }

  /// A reply that does not read names its column and keeps the row's place (spec LT2a's rule).
  @Test(arguments: [
    "not json", #"{"lineKeys":[],"categoryKeys":[],"names":[]}"#,
    #"{"text":"","lineKeys":[],"categoryKeys":[],"names":[]}"#,
    #"{"text":"x","lineKeys":[""],"categoryKeys":[],"names":[]}"#,
    #"{"text":"x","lineKeys":[],"categoryKeys":[],"names":[1]}"#,
    #"{"text":"x","lineKeys":["a","a"],"categoryKeys":[],"names":[]}"#,
    #"{"text":"x","lineKeys":[],"categoryKeys":["b","b"],"names":[]}"#,
  ])
  func aReplyThatDoesNotReadIsUnreadable(_ stored: String) async throws {
    let capture = try Capture.new(text: marker("damaged"), at: now)
    try await store.saveCapture(capture, replacing: nil)
    try await store.markInterpreted(capture.id, at: now, reply: try reply("damaged"))
    try await store.writer.write { db in
      try db.execute(
        sql: "UPDATE capture SET reply = ? WHERE id = ?", arguments: [stored, capture.id.uuid])
    }
    let open = try await store.openCaptures(limit: 20)
    #expect(open.items == [.unreadable(capture.id, .unreadable(column: "capture.reply"))])
    #expect(open.total == 1)
  }

  /// An interpreted row without its reply, or a new one with a reply, does not read.
  @Test func aReplyThatDoesNotMatchTheStateIsUnreadable() async throws {
    let new = try Capture.new(text: marker("new"), at: now)
    let read = try Capture.new(text: marker("read"), at: now.addingTimeInterval(1))
    for item in [new, read] { try await store.saveCapture(item, replacing: nil) }
    try await store.markInterpreted(read.id, at: now, reply: try reply("read"))
    try await store.writer.write { db in
      try db.execute(
        sql: "UPDATE capture SET reply = (SELECT reply FROM capture WHERE id = ?) WHERE id = ?",
        arguments: [read.id.uuid, new.id.uuid])
      try db.execute(sql: "UPDATE capture SET reply = NULL WHERE id = ?", arguments: [read.id.uuid])
    }
    let items = try await store.openCaptures(limit: 20).items
    #expect(
      items == [
        .unreadable(read.id, .unreadable(column: "capture.reply")),
        .unreadable(new.id, .unreadable(column: "capture.reply")),
      ])
  }
}
