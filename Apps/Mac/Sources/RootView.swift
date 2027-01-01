import AppKit
import MoonShineCore
import SwiftUI

/// The sidebar's entries; a plain path for auto-merge (scripts/guard/plain-rules.mjs), so a slice
/// that adds a screen need not touch AppModel.swift.
enum SidebarItem: Hashable {
  /// The sidebar's first row and ⌘0; the app still opens on Today (HZ-2; `horizons.md`).
  case horizons
  case today
  case week
  case lines
  case time
  /// The review: the sidebar's last row, ⌘7 and the View menu (U-13; `quarterly-review.md`).
  case quarterReview
}

extension EnvironmentValues {
  /// Opens the quarterly review on its default quarter (R1b: Today's two links); set by
  /// `RootView`, nil elsewhere, where the links are not shown.
  @Entry var openQuarterReview: (@MainActor () -> Void)? = nil
}

struct RootView: View {
  @Bindable var model: AppModel
  /// The review's mode, remembered per window (`design/screens/year-review.md`); here, not in
  /// the review, so ⌃⌘1 / ⌃⌘2 set it from any screen (U-8).
  @SceneStorage("review.mode") private var reviewMode = ReviewMode.quarter
  /// Horizons' quarter, choice and open Line detail while the window is open; never stored.
  @State private var horizons = HorizonsWindowState()
  /// This window, brought forward when ⌃⌘1 / ⌃⌘2 or ⌘L come from Settings.
  @State private var window: NSWindow?
  /// ⌘L's request once this window took it, for Time's add-time host (U-19a).
  @State private var addTimeAsk = AddTimeAsk()
  @Environment(\.openWindow) private var openWindow

  /// The sidebar's ideal width.
  static let sidebarWidth: CGFloat = 200
  /// The main window group's id, which `openWindow` names.
  static let windowID = "main"

  /// The open main window a ⌃⌘1 / ⌃⌘2 request goes to: the key one, else the frontmost, else a
  /// minimised one. Nil when none is open: then the command opens one (owner, 2026-12-22, PR
  /// #116 round 1), whose view takes the request, so a request never waits (U-8).
  @MainActor static func reviewTarget(among windows: [NSWindow], ordered: [NSWindow])
    -> NSWindow?
  {
    let open = windows.filter { $0.isVisible || $0.isMiniaturized }
    return open.first(where: \.isKeyWindow)
      ?? ordered.first(where: { candidate in open.contains { $0 === candidate } })
      ?? open.first
  }

  /// The target among this run's main windows.
  @MainActor static func reviewTarget() -> NSWindow? {
    reviewTarget(among: mainWindows.allObjects, ordered: NSApp.orderedWindows)
  }

  /// A pending ⌃⌘1 / ⌃⌘2 (U-8): the review in that mode, the request cleared. False when none.
  @MainActor static func applyReviewRequest(_ model: AppModel, to mode: inout ReviewMode) -> Bool {
    guard let request = model.reviewModeRequest else { return false }
    mode = request
    model.selection = .quarterReview
    model.reviewModeRequest = nil
    return true
  }

  /// A pending ⌘L (U-19a): Time chosen, where he stays afterwards, and the request cleared. False
  /// when none.
  @MainActor static func applyAddTimeRequest(_ model: AppModel) -> Bool {
    guard model.addTimeRequest else { return false }
    model.selection = .time
    model.addTimeRequest = false
    return true
  }

  var body: some View {
    NavigationSplitView {
      // Month joins with its view in the usage period (owner, 2026-10-28).
      List(selection: $model.selection) {
        Label("Horizons", systemImage: "mountain.2").tag(SidebarItem.horizons)
        Label("Today", systemImage: "sun.max").tag(SidebarItem.today)
        Label("Week", systemImage: "calendar").tag(SidebarItem.week)
        Label("Lines", systemImage: "chart.bar").tag(SidebarItem.lines)
        Label("Time", systemImage: "clock").tag(SidebarItem.time)
        // From another screen the review opens on its default period, as with ⌘7: its period
        // is the review's own state, which goes when another screen is chosen (U-13).
        Label("Review", systemImage: "text.magnifyingglass").tag(SidebarItem.quarterReview)
      }
      .navigationSplitViewColumnWidth(min: 180, ideal: Self.sidebarWidth)
    } detail: {
      // The bar takes its own height, so no row ends under it (owner, 2026-11-11).
      VStack(spacing: 0) {
        content.frame(maxHeight: .infinity)
          .environment(\.addTimeAsk, addTimeAsk)
        StatusBar(model: model, horizonsKeys: horizonsShown)
      }
      .toolbar {
        // The same request as ⌘R, whose shortcut stays on the menu item (S4-3c-2).
        Button {
          model.refresh()
        } label: {
          Label("Refresh", systemImage: "arrow.clockwise")
        }
        .help(Text("Refresh (⌘R)"))
        SettingsLink {
          Label("Settings", systemImage: "gearshape")
        }
        .help(Text("Settings (⌘,)"))
      }
    }
    .background(
      WindowReader {
        window = $0
        if let window = $0 { Self.mainWindows.add(window) }
      }
    )
    // For a quit held when no window is open (PR #146 round 1).
    .onAppear { model.openMainWindow = { openWindow(id: Self.windowID) } }
    // Every main window sees the request; only the one it is for applies it (U-8 round 1).
    // Demo and Live are other workspaces: Horizons starts again (owner, 2026-12-30, HZ-2).
    .onChange(of: model.source) { horizons = HorizonsWindowState() }
    .onChange(of: model.reviewModeRequest, initial: true) { takeReviewRequest() }
    .onChange(of: model.addTimeRequest, initial: true) { takeAddTimeRequest() }
    .onChange(of: window) {
      takeReviewRequest()
      takeAddTimeRequest()
    }
  }

  /// The main windows of this run, so a request goes to one of them only.
  @MainActor private static let mainWindows = NSHashTable<NSWindow>.weakObjects()

  /// The target window takes a pending ⌃⌘1 / ⌃⌘2 and comes forward; every other leaves it alone.
  /// With none open yet, the window the command just opened takes it as soon as it has one.
  private func takeReviewRequest() {
    guard let window, model.reviewModeRequest != nil else { return }
    guard (Self.reviewTarget() ?? window) === window,
      Self.applyReviewRequest(model, to: &reviewMode)
    else { return }
    if window.isMiniaturized { window.deminiaturize(nil) }
    window.makeKeyAndOrderFront(nil)
  }

  /// The same for ⌘L (U-19a): the target window shows Time, comes forward, and asks its Time to
  /// open the add-time window.
  private func takeAddTimeRequest() {
    guard let window, model.addTimeRequest else { return }
    guard (Self.reviewTarget() ?? window) === window, Self.applyAddTimeRequest(model) else {
      return
    }
    addTimeAsk.pending = true
    if window.isMiniaturized { window.deminiaturize(nil) }
    window.makeKeyAndOrderFront(nil)
  }

  /// Horizons' page itself shows: chosen, read, no Line detail on top (PR #140 round 1).
  private var horizonsShown: Bool {
    guard model.selection == .horizons, case .loaded = model.state else { return false }
    return horizons.path.isEmpty
  }

  @ViewBuilder private var content: some View {
    if case .loaded(let overview) = model.state {
      // Dates follow the workspace's zone, so Demo reads the same on any Mac.
      let zone = overview.workspace.timeZone
      Group {
        switch model.selection {
        case .horizons:
          HorizonsDetail(overview: overview, workbook: model.lineWorkbook, state: $horizons)
        case .week: WeekView(overview: overview)
        case .lines:
          LinesDetail(
            overview: overview, workbook: model.lineWorkbook,
            unreadable: model.loggedTimeUnreadable)
        case .time:
          TimeWeekView(
            overview: overview, unreadable: model.loggedTimeUnreadable, addTime: model.addTime,
            copier: model.weekCopier, reads: WeekHoursText.reads(model),
            demo: model.source == .demo)
        case .quarterReview:
          QuarterReviewView(
            overview: overview, unreadable: model.loggedTimeUnreadable, mode: $reviewMode)
        case .today, nil: TodayDetail(model: model, overview: overview)
        }
      }
      .environment(\.openQuarterReview) { model.selection = .quarterReview }
      .environment(\.timeZone, zone)
      .environment(\.calendar, TodayFormat.calendar(zone))
      .environment(\.dayRailInput, model.dayRailInput(calendar: overview.calendar))
      .onChange(of: overview.calendar.dateInterval(of: .day, for: overview.now), initial: true) {
        _, day in
        if let day { model.showCalendarDay(day) }
      }
      // Another source is another workspace: an open Line detail goes back to Lines.
      .id(model.source)
    } else {
      switch TodayPlaceholder(model) {
      case .importing, nil:
        ProgressView()
      case .demoUnavailable:
        ContentUnavailableView("Demo data could not be loaded.", systemImage: "tray")
      case .liveUnavailable:
        ContentUnavailableView("Live data could not be opened.", systemImage: "tray")
      case .notReadYet(let note):
        ContentUnavailableView {
          Label("MoonShine has not read OmniFocus yet", systemImage: "tray")
        } description: {
          note.map(OmniFocusWords.text) ?? Text("Press ⌘R to read OmniFocus")
        }
      }
    }
  }
}

/// Hands back the window its view is in, once it is in one.
struct WindowReader: NSViewRepresentable {
  let found: (NSWindow?) -> Void

  func makeNSView(context: Context) -> Reporter {
    let view = Reporter()
    view.found = found
    return view
  }

  func updateNSView(_ view: Reporter, context: Context) {}

  final class Reporter: NSView {
    var found: ((NSWindow?) -> Void)?

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      found?(window)
    }
  }
}

/// What Today shows instead of data. Nil when it shows data.
enum TodayPlaceholder: Equatable {
  case importing
  case demoUnavailable
  /// Live's folder, store or script could not be opened, or its store cannot be read: never
  /// "not read yet", which would invite an import over a store that holds history.
  case liveUnavailable
  /// With the note, or none: then ⌘R reads OmniFocus.
  case notReadYet(SourceFeed.OmniFocusNote?)

  @MainActor init?(_ model: AppModel) {
    switch (model.state, model.source) {
    case (.loaded, _): return nil
    case (_, _) where model.isImporting: self = .importing
    case (.loading, .demo): self = .importing
    case (.unavailable, .demo): self = .demoUnavailable
    // Until the store has been looked at, a store with history must not read "not read yet".
    case (.loading, .live):
      self = model.storeChecked ? .notReadYet(model.omniFocusNote) : .importing
    case (.unavailable, .live):
      // A failed first import names its kind; nothing named means Live could not be opened.
      let note = model.omniFocusNote
      self = model.storeUnreadable || note == nil ? .liveUnavailable : .notReadYet(note)
    }
  }
}

/// The words of an OmniFocus note; no "failed" (CLAUDE.md rule 8).
enum OmniFocusWords {
  static func text(_ note: SourceFeed.OmniFocusNote) -> Text {
    switch note {
    case .notRunning: Text("OmniFocus is not running")
    case .failure(.providerNotRunning): Text("OmniFocus is not running")
    case .failure(.permissionDenied):
      Text(
        "MoonShine is not allowed to read OmniFocus yet — allow it in System Settings → Privacy & Security → Automation"
      )
    case .failure(.timedOut):
      Text(
        "OmniFocus did not answer in time. If macOS is asking for permission, answer it, then press ⌘R."
      )
    case .failure(.invalidSnapshot), .failure(.partialSnapshot):
      Text("OmniFocus sent data MoonShine cannot read")
    case .failure(.mappingInvalid):
      Text("The mapping file cannot be read — fix it, then quit MoonShine (⌘Q) and open it again")
    case .failure(.other): Text("The last import did not finish")
    }
  }
}

/// Live's sentences in the status bar, in order, beside its data.
enum LiveNote: Hashable {
  case notRunning
  /// The last run could not read OmniFocus; Settings says why (owner, 2026-11-24).
  case omniFocusUnreadable
  case importUnfinished
  /// Shown whatever OmniFocus' state: no import runs until a valid file and a relaunch (⌘Q,
  /// then open: reopening a running app keeps the file it read).
  case mappingInvalid
  case vault(VaultReason)
  /// After the vault's note: why the workbook's hours are not as the file has them (X4b).
  case workbook(WorkbookReason)
  /// After the workbook's: why aTimeLogger's days are not as the exports have them (AT).
  case timeLog(TimeLogReason)
  /// After aTimeLogger's: the last read of the stored time entries did not succeed, so a line
  /// may read quiet though it has logged time (U-3; owner, 2026-12-07).
  case loggedTimeUnreadable
  /// Last: a copy of the store was due and not made; Settings says why (BK).
  case backupUnfinished

  /// Why the vault was not read for the workspace shown, in the words of the Settings row.
  enum VaultReason: Hashable {
    case notChosen
    case unreadable
    case tooLarge
    case notReadYet
  }

  @MainActor static func notes(_ model: AppModel) -> [LiveNote] {
    var workspace: Workspace?
    if case .loaded(let overview) = model.state { workspace = overview.workspace }
    return notes(
      source: model.source, workspace: workspace, vault: VaultLine(model),
      omniFocusNote: model.omniFocusNote, mapping: model.mapping, workbook: WorkbookLine(model),
      timeLog: TimeLogLine(model), loggedTimeUnreadable: model.loggedTimeUnreadable,
      backup: BackupLine(model))
  }

  /// `workspace` is the one shown, nil while none is.
  static func notes(
    source: AppModel.Source, workspace: Workspace?, vault: VaultLine,
    omniFocusNote: SourceFeed.OmniFocusNote?, mapping: MappingState?, workbook: WorkbookLine,
    timeLog: TimeLogLine = .notChosen, loggedTimeUnreadable: Bool, backup: BackupLine
  ) -> [LiveNote] {
    guard source == .live else { return [] }
    var notes: [LiveNote] = []
    // With nothing shown, Today's placeholder says what OmniFocus did.
    if workspace != nil, let omniFocusNote, let note = note(omniFocusNote) { notes.append(note) }
    if mapping == .invalid { notes.append(.mappingInvalid) }
    // Only while the vault was not read for the workspace shown (owner, 2026-11-10), in the
    // Settings row's words (owner, 2026-11-24).
    if VaultLine.vaultNotRead(workspace) { notes.append(.vault(VaultReason(vault))) }
    // The Settings row's reason, shorter; never for a workbook not chosen or not read yet (X4b).
    if case .reason(let reason) = workbook { notes.append(.workbook(reason)) }
    if case .reason(let reason) = timeLog { notes.append(.timeLog(reason)) }
    if loggedTimeUnreadable { notes.append(.loggedTimeUnreadable) }
    if case .problem = backup { notes.append(.backupUnfinished) }
    return notes
  }

  /// An invalid file has its own note, from the mapping.
  private static func note(_ note: SourceFeed.OmniFocusNote) -> LiveNote? {
    switch note {
    case .notRunning, .failure(.providerNotRunning): .notRunning
    case .failure(.permissionDenied), .failure(.timedOut), .failure(.invalidSnapshot),
      .failure(.partialSnapshot):
      .omniFocusUnreadable
    case .failure(.other): .importUnfinished
    case .failure(.mappingInvalid): nil
    }
  }
}

extension LiveNote.VaultReason {
  /// Under `VaultLine.vaultNotRead` the row is one of the first three or not read yet.
  init(_ line: VaultLine) {
    switch line {
    case .notChosen: self = .notChosen
    case .unreadable: self = .unreadable
    case .tooLarge: self = .tooLarge
    case .notReadYet, .reading, .notReadInDemo, .folder: self = .notReadYet
    }
  }
}

/// The workbook's sentences (`design/copy.md` § Live source): the status bar's short reason, and
/// the Settings row's, which adds the next step. None says "failed" (owner, 2026-12-05).
enum WorkbookWords {
  static func short(_ reason: WorkbookReason) -> Text {
    Text(shortWords(reason))
  }

  /// The status bar's words, which the copied week repeats (U-15, decision A).
  static func shortWords(_ reason: WorkbookReason) -> LocalizedStringResource {
    switch reason {
    case .fileMissing: "Workbook not found"
    case .permissionDenied: "Workbook not allowed"
    case .notDownloaded: "Workbook only in the cloud"
    case .tooLarge: "Workbook too large to read"
    case .unreadable: "Workbook can't be read"
    case .mappingMissing: "Workbook mapping file not found"
    case .mappingInvalid: "Workbook mapping file can't be read"
    case .notStored: "Workbook hours not saved"
    case .leftAlone: "Some workbook months kept as they were"
    }
  }

  static func withNextStep(_ reason: WorkbookReason) -> Text {
    switch reason {
    case .fileMissing: Text("Workbook not found — choose it again")
    case .permissionDenied:
      Text(
        "Workbook not allowed — allow MoonShine in System Settings → Privacy & Security → Files and Folders"
      )
    case .notDownloaded: Text("Workbook only in the cloud — download it in Finder")
    case .mappingMissing:
      Text("Workbook mapping file not found — add excel-mapping.yaml to the data folder")
    case .mappingInvalid: Text("Workbook mapping file can't be read — fix excel-mapping.yaml")
    // It holds when the refusal repeats too: a damaged stored entry (owner, PR #89 round 1).
    case .notStored:
      Text(
        "Workbook hours not saved — ⌘R tries again; if it repeats, a stored entry may be damaged"
      )
    case .leftAlone:
      Text("Some workbook months kept as they were — one of their stored entries can't be read")
    case .tooLarge, .unreadable: short(reason)
    }
  }
}

/// Source and freshness. The minute's tick only redraws; the time is the model's clock. The
/// tick falls on the clock's whole minutes, so a step can show up to a minute late: the text
/// counts in minutes. A finished import redraws at once: the body reads `lastImport`.
struct StatusBar: View {
  let model: AppModel
  /// Horizons' page shows, so its keys are named.
  var horizonsKeys = false
  @Environment(\.locale) private var locale
  @Environment(\.openSettings) private var openSettings

  var body: some View {
    let notes = LiveNote.notes(model)
    HStack {
      // In the order of `design/screens/settings.md` § Status bar.
      Text(model.source == .live ? "Live" : "Demo data")
      // An open that did not open says so for a few seconds in the freshness text's place
      // (owner, 2026-11-25, S4-5).
      if let notice = model.linkOpener.notice.flatMap(LinkOpener.text) {
        Text(verbatim: notice)
      } else if let copied = model.weekCopier.notice {
        // ⇧⌘C's, in the same place for as long (U-15); an open's comes first.
        Text(verbatim: copied)
      } else if case .loaded(let overview) = model.state,
        model.lastImport != nil || model.hoursPass != nil
      {
        TimelineView(.everyMinute) { _ in
          HStack {
            if let freshness = model.freshness() {
              text(freshness, timeZone: overview.workspace.timeZone)
            }
            // The hours read without a commit are newer than the import (U-17).
            if let hours = model.hoursFreshness() {
              hoursText(hours, timeZone: overview.workspace.timeZone)
            }
          }
        }
      }
      // Each note opens Settings on its row (U-12; `settings.md` § From the status bar to the row).
      ForEach(notes, id: \.self) { note in
        Button {
          model.lookAt(note.row)
          openSettings()
        } label: {
          HStack(spacing: 0) {
            Self.words(note)
            Text(verbatim: " ›")
          }
        }
        .buttonStyle(.plain)
        .modifier(LongWords(words: Self.longWords(note)))
        .accessibilityLabel(Text("\(Self.longWords(note) ?? Self.words(note)), opens Settings"))
      }
      if model.isImporting || model.isReadingHours {
        ProgressView().controlSize(.mini)
        Text("Updating…")
      }
      Spacer()
      if horizonsKeys { Text("↑ ↓ ← → Follow · ↵ Open · esc All") }
      if !notes.isEmpty { Text("⌥⌘, what needs a look") }
    }
    .font(.caption)
    .foregroundStyle(.secondary)
    .padding(.horizontal, 12)
    .padding(.vertical, 4)
    .background(.bar)
    .overlay(alignment: .top) { Divider() }
  }

  /// A note's longer words, for its tooltip and VoiceOver, where the bar has no room for them:
  /// in Russian at 1100 wide beside one more note it cut (u17-decisions A).
  static func longWords(_ note: LiveNote) -> Text? {
    guard note == .notRunning else { return nil }
    return Text("OmniFocus is not running — tasks and vault from the last import")
  }

  /// A note's words in the bar. Not running: `Updated …` beside it says how old the tasks are.
  static func words(_ note: LiveNote) -> Text {
    switch note {
    case .notRunning: OmniFocusWords.text(.notRunning)
    // The one sentence for an invalid file, here and in Settings.
    case .mappingInvalid: OmniFocusWords.text(.failure(.mappingInvalid))
    case .omniFocusUnreadable: Text("OmniFocus can't be read — see Settings")
    case .importUnfinished: OmniFocusWords.text(.failure(.other))
    case .vault(.notChosen): Text("Vault not chosen")
    case .vault(.unreadable): Text("Vault can't be read")
    case .vault(.tooLarge): Text("Vault too large to read")
    case .vault(.notReadYet): Text("Vault not read yet")
    case .workbook(let reason): WorkbookWords.short(reason)
    case .timeLog(let reason): TimeLogWords.short(reason)
    case .loggedTimeUnreadable: Text("Logged hours can't be read — quiet lines may be off")
    case .backupUnfinished: Text("Backup didn't finish — see Settings")
    }
  }

  private func text(_ freshness: Freshness, timeZone: TimeZone) -> Text {
    switch freshness {
    case .justNow: Text("Updated just now")
    case .minutes(let minutes): Text("Updated \(minutes) min ago")
    case .hours(let hours): Text("Updated \(hours) h ago")
    case .day(let day):
      Text(
        "Updated on \(TodayFormat.lastDate(day, today: model.clock.wall(), timeZone: timeZone, locale: locale))"
      )
    }
  }

  /// The hours' own freshness, in `Updated …`'s four forms (u17-decisions A).
  private func hoursText(_ freshness: Freshness, timeZone: TimeZone) -> Text {
    switch freshness {
    case .justNow: Text("Hours updated just now")
    case .minutes(let minutes): Text("Hours updated \(minutes) min ago")
    case .hours(let hours): Text("Hours updated \(hours) h ago")
    case .day(let day):
      Text(
        "Hours updated on \(TodayFormat.lastDate(day, today: model.clock.wall(), timeZone: timeZone, locale: locale))"
      )
    }
  }
}

/// A tooltip with a note's longer words, when it has them.
private struct LongWords: ViewModifier {
  let words: Text?

  func body(content: Content) -> some View {
    if let words { content.help(words) } else { content }
  }
}
