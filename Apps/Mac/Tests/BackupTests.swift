import Foundation
import MoonShineCore
import MoonShineFixtures
import SQLiteStore
import Synchronization
import Testing

@testable import MoonShineMac

/// A copier that records what it is asked, holds a copy until let go and answers as told; it
/// touches no file.
final class FakeCopier: Sendable {
  struct State {
    var folders: [String] = []
    var asked: [Bool] = []
    var results: [Result<StoreCopyReport, StoreCopyProblem>] = []
    var refusal: StoreCopyProblem?
    var exported: [String] = []
    /// Copies that have returned to the caller.
    var returned = 0
  }

  let state = Mutex(State())
  /// Set: each copy waits for one signal (bounded, so a broken test ends).
  let gate: DispatchSemaphore?
  static let name = StoreCopyName(fileName: "MoonShine-2031-02-03-091503+0200.sqlite")!
  static let done = StoreCopyReport(latest: name, copied: true)

  init(held: Bool = false) { gate = held ? DispatchSemaphore(value: 0) : nil }

  var folders: [String] { state.withLock { $0.folders } }

  var copying: StoreCopying {
    StoreCopying(
      refusal: { [self] _, _ in state.withLock { $0.refusal } },
      copy: { [self] (folder, _, asked) throws(StoreCopyProblem) in
        let result = state.withLock { state in
          state.folders.append(folder.lastPathComponent)
          state.asked.append(asked)
          return state.results.isEmpty ? .success(Self.done) : state.results.removeFirst()
        }
        _ = gate?.wait(timeout: .now() + .seconds(5))
        state.withLock { $0.returned += 1 }
        return try result.get()
      },
      export: { [self] (text, _, _) throws(StoreCopyProblem) in
        if let refusal = state.withLock({ $0.refusal }) { throw refusal }
        state.withLock { $0.exported.append(text) }
      })
  }
}

/// Settings → Backup folder, the hourly look, the status bar's note and the export (BK).
/// Temporary folders and invented entries only.
@MainActor @Suite struct BackupTests {
  let settings = CountingSettings("live")

  /// Returns once the hourly loop's first look has ended. A look still resolving the folder when a
  /// test chooses one finds it, takes the test's first result, and `choose` then looks again: the
  /// race behind #118's one red CI run.
  func model(
    _ copier: FakeCopier?, pause: Duration = .seconds(3_600), held: Duration = .zero
  ) async -> AppModel {
    let vault = VaultFolder(settings: settings)
    let fake = VaultFolderTests.FakeBookmarks()
    let folder = BackupFolder(settings: settings, bookmarks: fake.bookmarks)
    let model = AppModel(
      isTestHost: false, settings: settings, vaultFolder: vault,
      backup: StoreBackup(folder: folder, vault: vault, pause: pause, held: held)
    ) { _ in nil }
    guard let copier else { return model }
    model.backup.start(copier.copying)
    // The loop's task was queued on the main actor before this one, so once this one has run the
    // loop has started its first look; `look` hands back that look while it runs. With no folder
    // chosen, a look started here instead asks the copier nothing.
    await Task {}.value
    await model.backup.look(asked: false)?.value
    return model
  }

  func url(_ name: String) -> URL { FileManager.default.temporaryDirectory.appending(path: name) }

  func waitFor(_ condition: () -> Bool) async {
    for _ in 0..<1_000 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
  }

  @Test func theRowBeforeAFolderAndWithoutLive() async {
    #expect(await BackupLine(model(nil)) == .liveUnavailable)
    let ready = await model(FakeCopier())
    #expect(BackupLine(ready) == .notChosen)
    #expect(!ready.canBackUp)
    ready.select(.demo)
    #expect(BackupLine(ready) == .liveOnly)
    #expect(!ready.canBackUp)
  }

  @Test func choosingAFolderCopiesAtOnce() async {
    let copier = FakeCopier()
    let model = await model(copier)
    await model.backup.choose(url("Copies"))
    #expect(copier.folders == ["Copies"])
    #expect(copier.state.withLock { $0.asked } == [false])
    #expect(settings.backupWrites.map(\.name) == ["Copies"])
    #expect(BackupLine(model) == .last("Copies", FakeCopier.name, nil))
    #expect(model.canBackUp)
    await model.backup.look(asked: true)?.value
    #expect(copier.state.withLock { $0.asked } == [false, true])
  }

  @Test func aRefusedFolderSavesNothingAndTheOneBeforeStays() async {
    let copier = FakeCopier()
    let model = await model(copier)
    await model.backup.choose(url("Copies"))
    copier.state.withLock { $0.refusal = .insideVault }
    await model.backup.choose(url("Notes"))
    #expect(model.backup.refusal == .problem(.insideVault))
    #expect(settings.backupWrites.map(\.name) == ["Copies"])
    #expect(copier.folders == ["Copies"])
    copier.state.withLock { $0.refusal = nil }
    await model.backup.choose(url("Other"))
    #expect(model.backup.refusal == nil)
    #expect(copier.folders == ["Copies", "Other"])
  }

  /// A refused folder leaves the row on the folder in use, and is no status-bar note: nothing
  /// failed (U-8, plan-critic author 1).
  @Test func aRefusalKeepsTheRowAndSaysNothingInTheStatusBar() async {
    let copier = FakeCopier()
    let model = await model(copier)
    await model.backup.choose(url("Copies"))
    copier.state.withLock { $0.refusal = .insideVault }
    await model.backup.choose(url("Notes"))
    #expect(model.backup.refusal == .problem(.insideVault))
    #expect(BackupLine(model) == .last("Copies", FakeCopier.name, nil))
    #expect(!LiveNote.notes(model).contains(.backupUnfinished))
  }

  /// A copy shows as running for the hold at least, with `Back Up Now` off throughout (owner,
  /// 2026-12-22, U-8). Only a lower bound: a shared runner may take longer.
  @Test func aCopyIsShownForTheHoldAtLeast() async {
    let copier = FakeCopier(held: true)
    // The look on choosing finds a recent copy: nothing copied, so no hold there.
    copier.state.withLock {
      $0.results = [.success(StoreCopyReport(latest: FakeCopier.name, copied: false))]
    }
    let model = await model(copier, held: .seconds(2))
    let choosing = Task { await model.backup.choose(url("Copies")) }
    await waitFor { copier.folders.count == 1 }
    copier.gate?.signal()
    await choosing.value
    let started = ContinuousClock.now
    let look = model.backup.look(asked: true)
    await waitFor { copier.folders.count == 2 }
    copier.gate?.signal()
    // The copy has returned; the hold still shows it, with Back Up Now off.
    await waitFor { copier.state.withLock { $0.returned } == 2 }
    #expect(BackupLine(model) == .copying("Copies"))
    #expect(!model.canBackUp)
    await look?.value
    let took = ContinuousClock.now - started
    print("held copy took \(took)")
    #expect(took >= .seconds(2))
    #expect(BackupLine(model) == .last("Copies", FakeCopier.name, nil))
    #expect(model.canBackUp)
  }

  /// A look that copies nothing (the newest copy is recent) holds nothing: the row and Back Up
  /// Now come back at once (U-8 round 1). Bounded only by the hold a broken run would wait.
  @Test func aLookThatCopiesNothingIsNotHeld() async {
    let copier = FakeCopier()
    let recent = StoreCopyReport(latest: FakeCopier.name, copied: false)
    copier.state.withLock { $0.results = [.success(recent), .success(recent)] }
    let model = await model(copier, held: .seconds(30))
    let started = ContinuousClock.now
    await model.backup.choose(url("Copies"))
    await model.backup.look(asked: false)?.value
    let took = ContinuousClock.now - started
    print("unheld looks took \(took)")
    #expect(took < .seconds(30))
    #expect(!model.backup.isCopying)
    #expect(model.canBackUp)
  }

  /// A folder chosen during a copy gets its own right after, and the old copy's result is not
  /// shown for it; `Back Up Now` during a copy starts no second one.
  @Test func aFolderChosenDuringACopyIsCopiedIntoNext() async {
    let copier = FakeCopier(held: true)
    copier.state.withLock { $0.results = [.failure(.noSpace)] }
    let model = await model(copier)
    let first = Task { await model.backup.choose(url("First")) }
    await waitFor { copier.folders == ["First"] }
    #expect(BackupLine(model) == .copying("First"))
    #expect(!model.canBackUp)
    model.backup.look(asked: true)
    let second = Task { await model.backup.choose(url("Second")) }
    await waitFor { model.backup.folder.chosen?.name == "Second" }
    copier.gate?.signal()
    await waitFor { copier.folders.count == 2 }
    #expect(copier.folders == ["First", "Second"])
    #expect(model.backup.problem == nil)
    copier.gate?.signal()
    await first.value
    await second.value
    #expect(copier.folders == ["First", "Second"])
    #expect(BackupLine(model) == .last("Second", FakeCopier.name, nil))
  }

  /// A copy that was not made is said, and tried again at the next look, which clears it.
  @Test func anUnfinishedCopyIsTriedAgainAtTheNextLook() async {
    let copier = FakeCopier()
    copier.state.withLock { $0.results = [.failure(.notAllowed), .failure(.notAllowed)] }
    let model = await model(copier, pause: .milliseconds(50))
    await model.backup.choose(url("Copies"))
    await waitFor { copier.folders.count >= 3 && model.backup.problem == nil }
    #expect(copier.folders.count >= 3)
    #expect(BackupLine(model) == .last("Copies", FakeCopier.name, nil))
  }

  @Test func aProblemReachesTheRowAndTheStatusBar() async {
    let copier = FakeCopier()
    copier.state.withLock { $0.results = [.failure(.damaged)] }
    let model = await model(copier)
    await model.backup.choose(url("Copies"))
    #expect(BackupLine(model) == .problem(.damaged))
    #expect(LiveNote.notes(model).last == .backupUnfinished)
    #expect(model.canBackUp)
  }

  /// A look with nothing due keeps the last copy's note; the next copy replaces it.
  @Test func theNoteStaysUntilTheNextCopy() async {
    let copier = FakeCopier()
    let name = FakeCopier.name
    copier.state.withLock {
      $0.results = [
        .success(StoreCopyReport(latest: name, copied: true, note: .fewerEntries)),
        .success(StoreCopyReport(latest: name, copied: false)),
      ]
    }
    let model = await model(copier)
    await model.backup.choose(url("Copies"))
    await model.backup.look(asked: false)?.value
    #expect(BackupLine(model) == .last("Copies", name, .fewerEntries))
    await model.backup.look(asked: true)?.value
    #expect(BackupLine(model) == .last("Copies", name, nil))
  }

  /// The real copier and a real bookmark on temporary folders; the folder then goes to a Trash.
  @Test func aRealCopyIsMadeAndAFolderInTheTrashIsMissing() async throws {
    let files = FileManager.default
    let root = url("backup-\(UUID().uuidString)")
    defer { try? files.removeItem(at: root) }
    let (data, copies) = (root.appending(path: "Data"), root.appending(path: "Copies"))
    let trash = root.appending(path: ".Trash")
    for folder in [data, copies, trash] {
      try files.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    let store = try SQLiteStore(path: data.appending(path: "MoonShine.sqlite").path)
    defer { try? store.close() }
    let vault = VaultFolder(settings: settings)
    let backup = StoreBackup(folder: BackupFolder(settings: settings), vault: vault, held: .zero)
    backup.start(.live(StoreCopier(store: store, dataFolder: data)))
    await backup.choose(copies)
    let made = try files.contentsOfDirectory(atPath: copies.path)
    #expect(made.count == 1 && made.first == backup.latest?.fileName)
    try files.moveItem(at: copies, to: trash.appending(path: "Copies"))
    await backup.look(asked: true)?.value
    #expect(backup.problem == .folderMissing)
    #expect(try files.contentsOfDirectory(atPath: trash.path + "/Copies") == made)
  }

  @Test func demoAndTheTestHostHaveNoCopier() async throws {
    let demo = AppModel()
    await demo.load()
    #expect(demo.backup.copying == nil && demo.liveStore == nil && !demo.canBackUp)
  }

  @Test func theFolderIsStoredUnderItsOwnKey() throws {
    try #require(AppModel.isTestHost)
    let bookmark = StoredBookmark(data: Data([1]), name: "Copies", savedAt: DemoEnvironment.now)
    let storage = RecordingStorage()
    let host = StandardSettings(storage: storage, names: .english)
    host.setBackupBookmark(bookmark)
    #expect(host.backupBookmark == nil)
    #expect(storage.reads.isEmpty && storage.writes.isEmpty)
    let app = StandardSettings(storage: storage, isTestHost: false, names: .english)
    app.setBackupBookmark(bookmark)
    #expect(app.backupBookmark == bookmark)
    #expect(storage.writes == ["backupBookmark"])
  }

  // MARK: The export

  let day = LocalDay(year: 2031, month: 2, day: 3)!

  func store(_ count: Int) async throws -> EntriesFailingStore {
    let store = EntriesFailingStore()
    let entries = try (0..<count).map { _ in
      Identified(
        try TimeEntry.validated(
          day: day, clock: nil, minutes: 20, subject: .lifeOps(.food), source: .dictation))
    }
    try await store.apply(TimeChange(insertedEntries: entries), at: DemoEnvironment.now)
    return store
  }

  func export(
    _ store: any Store, _ copier: FakeCopier, days: ClosedRange<LocalDay>? = nil
  ) async -> TimeEntryExport.Outcome {
    await TimeEntryExport.export(
      store, copier.copying, days: days ?? TimeEntryExport.allDays, to: url("time.csv"), vault: nil)
  }

  @Test func theExportCountsWhatItWroteAndWhatItCouldNotRead() async throws {
    let (store, copier) = (try await store(2), FakeCopier())
    #expect(await export(store, copier) == .exported(2, unreadable: 0, named: true))
    store.setUnreadableRow(true)
    #expect(await export(store, copier) == .exported(2, unreadable: 1, named: true))
    store.setNamesFailing(true)
    #expect(await export(store, copier) == .exported(2, unreadable: 1, named: false))
    let texts = copier.state.withLock { $0.exported }
    #expect(texts.count == 3)
    #expect(texts.allSatisfy { $0.components(separatedBy: "2031-02-03,").count == 3 })
  }

  @Test func nothingIsWrittenWithoutEntriesOrWhereItMayNotGo() async throws {
    let (store, copier) = (try await store(1), FakeCopier())
    let next = try #require(day.adding(days: 1))
    #expect(await export(store, copier, days: next...next) == .empty(unreadable: 0))
    copier.state.withLock { $0.refusal = .insideVault }
    #expect(await export(store, copier) == .refused(.insideVault))
    store.setFailing(true)
    #expect(await export(store, copier) == .entriesUnreadable)
    #expect(copier.state.withLock { $0.exported }.isEmpty)
  }

  @Test func theMessagesNameWhatIsMissing() {
    let message = TimeEntryExport.message
    #expect(message(.exported(1, unreadable: 0, named: true)) == "1 entry exported.")
    #expect(
      message(.exported(4, unreadable: 2, named: false))
        == "4 entries exported. Names can't be read, so the file has ids. "
        + "2 stored entries can't be read and are not in the file.")
    #expect(message(.empty(unreadable: 0)) == "No entries in these dates.")
    #expect(
      message(.refused(.insideVault)) == "This folder is inside an Obsidian vault — choose another")
    // Never the backup's "tries again in an hour".
    #expect(
      message(.refused(.unfinished)) == "The file couldn't be written — nothing was exported")
  }

  /// Only unreadable entries: no file, and no word of one (owner, PR #110 round 1).
  @Test func onlyUnreadableEntriesSayThatNothingWasExported() throws {
    let english = [1, 2, 5].map { TimeEntryExport.message(.empty(unreadable: $0)) }
    #expect(
      english == [
        "1 stored entry in these dates can't be read — nothing was exported",
        "2 stored entries in these dates can't be read — nothing was exported",
        "5 stored entries in these dates can't be read — nothing was exported",
      ])
    let path = try #require(Bundle.main.path(forResource: "ru", ofType: "lproj"))
    let ru = try #require(Bundle(path: path))
    let key = "%lld stored entries in these dates can't be read — nothing was exported"
    let russian = [1, 2, 5].map {
      String(
        format: ru.localizedString(forKey: key, value: nil, table: nil),
        locale: Locale(identifier: "ru"), $0)
    }
    #expect(
      russian == [
        "1 сохранённая запись за эти даты не читается — ничего не экспортировано",
        "2 сохранённые записи за эти даты не читаются — ничего не экспортировано",
        "5 сохранённых записей за эти даты не читаются — ничего не экспортировано",
      ])
  }

  @Test func theRangeStartsWithTheYearAndTakesDatesEitherWay() throws {
    let calendar = TodayFormat.calendar(.gmt)
    let now = try #require(
      calendar.date(from: DateComponents(year: 2031, month: 2, day: 3, hour: 12)))
    let range = TimeEntryExport.Range(now: now, calendar: calendar)
    let first = try #require(LocalDay(year: 2031, month: 1, day: 1))
    #expect(range.days(in: .gmt) == first...day)
    swap(&range.from, &range.to)
    #expect(range.days(in: .gmt) == first...day)
    range.isAll = true
    #expect(range.days(in: .gmt) == TimeEntryExport.allDays)
  }
}
