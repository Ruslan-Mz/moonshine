import AIAdapter
import Foundation
import MoonShineCore
import SwiftUI
import Synchronization
import Testing

@testable import MoonShineMac

/// The one opener (S4-5): what it opens, what it refuses, and its notice. A recorder stands in
/// for the system; the vault is a temporary folder with invented notes (CLAUDE.md rule 5).
@MainActor @Suite struct LinkOpenerTests {
  final class Recorder: URLOpening {
    var opened: [URL] = []
    var revealed: [[URL]] = []
    var accepts = true

    func open(_ url: URL) -> Bool {
      opened.append(url)
      return accepts
    }

    func reveal(_ urls: [URL]) {
      revealed.append(urls)
    }
  }

  /// Each sleep waits until the test lets it go.
  final class ManualSleep: Sendable {
    let gates = Mutex<[CheckedContinuation<Void, Never>]>([])
    let delays = Mutex<[Duration]>([])

    var count: Int { gates.withLock { $0.count } }

    func sleep(_ delay: Duration) async {
      delays.withLock { $0.append(delay) }
      await withCheckedContinuation { gate in gates.withLock { $0.append(gate) } }
    }

    func release(_ index: Int) {
      gates.withLock { $0[index] }.resume()
    }

    /// Yields until `count` sleeps wait; bounded, so a notice that never starts a timer fails
    /// instead of hanging the run.
    @discardableResult
    func waitFor(_ count: Int) async -> Bool {
      for _ in 0..<10_000 {
        if self.count >= count { return true }
        await Task.yield()
      }
      return false
    }
  }

  static let now = Date(timeIntervalSince1970: 1_790_000_000)
  static let line = LineID.generate(at: now)
  static let taskID = TaskItemID.generate(at: now)
  static let bareTaskID = TaskItemID.generate(at: now)
  static let badTaskID = TaskItemID.generate(at: now)
  static let projectID = ProjectID.generate(at: now)
  static let noteIDs: [String: NoteID] = Dictionary(
    uniqueKeysWithValues: notePaths.map { ($0, NoteID.generate(at: now)) })
  /// Invented paths: present, missing, escaping, hidden, linked, in another case or form.
  static let notePaths = [
    "Notes/Plan.md", "Notes/Missing.md", "../outside.md", "/abs.md", ".obsidian/app.md",
    ".trash/Old.md", "Notes/Linked.md", "Linked folder/Inner.md", "Notes/plan.md",
    "Notes/Caf\u{00E9}.md", "Notes//Plan.md", "Notes", "Notes/A & B+C #1?.md",
    "Заметки/Йога.md",
  ]

  static func ref(_ id: String) -> [ExternalRef] {
    [ExternalRef(provider: .omnifocus, externalId: id, lastSeen: now)]
  }

  static func task(_ id: TaskItemID, refs: [ExternalRef]) -> TaskItem {
    TaskItem(
      id: id, refs: refs, title: "Invented task", projectID: projectID, parentTaskID: nil,
      tagIDs: [], status: .available, flagged: false, plannedAt: nil, deferUntil: nil,
      dueAt: nil, effectivePlannedAt: nil, effectiveDeferUntil: nil, effectiveDueAt: nil,
      estimateMinutes: nil, completedAt: nil, modifiedAt: nil, occurrenceOf: nil,
      line: .line(line))
  }

  static let overview = Overview(
    workspace: Workspace(
      timeZone: .gmt,
      notes: notePaths.map { path in
        NoteRef(
          id: noteIDs[path]!, refs: [], path: path, title: "Invented note", type: nil,
          scale: nil, period: nil, parentLink: nil, lineKey: nil, status: nil)
      },
      projects: [
        Project(
          id: projectID, refs: ref("kP9_q-2"), title: "Invented project", status: .active,
          tagIDs: [], line: .line(line))
      ],
      tasks: [
        task(taskID, refs: ref("aB3dE5fG7hJ")), task(bareTaskID, refs: []),
        task(badTaskID, refs: ref("a/b?add=x")),
      ]),
    now: now)

  /// A vault with `.obsidian`, the invented notes, a file outside it and links that lead out.
  final class Vault {
    let root: URL
    let outside: URL

    init() throws {
      let fm = FileManager.default
      let base = fm.temporaryDirectory.appending(path: "opener-\(UUID().uuidString)")
      root = base.appending(path: "My Vault")
      outside = base.appending(path: "Outside")
      for folder in [".obsidian", ".trash", "Notes", "Заметки"] {
        try fm.createDirectory(at: root.appending(path: folder), withIntermediateDirectories: true)
      }
      try fm.createDirectory(at: outside, withIntermediateDirectories: true)
      for file in [
        "Notes/Plan.md", ".obsidian/app.md", ".trash/Old.md", "Notes/A & B+C #1?.md",
        "Заметки/Йога.md",
        // Decomposed é on disk; the store holds the composed form.
        "Notes/Cafe\u{0301}.md",
      ] {
        try Data("invented".utf8).write(to: root.appending(path: file))
      }
      try Data("invented".utf8).write(to: base.appending(path: "outside.md"))
      try Data("invented".utf8).write(to: outside.appending(path: "Inner.md"))
      try fm.createSymbolicLink(
        at: root.appending(path: "Notes/Linked.md"),
        withDestinationURL: base.appending(path: "outside.md"))
      try fm.createSymbolicLink(
        at: root.appending(path: "Linked folder"), withDestinationURL: outside)
    }

    deinit { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
  }

  let recorder = Recorder()
  let sleeper = ManualSleep()

  func opener(
    vault: VaultFolder? = nil, workbook: WorkbookFile? = nil, timeLog: TimeLogExports? = nil,
    dataFolder: DataFolderFiles? = nil
  ) -> LinkOpener {
    let sleeper = sleeper
    return LinkOpener(
      opening: recorder, vault: vault ?? VaultFolder(settings: CountingSettings(nil)),
      workbook: workbook, timeLog: timeLog, dataFolder: dataFolder, noticeDelay: .seconds(5),
      sleep: { await sleeper.sleep($0) })
  }

  func chosen(_ vault: Vault) throws -> VaultFolder {
    let folder = VaultFolder(
      settings: CountingSettings("live"), bookmarks: VaultFolderTests.FakeBookmarks().bookmarks)
    try folder.choose(vault.root)
    return folder
  }

  func open(_ target: OpenTarget, vault: VaultFolder? = nil, isDemo: Bool = false) async
    -> OpenOutcome
  {
    await opener(vault: vault ?? VaultFolder(settings: CountingSettings(nil)))
      .open(target, in: Self.overview, isDemo: isDemo)
  }

  // MARK: OmniFocus

  @Test func aTaskAndAProjectOpenExactlyTheirURLs() async {
    #expect(await open(.task(Self.taskID)) == .opened)
    #expect(await open(.project(Self.projectID)) == .opened)
    #expect(
      recorder.opened.map(\.absoluteString) == [
        "omnifocus:///task/aB3dE5fG7hJ", "omnifocus:///project/kP9_q-2",
      ])
  }

  @Test func noRefAnUnknownIdOrARefusedIdOpensNothing() async {
    #expect(await open(.task(Self.bareTaskID)) == .notOpened)
    #expect(await open(.task(Self.badTaskID)) == .notOpened)
    #expect(await open(.task(TaskItemID.generate(at: Self.now))) == .notOpened)
    #expect(await open(.project(ProjectID.generate(at: Self.now))) == .notOpened)
    #expect(recorder.opened.isEmpty)
  }

  @Test func anAppThatTakesNothingIsNotOpened() async {
    recorder.accepts = false
    #expect(await open(.task(Self.taskID)) == .notOpened)
  }

  // MARK: Obsidian

  @Test func aNoteInTheVaultOpensWithVaultAndFileOnly() async throws {
    let vault = try Vault()
    let folder = try chosen(vault)
    #expect(await open(.note(Self.noteIDs["Notes/Plan.md"]!), vault: folder) == .opened)
    #expect(await open(.note(Self.noteIDs["Notes/A & B+C #1?.md"]!), vault: folder) == .opened)
    let items = recorder.opened.map {
      URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems
    }
    #expect(
      items == [
        [
          URLQueryItem(name: "vault", value: "My Vault"),
          URLQueryItem(name: "file", value: "Notes/Plan.md"),
        ],
        [
          URLQueryItem(name: "vault", value: "My Vault"),
          URLQueryItem(name: "file", value: "Notes/A & B+C #1?.md"),
        ],
      ])
    #expect(recorder.opened.allSatisfy { $0.scheme == "obsidian" && $0.host == "open" })
  }

  /// Missing, escaping, absolute, hidden, linked, another case, another Unicode form, an empty
  /// component, a folder: nothing opens (ADR-0015, 2026-10-13; owner, 2026-11-25).
  @Test(arguments: [
    "Notes/Missing.md", "../outside.md", "/abs.md", ".obsidian/app.md", ".trash/Old.md",
    "Notes/Linked.md", "Linked folder/Inner.md", "Notes/plan.md", "Notes/Caf\u{00E9}.md",
    "Notes//Plan.md", "Notes",
  ])
  func aNoteNotFoundByteForByteOpensNothing(_ path: String) async throws {
    let vault = try Vault()
    let folder = try chosen(vault)
    #expect(await open(.note(Self.noteIDs[path]!), vault: folder) == .noteNotFound)
    #expect(recorder.opened.isEmpty)
  }

  /// Cyrillic with a letter that has a decomposed form (й): the stored path is what the vault
  /// walk reports (`ObsidianAdapter/VaultWalk.swift`: the enumerator's URLs, relative to the
  /// root), whatever form the file system keeps, and it opens.
  @Test func aNoteOpensInTheFormTheVaultWalkStoredIt() async throws {
    let vault = try Vault()
    let folder = try chosen(vault)
    let root = vault.root.resolvingSymlinksInPath().standardizedFileURL
    let walker = try #require(
      FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
    let stored = try #require(
      walker.compactMap { ($0 as? URL)?.standardizedFileURL.path }
        // `Заметки` has no letter with a decomposed form, so it matches in either form.
        .first { $0.hasSuffix(".md") && $0.contains("/Заметки/") }
        .map { String($0.dropFirst(root.path.count + 1)) })
    let id = NoteID.generate(at: Self.now)
    let overview = Overview(
      workspace: Workspace(
        timeZone: .gmt,
        notes: [
          NoteRef(
            id: id, refs: [], path: stored, title: "Invented note", type: nil, scale: nil,
            period: nil, parentLink: nil, lineKey: nil, status: nil)
        ]),
      now: Self.now)
    let outcome = await opener(vault: folder).open(.note(id), in: overview, isDemo: false)
    #expect(outcome == .opened)
    let items = recorder.opened.first.flatMap {
      URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems
    }
    #expect(items?.last == URLQueryItem(name: "file", value: stored))
  }

  @Test func aNoteNotInTheWorkspaceIsNotFound() async throws {
    let vault = try Vault()
    let folder = try chosen(vault)
    #expect(await open(.note(NoteID.generate(at: Self.now)), vault: folder) == .noteNotFound)
  }

  @Test func aVaultNotChosenOrUnreadableSaysSo() async throws {
    let note = OpenTarget.note(Self.noteIDs["Notes/Plan.md"]!)
    #expect(await open(note) == .vaultUnavailable(.notChosen))
    let vault = try Vault()
    let fake = VaultFolderTests.FakeBookmarks()
    let folder = VaultFolder(settings: CountingSettings("live"), bookmarks: fake.bookmarks)
    try folder.choose(vault.root)
    fake.fails = true
    #expect(await open(note, vault: folder) == .vaultUnavailable(.unreadable))
    fake.fails = false
    try FileManager.default.removeItem(at: vault.root.appending(path: ".obsidian"))
    #expect(await open(note, vault: folder) == .vaultUnavailable(.unreadable))
    #expect(recorder.opened.isEmpty)
  }

  // MARK: Demo and text

  @Test func inDemoNothingOpens() async throws {
    let vault = try Vault()
    let folder = try chosen(vault)
    for target in [
      OpenTarget.task(Self.taskID), .project(Self.projectID), .note(Self.noteIDs["Notes/Plan.md"]!),
    ] {
      #expect(await open(target, vault: folder, isDemo: true) == .demo)
    }
    #expect(recorder.opened.isEmpty)
  }

  /// An `obsidian://` link as note text would hold it, built from its items (the pre-push
  /// guard reads a literal one that names a file as a vault path).
  nonisolated static func obsidian(_ action: String, _ items: KeyValuePairs<String, String>)
    -> String
  {
    var parts = URLComponents()
    parts.scheme = "obsidian"
    parts.host = action
    parts.queryItems = items.map { URLQueryItem(name: $0.key, value: $0.value) }
    return parts.string ?? ""
  }

  /// Each write parameter and each other action from text, and every other scheme: dropped in
  /// phase 1 (ADR-0015 `:60`, `:67`; owner, 2026-11-25).
  @Test(arguments: [
    obsidian("new", ["vault": "v", "name": "x"]),
    obsidian("open", ["vault": "v", "file": "f", "append": "x"]),
    obsidian("open", ["vault": "v", "file": "f", "prepend": "x"]),
    obsidian("open", ["vault": "v", "file": "f"]), obsidian("daily", ["vault": "v"]),
    obsidian("unique", ["vault": "v"]), "omnifocus:///add?name=x",
    "omnifocus:///paste?target=inbox&content=x", "omnifocus:///task/abc", "https://example.com",
    "http://example.com", "moonshine://x", "file:///etc/hosts",
  ])
  func aLinkFromTextIsDropped(_ link: String) throws {
    let url = try #require(URL(string: link))
    let result = opener(vault: VaultFolder(settings: CountingSettings(nil))).openFromText(url)
    #expect(String(describing: result) == String(describing: OpenURLAction.Result.discarded))
    #expect(recorder.opened.isEmpty)
  }

  // MARK: The notice

  @Test func aNewNoticeCancelsTheOldTimer() async throws {
    let opener = opener(vault: VaultFolder(settings: CountingSettings(nil)))
    await opener.open(.task(Self.bareTaskID), in: Self.overview, isDemo: false)
    #expect(opener.notice == .notOpened)
    let first = opener.clearing
    try #require(await sleeper.waitFor(1))
    await opener.open(.task(Self.taskID), in: Self.overview, isDemo: true)
    #expect(opener.notice == .demo)
    let second = opener.clearing
    try #require(await sleeper.waitFor(2))
    sleeper.release(0)
    await first?.value
    #expect(opener.notice == .demo)
    sleeper.release(1)
    await second?.value
    #expect(opener.notice == nil)
  }

  @Test func anOpenedItemLeavesNoNotice() async {
    let opener = opener(vault: VaultFolder(settings: CountingSettings(nil)))
    await opener.open(.task(Self.taskID), in: Self.overview, isDemo: false)
    #expect(opener.notice == nil)
  }

  /// No notice names the item: no path, file or vault name, id or title (owner, 2026-11-25).
  @Test func theNoticeHoldsNothingOfTheItem() {
    let outcomes: [OpenOutcome] = [
      .noteNotFound, .vaultUnavailable(.notChosen), .vaultUnavailable(.unreadable), .notOpened,
      .demo,
    ]
    let words =
      Self.notePaths.flatMap { $0.split(separator: "/").map(String.init) }
      + ["aB3dE5fG7hJ", "kP9_q-2", "My Vault", "Invented", Self.taskID.description]
    for outcome in outcomes {
      let text = LinkOpener.text(outcome) ?? ""
      #expect(!text.isEmpty)
      for word in words where !word.isEmpty {
        #expect(!text.localizedCaseInsensitiveContains(word))
      }
    }
    #expect(LinkOpener.text(.opened) == nil)
  }

  // MARK: Round 1 (PR #73)

  /// A note Obsidian wrote with composed names (й, a folder `Йога`): the vault walk stores its
  /// path decomposed, and it opens with the names on disk (PR #73 round 1). The names are
  /// created with POSIX calls, which keep the bytes as given; Foundation would decompose them.
  @Test func aComposedNameOnDiskOpensFromTheWalksStoredPath() async throws {
    let vault = try Vault()
    let folder = try chosen(vault)
    let composedFolder = "\u{0419}\u{043E}\u{0433}\u{0430}"
    let composedFile = "\u{0439}.md"
    let folderPath = vault.root.path(percentEncoded: false) + "/" + composedFolder
    try #require(mkdir(folderPath, 0o755) == 0)
    let descriptor = Darwin.open(folderPath + "/" + composedFile, O_CREAT | O_WRONLY, 0o644)
    try #require(descriptor >= 0)
    close(descriptor)
    let root = vault.root.resolvingSymlinksInPath().standardizedFileURL
    let walker = try #require(
      FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
    let stored = try #require(
      walker.compactMap { ($0 as? URL)?.standardizedFileURL.path }
        // The decomposed й (U+0306), outside the Foundation-written `Заметки` folder.
        .first {
          $0.hasSuffix(".md") && !$0.contains("/Заметки/") && $0.unicodeScalars.contains("\u{0306}")
        }
        .map { String($0.dropFirst(root.path.count + 1)) })
    let id = NoteID.generate(at: Self.now)
    let overview = Overview(
      workspace: Workspace(
        timeZone: .gmt,
        notes: [
          NoteRef(
            id: id, refs: [], path: stored, title: "Invented note", type: nil, scale: nil,
            period: nil, parentLink: nil, lineKey: nil, status: nil)
        ]),
      now: Self.now)
    #expect(await opener(vault: folder).open(.note(id), in: overview, isDemo: false) == .opened)
    let file = recorder.opened.first.flatMap {
      URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems?.last?.value
    }
    let onDisk = composedFolder + "/" + composedFile
    #expect(file.map { $0.unicodeScalars.elementsEqual(onDisk.unicodeScalars) } == true)
  }

  /// Obsidian names a vault by its folder as macOS gives the path back, in the form on disk;
  /// a resolved bookmark's URL is decomposed, as this test's root is (PR #73 round 2).
  @Test func theVaultIsNamedAsItsFolderIsOnDisk() async throws {
    let base = FileManager.default.temporaryDirectory
      .appending(path: "opener-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: base) }
    try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    let composed = "\u{0439}\u{0430}"
    let decomposed = "\u{0438}\u{0306}\u{0430}"
    let rootPath = base.path(percentEncoded: false) + "/" + composed
    try #require(mkdir(rootPath, 0o755) == 0)
    try #require(mkdir(rootPath + "/.obsidian", 0o755) == 0)
    try #require(mkdir(rootPath + "/Notes", 0o755) == 0)
    let descriptor = Darwin.open(rootPath + "/Notes/Plan.md", O_CREAT | O_WRONLY, 0o644)
    try #require(descriptor >= 0)
    close(descriptor)
    let folder = VaultFolder(
      settings: CountingSettings("live"), bookmarks: VaultFolderTests.FakeBookmarks().bookmarks)
    try folder.choose(base.appending(path: decomposed))
    #expect(await open(.note(Self.noteIDs["Notes/Plan.md"]!), vault: folder) == .opened)
    let vault = recorder.opened.first.flatMap {
      URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems?.first?.value
    }
    #expect(vault.map { $0.unicodeScalars.elementsEqual(composed.unicodeScalars) } == true)
  }

  /// The latest open wins: a note lookup that finishes after a newer open opens nothing and
  /// leaves the newer notice (PR #73 round 2).
  @Test func anOlderOpenThatFinishesLateChangesNothing() async throws {
    let vault = try Vault()
    let fake = VaultFolderTests.FakeBookmarks()
    let folder = VaultFolder(settings: CountingSettings("live"), bookmarks: fake.bookmarks)
    try folder.choose(vault.root)
    let (entered, signal) = AsyncStream.makeStream(of: Void.self)
    let release = DispatchSemaphore(value: 0)
    fake.whileResolving = {
      signal.yield(())
      _ = release.wait(timeout: .now() + .seconds(10))
    }
    let opener = opener(vault: folder)
    let note = OpenTarget.note(Self.noteIDs["Notes/Plan.md"]!)
    let older = Task { await opener.open(note, in: Self.overview, isDemo: false) }
    // Waits for the lookup to reach the resolve; the 10 s bound tells "never entered" from
    // "slow" (owner, 2026-11-26).
    let reached = await withTaskGroup(of: Bool.self) { group in
      group.addTask { await entered.first { _ in true } != nil }
      group.addTask {
        try? await Task.sleep(for: .seconds(10))
        return false
      }
      let first = await group.next() ?? false
      group.cancelAll()
      return first
    }
    try #require(reached)
    let newer = await opener.open(.task(Self.bareTaskID), in: Self.overview, isDemo: false)
    #expect(newer == .notOpened)
    release.signal()
    #expect(await older.value == .superseded)
    #expect(opener.notice == .notOpened)
    #expect(recorder.opened.isEmpty)
  }

  /// ⌘↵ opens in the other app, as everywhere (`design/principles.md`; owner, 2026-11-26).
  @Test func openInOmniFocusIsCommandReturn() {
    #expect(OpenCommands.shortcut == KeyboardShortcut(.return, modifiers: .command))
  }

  @Test func anOpenClearsAnEarlierNotice() async {
    let opener = opener(vault: VaultFolder(settings: CountingSettings(nil)))
    await opener.open(.task(Self.bareTaskID), in: Self.overview, isDemo: false)
    #expect(opener.notice == .notOpened)
    await opener.open(.task(Self.taskID), in: Self.overview, isDemo: false)
    #expect(opener.notice == nil)
    #expect(opener.clearing == nil)
  }

  @Test func theNoticeStaysFiveSeconds() async throws {
    #expect(LinkOpener.noticeDelay == .seconds(5))
    let opener = opener(vault: VaultFolder(settings: CountingSettings(nil)))
    await opener.open(.task(Self.bareTaskID), in: Self.overview, isDemo: false)
    try #require(await sleeper.waitFor(1))
    #expect(sleeper.delays.withLock { $0 } == [.seconds(5)])
    sleeper.release(0)
    await opener.clearing?.value
  }

  /// The model decides Demo and "nothing before a workspace" (PR #73 round 1).
  @Test func theModelOpensNothingInDemoNorBeforeAWorkspace() async throws {
    let environment = try AppEnvironment.demo(snapshot: Self.trackedSnapshot)
    let (recorder, sleeper) = (recorder, sleeper)
    let model = AppModel(
      isTestHost: true, settings: NoSettings(names: .english),
      linkOpener: { sources in
        LinkOpener(
          opening: recorder, vault: sources.vault, workbook: sources.workbook,
          timeLog: sources.timeLog, dataFolder: nil, noticeDelay: .seconds(5),
          sleep: { await sleeper.sleep($0) })
      },
      environments: { $0 == .demo ? environment : nil })
    #expect(model.open(.task(Self.taskID)) == nil)
    await model.load()
    guard case .loaded(let overview) = model.state else {
      Issue.record("Demo did not load")
      return
    }
    let task = try #require(overview.workspace.tasks.first)
    let outcome = await model.open(.task(task.id))?.value
    #expect(outcome == .demo)
    #expect(model.linkOpener.notice == .demo)
    #expect(recorder.opened.isEmpty)
    try #require(await sleeper.waitFor(1))
    sleeper.release(0)
    await model.linkOpener.clearing?.value
  }

  // MARK: System Settings (S4-3d)

  @Test func systemSettingsOpensExactlyThePrivacyCalendarsPane() async {
    #expect(await open(.calendarPrivacySettings) == .opened)
    let opener = opener(vault: VaultFolder(settings: CountingSettings(nil)))
    #expect(await opener.open(.calendarPrivacySettings, in: nil, isDemo: false) == .opened)
    let pane = SystemSettingsLink.calendarPrivacy
    #expect(recorder.opened == [pane, pane])
  }

  /// Without a workspace only System Settings has a URL.
  @Test func withoutAWorkspaceATaskOpensNothing() async {
    let opener = opener(vault: VaultFolder(settings: CountingSettings(nil)))
    #expect(await opener.open(.task(Self.taskID), in: nil, isDemo: false) == .notOpened)
    #expect(recorder.opened.isEmpty)
  }

  /// Live with nothing loaded yet (OmniFocus never read): System Settings still opens; in Demo
  /// nothing opens, as every link there (owner, 2026-11-27).
  @Test func theModelOpensSystemSettingsBeforeAWorkspaceAndNotInDemo() async throws {
    let (recorder, sleeper) = (recorder, sleeper)
    let opener: @MainActor (OpenerSources) -> LinkOpener = { sources in
      LinkOpener(
        opening: recorder, vault: sources.vault, workbook: sources.workbook,
        timeLog: sources.timeLog, dataFolder: nil, noticeDelay: .seconds(5),
        sleep: { await sleeper.sleep($0) })
    }
    let live = AppModel(
      isTestHost: false, settings: CountingSettings("live"), linkOpener: opener,
      environments: { _ in nil })
    #expect(live.open(.task(Self.taskID)) == nil)
    #expect(await live.open(.calendarPrivacySettings)?.value == .opened)
    #expect(recorder.opened == [SystemSettingsLink.calendarPrivacy])
    let demo = AppModel(
      isTestHost: true, settings: NoSettings(names: .english), linkOpener: opener,
      environments: { _ in nil })
    #expect(await demo.open(.calendarPrivacySettings)?.value == .demo)
    #expect(recorder.opened.count == 1)
    try #require(await sleeper.waitFor(1))
    // Every timer goes: a Live notice that should not exist holds a gate too, and the run must
    // fail on the expectations above, not hang.
    for index in 0..<sleeper.count { sleeper.release(index) }
    await demo.linkOpener.clearing?.value
  }

  // MARK: Settings' next steps (U-12)

  /// A temporary folder standing for Application Support, with invented, empty files only
  /// (CLAUDE.md rule 5): `DataFolder`'s names, never the owner's files.
  final class Base {
    let url: URL
    var files: DataFolderFiles { AppEnvironment.dataFolderFiles(base: url) }

    init() throws {
      url = FileManager.default.temporaryDirectory.appending(path: "opener-\(UUID().uuidString)")
      try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func makeDataFolder(with mappingFiles: [Int]) throws {
      try FileManager.default.createDirectory(at: files.folder, withIntermediateDirectories: true)
      for index in mappingFiles { try Data().write(to: files.mappingFiles[index]) }
    }

    deinit { try? FileManager.default.removeItem(at: url) }
  }

  /// The two panes and OmniFocus itself: exactly their constants, with no workspace.
  @Test func theNextStepsOpenExactlyTheirConstants() async {
    let opener = opener()
    for target in [OpenTarget.filesAndFoldersSettings, .automationSettings, .omniFocusApp] {
      #expect(await opener.open(target, in: nil, isDemo: false) == .opened)
    }
    #expect(
      recorder.opened == [
        SystemSettingsLink.filesAndFolders, SystemSettingsLink.automation, OmniFocusLink.app,
      ])
    #expect(recorder.revealed.isEmpty)
  }

  /// The assistant provider's pages: exactly their constants, and in Demo none (LT3d; ADR-0015,
  /// amendment of 2026-12-30).
  @Test func theProvidersPagesOpenExactlyTheirConstantsAndNotInDemo() async {
    let opener = opener()
    for page in ClaudeFacts.Page.allCases {
      #expect(await opener.open(.providerPage(page), in: nil, isDemo: true) == .demo)
    }
    #expect(recorder.opened.isEmpty)
    for page in ClaudeFacts.Page.allCases {
      #expect(OpenTarget.providerPage(page).needsNoWorkspace)
      #expect(await opener.open(.providerPage(page), in: nil, isDemo: false) == .opened)
    }
    #expect(recorder.opened == ClaudeFacts.Page.allCases.map(\.url))
  }

  /// The data folder's files are the three names `DataFolder` gives, in the rows' order.
  @Test func theDataFolderFilesAreDataFoldersNames() throws {
    let base = try Base()
    let files = base.files
    #expect(files.folder.lastPathComponent == "MoonShine")
    #expect(
      files.folder.deletingLastPathComponent().standardizedFileURL
        == base.url.standardizedFileURL)
    #expect(
      files.mappingFiles.map(\.lastPathComponent) == [
        "mapping.yaml", "excel-mapping.yaml", "atimelogger-mapping.yaml",
      ])
    #expect(files.mappingFiles.allSatisfy { $0.deletingLastPathComponent() == files.folder })
  }

  /// Finder stands inside the folder: the mapping files there are selected, in their order
  /// (decision 3).
  @Test func theDataFolderSelectsTheMappingFilesThatAreThere() async throws {
    let base = try Base()
    try base.makeDataFolder(with: [2, 0])
    let opener = opener(dataFolder: base.files)
    #expect(await opener.open(.reveal(.dataFolder), in: nil, isDemo: false) == .opened)
    #expect(recorder.revealed == [[base.files.mappingFiles[0], base.files.mappingFiles[2]]])
    #expect(recorder.opened.isEmpty)
  }

  @Test func aDataFolderWithNoMappingFileSelectsTheFolder() async throws {
    let base = try Base()
    try base.makeDataFolder(with: [])
    let opener = opener(dataFolder: base.files)
    #expect(await opener.open(.reveal(.dataFolder), in: nil, isDemo: false) == .opened)
    #expect(recorder.revealed == [[base.files.folder]])
  }

  /// Nothing to show is no open: the notice says so, and Finder is not asked (critic 3).
  @Test func aDataFolderThatIsNotThereRevealsNothing() async throws {
    let base = try Base()
    let missing = opener(dataFolder: base.files)
    #expect(await missing.open(.reveal(.dataFolder), in: nil, isDemo: false) == .notOpened)
    #expect(missing.notice == .notOpened)
    #expect(await opener().open(.reveal(.dataFolder), in: nil, isDemo: false) == .notOpened)
    // A file where the folder should be.
    try Data().write(to: base.url.appending(path: "MoonShine", directoryHint: .notDirectory))
    #expect(await missing.open(.reveal(.dataFolder), in: nil, isDemo: false) == .notOpened)
    #expect(recorder.revealed.isEmpty)
  }

  /// The chosen workbook and exports folder are selected while they are there.
  @Test func theWorkbookAndTheExportsFolderAreSelectedWhileThere() async throws {
    let base = try Base()
    let file = base.url.appending(path: "Invented hours.xlsx")
    try Data().write(to: file)
    let exports = base.url.appending(path: "Invented exports", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: exports, withIntermediateDirectories: true)
    let fake = VaultFolderTests.FakeBookmarks()
    let workbook = WorkbookFile(settings: CountingSettings("live"), bookmarks: fake.bookmarks)
    try workbook.choose(file)
    let timeLog = TimeLogExports(settings: CountingSettings("live"), bookmarks: fake.bookmarks)
    try timeLog.choose(exports)
    let opener = opener(workbook: workbook, timeLog: timeLog)
    #expect(await opener.open(.reveal(.workbook), in: nil, isDemo: false) == .opened)
    #expect(await opener.open(.reveal(.timeLog), in: nil, isDemo: false) == .opened)
    #expect(
      recorder.revealed.map { $0.map(\.standardizedFileURL.path) } == [
        [file.standardizedFileURL.path], [exports.standardizedFileURL.path],
      ])
    try FileManager.default.removeItem(at: file)
    try FileManager.default.removeItem(at: exports)
    #expect(await opener.open(.reveal(.workbook), in: nil, isDemo: false) == .notOpened)
    #expect(await opener.open(.reveal(.timeLog), in: nil, isDemo: false) == .notOpened)
    #expect(recorder.revealed.count == 2)
  }

  /// Not chosen, a bookmark that does not resolve, or no source given: nothing is revealed.
  @Test func aWorkbookOrFolderNotChosenOrUnreadableRevealsNothing() async throws {
    let base = try Base()
    let fake = VaultFolderTests.FakeBookmarks()
    let workbook = WorkbookFile(settings: CountingSettings("live"), bookmarks: fake.bookmarks)
    let timeLog = TimeLogExports(settings: CountingSettings("live"), bookmarks: fake.bookmarks)
    let opener = opener(workbook: workbook, timeLog: timeLog)
    #expect(await opener.open(.reveal(.workbook), in: nil, isDemo: false) == .notOpened)
    #expect(await opener.open(.reveal(.timeLog), in: nil, isDemo: false) == .notOpened)
    let file = base.url.appending(path: "Invented hours.xlsx")
    try Data().write(to: file)
    try workbook.choose(file)
    try timeLog.choose(base.url)
    fake.fails = true
    #expect(await opener.open(.reveal(.workbook), in: nil, isDemo: false) == .notOpened)
    #expect(await opener.open(.reveal(.timeLog), in: nil, isDemo: false) == .notOpened)
    let none = self.opener()
    #expect(await none.open(.reveal(.workbook), in: nil, isDemo: false) == .notOpened)
    #expect(await none.open(.reveal(.timeLog), in: nil, isDemo: false) == .notOpened)
    #expect(recorder.revealed.isEmpty)
  }

  /// In Demo none of them opens (ADR-0015, amendment of 2026-12-29).
  @Test func inDemoNoNextStepOpens() async throws {
    let base = try Base()
    try base.makeDataFolder(with: [0])
    let opener = opener(dataFolder: base.files)
    for target in [
      OpenTarget.filesAndFoldersSettings, .automationSettings, .omniFocusApp,
      .reveal(.dataFolder), .reveal(.workbook), .reveal(.timeLog),
    ] {
      #expect(await opener.open(target, in: nil, isDemo: true) == .demo, "\(target)")
    }
    #expect(recorder.opened.isEmpty)
    #expect(recorder.revealed.isEmpty)
  }

  /// The model lets every target that needs no workspace through before one is shown; the
  /// default opener has no data folder.
  @Test func theModelLetsTheNextStepsThroughBeforeAWorkspace() async throws {
    let (recorder, sleeper) = (recorder, sleeper)
    let live = AppModel(
      isTestHost: false, settings: CountingSettings("live"),
      linkOpener: { sources in
        LinkOpener(
          opening: recorder, vault: sources.vault, workbook: sources.workbook,
          timeLog: sources.timeLog, dataFolder: nil, noticeDelay: .seconds(5),
          sleep: { await sleeper.sleep($0) })
      },
      environments: { _ in nil })
    #expect(await live.open(.filesAndFoldersSettings)?.value == .opened)
    #expect(await live.open(.automationSettings)?.value == .opened)
    #expect(await live.open(.omniFocusApp)?.value == .opened)
    #expect(await live.open(.reveal(.dataFolder))?.value == .notOpened)
    #expect(await live.open(.reveal(.workbook))?.value == .notOpened)
    #expect(
      recorder.opened == [
        SystemSettingsLink.filesAndFolders, SystemSettingsLink.automation, OmniFocusLink.app,
      ])
    #expect(OpenTarget.task(Self.taskID).needsNoWorkspace == false)
    #expect(live.open(.task(Self.taskID)) == nil)
    // The two refused reveals each start a timer: both gates are released, so the last timer,
    // which `clearing` holds, ends (PR #136 round 1).
    try #require(await sleeper.waitFor(2))
    for index in 0..<sleeper.count { sleeper.release(index) }
    await live.linkOpener.clearing?.value
  }

  /// The tracked fixture, read from the checkout (CLAUDE.md rule 5).
  nonisolated static let trackedSnapshot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")
}
