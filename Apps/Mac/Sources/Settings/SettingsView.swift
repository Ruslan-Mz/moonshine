import AppKit
import MoonShineCore
import ObsidianAdapter
import SwiftUI
import UniformTypeIdentifiers

/// Settings (⌘,), applied at once (`design/screens/settings.md`): the Data tab, with the Data and
/// Deadlines groups, and the Calendars tab (S4-3d-2).
struct SettingsView: View {
  @Bindable var model: AppModel
  /// What the one file picker chooses: the vault (`Choose…`, and a switch to Live with no folder
  /// chosen; S4-4d), the hours workbook (X4b) or the backup folder (BK). One picker, so no row's
  /// hides another's.
  private enum Picking {
    case vault, workbook, timeLog, backup
  }

  @State private var picking = Picking.vault
  @State private var isPicking = false
  /// The deadline tag as typed, seeded with the stored one, so a commit before it is edited
  /// changes nothing; committed on Return, focus loss, any window resigning key and closing,
  /// never per keystroke. Empty means the language's name, which the placeholder shows (U-5).
  @State private var tagDraft: String
  @FocusState private var tagFocused: Bool
  /// The milestone tag as typed (U-5), committed the same way.
  @State private var milestoneDraft: String
  @FocusState private var milestoneFocused: Bool

  init(model: AppModel) {
    self.model = model
    _tagDraft = State(initialValue: model.deadlineRule.typed)
    _milestoneDraft = State(initialValue: model.milestoneRule.typed)
  }

  var body: some View {
    // Two tabs in phase 1 (owner, 2026-11-27): General and Refresh wait for the usage period.
    TabView {
      data.tabItem { Label("Data", systemImage: "externaldrive") }
      CalendarsSettingsView(model: model)
        .tabItem { Label("Calendars", systemImage: "calendar") }
    }
  }

  /// The Data and Deadlines groups.
  private var data: some View {
    Form {
      Section("Data") {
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
        // One grid, so every row's buttons share one trailing column and each state shows in
        // full, wrapping; a refusal sits in its row, under the state it leaves as it was (U-8).
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 10) {
          GridRow {
            Text("Obsidian vault")
            state {
              line(VaultLine(model))
              if let refusal = model.vaultRefusal {
                Group {
                  switch VaultRefusalLine(refusal: refusal, chosen: model.vaultFolder.chosen) {
                  case .notAVault:
                    Text(
                      "This folder is not an Obsidian vault — choose the folder that holds .obsidian"
                    )
                  case .keptPrevious(let name):
                    Text("Couldn't keep the new folder — the vault is still \(name)")
                  case .notKept: Text("Couldn't keep this folder — choose it again")
                  }
                }
                .foregroundStyle(.primary)
              }
            }
            Button("Choose…") { pick(.vault) }
              .disabled(model.source != .live)
              .gridColumnAlignment(.trailing)
          }
          GridRow {
            Text("OmniFocus")
            state {
              line(
                OmniFocusLine(
                  source: model.source, lastImport: model.lastImport, note: model.omniFocusNote,
                  importing: model.isImporting,
                  unavailable: TodayPlaceholder(model) == .liveUnavailable))
            }
          }
          GridRow {
            Text("Tag groups")
            state { line(TagGroupsLine(model)) }
          }
          GridRow {
            Text("Hours workbook")
            state {
              line(WorkbookLine(model))
              if model.workbookRefused {
                Text("Couldn't keep this file — choose it again").foregroundStyle(.primary)
              }
            }
            Button("Choose…") { pick(.workbook) }
              .disabled(model.source != .live)
          }
          GridRow {
            Text("aTimeLogger exports")
            state { TimeLogState(model: model) }
            Button("Choose…") { pick(.timeLog) }
              .disabled(model.source != .live)
          }
          GridRow {
            Text("Backup folder")
            state { BackupState(model: model) }
            BackupButtons(model: model) { pick(.backup) }
          }
        }
        BackupCaption()
        VStack(alignment: .leading, spacing: 2) {
          Text(
            "Demo shows bundled sample data — nothing is read from OmniFocus or your vault."
          )
          Text("MoonShine only reads the vault; the folder is remembered as a bookmark")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
      }
      deadlines
      milestones
    }
    .formStyle(.grouped)
    .frame(width: 580)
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
    .onChange(of: tagFocused) { _, focused in
      if !focused { commitTag() }
    }
    .onChange(of: milestoneFocused) { _, focused in
      if !focused { commitMilestone() }
    }
    // A click into the main window keeps the field's focus; ⌘W closes without a focus change.
    // Any window's notification commits: an unchanged draft writes nothing.
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) {
      _ in commitTags()
    }
    .onDisappear(perform: commitTags)
  }

  /// `design/screens/settings.md` § Milestones (U-5).
  private var milestones: some View {
    Section("Milestones") {
      TextField("Tag", text: $milestoneDraft, prompt: Text(verbatim: model.milestoneRule.fallback))
        .focused($milestoneFocused)
        .onSubmit(commitMilestone)
      if let line = MilestoneTagLine(rule: model.milestoneRule, workspace: shownWorkspace) {
        Group {
          switch line {
          case .notFound(let tag):
            Text("No tag is named “\(tag)” — no milestones are shown")
          }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
      }
      Text("A task, action group or project with this tag and a due date is a milestone.")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
  }

  /// `design/screens/settings.md` § Deadlines.
  private var deadlines: some View {
    Section("Deadlines") {
      Picker(
        "Deadlines",
        selection: Binding(
          get: { model.deadlineRule.mode },
          set: { mode in
            // The draft is what was typed: an untouched field stores no name (U-5, finding 1).
            model.setDeadlineRule(
              DeadlineRule(mode: mode, tag: tagDraft, fallback: model.deadlineRule.fallback))
            tagDraft = model.deadlineRule.typed
          })
      ) {
        Text("All due dates").tag(DeadlineRule.Mode.allDueDates)
        Text("Due date + tag").tag(DeadlineRule.Mode.dueDateAndTag)
      }
      .pickerStyle(.radioGroup)
      .labelsHidden()
      if model.deadlineRule.mode == .dueDateAndTag {
        TextField("Tag", text: $tagDraft, prompt: Text(verbatim: model.deadlineRule.fallback))
          .focused($tagFocused)
          .onSubmit(commitTag)
        if let line = DeadlineTagLine(rule: model.deadlineRule, workspace: shownWorkspace) {
          Group {
            switch line {
            case .notFound(let tag):
              Text("No tag is named “\(tag)” — check the name; no due date is amber now")
            }
          }
          .font(.caption)
          .foregroundStyle(.secondary)
        }
      }
      Text("Only deadlines get the amber due badge. Other due dates are shown as plain text.")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
  }

  private var shownWorkspace: Workspace? {
    if case .loaded(let overview) = model.state { overview.workspace } else { nil }
  }

  private func pick(_ what: Picking) {
    picking = what
    isPicking = true
  }

  /// The field shows the stored tag after it; an empty one shows the language's name as its
  /// placeholder.
  private func commitTag() {
    tagDraft = model.commitDeadlineTag(tagDraft)
  }

  private func commitMilestone() {
    milestoneDraft = model.commitMilestoneTag(milestoneDraft)
  }

  private func commitTags() {
    commitTag()
    commitMilestone()
  }

  /// A Data row's state cell: the remaining width, wrapping rather than cut off, in the quiet
  /// style a labelled row's value had; a problem sets its own primary style.
  private func state(@ViewBuilder _ content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 2, content: content)
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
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
  /// Chosen after the shown import started, or no workbook step has run since.
  case notReadYet
  /// Not read yet, and the running import started after the choice: it reads this file (U-8).
  case reading
  case file(String)
  case reason(WorkbookReason)

  @MainActor init(_ model: AppModel) {
    self.init(
      source: model.source, chosen: model.workbookFile.chosen, status: model.workbookStatus,
      lastImport: model.lastImport, importStartedAt: model.importStartedAt)
  }

  init(
    source: AppModel.Source, chosen: StoredBookmark?, status: WorkbookStatus?,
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
    // The step runs inside a committed import: one that started before the choice read the
    // file chosen before, or none.
    let readSince = lastImport.map { $0.startedAt >= chosen.savedAt } ?? false
    guard readSince, let status, status != .unavailable(.notChosen) else {
      self = VaultLine.readsIt(chosen, importStartedAt) ? .reading : .notReadYet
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
