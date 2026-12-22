import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// aTimeLogger's exports in the app (AT): the folder's bookmark, the Settings row, its reasons and
/// the status bar's note. Folders are temporary and empty; no export is read.
@MainActor @Suite struct TimeLogExportsTests {
  static let chosenAt = Date(timeIntervalSince1970: 1_790_000_000)
  static let bookmark = StoredBookmark(data: Data([1]), name: "Exports", savedAt: chosenAt)
  static let later = WorkbookFileTests.run(startedAt: chosenAt.addingTimeInterval(60))

  static func line(
    _ status: TimeLogStatus?, source: AppModel.Source = .live,
    chosen: StoredBookmark? = bookmark, run: ImportRun? = later, importStartedAt: Date? = nil
  ) -> TimeLogLine {
    TimeLogLine(
      source: source, chosen: chosen, status: status, lastImport: run,
      importStartedAt: importStartedAt)
  }

  /// As the workbook's row (U-8, after #113): Reading… while the import the choice asked for
  /// runs, "Not read yet" while one that started before it runs or none does.
  @Test func theFolderIsReadingOnlyInAnImportAfterTheChoice() {
    let before = WorkbookFileTests.run(startedAt: Self.chosenAt.addingTimeInterval(-60))
    let after = Self.chosenAt.addingTimeInterval(1)
    #expect(Self.line(nil, run: before, importStartedAt: after) == .reading)
    #expect(
      Self.line(nil, run: before, importStartedAt: Self.chosenAt.addingTimeInterval(-1))
        == .notReadYet)
    #expect(Self.line(nil, run: before) == .notReadYet)
    #expect(
      Self.line(.stored(Self.counts { _ in }), importStartedAt: after)
        == .folder("Exports", removed: 0))
    #expect(Self.line(nil, source: .demo, importStartedAt: after) == .notReadInDemo)
  }

  static func counts(_ change: (inout TimeLogStoreCounts) -> Void) -> TimeLogStoreCounts {
    var counts = TimeLogStoreCounts()
    counts.exports = 1
    change(&counts)
    return counts
  }

  @Test func aChosenFolderIsKeptByItsNameOnly() throws {
    let root = FileManager.default.temporaryDirectory
      .appending(path: "Exports-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let settings = CountingSettings("live")
    let exports = TimeLogExports(
      settings: settings, bookmarks: VaultFolderTests.FakeBookmarks().bookmarks)
    try exports.choose(root)
    #expect(settings.timeLogWrites.count == 1)
    #expect(exports.chosen?.name == root.lastPathComponent)
    #expect(settings.workbookWrites.isEmpty && settings.vaultWrites.isEmpty)
  }

  @Test func theRowStates() {
    #expect(Self.line(.stored(Self.counts { _ in }), source: .demo) == .notReadInDemo)
    #expect(Self.line(.unavailable(.notChosen), chosen: nil) == .notChosen)
    #expect(Self.line(nil) == .notReadYet)
    #expect(Self.line(.notStored, run: nil) == .notReadYet)
    #expect(Self.line(.stored(Self.counts { _ in })) == .folder("Exports", removed: 0))
    // D3: the removed count stays on the row after a read that removed entries, and the next
    // read's count replaces it (owner, PR #113 round 1: fix b).
    #expect(Self.line(.stored(Self.counts { $0.removed = 3 })) == .folder("Exports", removed: 3))
    #expect(Self.line(.stored(Self.counts { $0.removed = 0 })) == .folder("Exports", removed: 0))
  }

  @Test func eachStatusHasItsReason() {
    let table: [(TimeLogStatus, TimeLogReason?)] = [
      (.unavailable(.notChosen), nil),
      (.unavailable(.mappingMissing), .mappingMissing),
      (.unavailable(.mappingInvalid), .mappingInvalid),
      (.unavailable(.folderMissing), .folderMissing),
      (.unavailable(.folderUnreadable), .unreadable),
      (.unavailable(.permissionDenied), .permissionDenied),
      (.notStored, .notStored),
      (.stored(TimeLogStoreCounts()), .noExport),
      (.stored(Self.counts { $0.notRead = 1 }), .someNotRead),
      (.stored(Self.counts { $0.leftAlone = 1 }), .leftAlone),
      (.stored(Self.counts { $0.unknownLineDays = 1 }), .unknownLine),
      (.stored(Self.counts { $0.problemDays = 1 }), .problemDays),
      (.stored(Self.counts { $0.removed = 4 }), nil),
    ]
    for (status, reason) in table {
      #expect(TimeLogReason(status) == reason, "\(status)")
    }
  }

  /// PR #113 round 1: with several reasons at once, the first in `design/copy.md`'s order wins.
  @Test func theFirstReasonThatAppliesWins() {
    var counts = Self.counts {
      $0.notRead = 1
      $0.leftAlone = 1
      $0.unknownLineDays = 1
      $0.problemDays = 1
    }
    #expect(TimeLogReason(.stored(counts)) == .someNotRead)
    counts.notRead = 0
    #expect(TimeLogReason(.stored(counts)) == .leftAlone)
    counts.leftAlone = 0
    #expect(TimeLogReason(.stored(counts)) == .unknownLine)
    counts.unknownLineDays = 0
    #expect(TimeLogReason(.stored(counts)) == .problemDays)
  }

  /// The status bar says the row's reason after the workbook's, and nothing for a clean read.
  @Test func theStatusBarSaysTheReasonAfterTheWorkbooks() {
    let notes = LiveNote.notes(
      source: .live, workspace: nil, vault: .folder("Vault"), omniFocusNote: nil,
      mapping: .groups([]), workbook: .reason(.fileMissing),
      timeLog: Self.line(.stored(Self.counts { $0.notRead = 2 })),
      loggedTimeUnreadable: false, backup: .notChosen)
    let workbook = notes.firstIndex(of: .workbook(.fileMissing))
    let timeLog = notes.firstIndex(of: .timeLog(.someNotRead))
    #expect(workbook != nil && timeLog != nil && workbook! < timeLog!)
    let clean = LiveNote.notes(
      source: .live, workspace: nil, vault: .folder("Vault"), omniFocusNote: nil,
      mapping: .groups([]), workbook: .notChosen,
      timeLog: Self.line(.stored(Self.counts { _ in })), loggedTimeUnreadable: false,
      backup: .notChosen)
    #expect(!clean.contains { if case .timeLog = $0 { true } else { false } })
  }

  @Test func theBookmarkIsStoredUnderItsOwnKey() throws {
    try #require(AppModel.isTestHost)
    let storage = RecordingStorage()
    let host = StandardSettings(storage: storage, names: .english)
    #expect(host.timeLogBookmark == nil)
    host.setTimeLogBookmark(Self.bookmark)
    #expect(storage.reads.isEmpty && storage.writes.isEmpty)
    let app = StandardSettings(storage: storage, isTestHost: false, names: .english)
    app.setTimeLogBookmark(Self.bookmark)
    #expect(app.timeLogBookmark == Self.bookmark)
    #expect(storage.writes == ["timeLogBookmark"])
  }
}
