import Foundation
import GRDB
import MoonShineCore
import Testing

@testable import SQLiteStore

/// Copies of a store on disk (BK): invented entries, temporary folders only.
@Suite final class StoreCopierTests: Sendable {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  var files: FileManager { .default }
  let day = LocalDay(year: 2031, month: 3, day: 4)!
  /// 2031-03-04 12:00 in Riga.
  let noon: Date
  let root: URL
  let dataFolder: URL
  let folder: URL
  let store: SQLiteStore

  init() throws {
    noon = Calendar.iso8601(in: Self.riga).date(
      from: DateComponents(year: 2031, month: 3, day: 4, hour: 12))!
    root = FileManager.default.temporaryDirectory.appending(path: "copies-\(UUID().uuidString)")
    dataFolder = root.appending(path: "Data")
    folder = root.appending(path: "Backups")
    for folder in [dataFolder, folder] {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    store = try SQLiteStore(path: DataFolder.appStorePath(in: dataFolder))
  }

  deinit {
    try? store.close()
    try? files.removeItem(at: root)
  }

  var copier: StoreCopier { StoreCopier(store: store, dataFolder: dataFolder) }

  func log(_ count: Int, into store: SQLiteStore? = nil) async throws {
    let entries = try (0..<count).map { _ in
      Identified(
        try TimeEntry.validated(
          day: day, clock: nil, minutes: 20, subject: .lifeOps(.food), source: .dictation))
    }
    try await (store ?? self.store).apply(TimeChange(insertedEntries: entries), at: noon)
  }

  @discardableResult
  func copy(
    into folder: URL? = nil, vault: URL? = nil, asked: Bool = false, after: TimeInterval = 0
  ) throws(StoreCopyProblem) -> StoreCopyReport {
    try copier.copy(
      into: folder ?? self.folder, vault: vault, asked: asked, now: noon.addingTimeInterval(after),
      timeZone: Self.riga)
  }

  func names(_ folder: URL? = nil) throws -> [String] {
    try files.contentsOfDirectory(atPath: (folder ?? self.folder).path).sorted()
  }

  func live(_ name: String) -> Int? {
    SQLiteStore.liveEntries(inCopyAt: folder.appending(path: name).path(percentEncoded: false))
  }

  /// An old copy of `store` as it is now, under another day's name.
  func place(_ name: String) throws {
    try copy(asked: true, after: 1)
    try files.moveItem(
      at: folder.appending(path: "MoonShine-2031-03-04-120001.sqlite"),
      to: folder.appending(path: name))
  }

  func folder(_ path: String) throws -> URL {
    let url = root.appending(path: path, directoryHint: .isDirectory)
    try files.createDirectory(at: url, withIntermediateDirectories: true)
    return url
  }

  // MARK: One copy

  @Test func aCopyIsOneFileThatReadsAlone() async throws {
    try await log(3)
    let report = try copy()
    #expect(report.copied && report.note == nil)
    #expect(report.latest?.fileName == "MoonShine-2031-03-04-120000.sqlite")
    #expect(try names() == ["MoonShine-2031-03-04-120000.sqlite"])
    #expect(live("MoonShine-2031-03-04-120000.sqlite") == 3)
    // Read-only, and still one file: the copy is out of WAL mode.
    #expect(try names().count == 1)
    #expect(try names(dataFolder).allSatisfy { $0.hasPrefix(DataFolder.appStore) })
  }

  /// The documented restore: the copy alone, under the store's name.
  @Test func aRestoredCopyIsTheAppsStoreAgain() async throws {
    try await log(3)
    try copy()
    let restored = try folder("Restored")
    try files.copyItem(
      at: folder.appending(path: "MoonShine-2031-03-04-120000.sqlite"),
      to: restored.appending(path: DataFolder.appStore))
    let opened = try SQLiteStore(path: DataFolder.appStorePath(in: restored))
    let before = try await store.timeEntries(in: day...day).rows
    #expect(before.count == 3)
    #expect(try await opened.timeEntries(in: day...day).rows == before)
    try await log(1, into: opened)
    #expect(try await opened.timeEntries(in: day...day).rows.count == 4)
    try opened.close()
  }

  /// Every change adds two entries: a copy between them would hold an odd number.
  @Test func aCopyTakenWhileAnotherTaskWritesIsOneState() async throws {
    try await log(2)
    let writing = Task { for _ in 0..<200 { try await self.log(2) } }
    for offset in 0..<8 { try copy(asked: true, after: Double(offset)) }
    try await writing.value
    let counts = try names().map { live($0) }
    #expect(counts.count == 8)
    #expect(counts.allSatisfy { $0.map { $0 >= 2 && $0.isMultiple(of: 2) } ?? false })
  }

  @Test func nothingIsCopiedBeforeSixHoursUnlessAsked() throws {
    try copy()
    #expect(try !copy(after: 6 * 3_600 - 1).copied)
    #expect(try copy(after: 60).latest?.fileName == "MoonShine-2031-03-04-120000.sqlite")
    #expect(try copy(asked: true, after: 60).copied)
    #expect(try copy(after: 60 + 6 * 3_600).copied)
    #expect(try names().count == 3)
  }

  @Test func aCopyNeverOverwritesOne() throws {
    let name = "MoonShine-2031-03-04-120000.sqlite"
    try Data("kept".utf8).write(to: folder.appending(path: name))
    #expect(throws: StoreCopyProblem.unfinished) { try copy(asked: true) }
    #expect(try names() == [name])
    #expect(files.contents(atPath: folder.appending(path: name).path) == Data("kept".utf8))
  }

  @Test func whatAQuitLeftBehindIsRemoved() throws {
    let staging = try folder("Data/backup-staging")
    try Data([1]).write(to: staging.appending(path: "MoonShine-2031-03-01-080000.sqlite"))
    try Data([1]).write(
      to: folder.appending(path: ".MoonShine-2031-03-01-080000.sqlite.partial"))
    try Data([1]).write(to: folder.appending(path: ".other.partial"))
    // Not files we made: a folder and a link with such a name (PR #110 round 1).
    let kept = [
      ".MoonShine-2031-03-02-080000.sqlite.partial", ".MoonShine-2031-03-03-080000.sqlite.partial",
    ]
    try Data([1]).write(to: folder("Backups/\(kept[0])").appending(path: "inside.txt"))
    try files.createSymbolicLink(
      at: folder.appending(path: kept[1]), withDestinationURL: folder.appending(path: "x"))
    try copy()
    #expect(try names() == kept + [".other.partial", "MoonShine-2031-03-04-120000.sqlite"])
    #expect(try names(folder.appending(path: kept[0])) == ["inside.txt"])
    #expect(!files.fileExists(atPath: staging.path))
  }

  /// A page overwritten on disk: the copy would carry the damage, and old copies must stay.
  @Test func aDamagedStoreGivesNoCopyAndDeletesNothing() async throws {
    try await log(400)
    for day in 1...31 { try place(String(format: "MoonShine-2031-01-%02d-080000.sqlite", day)) }
    let before = try names()
    let path = root.appending(path: "Damaged.sqlite").path
    try files.copyItem(atPath: folder.appending(path: before[0]).path, toPath: path)
    let handle = try FileHandle(forWritingTo: URL(filePath: path))
    let size = try handle.seekToEnd()
    try handle.seek(toOffset: size - 4_096)
    try handle.write(contentsOf: Data(repeating: 0xFF, count: 4_096))
    try handle.close()
    let damaged = StoreCopier(store: try SQLiteStore(path: path), dataFolder: dataFolder)
    #expect(throws: StoreCopyProblem.damaged) {
      try damaged.copy(into: folder, vault: nil, asked: true, now: noon, timeZone: Self.riga)
    }
    #expect(try names() == before)
    try damaged.store.close()
  }

  @Test func aFolderThatCannotBeWrittenKeepsWhatItHas() throws {
    try place("MoonShine-2031-01-01-080000.sqlite")
    try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
    defer { try? files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
    #expect(throws: StoreCopyProblem.notAllowed) { try copy() }
    #expect(try names() == ["MoonShine-2031-01-01-080000.sqlite"])
  }

  @Test func aFolderThatIsGoneIsMissing() {
    #expect(throws: StoreCopyProblem.folderMissing) {
      try copy(into: root.appending(path: "Nowhere"))
    }
  }

  // MARK: Old copies

  /// 1–31 January and 4 March: 30 days stay, and 1 January as its month's first, so 2 January
  /// goes. Everything that is not a copy of ours stays.
  @Test func onlyOurOwnExpiredCopiesAreDeleted() throws {
    for day in 1...31 { try place(String(format: "MoonShine-2031-01-%02d-080000.sqlite", day)) }
    let others = ["MoonShine-2031-01-02-080000 2.sqlite", "notes.txt"]
    for name in others { try Data([1]).write(to: folder.appending(path: name)) }
    // On the day that expires, and not its month's first copy: only what they are keeps them.
    try files.createSymbolicLink(
      at: folder.appending(path: "MoonShine-2031-01-02-090000.sqlite"),
      withDestinationURL: folder.appending(path: "MoonShine-2031-01-03-080000.sqlite"))
    _ = try folder("Backups/MoonShine-2031-01-02-100000.sqlite")
    let before = Set(try names())
    let report = try copy()
    #expect(report.copied && report.note == nil)
    #expect(before.subtracting(try names()) == ["MoonShine-2031-01-02-080000.sqlite"])
  }

  /// Entries lost: the copy is made, and nothing older goes, at this copy or the next one, whose
  /// newest earlier copy is itself a small one.
  @Test func farFewerEntriesHoldEveryDeletion() async throws {
    try await log(10)
    for day in 1...31 { try place(String(format: "MoonShine-2031-01-%02d-080000.sqlite", day)) }
    let emptied = try store.timeEntriesNow(day)
    try await store.apply(TimeChange(removedEntries: Array(emptied.prefix(6))), at: noon)
    let before = try names().count
    let first = try copy()
    #expect(first.copied && first.note == .fewerEntries)
    #expect(try copy(asked: true, after: 60).note == .fewerEntries)
    #expect(try names().count == before + 2)
    // Half is not far fewer: the old copy goes.
    try await log(1)
    #expect(try copy(asked: true, after: 120).note == nil)
    #expect(try names().count == before + 2)
  }

  /// The newest earlier copy alone holds the deletion: the expiring one is as small as the new
  /// one, so the guard per copy would let it go (PR #110 round 1).
  @Test func aDropAfterTheNewestCopyHoldsSmallExpiredCopiesToo() async throws {
    try await log(1)
    for day in 1...30 { try place(String(format: "MoonShine-2031-01-%02d-080000.sqlite", day)) }
    try await log(9)
    #expect(try copy(asked: true).note == nil)
    let entries = try store.timeEntriesNow(day)
    try await store.apply(TimeChange(removedEntries: Array(entries.prefix(9))), at: noon)
    let before = try names()
    let report = try copy(asked: true, after: 86_400)
    #expect(report.note == .fewerEntries)
    #expect(try Set(before).isSubset(of: names()))
    #expect(try names().contains("MoonShine-2031-01-02-080000.sqlite"))
  }

  /// A file named like a copy whose `time_entry` is a view: a view can run without end, so it is
  /// not counted at all (PR #110 round 1). This one would count 1.
  @Test func aViewIsNotCountedAsTheEntries() throws {
    let path = folder.appending(path: "MoonShine-2031-01-02-080000.sqlite").path
    let queue = try DatabaseQueue(path: path)
    try queue.write { try $0.execute(sql: "CREATE VIEW time_entry AS SELECT NULL AS removed_at") }
    try queue.close()
    #expect(SQLiteStore.liveEntries(inCopyAt: path) == nil)
  }

  @Test func anExpiredCopyThatDoesNotReadStaysAndIsSaid() throws {
    for day in 1...31 { try place(String(format: "MoonShine-2031-01-%02d-080000.sqlite", day)) }
    try Data("no database".utf8).write(
      to: folder.appending(path: "MoonShine-2031-01-02-080000.sqlite"))
    #expect(try copy().note == .oldCopyKept)
    #expect(try names().contains("MoonShine-2031-01-02-080000.sqlite"))
  }

  // MARK: Where nothing may go

  @Test func aFolderInAVaultACheckoutOrTheDataFolderIsRefused() throws {
    let vault = try folder("Vault")
    _ = try folder("Vault/.obsidian")
    let checkout = try folder("Checkout/a/b")
    try Data("gitdir: elsewhere".utf8).write(to: root.appending(path: "Checkout/.git"))
    let bare = try folder("Bare/x")
    _ = try folder("Bare/.git")
    let trashed = try folder(".Trash/Backups")
    let expected: [(URL, StoreCopyProblem)] = [
      (vault, .insideVault), (try folder("Vault/a/b"), .insideVault),
      (checkout, .insideCheckout), (bare, .insideCheckout), (dataFolder, .dataFolder),
      (try folder("Data/deep"), .dataFolder), (trashed, .folderMissing),
    ]
    for (url, problem) in expected {
      #expect(copier.refusal(for: url, vault: nil) == problem, "\(problem)")
      #expect(throws: problem) { try copy(into: url, asked: true) }
      #expect(try names(url).allSatisfy { !$0.hasSuffix(".sqlite") || url == dataFolder })
    }
    #expect(copier.refusal(for: folder, vault: vault) == nil)
  }

  /// The chosen vault without its `.obsidian`, reached by a link and in another letter case.
  @Test func theChosenVaultIsRefusedByWhatItIsNotByItsPath() throws {
    let vault = try folder("Notes")
    _ = try folder("Notes/inner")
    let link = root.appending(path: "Link")
    try files.createSymbolicLink(at: link, withDestinationURL: vault.appending(path: "inner"))
    #expect(copier.refusal(for: link, vault: nil) == nil)
    #expect(copier.refusal(for: link, vault: vault) == .insideVault)
    let cased = root.appending(path: "nOTES/INNER")
    if files.fileExists(atPath: cased.path) {
      #expect(copier.refusal(for: cased, vault: vault) == .insideVault)
    }
  }

  @Test func aFolderThatCannotBeLookedUpIsRefused() throws {
    let inner = try folder("Closed/inner")
    let closed = root.appending(path: "Closed").path
    try files.setAttributes([.posixPermissions: 0], ofItemAtPath: closed)
    defer { try? files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: closed) }
    #expect(copier.refusal(for: inner, vault: nil) == .cannotCheck)
    // The path resolves here, and only the look inside it is denied (PR #110 round 1).
    let shut = try folder("Shut")
    try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: shut.path)
    #expect(copier.refusal(for: shut, vault: nil) == .cannotCheck)
  }

  // MARK: The export's file

  @Test func anExportIsWrittenWholeAndNeverIntoAVault() throws {
    let file = folder.appending(path: "time.csv")
    try Data("old and longer".utf8).write(to: file)
    try copier.export("new", to: file, vault: nil)
    #expect(files.contents(atPath: file.path) == Data("new".utf8))
    let vault = try folder("Vault")
    _ = try folder("Vault/.obsidian")
    #expect(throws: StoreCopyProblem.insideVault) {
      try copier.export("new", to: vault.appending(path: "time.csv"), vault: nil)
    }
    // A link outside the vault to a note inside it.
    let note = vault.appending(path: "note.md")
    try Data("note".utf8).write(to: note)
    let link = folder.appending(path: "link.csv")
    try files.createSymbolicLink(at: link, withDestinationURL: note)
    #expect(throws: StoreCopyProblem.insideVault) {
      try copier.export("new", to: link, vault: nil)
    }
    #expect(files.contents(atPath: note.path) == Data("note".utf8))
    #expect(try names(vault) == [".obsidian", "note.md"])
  }
}

extension SQLiteStore {
  fileprivate func timeEntriesNow(_ day: LocalDay) throws -> [TimeEntryID] {
    try writer.read { db in
      try TimeRecords.rows(db, TimeRecords.entries, in: day...day, value: TimeRecords.entry)
        .rows.map(\.id)
    }
  }
}
