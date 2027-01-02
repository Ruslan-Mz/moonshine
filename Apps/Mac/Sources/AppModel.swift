import AIAdapter
import AppKit
import AssistantKeychain
import CalendarAdapter
import Foundation
import MoonShineCore
import Observation

/// The app's settings. Tests pass their own; `StandardSettings` reads and writes nothing in a
/// test host, whose defaults domain is the owner's app's (`dev.moonshine.mac`).
protocol AppSettings {
  var source: String? { get }
  func setSource(_ value: String)
  /// The vault folder's bookmark (S4-4d); nil while none is chosen.
  var vaultBookmark: StoredBookmark? { get }
  func setVaultBookmark(_ value: StoredBookmark)
  /// The hours workbook's bookmark (X4b); nil while none is chosen.
  var workbookBookmark: StoredBookmark? { get }
  func setWorkbookBookmark(_ value: StoredBookmark)
  /// The bookmark of the folder for the store's copies (BK); nil while none is chosen.
  var backupBookmark: StoredBookmark? { get }
  func setBackupBookmark(_ value: StoredBookmark)
  /// The bookmark of the folder of aTimeLogger's exports (AT); nil while none is chosen.
  var timeLogBookmark: StoredBookmark? { get }
  func setTimeLogBookmark(_ value: StoredBookmark)
  /// Which due dates are deadlines (S4-3c-2); all due dates while none is stored. Its tag is the
  /// one typed, or the language's name when none is (U-5).
  var deadlineRule: DeadlineRule { get }
  /// Stores the mode and the tag as typed (`DeadlineRule.typed`), never the language's name.
  func setDeadlineRule(_ value: DeadlineRule)
  /// Which tag makes a milestone (U-5); the language's name while none is typed.
  var milestoneRule: MilestoneRule { get }
  /// Stores the tag as typed (`MilestoneRule.typed`).
  func setMilestoneRule(_ value: MilestoneRule)
  /// Show and Counts as busy per calendar (S4-3d), each entry checked on read.
  var calendarVisibility: CalendarVisibility { get }
  /// Stores one calendar's setting; every other stored entry stays as it is.
  func setCalendarSetting(_ value: CalendarSetting, for id: CalendarID)
  /// The span of the Day rail and the free term (S4-3d); `DayWindow.standard` while none is
  /// stored or the stored one is not valid.
  var dayWindow: DayWindow { get }
  func setDayWindow(_ value: DayWindow)
  /// When `Not now` was pressed on Today's calendar row (S4-3d); nil when never.
  var calendarNotNow: Date? { get }
  func setCalendarNotNow(_ value: Date)
}

/// A bookmark, its name and when it was chosen: one value under one key, so a reader never pairs
/// new data with an old time (S4-4d). The vault's and the workbook's (X4b). Kept in the app's
/// defaults only.
struct StoredBookmark: Codable, Equatable, Sendable {
  var data: Data
  /// The folder's or the file's own name, which the Settings row shows; never its path.
  var name: String
  var savedAt: Date
}

/// Where `StandardSettings` keeps its values; tests pass an in-memory one.
protocol SettingsStorage {
  func string(forKey key: String) -> String?
  func data(forKey key: String) -> Data?
  func set(_ value: Any?, forKey key: String)
  /// As stored, of any type: a value of the wrong type is not "none" (LT3d).
  func object(forKey key: String) -> Any?
}

extension UserDefaults: SettingsStorage {}

struct StandardSettings: AppSettings {
  private static let sourceKey = "source"
  private static let vaultKey = "vaultBookmark"
  private static let workbookKey = "workbookBookmark"
  private static let backupKey = "backupBookmark"
  private static let timeLogKey = "timeLogBookmark"
  /// The rule's mode and tag apart: each is meaningful alone, so a reader never pairs them
  /// wrongly (S4-3c-2).
  private static let deadlineModeKey = "deadlineMode"
  private static let deadlineTagKey = "deadlineTag"
  private static let milestoneTagKey = "milestoneTag"
  private let storage: any SettingsStorage
  private let isTestHost: Bool
  /// The app language's tag names (U-5), which an untyped tag stands for.
  private let names: TagNames

  /// `names` has no default: the app passes its language's, a test names its own (U-5, critic
  /// finding 3).
  init(
    storage: any SettingsStorage = UserDefaults.standard, isTestHost: Bool = AppModel.isTestHost,
    names: TagNames
  ) {
    self.storage = storage
    self.isTestHost = isTestHost
    self.names = names
  }

  var source: String? {
    isTestHost ? nil : storage.string(forKey: Self.sourceKey)
  }

  func setSource(_ value: String) {
    guard !isTestHost else { return }
    storage.set(value, forKey: Self.sourceKey)
  }

  var vaultBookmark: StoredBookmark? {
    guard !isTestHost, let data = storage.data(forKey: Self.vaultKey) else { return nil }
    return try? PropertyListDecoder().decode(StoredBookmark.self, from: data)
  }

  func setVaultBookmark(_ value: StoredBookmark) {
    guard !isTestHost, let data = try? PropertyListEncoder().encode(value) else { return }
    storage.set(data, forKey: Self.vaultKey)
  }

  var workbookBookmark: StoredBookmark? {
    guard !isTestHost, let data = storage.data(forKey: Self.workbookKey) else { return nil }
    return try? PropertyListDecoder().decode(StoredBookmark.self, from: data)
  }

  func setWorkbookBookmark(_ value: StoredBookmark) {
    guard !isTestHost, let data = try? PropertyListEncoder().encode(value) else { return }
    storage.set(data, forKey: Self.workbookKey)
  }

  var backupBookmark: StoredBookmark? {
    guard !isTestHost, let data = storage.data(forKey: Self.backupKey) else { return nil }
    return try? PropertyListDecoder().decode(StoredBookmark.self, from: data)
  }

  func setBackupBookmark(_ value: StoredBookmark) {
    guard !isTestHost, let data = try? PropertyListEncoder().encode(value) else { return }
    storage.set(data, forKey: Self.backupKey)
  }

  var timeLogBookmark: StoredBookmark? {
    guard !isTestHost, let data = storage.data(forKey: Self.timeLogKey) else { return nil }
    return try? PropertyListDecoder().decode(StoredBookmark.self, from: data)
  }

  func setTimeLogBookmark(_ value: StoredBookmark) {
    guard !isTestHost, let data = try? PropertyListEncoder().encode(value) else { return }
    storage.set(data, forKey: Self.timeLogKey)
  }

  /// An absent or unknown mode reads as all due dates, the spec's default; an absent or empty
  /// tag as the language's name. A stored name stays as stored, `deadline` included (owner,
  /// 2026-12-10).
  var deadlineRule: DeadlineRule {
    guard !isTestHost else {
      return DeadlineRule(mode: .allDueDates, tag: "", fallback: names.deadline)
    }
    let mode = storage.string(forKey: Self.deadlineModeKey).flatMap(DeadlineRule.Mode.init)
    return DeadlineRule(
      mode: mode ?? .allDueDates, tag: storage.string(forKey: Self.deadlineTagKey) ?? "",
      fallback: names.deadline)
  }

  func setDeadlineRule(_ value: DeadlineRule) {
    guard !isTestHost else { return }
    storage.set(value.mode.rawValue, forKey: Self.deadlineModeKey)
    storage.set(value.typed, forKey: Self.deadlineTagKey)
  }

  /// An absent or empty tag reads as the language's name (U-5).
  var milestoneRule: MilestoneRule {
    let typed = isTestHost ? nil : storage.string(forKey: Self.milestoneTagKey)
    return MilestoneRule(tag: typed ?? "", fallback: names.milestone)
  }

  func setMilestoneRule(_ value: MilestoneRule) {
    guard !isTestHost else { return }
    storage.set(value.typed, forKey: Self.milestoneTagKey)
  }

  /// Read in key order; an entry without both booleans, or with an id the system would not
  /// give (empty, longer than 256 bytes), is left out, and so is everything after 500 entries.
  var calendarVisibility: CalendarVisibility {
    guard !isTestHost, let data = storage.data(forKey: Self.calendarSettingsKey),
      let entries = try? JSONDecoder().decode([String: StoredCalendarSetting].self, from: data)
    else { return CalendarVisibility() }
    let read = entries.keys.sorted().lazy
      .filter(Self.isStorable)
      .compactMap { id in entries[id]?.setting.map { (CalendarID(id), $0) } }
      .prefix(Self.calendarSettingsLimit)
    return CalendarVisibility(Dictionary(read, uniquingKeysWith: { first, _ in first }))
  }

  /// Replaces this calendar's entry only: entries the read ignores stay as stored. Bytes the
  /// read accepts but `JSONSerialization` does not (a number out of range) keep the entries the
  /// read shows. A new calendar past the 500 entries the read takes is not stored: it could
  /// never be read back.
  func setCalendarSetting(_ value: CalendarSetting, for id: CalendarID) {
    guard !isTestHost, Self.isStorable(id.rawValue) else { return }
    let readable = calendarVisibility.stored
    guard readable[id] != nil || readable.count < Self.calendarSettingsLimit else { return }
    let data = storage.data(forKey: Self.calendarSettingsKey)
    let object = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    var entries: [String: Any]
    if let object {
      entries = object
    } else {
      entries = [:]
      for (id, setting) in readable {
        entries[id.rawValue] = ["show": setting.show, "busy": setting.countsAsBusy]
      }
    }
    entries[id.rawValue] = ["show": value.show, "busy": value.countsAsBusy]
    guard let data = try? JSONSerialization.data(withJSONObject: entries, options: .sortedKeys)
    else { return }
    storage.set(data, forKey: Self.calendarSettingsKey)
  }

  /// A window off the quarter hour is not one Settings offers: it reads as the standard one.
  var dayWindow: DayWindow {
    guard !isTestHost, let data = storage.data(forKey: Self.dayWindowKey),
      let stored = try? JSONDecoder().decode(StoredDayWindow.self, from: data),
      stored.start % Self.windowStep == 0, stored.end % Self.windowStep == 0,
      let window = DayWindow(startMinute: stored.start, endMinute: stored.end)
    else { return .standard }
    return window
  }

  func setDayWindow(_ value: DayWindow) {
    guard !isTestHost, value.startMinute % Self.windowStep == 0,
      value.endMinute % Self.windowStep == 0,
      let data = try? JSONEncoder().encode(
        StoredDayWindow(start: value.startMinute, end: value.endMinute))
    else { return }
    storage.set(data, forKey: Self.dayWindowKey)
  }

  var calendarNotNow: Date? {
    guard !isTestHost, let data = storage.data(forKey: Self.calendarNotNowKey) else { return nil }
    return (try? JSONDecoder().decode(StoredDay.self, from: data))?.day
  }

  func setCalendarNotNow(_ value: Date) {
    guard !isTestHost, let data = try? JSONEncoder().encode(StoredDay(day: value)) else { return }
    storage.set(data, forKey: Self.calendarNotNowKey)
  }

  /// One value per setting under its own key (S4-3d), each checked on read.
  private static let calendarSettingsKey = "calendarSettings"
  private static let dayWindowKey = "dayWindow"
  private static let calendarNotNowKey = "calendarNotNow"
  private static let calendarSettingsLimit = 500
  private static let windowStep = 15

  private static func isStorable(_ id: String) -> Bool {
    (1...256).contains(id.utf8.count)
  }
}

/// One stored calendar entry; anything but both booleans reads as none, so one bad entry never
/// hides the others.
private struct StoredCalendarSetting: Decodable {
  let setting: CalendarSetting?

  private enum Key: String, CodingKey {
    case show, busy
  }

  init(from decoder: any Decoder) throws {
    guard let container = try? decoder.container(keyedBy: Key.self),
      let show = try? container.decode(Bool.self, forKey: .show),
      let busy = try? container.decode(Bool.self, forKey: .busy)
    else {
      setting = nil
      return
    }
    setting = CalendarSetting(show: show, countsAsBusy: busy)
  }
}

private struct StoredDayWindow: Codable {
  let start: Int
  let end: Int
}

private struct StoredDay: Codable {
  let day: Date
}

@MainActor @Observable
final class AppModel {
  enum State {
    case loading
    /// Views build their screens from it, with their own view state (Top 3's "Show all").
    case loaded(Overview)
    /// Shown as one neutral sentence; no error text, id or value reaches the screen.
    case unavailable
  }

  /// Where Today's data comes from (the setting `source`).
  enum Source: String, CaseIterable {
    case demo
    case live
  }

  var selection: SidebarItem? = .today
  /// ⌃⌘1 / ⌃⌘2 from any screen or window (U-8): the main window shows the review in this mode,
  /// comes to the front and clears it.
  var reviewModeRequest: ReviewMode?
  /// ⌘L from any screen or window (U-19a): the main window shows Time, comes to the front and
  /// opens the add-time window there, the same way.
  var addTimeRequest = false
  private(set) var source: Source
  private var feeds: [Source: SourceFeed] = [:]
  private let environments: @MainActor (Source) -> AppEnvironment?
  private let settings: any AppSettings
  private let isTestHost: Bool
  private var termination: (any NSObjectProtocol)?
  private var closed = false
  /// The vault folder Live reads (S4-4d).
  let vaultFolder: VaultFolder
  /// Why the last folder picked was not kept; cleared by a kept one.
  private(set) var vaultRefusal: VaultFolder.Refusal?
  /// The hours workbook Live reads (X4b).
  let workbookFile: WorkbookFile
  /// The last file picked could not be kept; cleared by a kept one.
  private(set) var workbookRefused = false
  /// The folder of aTimeLogger's exports Live reads (AT).
  let timeLogExports: TimeLogExports
  /// The last folder picked for them could not be kept; cleared by a kept one.
  private(set) var timeLogRefused = false
  /// The copies of Live's store (BK).
  let backup: StoreBackup
  /// Which due dates are deadlines; every source's overview is built with it (S4-3c-2).
  private(set) var deadlineRule: DeadlineRule
  /// Which tag makes a milestone; every source's overview is built with it (U-5).
  private(set) var milestoneRule: MilestoneRule
  /// The one way the app opens a task, project or note (S4-5).
  let linkOpener: LinkOpener
  /// Settings → Assistant (LT3d) of the selected source: Live's is the owner's stored settings and
  /// Keychain, Demo's an invented state in memory, so neither ever reaches the other.
  var assistant: AssistantModel { assistant(of: source) }
  private func assistant(of source: Source) -> AssistantModel {
    source == .live ? liveAssistant : demoAssistant
  }
  private let liveAssistant: AssistantModel
  private let demoAssistant = AssistantModel.demo()
  /// The names that go, kept until what they are chosen from changes: a year of entries is not
  /// read through at every key press in Settings.
  @ObservationIgnored private var namesBuilt: (key: NamesKey, names: NamesThatGo)?
  /// ⇧⌘C's copier and its notice (U-15).
  let weekCopier: WeekCopier
  private let calendarProviders: @MainActor (Source) -> any CalendarProvider
  /// Built on a source's first use, like its feed; ignored, so a view's read may build one.
  @ObservationIgnored private var calendarFeeds: [Source: CalendarFeed] = [:]
  /// Live's stored calendar rules, read at launch (S4-3d).
  private(set) var liveCalendarVisibility: CalendarVisibility
  private(set) var liveDayWindow: DayWindow
  /// Demo's invented rules; its switches change them for the session, never stored.
  private var demoCalendarVisibility = DemoEnvironment.calendarVisibility
  /// When Today's `Not now` was pressed; nil when never.
  private(set) var calendarNotNow: Date?
  /// The tab Settings shows; Data after a launch, never stored (U-12, decision 5).
  var settingsTab = SettingsTab.data
  /// The row a status note or ⌥⌘, sent the owner to; the tab that holds it lands on it and
  /// clears it.
  var settingsTarget: SettingsRow?
  /// The row looked at last: ⌥⌘, goes on after it, and its tab's accent stays on it while it
  /// needs a look (decision 4). Closing Settings clears it (u12-approved.md, 1).
  private(set) var lastLooked: SettingsRow?

  /// The unit tests run inside the app (`project.yml`), so every test run launches it.
  nonisolated static var isTestHost: Bool {
    ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
  }

  /// A test host always gets Demo, before any setting is read (CLAUDE.md rule 5); any other
  /// launch gets Live when the setting says `live`.
  nonisolated static func source(isTestHost: Bool, settings: any AppSettings) -> Source {
    guard !isTestHost else { return .demo }
    return settings.source == Source.live.rawValue ? .live : .demo
  }

  /// Live reads the system calendars outside the test host only; the test host gets Demo's
  /// whatever the source (CLAUDE.md rule 5), and `live` is not called then.
  nonisolated static func calendarProvider(
    for source: Source, isTestHost: Bool, live: () -> any CalendarProvider
  ) -> any CalendarProvider {
    source == .live && !isTestHost ? live() : DemoEnvironment.calendarProvider()
  }

  /// The assistant over the owner's stored settings and Keychain; none in a test host, which
  /// touches neither (CLAUDE.md rule 5).
  static func assistantModel(isTestHost: Bool, live: () -> AssistantModel) -> AssistantModel? {
    isTestHost ? nil : live()
  }

  /// `environments` builds a source's environment on its first selection, once per process.
  /// Live's environment reads `vaultFolder`, which keeps its bookmark in `settings`. `calendars`
  /// builds a source's calendar provider on its first use; only `production()` names the
  /// system's, so no test reaches a live calendar store (CLAUDE.md rule 5). Without `assistant`
  /// there is one that stores nothing and has no Keychain.
  init(
    isTestHost: Bool = AppModel.isTestHost, settings: any AppSettings,
    vaultFolder: VaultFolder? = nil, workbookFile: WorkbookFile? = nil,
    timeLogExports: TimeLogExports? = nil, backup: StoreBackup? = nil,
    assistant: AssistantModel? = nil,
    linkOpener: @MainActor (OpenerSources) -> LinkOpener = {
      LinkOpener.production($0, dataFolder: nil)
    },
    weekCopier: WeekCopier? = nil,
    calendars: @escaping @MainActor (Source) -> any CalendarProvider = { _ in
      DemoEnvironment.calendarProvider()
    },
    environments: @escaping @MainActor (Source) -> AppEnvironment?
  ) {
    self.isTestHost = isTestHost
    self.settings = settings
    self.environments = environments
    calendarProviders = calendars
    liveAssistant =
      assistant ?? AssistantModel(settings: AssistantSettings(storage: nil), keys: NoKeyStore())
    let vaultFolder = vaultFolder ?? VaultFolder(settings: settings)
    let workbookFile = workbookFile ?? WorkbookFile(settings: settings)
    let timeLogExports = timeLogExports ?? TimeLogExports(settings: settings)
    self.vaultFolder = vaultFolder
    self.workbookFile = workbookFile
    self.timeLogExports = timeLogExports
    self.backup =
      backup ?? StoreBackup(folder: BackupFolder(settings: settings), vault: vaultFolder)
    self.linkOpener = linkOpener(
      OpenerSources(vault: vaultFolder, workbook: workbookFile, timeLog: timeLogExports))
    self.weekCopier = weekCopier ?? .production()
    source = Self.source(isTestHost: isTestHost, settings: settings)
    deadlineRule = settings.deadlineRule
    milestoneRule = settings.milestoneRule
    liveCalendarVisibility = settings.calendarVisibility
    liveDayWindow = settings.dayWindow
    calendarNotNow = settings.calendarNotNow
  }

  /// Demo only, with no settings; for tests, which name no language unless they test one.
  /// `production()` passes the app language's names through `StandardSettings` (U-5).
  convenience init(environment: AppEnvironment?, isTestHost: Bool = AppModel.isTestHost) {
    self.init(
      isTestHost: isTestHost, settings: NoSettings(names: .english),
      environments: { $0 == .demo ? environment : nil })
  }

  convenience init(
    snapshot: URL? = DemoEnvironment.bundledSnapshot, isTestHost: Bool = AppModel.isTestHost
  ) {
    self.init(
      environment: snapshot.flatMap { try? AppEnvironment.demo(snapshot: $0) },
      isTestHost: isTestHost)
  }

  /// The default tag names of the app's language: there is no language picker yet (ADR-0009),
  /// so the first of the localizations the system chose for the bundle (U-5).
  nonisolated static func tagNames(_ preferredLocalizations: [String]) -> TagNames {
    TagNames.defaults(language: preferredLocalizations.first)
  }

  /// The app's own: the setting, the bundled Demo and Live in Application Support.
  static func production() -> AppModel {
    let settings = StandardSettings(names: tagNames(Bundle.main.preferredLocalizations))
    let vault = VaultFolder(settings: settings)
    let workbook = WorkbookFile(settings: settings)
    let timeLog = TimeLogExports(settings: settings)
    // The data folder's files for `Show in Finder`; none in a test host, which never computes
    // a path in the home folder (CLAUDE.md rule 5).
    let dataFolder =
      isTestHost ? nil : applicationSupport().map { AppEnvironment.dataFolderFiles(base: $0) }
    // The one place that names the real Keychain and the assistant's stored settings.
    let assistant = assistantModel(
      isTestHost: isTestHost,
      live: {
        AssistantModel(
          settings: AssistantSettings(storage: UserDefaults.standard),
          keys: AssistantKeychain.live(provider: ClaudeFacts.account))
      })
    let model = AppModel(
      settings: settings, vaultFolder: vault, workbookFile: workbook, timeLogExports: timeLog,
      assistant: assistant,
      linkOpener: { LinkOpener.production($0, dataFolder: dataFolder) },
      calendars: {
        calendarProvider(for: $0, isTestHost: isTestHost, live: { EventKitCalendarProvider() })
      },
      environments: { source in
        switch source {
        case .demo:
          DemoEnvironment.bundledSnapshot.flatMap { try? AppEnvironment.demo(snapshot: $0) }
        case .live:
          applicationSupport().flatMap {
            AppEnvironment.live(base: $0, vault: vault, workbook: workbook, timeLog: timeLog)
          }
        }
      })
    model.closeStores(onTerminationOf: .default)
    return model
  }

  /// Quit closes every store built, so its data is in the main file (the #46 follow-up). The
  /// block runs on the posting thread, the main one, before the app exits.
  func closeStores(onTerminationOf center: NotificationCenter) {
    termination = center.addObserver(
      forName: NSApplication.willTerminateNotification, object: nil, queue: nil
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.closeStores() }
    }
  }

  /// What quitting was already held for, by its content, so a change since counts as new.
  @ObservationIgnored private var heldFor: (texts: Set<LogTextModel.Unsaved>, rows: [AddTimeRow]) =
    ([], [])

  /// What is typed in Live. Demo's store ends with the app, so nothing of Demo's waits or holds.
  private var typed: (text: LogTextModel, addTime: AddTimeModel)? {
    feeds[.live].map { ($0.logText, $0.addTime) }
  }

  /// A text to keep or to delete is not written yet, also while Demo is shown (LT4b, author 4), or
  /// rows are typed and not stored (`lt4b-quit.md`).
  var quitWaits: Bool { typed.map { $0.text.hasWrites || !$0.addTime.typedRows.isEmpty } ?? false }

  /// Asks in a dialog while Demo is shown; true quits. Tests answer in its place.
  @ObservationIgnored var asksToQuit: @MainActor () -> Bool = AppModel.askToQuit
  /// Opens a main window; set by the first one.
  @ObservationIgnored var openMainWindow: (@MainActor () -> Void)?

  /// Writes the texts before the stores close. False holds the quit: a text could not be kept in
  /// time, or typed rows wait. Only once for the same ones, so the next ⌘Q quits (owner,
  /// 2027-01-01). A held quit has replaced no read text and deleted none (PR #146 round 1).
  func settleBeforeQuit(within limit: Duration = .seconds(2)) async -> Bool {
    guard let text = typed?.text else { return true }
    var deadline = ContinuousClock.now + limit
    var agreed = false
    for edits in [false, true] {
      await Self.finish(Task { await text.saveForQuit(edits: edits) }, deadline)
      guard !agreed, wouldLose(edits: edits) else { continue }
      // Nothing of Live's comes up by itself over Demo.
      guard source == .demo, asksToQuit() else {
        if source == .live { showWhatHolds(edits: edits) }
        return false
      }
      agreed = true
      // His answer may have taken longer than the limit, which is the store's alone.
      deadline = ContinuousClock.now + limit
    }
    await Self.finish(Task { await text.deleteForQuit() }, deadline)
    return true
  }

  /// Until the task has ended or the time is up. Not a task group, which would wait for a write
  /// that never ends.
  private static func finish(_ task: Task<Void, Never>, _ deadline: ContinuousClock.Instant) async {
    let (ended, end) = AsyncStream.makeStream(of: Void.self)
    Task {
      await task.value
      end.finish()
    }
    let timer = Task {
      try? await Task.sleep(until: deadline)
      end.finish()
    }
    for await _ in ended {}
    timer.cancel()
  }

  /// Something would be lost that no ⌘Q was held for yet.
  private func wouldLose(edits: Bool) -> Bool {
    guard let typed else { return false }
    let rows = typed.addTime.typedRows
    return !Set(typed.text.unsaved(edits: edits)).isSubset(of: heldFor.texts)
      || !(rows.isEmpty || rows == heldFor.rows)
  }

  /// Said where it waits; the next ⌘Q quits.
  private func showWhatHolds(edits: Bool) {
    guard let typed else { return }
    let texts = typed.text.unsaved(edits: edits)
    heldFor = (Set(texts), typed.addTime.typedRows)
    selection = .time
    if !texts.isEmpty { typed.text.quitWasHeld() }
    if !heldFor.rows.isEmpty { typed.addTime.quitWasHeld() }
  }

  /// The held quit's window comes forward, or a new one opens on what is not stored. Over Demo the
  /// dialog has said it.
  func comeForward(_ window: NSWindow?) {
    if let window {
      window.makeKeyAndOrderFront(nil)
    } else if source == .live {
      openMainWindow?()
    }
  }

  private static func askToQuit() -> Bool {
    let alert = NSAlert()
    alert.messageText = String(
      localized: "Something you typed in Live isn’t stored yet. Quitting loses it.")
    // The first button is the default one.
    alert.addButton(withTitle: String(localized: "Don’t Quit"))
    alert.addButton(withTitle: String(localized: "Quit"))
    return alert.runModal() == .alertSecondButtonReturn
  }

  /// Once; a source never selected is not built for it.
  func closeStores() {
    guard !closed else { return }
    closed = true
    for feed in feeds.values { feed.environment?.close?() }
  }

  /// The data folder's base; only this entry point and the CLI's name it.
  private static func applicationSupport() -> URL? {
    try? FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
  }

  private var feed: SourceFeed? { feeds[source] }
  var state: State { feed?.state ?? .loading }
  var lastImport: ImportRun? { feed?.lastImport }
  var clock: ImportClock { feed?.clock ?? DemoEnvironment.clock }
  var isImporting: Bool { feed?.isImporting ?? false }
  var importStartedAt: Date? { feed?.importStartedAt }
  var importOutcomes: Int { feed?.importOutcomes ?? 0 }
  var droppedRequests: Int { feed?.droppedRequests ?? 0 }
  var omniFocusState: OmniFocusState? { feed?.omniFocusState }
  var lastFailure: ImportFailure? { feed?.lastFailure }
  var omniFocusNote: SourceFeed.OmniFocusNote? { feed?.omniFocusNote }
  /// The last workbook step's outcome; nil before one (X4b). Demo's workbook is invented (X5).
  var workbookStatus: WorkbookStatus? { feed?.workbookStatus }
  /// The last aTimeLogger step's outcome; nil before one, and in Demo, which has none (AT).
  var timeLogStatus: TimeLogStatus? { feed?.timeLogStatus }
  /// The exports' times and days from the last step that stored a whole read; nil before one (TD).
  var timeLogDays: TimeLogExportDays? { feed?.timeLogDays }
  /// The stored day boundaries, read with the entries and on their own (TD).
  var dayBoundaries: DayBoundariesRead { feed?.dayBoundaries ?? .notRead }
  /// The last pass over the hours, with or without a commit (U-17); nil before one.
  var hoursPass: HoursPass? { feed?.hoursPass }
  /// The last pass that read a source or found it as stored (PR #141 round 1).
  var hoursUpdated: HoursPass? { feed?.hoursUpdated }
  /// The last attempt at that pass could not read the store (U-17).
  var hoursStoreUnreadable: Bool { feed?.hoursStoreUnreadable ?? false }
  /// The hours are read alone, and it is shown: `Updating…` (U-17).
  var isReadingHours: Bool { feed?.isReadingHours ?? false }
  /// When the running read of the hours started; the hours' rows read `Reading…` (U-8, U-17).
  var hoursStartedAt: Date? { feed?.hoursStartedAt }
  var hoursOutcomes: Int { feed?.hoursOutcomes ?? 0 }
  /// The last read of the store's time entries did not succeed (U-3).
  var loggedTimeUnreadable: Bool { feed?.loggedTimeUnreadable ?? false }
  /// The shown source's add-time window (LT2c); nil when its environment could not be built.
  var addTime: AddTimeModel? { feed?.environment == nil ? nil : feed?.addTime }
  /// Its texts (LT4b), as `addTime`.
  var logText: LogTextModel? { feed?.environment == nil ? nil : feed?.logText }
  /// What Line detail's Hours workbook row reads besides the overview (U-4), and its aTimeLogger
  /// section (U-9), which Demo has none of.
  var lineWorkbook: LineDetailScreen.WorkbookSource {
    LineDetailScreen.WorkbookSource(
      mapping: feed?.workbookMapping,
      workbookChosen: source != .live || workbookFile.chosen != nil,
      timeLog: source == .live
        ? LineDetailScreen.TimeLogSource(
          mapping: feed?.timeLogMapping, folderChosen: timeLogExports.chosen != nil)
        : nil)
  }
  /// Nil when the source's environment could not be built.
  var mapping: MappingState? { feed?.environment?.mapping }
  var storeUnreadable: Bool { feed?.storeUnreadable ?? false }
  var storeChecked: Bool { feed?.storeChecked ?? false }
  var heldLineRemoval: [Line] { feed?.heldLineRemoval ?? [] }
  var removalApproved: Bool { feed?.removalApproved ?? false }
  var removalKept: Bool { feed?.removalKept ?? false }

  /// Starts the selected source's feed and calendar. Idempotent.
  func start() {
    feed(for: source).start()
    calendar.resume()
  }

  /// The Settings picker. The first selection of a source starts its feed (a launch import);
  /// a switch back to it imports as ⌘R does (owner, 2026-11-05). The source left imports
  /// nothing until then (owner, 2026-11-07). A test host never selects Live and never writes
  /// the setting.
  func select(_ new: Source) {
    guard new != source, !(isTestHost && new == .live) else { return }
    settings.setSource(new.rawValue)
    feeds[source]?.pause()
    calendarFeeds[source]?.pause()
    source = new
    if let feed = feeds[new] { feed.refresh() } else { feed(for: new).start() }
    calendar.resume()
  }

  /// ⌘R.
  func refresh() {
    feed?.refresh()
  }

  /// Remove N lines: approves exactly the held set and imports as ⌘R (S4-4e).
  func approveHeldRemoval() {
    feed?.approveHeldRemoval()
  }

  /// The folder a picker returned (S4-4d): kept when it is an Obsidian vault, then read at once
  /// in Live; otherwise nothing is saved and the row says why.
  func chooseVault(_ url: URL) {
    do throws(VaultFolder.Refusal) {
      try vaultFolder.choose(url)
      vaultRefusal = nil
      if source == .live { refresh() }
    } catch {
      vaultRefusal = error
    }
  }

  /// The file a picker returned (X4b): kept as a bookmark, then read at once in Live, as the
  /// vault's row does; otherwise nothing is saved and the row says so.
  func chooseWorkbook(_ url: URL) {
    do throws(VaultFolder.Refusal) {
      try workbookFile.choose(url)
      workbookRefused = false
      if source == .live { refresh() }
    } catch {
      workbookRefused = true
    }
  }

  /// The folder a picker returned for aTimeLogger's exports (AT), as `chooseWorkbook`.
  func chooseTimeLog(_ url: URL) {
    do throws(VaultFolder.Refusal) {
      try timeLogExports.choose(url)
      timeLogRefused = false
      if source == .live { refresh() }
    } catch {
      timeLogRefused = true
    }
  }

  /// Live's open store, while Live is shown: what the export reads (BK).
  var liveStore: (any Store)? { source == .live ? feed?.environment?.store : nil }
  /// Whether `Back Up Now` has a store and a folder, and no copy is running.
  var canBackUp: Bool {
    source == .live && backup.copying != nil && backup.folder.chosen != nil && !backup.isCopying
  }

  /// The rows the status bar's notes name, in their order (U-12).
  var rowsNeedingALook: [SettingsRow] { SettingsRow.needingALook(LiveNote.notes(self)) }

  /// A status note's click: Settings on its row.
  func lookAt(_ row: SettingsRow) {
    settingsTab = row.tab
    settingsTarget = row
    lastLooked = row
  }

  /// ⌥⌘,: the row after the one looked at last; nil, changing nothing, when none needs a look.
  @discardableResult
  func lookAtNext() -> SettingsRow? { lookAtNext(in: rowsNeedingALook) }

  @discardableResult
  func lookAtNext(in rows: [SettingsRow]) -> SettingsRow? {
    guard let row = SettingsRow.next(after: lastLooked, in: rows) else { return nil }
    lookAt(row)
    return row
  }

  /// The Settings window closed: ⌥⌘, starts again at the first row; the tab stays.
  func settingsClosed() {
    lastLooked = nil
    settingsTarget = nil
  }

  /// Settings opened, or its source changed: whether there is a key, never the key. Demo's is
  /// invented and touches no Keychain (LT3d).
  func lookAtAssistantKey() async { await assistant.lookAtKey() }

  /// The Assistant tab's rows with a `●`; none in Demo.
  var assistantRowsNeedingALook: [SettingsRow] {
    source == .live ? assistant.rowsNeedingALook(lines: assistantLines) : []
  }

  private var assistantLines: LinesRead { assistantLines(of: source) }

  private func assistantLines(of source: Source) -> LinesRead {
    guard case .loaded(let overview)? = feeds[source]?.state else { return .unreadable }
    return AssistantInput.lines(of: overview.workspace)
  }

  /// Taken when Read is pressed (LT4b); in Demo it makes no provider.
  func assistantReading() -> AssistantReading { assistant.reading(isDemo: source == .demo) }

  /// What a request would be built from now.
  func assistantInput(_ locale: Locale) -> AssistantInput { assistantInput(locale, of: source) }

  /// Of a source given, which a Read keeps while the one shown changes (LT4b, author 5).
  private func assistantInput(_ locale: Locale, of source: Source) -> AssistantInput {
    let (feed, assistant) = (feeds[source], assistant(of: source))
    let mapping = feed?.timeLogMapping.map(AddTimeModel.mappingState) ?? .absent
    var mappingUnreadable = false
    if case .invalid = mapping { mappingUnreadable = true }
    let lines = assistantLines(of: source)
    let categoryNames = TimeWeekScreen.categoryNames(locale)
    return AssistantInput(
      lines: lines, categoryNames: categoryNames, mappingUnreadable: mappingUnreadable,
      leftOut: assistant.leftOut,
      names: assistant.sendsNames ? namesThatGo(lines, categoryNames, mapping, of: source) : nil)
  }

  private struct NamesKey: Equatable {
    let source: Source
    let feed: Int?
    let hours: HoursRead
    let leftOut: LeftOutRead
    let categoryNames: [LifeCategoryKey: String]
  }

  /// Chosen from the mapping file and the hours the app holds: at least the last 365 days, and all
  /// of last year (owner, 2027-01-01), as the reading's own lookup is built (`AddTimeModel.context`).
  private func namesThatGo(
    _ lines: LinesRead, _ categoryNames: [LifeCategoryKey: String], _ mapping: TimeLogMappingState,
    of source: Source
  ) -> NamesThatGo {
    let (feed, assistant) = (feeds[source], assistant(of: source))
    // Read through the observed properties, so a view that shows the names follows their changes.
    let rows = feed?.timeRows ?? []
    let key = NamesKey(
      source: source, feed: feed?.revision, hours: feed?.hoursRead ?? .notReadYet,
      leftOut: assistant.leftOut, categoryNames: categoryNames)
    if let namesBuilt, namesBuilt.key == key { return namesBuilt.names }
    var read: [Line] = []
    if case .read(let all) = lines { read = all }
    let entries = rows.map(\.value)
    let names = ActivityLines(
      mapping: mapping, lines: read, typed: rows,
      phone: entries.filter { $0.source == .atimelogger }
    ).namesThatGo(
      entries: entries, hours: key.hours, leftOut: key.leftOut, categoryNames: categoryNames)
    namesBuilt = (key, names)
    return names
  }

  /// Opens a task, project or note of the workspace shown, through the one opener; nothing
  /// while no workspace is shown, except the targets that need none: System Settings (S4-3d)
  /// and Settings' next steps (U-12); nothing in Demo (owner, 2026-11-25). The task is for tests.
  @discardableResult
  func open(_ target: OpenTarget) -> Task<OpenOutcome, Never>? {
    var overview: Overview?
    if case .loaded(let shown) = state { overview = shown }
    guard overview != nil || target.needsNoWorkspace else { return nil }
    let isDemo = source == .demo
    return Task { await linkOpener.open(target, in: overview, isDemo: isDemo) }
  }

  /// The selected source's calendar.
  var calendar: CalendarFeed {
    if let feed = calendarFeeds[source] { return feed }
    let feed = CalendarFeed(provider: calendarProviders(source))
    calendarFeeds[source] = feed
    return feed
  }

  /// A calendar of its own for one window's Day (TD): it reads the day that window shows, so two
  /// windows on two days never show each other's events. The window resumes and pauses it.
  func dayCalendar() -> CalendarFeed {
    CalendarFeed(provider: calendarProviders(source))
  }

  /// Show and Counts as busy: Demo's invented ones, in memory only; Live's stored (owner,
  /// 2026-11-27).
  var calendarVisibility: CalendarVisibility {
    source == .demo ? demoCalendarVisibility : liveCalendarVisibility
  }

  /// Demo always spans 08:00–22:00, as `design/demo-data.md` draws it (owner, 2026-11-27).
  var dayWindow: DayWindow { source == .demo ? .standard : liveDayWindow }

  /// What the Day rail reads, in `calendar`'s zone (Today's).
  func dayRailInput(calendar zone: Calendar) -> DayRailInput {
    let feed = calendar
    var input = DayRailInput(
      events: feed.events, visibility: calendarVisibility, calendars: feed.calendars,
      window: dayWindow, isFrozen: source == .demo)
    input.row = CalendarRow(
      access: feed.access, notNow: calendarNotNow, now: clock.wall(), calendar: zone)
    input.isConnecting = feed.isConnecting
    input.connect = { [weak self] in self?.calendar.connect() }
    input.notNow = { [weak self] in self?.calendarNotNowPressed() }
    return input
  }

  /// Today's day, which the calendar reads.
  func showCalendarDay(_ day: DateInterval) {
    calendar.show(day: day)
  }

  /// Settings → Calendars' switches, applied at once from the events held: Demo's in memory
  /// only; Live's stored, then read back, so what shows is what is stored (owner, 2026-11-27).
  func setCalendarSetting(_ setting: CalendarSetting, for id: CalendarID) {
    guard source == .live else {
      demoCalendarVisibility.stored[id] = setting
      return
    }
    settings.setCalendarSetting(setting, for: id)
    liveCalendarVisibility = settings.calendarVisibility
  }

  /// Live's only: Demo always spans 08:00–22:00.
  func setDayWindow(_ window: DayWindow) {
    guard source == .live else { return }
    settings.setDayWindow(window)
    liveDayWindow = settings.dayWindow
  }

  /// Today's `Not now`: the connect row hides for 30 days, in every window (owner, 2026-11-27).
  func calendarNotNowPressed() {
    let now = clock.wall()
    calendarNotNow = now
    settings.setCalendarNotNow(now)
  }

  /// Settings → Deadlines: stored, then every source built shows it at once, without an import.
  func setDeadlineRule(_ rule: DeadlineRule) {
    guard rule != deadlineRule else { return }
    deadlineRule = rule
    settings.setDeadlineRule(rule)
    for feed in feeds.values { feed.deadlineRule = rule }
  }

  /// The Tag field's draft, committed with the current mode; returns the tag as stored, which
  /// the field then shows: empty for the language's name, its placeholder (U-5). An unchanged
  /// draft writes nothing; clearing a typed name equal to the default is a change.
  func commitDeadlineTag(_ draft: String) -> String {
    setDeadlineRule(
      DeadlineRule(mode: deadlineRule.mode, tag: draft, fallback: deadlineRule.fallback))
    return deadlineRule.typed
  }

  /// Settings → Milestones (U-5): stored, then every source built shows it at once, without an
  /// import.
  func setMilestoneRule(_ rule: MilestoneRule) {
    guard rule != milestoneRule else { return }
    milestoneRule = rule
    settings.setMilestoneRule(rule)
    for feed in feeds.values { feed.milestoneRule = rule }
  }

  /// The milestone Tag field's draft, as `commitDeadlineTag`.
  func commitMilestoneTag(_ draft: String) -> String {
    setMilestoneRule(MilestoneRule(tag: draft, fallback: milestoneRule.fallback))
    return milestoneRule.typed
  }

  /// For tests: `start()`, then wait until the first import has ended (bounded).
  func load() async {
    start()
    guard feed?.environment != nil else { return }
    for _ in 0..<1_000 where importOutcomes == 0 {
      try? await Task.sleep(for: .milliseconds(10))
    }
  }

  private func feed(for source: Source) -> SourceFeed {
    if let feed = feeds[source] { return feed }
    let feed = SourceFeed(
      environment: environments(source), deadlineRule: deadlineRule, milestoneRule: milestoneRule)
    feeds[source] = feed
    feed.logText.source = LogTextSource(
      assistant: assistant(of: source), isDemo: source == .demo,
      input: { [weak self] in self?.assistantInput($0, of: source) })
    if source == .live, let copying = feed.environment?.copying { backup.start(copying) }
    return feed
  }

  /// Read again on every minute's tick of the status bar.
  func freshness() -> Freshness? {
    lastImport.map { Freshness(finishedAt: $0.finishedAt, now: clock.wall()) }
  }

  /// `Hours updated …`: while the last pass that read a source was not part of a commit, so the
  /// hours are newer than `Updated …` (u17-decisions A). A pass whose sources were all refused or
  /// not chosen counts for nothing (PR #141 round 1, the owner's decision).
  func hoursFreshness() -> Freshness? {
    guard let updated = hoursUpdated, !updated.committed else { return nil }
    return Freshness(finishedAt: updated.finishedAt, now: clock.wall())
  }
}

/// No setting is read or written.
struct NoSettings: AppSettings {
  /// The tag names an untyped tag stands for (U-5).
  let names: TagNames
  var source: String? { nil }
  func setSource(_ value: String) {}
  var vaultBookmark: StoredBookmark? { nil }
  func setVaultBookmark(_ value: StoredBookmark) {}
  var workbookBookmark: StoredBookmark? { nil }
  func setWorkbookBookmark(_ value: StoredBookmark) {}
  var backupBookmark: StoredBookmark? { nil }
  func setBackupBookmark(_ value: StoredBookmark) {}
  var timeLogBookmark: StoredBookmark? { nil }
  func setTimeLogBookmark(_ value: StoredBookmark) {}
  var deadlineRule: DeadlineRule {
    DeadlineRule(mode: .allDueDates, tag: "", fallback: names.deadline)
  }
  func setDeadlineRule(_ value: DeadlineRule) {}
  var milestoneRule: MilestoneRule { MilestoneRule(tag: "", fallback: names.milestone) }
  func setMilestoneRule(_ value: MilestoneRule) {}
  var calendarVisibility: CalendarVisibility { CalendarVisibility() }
  func setCalendarSetting(_ value: CalendarSetting, for id: CalendarID) {}
  var dayWindow: DayWindow { .standard }
  func setDayWindow(_ value: DayWindow) {}
  var calendarNotNow: Date? { nil }
  func setCalendarNotNow(_ value: Date) {}
}
