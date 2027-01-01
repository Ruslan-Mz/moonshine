import AppKit
import MoonShineCore
import ObsidianAdapter
import SwiftUI
import UniformTypeIdentifiers

/// Settings (⌘,), applied at once (`design/screens/settings.md` § Tabs; U-12): Data,
/// Calendars, Rules, Assistant (LT3d) and Backup, 640 wide. The Data tab is this view's form.
struct SettingsView: View {
  @Bindable var model: AppModel
  /// What the one file picker chooses: the vault (`Choose…`, and a switch to Live with no folder
  /// chosen; S4-4d), the hours workbook (X4b), aTimeLogger's folder (AT) or the backup folder
  /// (BK). One picker on the `TabView`, for Data and Backup, so no row's hides another's.
  private enum Picking {
    case vault, workbook, timeLog, backup
  }

  @State private var picking = Picking.vault
  @State private var isPicking = false
  /// The row a note or ⌥⌘, sent the owner to, until the next click or key.
  @State private var marked: SettingsRow?
  @FocusState private var focused: SettingsRow?
  @Environment(\.openTarget) private var openTarget

  init(model: AppModel) {
    self.model = model
  }

  var body: some View {
    // General and Time come later (`settings.md` § Tabs); a tab's title counts its rows that need
    // a look, as text, since a Settings tab shows no badge.
    let rows = model.rowsNeedingALook
    TabView(selection: $model.settingsTab) {
      data(rows)
        .tabItem {
          let count = SettingsTab.data.count(rows)
          if count > 0 {
            Label("Data · \(count)", systemImage: "externaldrive")
          } else {
            Label("Data", systemImage: "externaldrive")
          }
        }
        .tag(SettingsTab.data)
      CalendarsSettingsView(model: model)
        .tabItem {
          // Its access, apart from the status bar's rows (`settings-calendars.md` § Layout).
          let count = CalendarAccessLine.count(model.calendar.access)
          if count > 0 {
            Label("Calendars · \(count)", systemImage: "calendar")
          } else {
            Label("Calendars", systemImage: "calendar")
          }
        }
        .tag(SettingsTab.calendars)
      RulesSettingsView(model: model)
        .tabItem { Label("Rules", systemImage: "slider.horizontal.3") }
        .tag(SettingsTab.rules)
      AssistantSettingsView(model: model)
        // Each source has its own assistant, so its own half-typed text and open sheet.
        .id(model.source)
        .tabItem {
          // Its own rows: no status note speaks of them.
          let count = SettingsTab.assistant.count(model.assistantRowsNeedingALook)
          if count > 0 {
            Label("Assistant · \(count)", systemImage: "text.bubble")
          } else {
            Label("Assistant", systemImage: "text.bubble")
          }
        }
        .tag(SettingsTab.assistant)
      BackupSettingsView(model: model, choose: { pick(.backup) }, rows: rows)
        .tabItem {
          let count = SettingsTab.backup.count(rows)
          if count > 0 {
            Label("Backup · \(count)", systemImage: "clock.arrow.circlepath")
          } else {
            Label("Backup", systemImage: "clock.arrow.circlepath")
          }
        }
        .tag(SettingsTab.backup)
    }
    .fileImporter(
      isPresented: $isPicking,
      allowedContentTypes: picking == .workbook ? WorkbookFile.contentTypes : [.folder]
    ) { result in
      guard case .success(let url) = result else { return }
      switch picking {
      case .vault: model.chooseVault(url)
      case .workbook: model.chooseWorkbook(url)
      case .timeLog: model.chooseTimeLog(url)
      case .backup: Task { await model.backup.choose(url) }
      }
    }
    // Whether there is a key, for the Assistant tab and its count; never the key itself.
    .task(id: model.source) { await model.lookAtAssistantKey() }
    // The window closed: ⌥⌘, starts again at the first row (u12-approved.md, 1).
    .onDisappear { model.settingsClosed() }
  }

  /// Source, what MoonShine reads, and MoonShine's own folder (`settings.md` § Settings, Data).
  private func data(_ rows: [SettingsRow]) -> some View {
    let accented = SettingsRow.accented(
      tab: .data, needingALook: rows, lastLooked: model.lastLooked)
    let omniFocus = OmniFocusLine(model)
    let tagGroups = TagGroupsLine(model)
    let vault = VaultLine(model)
    let workbook = WorkbookLine(model)
    let timeLog = TimeLogLine(model)
    func source<Content: View>(
      _ row: SettingsRow, _ name: Text, _ gives: Text, steps: [NextStep], own: [NextStep],
      @ViewBuilder state: @escaping () -> Content
    ) -> SourceRow<Content> {
      SourceRow(
        row: row, name: name, gives: gives, needsALook: rows.contains(row), steps: steps,
        own: own, accented: accented == row, marked: marked == row, focus: $focused,
        act: { act($0, row) }, enabled: enabled, state: state)
    }
    return ScrollViewReader { proxy in
      Form {
        Section {
          Picker(
            "Source",
            selection: Binding(
              get: { model.source },
              set: { new in
                model.select(new)
                // Switching to Live without a vault asks for one, not an error (settings.md).
                if model.source == .live, model.vaultFolder.chosen == nil { pick(.vault) }
              })
          ) {
            Text("Demo").tag(AppModel.Source.demo)
            Text("Live").tag(AppModel.Source.live)
          }
          .pickerStyle(.segmented)
          Text("Demo shows bundled sample data — nothing is read from OmniFocus or your vault.")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Section {
          source(
            .omniFocus, Text("OmniFocus"), Text("tasks, projects, tags"),
            steps: NextStep.steps(omniFocus: omniFocus, tagGroups: tagGroups), own: []
          ) {
            line(omniFocus)
            Text("\(Text("Tag groups")) · \(line(tagGroups))")
          }
          source(
            .vault, Text("Obsidian vault"), Text("lines, budgets, period notes"),
            steps: NextStep.steps(vault: vault, omniFocus: omniFocus), own: [.choose]
          ) {
            line(vault)
            vaultRefusal
          }
          source(
            .workbook, Text("Hours workbook"), Text("hours by day"),
            steps: NextStep.shown(NextStep.steps(workbook), omniFocus: omniFocus), own: [.choose]
          ) {
            line(workbook)
            if model.workbookRefused {
              Text("Couldn't keep this file — choose it again").foregroundStyle(.primary)
            }
          }
          source(
            .timeLog, Text("aTimeLogger exports"), Text("the phone’s timers"),
            steps: NextStep.shown(NextStep.steps(timeLog), omniFocus: omniFocus), own: [.choose]
          ) {
            TimeLogState(model: model)
          }
        } header: {
          Text("What MoonShine reads")
        } footer: {
          Text("MoonShine only reads the vault; the folder is remembered as a bookmark")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Section("MoonShine’s own folder") {
          // No step: the sentence says what is kept; the row's own button shows the folder.
          source(
            .dataFolder, Text("Data folder"), Text("the mapping files"), steps: [],
            own: [.showInFinder(.dataFolder)]
          ) {
            if model.loggedTimeUnreadable {
              Text("Logged hours can't be read — quiet lines may be off")
            }
          }
        }
      }
      .formStyle(.grouped)
      .frame(width: 640)
      .frame(maxHeight: 720)
      .modifier(
        LandsOnRow(tab: .data, model: model, proxy: proxy, marked: $marked, focus: $focused))
    }
  }

  /// A picked folder that was not kept, under the vault in use (S4-4d).
  @ViewBuilder private var vaultRefusal: some View {
    if let refusal = model.vaultRefusal {
      Group {
        switch VaultRefusalLine(refusal: refusal, chosen: model.vaultFolder.chosen) {
        case .notAVault:
          Text("This folder is not an Obsidian vault — choose the folder that holds .obsidian")
        case .keptPrevious(let name):
          Text("Couldn't keep the new folder — the vault is still \(name)")
        case .notKept: Text("Couldn't keep this folder — choose it again")
        }
      }
      .foregroundStyle(.primary)
    }
  }

  private func act(_ step: NextStep, _ row: SettingsRow) {
    switch (step, row) {
    case (.choose, .vault): pick(.vault)
    case (.choose, .workbook): pick(.workbook)
    case (.choose, .timeLog): pick(.timeLog)
    case (.refresh, _): model.refresh()
    default: if let target = step.target { openTarget(target) }
    }
  }

  /// Live only, as `Choose…` was before U-12; in Demo nothing opens. `Refresh` imports as ⌘R
  /// does, in either source.
  private func enabled(_ step: NextStep) -> Bool {
    step == .refresh || model.source == .live
  }

  private func pick(_ what: Picking) {
    picking = what
    isPicking = true
  }

  private func line(_ line: VaultLine) -> some View {
    Group {
      switch line {
      case .notReadInDemo: Text("not read in Demo mode")
      case .notChosen: Text("Not chosen")
      case .notReadYet: Text("Not read yet")
      case .reading: Text("Reading…")
      case .unreadable: Text("Can't be read — choose it again")
      case .tooLarge(let limit): Text("More than \(limit) notes — not read")
      case .folder(let name): Label(name, systemImage: "folder")
      }
    }
  }

  private func line(_ line: WorkbookLine) -> some View {
    Group {
      switch line {
      case .notReadInDemo: Text("not read in Demo mode")
      case .notChosen: Text("Not chosen")
      case .notReadYet: Text("Not read yet")
      case .reading: Text("Reading…")
      case .file(let name): Label(name, systemImage: "tablecells")
      case .reason(let reason): WorkbookWords.withNextStep(reason)
      }
    }
  }

  private func line(_ line: OmniFocusLine) -> Text {
    switch line {
    case .notReadInDemo: Text("not read in Demo mode")
    case .lastImport(let duration?):
      Text("last full import \(Double(duration / .milliseconds(1)) / 1_000, specifier: "%.1f") s")
    case .lastImport(nil): Text("last full import")
    case .notReadYet: Text("not read yet")
    case .reading: Text("Reading…")
    case .unavailable: Text("Live data could not be opened.")
    case .note(let note): OmniFocusWords.text(note)
    }
  }

  private func line(_ line: TagGroupsLine) -> Text {
    switch line {
    case .found(let found, let of): Text("groups found: \(found) of \(of)")
    case .notCountedYet: Text("not counted yet")
    case .missing:
      Text(
        "no mapping file — no tag group is read as attributes. Add mapping.yaml to the data folder, then quit MoonShine (⌘Q) and open it again."
      )
    // The OmniFocus line's sentence: one sentence for an invalid file.
    case .invalid: OmniFocusWords.text(.failure(.mappingInvalid))
    case .liveUnavailable: Text("Live data could not be opened.")
    case .demoUnavailable: Text("Demo data could not be loaded.")
    }
  }
}

/// The Obsidian vault line of the Data group (S4-4d): the folder's name only, never its path,
/// and never the bookmark in Demo.
enum VaultLine: Equatable {
  case notReadInDemo
  case notChosen
  /// Chosen after the shown import started, or that import had none chosen.
  case notReadYet
  /// Not read yet, and the running import started after the choice: it reads this one (U-8).
  case reading
  case unreadable
  case tooLarge(Int)
  case folder(String)

  @MainActor init(_ model: AppModel) {
    var workspace: Workspace?
    if case .loaded(let overview) = model.state { workspace = overview.workspace }
    self.init(
      source: model.source, chosen: model.vaultFolder.chosen, workspace: workspace,
      lastImport: model.lastImport, importStartedAt: model.importStartedAt)
  }

  init(
    source: AppModel.Source, chosen: StoredBookmark?, workspace: Workspace?,
    lastImport: ImportRun?, importStartedAt: Date?
  ) {
    guard source == .live else {
      self = .notReadInDemo
      return
    }
    guard let chosen else {
      self = .notChosen
      return
    }
    let kinds = Self.vaultWideKinds(workspace)
    let readBefore = lastImport.map { $0.startedAt >= chosen.savedAt } ?? false
    if workspace == nil || !readBefore || kinds.contains(.vaultNotChosen) {
      self = Self.readsIt(chosen, importStartedAt) ? .reading : .notReadYet
    } else if kinds.contains(.vaultUnreadable) {
      self = .unreadable
    } else if kinds.contains(.vaultTooLarge) {
      self = .tooLarge(VaultLimits().maxNotes)
    } else {
      self = .folder(chosen.name)
    }
  }

  /// A running import started at or after the choice, so it reads the chosen source. One that
  /// started before reads the source chosen before: the row stays "Not read yet" until the
  /// import the choice asked for starts (U-8).
  static func readsIt(_ chosen: StoredBookmark, _ importStartedAt: Date?) -> Bool {
    importStartedAt.map { $0 >= chosen.savedAt } ?? false
  }

  /// The shown workspace's vault was not read: none shown, or not chosen, unreadable or too
  /// large.
  static func vaultNotRead(_ workspace: Workspace?) -> Bool {
    guard workspace != nil else { return true }
    return !vaultWideKinds(workspace).isDisjoint(with: [
      .vaultNotChosen, .vaultUnreadable, .vaultTooLarge,
    ])
  }

  private static func vaultWideKinds(_ workspace: Workspace?) -> Set<VaultProblem.Kind> {
    Set(
      (workspace?.issues ?? []).compactMap { issue in
        if case .vaultWide(let problem) = issue { problem.kind } else { nil }
      })
  }
}

/// Why the workbook's hours are not as the file has them (X4b): the status bar's short reason,
/// and with its next step the Settings row's sentence (`design/copy.md` § Live source). Nil for
/// a stored step with no month left alone, and for `notChosen`, which the status bar never says.
enum WorkbookReason: Hashable {
  case fileMissing, permissionDenied, notDownloaded, tooLarge, unreadable
  case mappingMissing, mappingInvalid
  case notStored
  /// Stored, with months kept as they were: a stored entry of theirs does not read (X4a).
  case leftAlone

  init?(_ status: WorkbookStatus) {
    switch status {
    case .unavailable(.notChosen): return nil
    case .unavailable(.mappingMissing): self = .mappingMissing
    case .unavailable(.mappingInvalid): self = .mappingInvalid
    case .unavailable(.workbook(.fileMissing)): self = .fileMissing
    case .unavailable(.workbook(.permissionDenied)): self = .permissionDenied
    case .unavailable(.workbook(.notDownloaded)): self = .notDownloaded
    case .unavailable(.workbook(.fileTooLarge)): self = .tooLarge
    case .unavailable(.workbook(.fileUnreadable)), .unavailable(.workbook(.workbookInvalid)):
      self = .unreadable
    case .notStored: self = .notStored
    case .stored(let counts):
      guard !counts.leftAlone.isEmpty else { return nil }
      self = .leftAlone
    }
  }
}

/// The Hours workbook row of the Data group (X4b): the file's name only, never its path.
enum WorkbookLine: Equatable {
  case notReadInDemo
  case notChosen
  /// Chosen after the last pass over the hours started, or no pass has run since.
  case notReadYet
  /// Not read yet, and the running read of the hours started after the choice: it reads this
  /// file (U-8).
  case reading
  case file(String)
  case reason(WorkbookReason)

  @MainActor init(_ model: AppModel) {
    self.init(
      source: model.source, chosen: model.workbookFile.chosen, status: model.workbookStatus,
      hoursPass: model.hoursPass, hoursStartedAt: model.hoursStartedAt)
  }

  init(
    source: AppModel.Source, chosen: StoredBookmark?, status: WorkbookStatus?,
    hoursPass: HoursPass?, hoursStartedAt: Date?
  ) {
    guard source == .live else {
      self = .notReadInDemo
      return
    }
    guard let chosen else {
      self = .notChosen
      return
    }
    // The step runs in a pass over the hours, with or without a commit (U-17): one that started
    // before the choice read the file chosen before, or none.
    let readSince = hoursPass.map { $0.startedAt >= chosen.savedAt } ?? false
    guard readSince, let status, status != .unavailable(.notChosen) else {
      self = VaultLine.readsIt(chosen, hoursStartedAt) ? .reading : .notReadYet
      return
    }
    self = WorkbookReason(status).map { .reason($0) } ?? .file(chosen.name)
  }
}

/// The sentence under the vault row after a picked folder was not kept (S4-4d).
enum VaultRefusalLine: Equatable {
  case notAVault
  /// No bookmark could be made of the new folder; the vault chosen before stays and is named
  /// (owner, 2026-11-10, PR #53 round 1).
  case keptPrevious(String)
  /// The same, with no vault chosen before: the folder is readable, it just could not be kept
  /// (owner, 2026-11-10).
  case notKept

  init(refusal: VaultFolder.Refusal, chosen: StoredBookmark?) {
    switch refusal {
    case .notAVault: self = .notAVault
    case .bookmarkFailed: self = chosen.map { .keptPrevious($0.name) } ?? .notKept
    }
  }
}

/// The Tag groups line of the Data group: how many of the current mapping's groups a top-level
/// tag of the workspace shown has the name of (S4-4c-2), whatever groups it was imported under.
enum TagGroupsLine: Equatable {
  case found(Int, of: Int)
  /// Nothing imported yet to count in.
  case notCountedYet
  case missing
  case invalid
  case liveUnavailable
  case demoUnavailable

  @MainActor init(_ model: AppModel) {
    var workspace: Workspace?
    if case .loaded(let overview) = model.state { workspace = overview.workspace }
    self.init(source: model.source, mapping: model.mapping, workspace: workspace)
  }

  init(source: AppModel.Source, mapping: MappingState?, workspace: Workspace?) {
    switch mapping {
    case nil: self = source == .live ? .liveUnavailable : .demoUnavailable
    case .missing: self = .missing
    case .invalid: self = .invalid
    case .demo(let groups), .groups(let groups):
      self = workspace.map { .found($0.groupsFound(groups), of: groups.count) } ?? .notCountedYet
    }
  }
}

/// The quiet caption under the deadline tag: no tag of the workspace shown has its name, so no
/// due date is amber (owner, 2026-11-25, S4-3c-2). Nil in all-due-dates mode, while no workspace
/// is shown, and when a tag has the name.
enum DeadlineTagLine: Equatable {
  case notFound(String)

  init?(rule: DeadlineRule, workspace: Workspace?) {
    guard let workspace, !rule.tagFound(in: workspace) else { return nil }
    self = .notFound(rule.tag)
  }
}

/// The caption under the milestone tag field (U-5): no tag of the workspace shown has the name.
enum MilestoneTagLine: Equatable {
  case notFound(String)

  init?(rule: MilestoneRule, workspace: Workspace?) {
    guard let workspace, !rule.tagFound(in: workspace) else { return nil }
    self = .notFound(rule.tag)
  }
}

/// The OmniFocus line of the Data group.
enum OmniFocusLine: Equatable {
  case notReadInDemo
  /// Nil when the duration could not be measured: no number, never 0.
  case lastImport(Duration?)
  case notReadYet
  /// No import yet, and the first one is running: every import reads OmniFocus (U-8).
  case reading
  /// Where Today says `Live data could not be opened.`: never "not read yet".
  case unavailable
  case note(SourceFeed.OmniFocusNote)

  /// As Settings shows it: `Live data could not be opened.` where Today says so.
  @MainActor init(_ model: AppModel) {
    self.init(
      source: model.source, lastImport: model.lastImport, note: model.omniFocusNote,
      importing: model.isImporting, unavailable: TodayPlaceholder(model) == .liveUnavailable)
  }

  init(
    source: AppModel.Source, lastImport: ImportRun?, note: SourceFeed.OmniFocusNote?,
    importing: Bool, unavailable: Bool = false
  ) {
    if source == .demo {
      self = .notReadInDemo
    } else if unavailable {
      self = .unavailable
    } else if let note {
      self = .note(note)
    } else if let lastImport {
      self = .lastImport(lastImport.duration)
    } else {
      self = importing ? .reading : .notReadYet
    }
  }
}
