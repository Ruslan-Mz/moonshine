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

  @Test func aDiscardedCaptureLeavesNoTextInTheStoreFiles() async throws {
    let text = marker("discard")
    let capture = try Capture.new(text: text, at: now)
    try await store.saveCapture(capture, replacing: nil)
    try await store.markInterpreted(capture.id, at: now)
    #expect(try storeFilesHold(text))
    try await store.deleteCapture(capture.id)
    #expect(try !storeFilesHold(text))
  }

  @Test func aReplacedOrPurgedCaptureLeavesNoText() async throws {
    let replaced = marker("replaced")
    let purged = marker("purged")
    let first = try Capture.new(text: replaced, at: now)
    try await store.saveCapture(first, replacing: nil)
    try await store.saveCapture(try Capture.new(text: purged, at: now), replacing: first.id)
    #expect(try !storeFilesHold(replaced))
    let open = try await store.openCaptures(limit: 1).items.map(\.id)
    try await store.markInterpreted(try #require(open.first), at: now)
    _ = try await store.purgeCaptures(interpretedBefore: now.addingTimeInterval(1))
    #expect(try !storeFilesHold(purged))
  }

  @Test func aConfirmedCaptureLeavesNoText() async throws {
    let text = marker("confirmed")
    let capture = try Capture.new(text: text, at: now)
    try await store.saveCapture(capture, replacing: nil)
    let entry = try TimeEntry.validated(
      day: LocalDay(year: 2031, month: 3, day: 4)!, clock: nil, minutes: 30, subject: .unmapped,
      source: .dictation, activity: "invented")
    let command = try LogEntries(
      id: .generate(), entries: [Identified(entry)], boundaries: [], capture: capture.id)
    #expect(try await store.run(command.run, at: now) == .done)
    #expect(try !storeFilesHold(text))
  }

  @Test func noBackupCopyHoldsACapture() async throws {
    let text = marker("backup")
    try await store.saveCapture(try Capture.new(text: text, at: now), replacing: nil)
    let report = try StoreCopier(store: store, dataFolder: dataFolder)
      .copy(into: backups, vault: nil, asked: true, now: now, timeZone: .gmt)
    let name = try #require(report.latest)
    let copy = backups.appending(path: name.fileName)
    #expect(try !Self.holds(copy, text))
    #expect(try storeFilesHold(text))
    // The live store keeps it.
    #expect(try await store.openCaptures(limit: 20).total == 1)
  }
}
