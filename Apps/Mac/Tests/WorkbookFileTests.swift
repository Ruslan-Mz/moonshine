import Foundation
import MoonShineCore
import MoonShineFixtures
import ObsidianAdapter
import OmniFocusAdapter
import Synchronization
import Testing
import UniformTypeIdentifiers

@testable import MoonShineMac

/// The tracked fixture, read from the checkout (CLAUDE.md rule 5).
private let trackedSnapshot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")

/// The invented workbook mapping file (X3), tracked in the checkout.
private let trackedMapping = trackedSnapshot.deletingLastPathComponent()
  .appendingPathComponent("workbook/mapping.yaml")

/// A workbook whose reads wait until the test releases them; it has no stamps, so every pass
/// reads, and it reads as a missing mapping file.
private actor HeldWorkbook: TimeSource {
  private var released = false
  private var waiting: [CheckedContinuation<Void, Never>] = []

  func stamps() -> WorkbookStamps { WorkbookStamps(workbook: nil, mapping: nil) }

  func read() async -> WorkbookInput {
    if !released { await withCheckedContinuation { waiting.append($0) } }
    return .unavailable(.mappingMissing)
  }

  func release() {
    released = true
    for continuation in waiting { continuation.resume() }
    waiting = []
  }
}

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

    /// A folder holding `Hours.xlsx` (invented bytes) and, when asked, `excel-mapping.yaml`, a
    /// copy of the tracked invented mapping.
    func make(mapping: Bool = false) throws -> (folder: URL, file: URL) {
      let root = FileManager.default.temporaryDirectory
        .appending(path: "workbook-\(UUID().uuidString)", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      made.append(root)
      let file = root.appending(path: "Hours.xlsx")
      try Data("not a workbook".utf8).write(to: file)
      if mapping {
        try FileManager.default.copyItem(
          at: trackedMapping, to: root.appending(path: "excel-mapping.yaml"))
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
    // The clock moves on after the choice, so a remade bookmark that took the time now fails.
    let times = Times(Self.chosenAt)
    let file = WorkbookFile(settings: settings, bookmarks: fake.bookmarks, now: times.next)
    #expect(await file.resolve() == .notChosen)
    let chosen = try folders.make().file
    try file.choose(chosen)
    let resolved = URL(filePath: chosen.path(percentEncoded: false))
    #expect(await file.resolve() == .file(resolved))
    fake.stale = true
    #expect(await file.resolve() == .file(resolved))
    #expect(settings.workbookWrites.count == 2)
    #expect(settings.workbookWrites.last?.savedAt == Self.chosenAt)
    fake.fails = true
    #expect(await file.resolve() == .unreadable)
  }

  /// A stale bookmark that cannot be made again still reads the file, and keeps the stored one.
  @Test func aStaleBookmarkThatCannotBeMadeAgainStillReadsTheFile() async throws {
    let settings = CountingSettings("live")
    let fake = VaultFolderTests.FakeBookmarks()
    let file = WorkbookFile(settings: settings, bookmarks: fake.bookmarks)
    let chosen = try folders.make().file
    try file.choose(chosen)
    fake.stale = true
    fake.makeFails = true
    #expect(await file.resolve() == .file(URL(filePath: chosen.path(percentEncoded: false))))
    #expect(settings.workbookWrites.count == 1)
  }

  /// Compare-and-set: a choice that lands while a stale bookmark is made again wins.
  @Test func aRefreshNeverOverwritesANewerChoice() async throws {
    let settings = CountingSettings("live")
    let fake = VaultFolderTests.FakeBookmarks()
    let file = WorkbookFile(settings: settings, bookmarks: fake.bookmarks)
    try file.choose(folders.make().file)
    let newer = try folders.make().file
    fake.stale = true
    fake.duringMake = { try? file.choose(newer) }
    _ = await file.resolve()
    #expect(settings.workbookWrites.count == 2)
    #expect(settings.workbookWrites.last?.data == Data(newer.path(percentEncoded: false).utf8))
    #expect(file.chosen?.data == Data(newer.path(percentEncoded: false).utf8))
  }

  /// Resolving runs off the main actor, so a slow file never blocks the window, as the vault's.
  @Test func resolvingNeverBlocksTheMainActor() async throws {
    let fake = VaultFolderTests.FakeBookmarks()
    let file = WorkbookFile(settings: CountingSettings("live"), bookmarks: fake.bookmarks)
    try file.choose(folders.make().file)
    let mainRan = DispatchSemaphore(value: 0)
    let mainWasFree = Mutex(false)
    fake.whileResolving = {
      let ran = mainRan.wait(timeout: .now() + .seconds(5)) == .success
      mainWasFree.withLock { $0 = ran }
    }
    Task { @MainActor in mainRan.signal() }
    _ = await file.resolve()
    #expect(mainWasFree.withLock { $0 })
  }

  /// Choosing a file in Live imports at once, as ⌘R; in Demo it imports nothing.
  @Test func choosingAFileInLiveImportsAtOnceAndInDemoDoesNot() async throws {
    let chosen = try folders.make().file
    let settings = CountingSettings("live")
    let live = AppModel(
      isTestHost: false, settings: settings,
      workbookFile: WorkbookFile(
        settings: settings, bookmarks: VaultFolderTests.FakeBookmarks().bookmarks)
    ) { $0 == .live ? Self.environment(nil) : nil }
    await live.load()
    let before = live.importOutcomes
    live.chooseWorkbook(chosen)
    await waitUntil { live.importOutcomes == before + 1 }
    #expect(live.importOutcomes == before + 1)

    let demo = AppModel(
      isTestHost: true, settings: NoSettings(names: .english),
      workbookFile: WorkbookFile(
        settings: CountingSettings(nil), bookmarks: VaultFolderTests.FakeBookmarks().bookmarks)
    ) { $0 == .demo ? try? AppEnvironment.demo(snapshot: trackedSnapshot) : nil }
    await demo.load()
    let demoBefore = demo.importOutcomes
    demo.chooseWorkbook(chosen)
    try await Task.sleep(for: .milliseconds(300))
    #expect(demo.importOutcomes == demoBefore)
  }

  /// One time per call: the first, then each a minute later.
  final class Times: @unchecked Sendable {
    private var current: Date

    init(_ first: Date) { current = first }

    func next() -> Date {
      defer { current = current.addingTimeInterval(60) }
      return current
    }
  }

  /// A Live-like environment over the tracked snapshot and Demo's vault.
  static func environment(
    _ workbook: (any TimeSource)?,
    tasks: any TaskProvider = SnapshotFileTaskProvider(url: trackedSnapshot),
    store: any Store & CaptureStore = InMemoryStore(timeZone: DemoVault.calendar.timeZone),
    source: any ChangeSignalSource = DemoSignals()
  ) -> AppEnvironment {
    AppEnvironment.make(
      tasks: tasks, notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: DemoMapping.metaTagGroups),
      vaultTimeZone: { DemoVault.calendar.timeZone }, workbook: workbook, workbookMapping: nil,
      timeLog: nil, timeLogMapping: nil, mapping: .groups(DemoMapping.metaTagGroups),
      clock: DemoEnvironment.clock,
      source: source)
  }

  /// A store holding one committed launch import of the tracked snapshot.
  static func storeWithAnImport() async throws -> InMemoryStore {
    let store = InMemoryStore(timeZone: DemoVault.calendar.timeZone)
    try await AppEnvironment.demo(snapshot: trackedSnapshot, store: store).coordinator.service
      .run(ImportRequest(trigger: .launch))
    return store
  }

  /// A Live model with the workbook chosen, over `environment`.
  static func model(_ environment: AppEnvironment) throws -> AppModel {
    let settings = CountingSettings("live")
    let file = WorkbookFile(
      settings: settings, bookmarks: VaultFolderTests.FakeBookmarks().bookmarks,
      now: { .distantPast })
    try file.choose(URL(filePath: "/invented/Hours.xlsx"))
    return AppModel(isTestHost: false, settings: settings, workbookFile: file) {
      $0 == .live ? environment : nil
    }
  }

  /// U-17: with OmniFocus not running, the launch reads the workbook alone, on the stored lines.
  /// The row, the status bar and the copied week say what was read, and the import stays the
  /// last one. Once OmniFocus runs, a commit hides the hours' own freshness again (PR #141
  /// round 1).
  @Test func withOmniFocusNotRunningTheWorkbookIsReadAlone() async throws {
    let store = try await Self.storeWithAnImport()
    let committed = try await store.lastCommittedImport()
    let source = PushSource()
    source.send(.omniFocus(.notRunning))
    let model = try Self.model(
      Self.environment(
        FixedWorkbook(input: .unavailable(.mappingMissing)), store: store, source: source))
    model.start()
    await waitUntil { model.hoursOutcomes == 1 }
    #expect(model.importOutcomes == 0)
    #expect(model.lastImport == committed)
    #expect(model.hoursPass?.committed == false)
    #expect(model.workbookStatus == .unavailable(.mappingMissing))
    #expect(WorkbookLine(model) == .reason(.mappingMissing))
    #expect(model.freshness() != nil)
    // Its one source was not read, so the hours were not updated (PR #141 round 1).
    #expect(model.hoursUpdated == nil)
    #expect(model.hoursFreshness() == nil)
    #expect(!model.isReadingHours)
    #expect(LiveNote.notes(model) == [.notRunning, .workbook(.mappingMissing)])
    #expect(WeekHoursText.reads(model) == [.workbook(.mappingMissing, until: nil)])

    source.send(.omniFocus(.background))
    await waitUntil { model.omniFocusState == .background }
    model.refresh()
    await waitUntil { model.importOutcomes == 1 }
    #expect(model.hoursPass?.committed == true)
    #expect(model.hoursFreshness() == nil)
  }

  /// October 2026, Demo's month: `minutes` of Scales on the 1st, under the Violin line.
  static func scales(_ minutes: Int) throws -> WorkbookInput {
    let october = try #require(CalendarMonth(year: 2026, month: 10))
    let mapping = try WorkbookMapping.validated(
      markers: WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: ["SIGNALS"]),
      versions: [
        WorkbookMappingVersion(
          from: october, groups: [WorkbookGroupRule(group: "🎻 Music", target: .line("violin"))],
          items: [])
      ])
    return .read(
      mapping: mapping,
      snapshot: .read([
        WorkbookMonth(
          month: october,
          read: .success([
            WorkbookRow(number: 1, label: "🎻 Music", days: [:]),
            WorkbookRow(number: 2, label: "  Scales", days: [1: .minutes(minutes)]),
          ]))
      ]))
  }

  /// The workbook's entries of 1 October that the shown overview holds, in minutes.
  static func shownOctoberFirst(_ model: AppModel) -> [Int] {
    guard case .loaded(let overview) = model.state else { return [] }
    return overview.logged.entries
      .filter { $0.source == .excel && $0.day == LocalDay(year: 2026, month: 10, day: 1) }
      .map(\.minutes)
  }

  /// PR #141 round 1: hours stored by a pass without a commit reach the screen, with OmniFocus
  /// not running and after an import that did not commit. OmniFocus' state comes only once the
  /// stored workspace is shown, so the pass stores after that first read.
  @Test func hoursStoredWithoutACommitAreShown() async throws {
    for refused in [false, true] {
      let store = try await Self.storeWithAnImport()
      let input = try Self.scales(53)
      let source = PushSource()
      let environment =
        refused
        ? Self.environment(
          FixedWorkbook(input: input), tasks: RefusedTasks(error: .unreadable), store: store,
          source: source)
        : Self.environment(FixedWorkbook(input: input), store: store, source: source)
      let model = try Self.model(environment)
      model.start()
      await waitUntil {
        if case .loaded = model.state { true } else { false }
      }
      #expect(!Self.shownOctoberFirst(model).contains(53))
      source.send(.omniFocus(refused ? .background : .notRunning))
      await waitUntil { Self.shownOctoberFirst(model).contains(53) }
      #expect(Self.shownOctoberFirst(model).contains(53), "refused: \(refused)")
      #expect(model.importOutcomes == (refused ? 1 : 0))
      #expect(model.hoursPass?.changed == true)
      #expect(model.hoursFreshness() == .justNow)
    }
  }

  /// PR #141 round 1: while a shown read of the hours runs, the model says so and the row reads
  /// `Reading…`; both end with it.
  @Test func aShownReadOfTheHoursIsReadingUntilItEnds() async throws {
    let store = try await Self.storeWithAnImport()
    let workbook = HeldWorkbook()
    let model = try Self.model(
      Self.environment(workbook, store: store, source: OneState(state: .notRunning)))
    model.start()
    await waitUntil { model.isReadingHours }
    #expect(model.isReadingHours)
    #expect(model.hoursStartedAt == DemoEnvironment.now)
    #expect(WorkbookLine(model) == .reading)
    await workbook.release()
    await waitUntil { model.hoursOutcomes == 1 }
    #expect(!model.isReadingHours)
    #expect(model.hoursStartedAt == nil)
    #expect(WorkbookLine(model) == .reason(.mappingMissing))
  }

  /// U-17: an import that does not commit (here an invalid `mapping.yaml`) reads the workbook
  /// all the same.
  @Test func anImportThatDoesNotCommitReadsTheWorkbook() async throws {
    let store = try await Self.storeWithAnImport()
    let model = try Self.model(
      Self.environment(
        FixedWorkbook(input: .unavailable(.mappingMissing)),
        tasks: RefusedTasks(error: .unreadable), store: store))
    await model.load()
    await waitUntil { model.workbookStatus != nil }
    #expect(model.lastFailure == .mappingInvalid)
    #expect(model.hoursPass?.committed == false)
    #expect(WorkbookLine(model) == .reason(.mappingMissing))
    // The refused source updated nothing, and the commit that showed the workspace predates
    // this run: no `Hours updated …` (PR #141 round 1).
    #expect(model.hoursFreshness() == nil)
    #expect(WeekHoursText.reads(model) == [.workbook(.mappingMissing, until: nil)])
  }

  /// U-17, critic 4: with nothing committed there are no lines to map to, so nothing is read and
  /// nothing shows as reading; the copied week says no import ran.
  @Test func withNothingCommittedTheWorkbookIsNotReadAlone() async throws {
    let model = try Self.model(
      Self.environment(
        FixedWorkbook(input: .unavailable(.mappingMissing)),
        source: OneState(state: .notRunning)))
    model.start()
    await waitUntil { model.omniFocusState == .notRunning }
    try await Task.sleep(for: .milliseconds(100))
    #expect(model.hoursOutcomes == 0)
    #expect(model.hoursPass == nil)
    #expect(!model.isReadingHours)
    #expect(WorkbookLine(model) == .notReadYet)
    #expect(WeekHoursText.reads(model) == [.notImported(last: nil, from: nil)])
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

  /// After the mapping file, as the port's order says (PR #89 round 1).
  @Test func aBookmarkThatDoesNotResolveIsAFileNotFoundAfterTheMappingFile() async throws {
    let fake = VaultFolderTests.FakeBookmarks()
    let file = WorkbookFile(settings: CountingSettings("live"), bookmarks: fake.bookmarks)
    let made = try folders.make(mapping: true)
    try file.choose(made.file)
    fake.fails = true
    let source = BookmarkedWorkbook(
      file: file, mappingFile: made.folder.appending(path: "excel-mapping.yaml"))
    #expect(await source.read() == .unavailable(.workbook(.fileMissing)))
    let bare = try folders.make()
    let noMapping = BookmarkedWorkbook(
      file: file, mappingFile: bare.folder.appending(path: "excel-mapping.yaml"))
    #expect(await noMapping.read() == .unavailable(.mappingMissing))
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

  /// Live's environment carries the source, with the data folder's mapping file; Demo carries
  /// its invented workbook, never a file (X5).
  @Test func liveCarriesAWorkbookAndDemoItsInventedOne() async throws {
    let folder = URL(filePath: "/invented/MoonShine", directoryHint: .isDirectory)
    let source = AppEnvironment.liveWorkbook(
      WorkbookFile(settings: CountingSettings("live")), folder: folder)
    let bookmarked = try #require(source as? BookmarkedWorkbook)
    #expect(bookmarked.mappingFile == folder.appending(path: "excel-mapping.yaml"))
    let demo = try AppEnvironment.demo(snapshot: trackedSnapshot)
    #expect(await demo.coordinator.service.workbook is DemoWorkbook)
  }

  /// The status of the step after a committed import reaches the model, the row and the bar.
  @Test func theStepsStatusReachesTheRowAndTheStatusBar() async {
    let settings = CountingSettings("live")
    let file = WorkbookFile(
      settings: settings, bookmarks: VaultFolderTests.FakeBookmarks().bookmarks,
      now: { .distantPast })
    try? file.choose(URL(filePath: "/invented/Hours.xlsx"))
    let environment = Self.environment(FixedWorkbook(input: .unavailable(.mappingMissing)))
    let model = AppModel(isTestHost: false, settings: settings, workbookFile: file) {
      $0 == .live ? environment : nil
    }
    await model.load()
    await waitUntil { model.workbookStatus != nil }
    #expect(model.workbookStatus == .unavailable(.mappingMissing))
    #expect(WorkbookLine(model) == .reason(.mappingMissing))
    #expect(LiveNote.notes(model).contains(.workbook(.mappingMissing)))
    // U-15: the copied week names it too; no mapping file was read, so no date (PR #137).
    #expect(WeekHoursText.reads(model) == [.workbook(.mappingMissing, until: nil)])
  }

  // MARK: The Settings row

  static let bookmark = StoredBookmark(data: Data([1]), name: "Hours.xlsx", savedAt: chosenAt)

  /// A pass over the hours (U-17): the rows count a source as read from it, with or without a
  /// commit.
  static func run(startedAt: Date, committed: Bool = true) -> HoursPass {
    HoursPass(
      startedAt: startedAt, finishedAt: startedAt.addingTimeInterval(4), committed: committed,
      changed: false)
  }

  static let later = run(startedAt: chosenAt.addingTimeInterval(60))

  static func line(
    _ status: WorkbookStatus?, source: AppModel.Source = .live,
    chosen: StoredBookmark? = bookmark, run: HoursPass? = later, importStartedAt: Date? = nil
  ) -> WorkbookLine {
    WorkbookLine(
      source: source, chosen: chosen, status: status, hoursPass: run,
      hoursStartedAt: importStartedAt)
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
    // A pass without a commit counts as a read (U-17).
    let alone = Self.run(startedAt: Self.chosenAt.addingTimeInterval(60), committed: false)
    #expect(Self.line(.stored(WorkbookStoreCounts()), run: alone) == .file("Hours.xlsx"))
  }

  /// A file chosen while an import ran: that import read the old file, or none.
  @Test func aChoiceDuringAnImportIsNotReadYet() {
    let started = Self.run(startedAt: Self.chosenAt.addingTimeInterval(-1))
    #expect(Self.line(.notStored, run: started) == .notReadYet)
    #expect(Self.line(.notStored, run: nil) == .notReadYet)
  }

  /// The original U-8: Reading… while the import the choice asked for runs, "Not read yet" while
  /// one that started before it runs or none does, then the result.
  @Test func theWorkbookIsReadingOnlyInAnImportAfterTheChoice() {
    let before = Self.run(startedAt: Self.chosenAt.addingTimeInterval(-60))
    let after = Self.chosenAt.addingTimeInterval(1)
    #expect(Self.line(nil, run: before, importStartedAt: after) == .reading)
    #expect(Self.line(nil, run: nil, importStartedAt: after) == .reading)
    #expect(
      Self.line(nil, run: before, importStartedAt: Self.chosenAt.addingTimeInterval(-1))
        == .notReadYet)
    #expect(Self.line(nil, run: before) == .notReadYet)
    #expect(
      Self.line(.stored(WorkbookStoreCounts()), importStartedAt: after) == .file("Hours.xlsx"))
    #expect(Self.line(nil, source: .demo, importStartedAt: after) == .notReadInDemo)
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
    let host = StandardSettings(storage: storage, names: .english)
    #expect(host.workbookBookmark == nil)
    host.setWorkbookBookmark(Self.bookmark)
    #expect(storage.reads.isEmpty && storage.writes.isEmpty)
    let app = StandardSettings(storage: storage, isTestHost: false, names: .english)
    app.setWorkbookBookmark(Self.bookmark)
    #expect(app.workbookBookmark == Self.bookmark)
    #expect(storage.writes == ["workbookBookmark"])
  }
}
