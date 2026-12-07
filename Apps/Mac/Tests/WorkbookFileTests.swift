import Foundation
import MoonShineCore
import MoonShineFixtures
import OmniFocusAdapter
import Testing
import UniformTypeIdentifiers

@testable import MoonShineMac

/// The tracked fixture, read from the checkout (CLAUDE.md rule 5).
private let trackedSnapshot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")

/// A workbook that reads as one fixed input; its stamps are never taken, so every step reads.
private struct FixedWorkbook: TimeSource {
  let input: WorkbookInput

  func stamps() async -> WorkbookStamps { WorkbookStamps(workbook: nil, mapping: nil) }
  func read() async -> WorkbookInput { input }
}

/// The hours workbook in the app (X4b): the bookmark, the source, the Settings row and the
/// wiring. Every file is a temporary one with invented bytes; no workbook is ever opened.
@MainActor @Suite struct WorkbookFileTests {
  /// Temporary folders, removed when the test ends.
  final class Folders {
    private var made: [URL] = []

    /// A folder holding `Hours.xlsx` (invented bytes) and, when asked, `excel-mapping.yaml`.
    func make(mapping: Bool = false) throws -> (folder: URL, file: URL) {
      let root = FileManager.default.temporaryDirectory
        .appending(path: "workbook-\(UUID().uuidString)", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      made.append(root)
      let file = root.appending(path: "Hours.xlsx")
      try Data("not a workbook".utf8).write(to: file)
      if mapping {
        try Data("invented: true\n".utf8).write(to: root.appending(path: "excel-mapping.yaml"))
      }
      return (root, file)
    }

    deinit {
      for root in made { try? FileManager.default.removeItem(at: root) }
    }
  }

  let folders = Folders()
  static let chosenAt = Date(timeIntervalSince1970: 1_790_000_000)

  // MARK: The bookmark

  @Test func aChosenFileIsKeptByItsNameOnly() throws {
    let settings = CountingSettings("live")
    let file = WorkbookFile(
      settings: settings, bookmarks: VaultFolderTests.FakeBookmarks().bookmarks)
    try file.choose(folders.make().file)
    #expect(settings.workbookWrites.count == 1)
    #expect(file.chosen?.name == "Hours.xlsx")
    #expect(settings.vaultWrites.isEmpty)
  }

  @Test func aFileThatCannotBeKeptSavesNothingAndTheRowSaysSo() throws {
    let settings = CountingSettings("live")
    let fake = VaultFolderTests.FakeBookmarks()
    fake.makeFails = true
    let file = WorkbookFile(settings: settings, bookmarks: fake.bookmarks)
    let model = AppModel(isTestHost: false, settings: settings, workbookFile: file) { _ in nil }
    model.chooseWorkbook(try folders.make().file)
    #expect(model.workbookRefused)
    #expect(settings.workbookWrites.isEmpty)
    #expect(file.chosen == nil)
    fake.makeFails = false
    model.chooseWorkbook(try folders.make().file)
    #expect(!model.workbookRefused)
    #expect(settings.workbookWrites.count == 1)
  }

  @Test func theBookmarkResolves() async throws {
    let settings = CountingSettings("live")
    let fake = VaultFolderTests.FakeBookmarks()
    let file = WorkbookFile(settings: settings, bookmarks: fake.bookmarks, now: { Self.chosenAt })
    #expect(await file.resolve() == .notChosen)
    let chosen = try folders.make().file
    try file.choose(chosen)
    #expect(await file.resolve() == .file(URL(filePath: chosen.path(percentEncoded: false))))
    fake.stale = true
    _ = await file.resolve()
    #expect(settings.workbookWrites.count == 2)
    #expect(settings.workbookWrites.last?.savedAt == Self.chosenAt)
    fake.fails = true
    #expect(await file.resolve() == .unreadable)
  }

  /// The real security-scoped bookmark of a temporary file, made and resolved in the test host.
  @Test func aRealBookmarkOfATemporaryFileResolves() async throws {
    let chosen = try folders.make().file
    let file = WorkbookFile(settings: CountingSettings("live"))
    try file.choose(chosen)
    guard case .file(let url) = await file.resolve() else {
      Issue.record("not resolved")
      return
    }
    #expect(url.lastPathComponent == "Hours.xlsx")
  }

  @Test func thePickerOffersXlsxByItsExtension() {
    #expect(WorkbookFile.contentTypes.map(\.preferredFilenameExtension) == ["xlsx"])
  }

  // MARK: The source

  @Test func noBookmarkIsNotChosenAndHasNoStamps() async {
    let source = BookmarkedWorkbook(
      file: WorkbookFile(settings: CountingSettings("live")),
      mappingFile: URL(filePath: "/nonexistent/excel-mapping.yaml"))
    #expect(await source.read() == .unavailable(.notChosen))
    #expect(await source.stamps() == WorkbookStamps(workbook: nil, mapping: nil))
  }

  @Test func aBookmarkThatDoesNotResolveIsAFileNotFound() async throws {
    let fake = VaultFolderTests.FakeBookmarks()
    let file = WorkbookFile(settings: CountingSettings("live"), bookmarks: fake.bookmarks)
    let made = try folders.make(mapping: true)
    try file.choose(made.file)
    fake.fails = true
    let source = BookmarkedWorkbook(
      file: file, mappingFile: made.folder.appending(path: "excel-mapping.yaml"))
    #expect(await source.read() == .unavailable(.workbook(.fileMissing)))
  }

  /// The chosen file is read with the data folder's mapping file: absent here, so nothing opens
  /// the workbook; with both files, both stamps are taken.
  @Test func aChosenFileReadsThroughTheMappingFile() async throws {
    let file = WorkbookFile(
      settings: CountingSettings("live"), bookmarks: VaultFolderTests.FakeBookmarks().bookmarks)
    let bare = try folders.make()
    try file.choose(bare.file)
    let missing = BookmarkedWorkbook(
      file: file, mappingFile: bare.folder.appending(path: "excel-mapping.yaml"))
    #expect(await missing.read() == .unavailable(.mappingMissing))
    let stamps = await missing.stamps()
    #expect(stamps.workbook != nil)
    #expect(stamps.mapping == nil)

    let full = try folders.make(mapping: true)
    try file.choose(full.file)
    let both = await BookmarkedWorkbook(
      file: file, mappingFile: full.folder.appending(path: "excel-mapping.yaml")
    ).stamps()
    #expect(both.workbook != nil && both.mapping != nil)
  }

  // MARK: The wiring

  /// Live's environment carries the source, with the data folder's mapping file; Demo has none.
  @Test func liveCarriesAWorkbookAndDemoNone() async throws {
    let folder = URL(filePath: "/invented/MoonShine", directoryHint: .isDirectory)
    let source = AppEnvironment.liveWorkbook(
      WorkbookFile(settings: CountingSettings("live")), folder: folder)
    let bookmarked = try #require(source as? BookmarkedWorkbook)
    #expect(bookmarked.mappingFile == folder.appending(path: "excel-mapping.yaml"))
    let demo = try AppEnvironment.demo(snapshot: trackedSnapshot)
    #expect(await demo.coordinator.service.workbook == nil)
  }

  /// The status of the step after a committed import reaches the model, the row and the bar.
  @Test func theStepsStatusReachesTheRowAndTheStatusBar() async {
    let settings = CountingSettings("live")
    let file = WorkbookFile(
      settings: settings, bookmarks: VaultFolderTests.FakeBookmarks().bookmarks,
      now: { .distantPast })
    try? file.choose(URL(filePath: "/invented/Hours.xlsx"))
    let environment = AppEnvironment.make(
      tasks: SnapshotFileTaskProvider(url: trackedSnapshot), notes: DemoVault(),
      store: InMemoryStore(timeZone: DemoVault.calendar.timeZone),
      importer: Importer(metaTagGroups: DemoMapping.metaTagGroups),
      vaultTimeZone: { DemoVault.calendar.timeZone },
      workbook: FixedWorkbook(input: .unavailable(.mappingMissing)),
      mapping: .groups(DemoMapping.metaTagGroups), clock: DemoEnvironment.clock,
      source: DemoSignals())
    let model = AppModel(isTestHost: false, settings: settings, workbookFile: file) {
      $0 == .live ? environment : nil
    }
    await model.load()
    await waitUntil { model.workbookStatus != nil }
    #expect(model.workbookStatus == .unavailable(.mappingMissing))
    #expect(WorkbookLine(model) == .reason(.mappingMissing))
    #expect(LiveNote.notes(model).contains(.workbook(.mappingMissing)))
  }

  // MARK: The Settings row

  static let bookmark = StoredBookmark(data: Data([1]), name: "Hours.xlsx", savedAt: chosenAt)

  static func run(startedAt: Date) -> ImportRun {
    ImportRun(
      trigger: .manual, startedAt: startedAt, finishedAt: startedAt.addingTimeInterval(4),
      waited: nil, duration: .seconds(4), providerHeld: nil,
      outcome: .committed(
        ImportCounts(lines: 1, notes: 1, artifacts: 0, projects: 0, tasks: 0, tags: 0)))
  }

  static let later = run(startedAt: chosenAt.addingTimeInterval(60))

  static func line(
    _ status: WorkbookStatus?, source: AppModel.Source = .live,
    chosen: StoredBookmark? = bookmark, run: ImportRun? = later
  ) -> WorkbookLine {
    WorkbookLine(source: source, chosen: chosen, status: status, lastImport: run)
  }

  @Test func theRowStates() {
    var leftAlone = WorkbookStoreCounts()
    leftAlone.leftAlone = [CalendarMonth(year: 2026, month: 1)!]
    #expect(Self.line(.stored(WorkbookStoreCounts()), source: .demo) == .notReadInDemo)
    #expect(Self.line(.unavailable(.notChosen), chosen: nil) == .notChosen)
    #expect(Self.line(nil) == .notReadYet)
    #expect(Self.line(.unavailable(.notChosen)) == .notReadYet)
    #expect(Self.line(.stored(WorkbookStoreCounts())) == .file("Hours.xlsx"))
    #expect(Self.line(.stored(leftAlone)) == .reason(.leftAlone))
    #expect(Self.line(.notStored) == .reason(.notStored))
    #expect(Self.line(.unavailable(.mappingInvalid)) == .reason(.mappingInvalid))
  }

  /// A file chosen while an import ran: that import read the old file, or none.
  @Test func aChoiceDuringAnImportIsNotReadYet() {
    let started = Self.run(startedAt: Self.chosenAt.addingTimeInterval(-1))
    #expect(Self.line(.notStored, run: started) == .notReadYet)
    #expect(Self.line(.notStored, run: nil) == .notReadYet)
  }

  @Test func eachStatusHasItsReason() {
    let table: [(WorkbookStatus, WorkbookReason?)] = [
      (.unavailable(.notChosen), nil),
      (.unavailable(.mappingMissing), .mappingMissing),
      (.unavailable(.mappingInvalid), .mappingInvalid),
      (.unavailable(.workbook(.fileMissing)), .fileMissing),
      (.unavailable(.workbook(.permissionDenied)), .permissionDenied),
      (.unavailable(.workbook(.notDownloaded)), .notDownloaded),
      (.unavailable(.workbook(.fileTooLarge)), .tooLarge),
      (.unavailable(.workbook(.fileUnreadable)), .unreadable),
      (.unavailable(.workbook(.workbookInvalid)), .unreadable),
      (.notStored, .notStored),
      (.stored(WorkbookStoreCounts()), nil),
    ]
    for (status, reason) in table {
      #expect(WorkbookReason(status) == reason, "\(status)")
    }
  }

  // MARK: The setting

  /// Stored as one value under its own key; never read or written in a test host.
  @Test func theBookmarkIsStoredUnderItsOwnKey() throws {
    try #require(AppModel.isTestHost)
    let storage = RecordingStorage()
    let host = StandardSettings(storage: storage)
    #expect(host.workbookBookmark == nil)
    host.setWorkbookBookmark(Self.bookmark)
    #expect(storage.reads.isEmpty && storage.writes.isEmpty)
    let app = StandardSettings(storage: storage, isTestHost: false)
    app.setWorkbookBookmark(Self.bookmark)
    #expect(app.workbookBookmark == Self.bookmark)
    #expect(storage.writes == ["workbookBookmark"])
  }
}
