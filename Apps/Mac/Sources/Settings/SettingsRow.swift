import MoonShineCore
import SwiftUI

/// Settings' tabs in the reading order of `design/screens/settings.md` § Tabs (U-12); General and
/// Time come later.
enum SettingsTab: Hashable, CaseIterable {
  case data, calendars, rules, assistant, backup

  /// A tab acts on, and clears, only a target among its own rows, so a tab that is going away
  /// leaves the target for the tab that holds it (critic 4).
  func takes(_ target: SettingsRow?) -> Bool { target?.tab == self }

  /// How many of the rows that need a look are in this tab: its title's count.
  func count(_ rows: [SettingsRow]) -> Int { rows.filter { $0.tab == self }.count }
}

/// A row Settings can land on. The first six are those a status note speaks of
/// (`design/screens/settings.md` § From the status bar to the row); no note speaks of the
/// Assistant's four, which Log by text lands on (LT4b) and `What it needs` goes to.
enum SettingsRow: Hashable, CaseIterable {
  case omniFocus, vault, workbook, timeLog, dataFolder, backup
  case assistantConsent, assistantKey, assistantModel, assistantLines

  var tab: SettingsTab {
    switch self {
    case .omniFocus, .vault, .workbook, .timeLog, .dataFolder: .data
    case .backup: .backup
    case .assistantConsent, .assistantKey, .assistantModel, .assistantLines: .assistant
    }
  }

  /// The rows of the status bar's notes, once each, in the notes' order: their `●`, the counts of
  /// Data and Backup and ⌥⌘, read this one list. Calendars and Assistant, of which the status bar
  /// says nothing, count their own rows, and ⌥⌘, does not go there.
  static func needingALook(_ notes: [LiveNote]) -> [SettingsRow] {
    notes.reduce(into: []) { rows, note in
      if !rows.contains(note.row) { rows.append(note.row) }
    }
  }

  /// ⌥⌘,'s row: the one after `last`, wrapping; the first when none was looked at. When `last`
  /// no longer needs a look (fixed meanwhile), the first listed after it in the notes' order,
  /// which is `allCases`', so a row looked at is not visited again (PR #136 round 1).
  static func next(after last: SettingsRow?, in rows: [SettingsRow]) -> SettingsRow? {
    guard let last else { return rows.first }
    if let index = rows.firstIndex(of: last) { return rows[(index + 1) % rows.count] }
    let rank = { (row: SettingsRow) in allCases.firstIndex(of: row) ?? 0 }
    return rows.first { rank($0) > rank(last) } ?? rows.first
  }

  /// The row whose first step is the tab's one accent button: the row looked at while it needs
  /// a look in this tab, otherwise the tab's first that does (decision 4).
  static func accented(
    tab: SettingsTab, needingALook rows: [SettingsRow], lastLooked: SettingsRow?
  ) -> SettingsRow? {
    let own = rows.filter { $0.tab == tab }
    if let lastLooked, own.contains(lastLooked) { return lastLooked }
    return own.first
  }
}

extension LiveNote {
  /// The row that carries the note's sentence; a new note does not compile without one.
  var row: SettingsRow {
    switch self {
    case .notRunning, .omniFocusUnreadable, .importUnfinished, .mappingInvalid: .omniFocus
    case .vault: .vault
    case .workbook: .workbook
    case .timeLog: .timeLog
    case .loggedTimeUnreadable: .dataFolder
    case .backupUnfinished: .backup
    }
  }
}

/// The next step a row's sentence names, as a button (`design/screens/settings.md` § The next
/// step as a button). It comes from the lines the row shows, never from the status notes, so a
/// row can have a step and no `●`.
enum NextStep: Hashable {
  /// The row's own `Choose…`.
  case choose
  case allowInFilesAndFolders
  case allowInAutomation
  case openOmniFocus
  case showInFinder(FinderItem)
  case showDataFolder
  case refresh
  case backUpNow

  /// What the opener opens for it; nil for a step the model takes.
  var target: OpenTarget? {
    switch self {
    case .allowInFilesAndFolders: .filesAndFoldersSettings
    case .allowInAutomation: .automationSettings
    case .openOmniFocus: .omniFocusApp
    case .showInFinder(let item): .reveal(item)
    case .showDataFolder: .reveal(.dataFolder)
    case .choose, .refresh, .backUpNow: nil
    }
  }

  var label: Text {
    switch self {
    case .choose: Text("Choose…")
    case .allowInFilesAndFolders, .allowInAutomation: Text("Open System Settings…")
    case .openOmniFocus: Text("Open OmniFocus")
    case .showInFinder: Text("Show in Finder")
    case .showDataFolder: Text("Show Data Folder")
    case .refresh: Text("Refresh")
    case .backUpNow: Text("Back Up Now")
    }
  }

  /// Data MoonShine cannot read has no step: nothing he can press would help.
  static func step(_ line: OmniFocusLine) -> NextStep? {
    guard case .note(let note) = line else { return nil }
    switch note {
    case .notRunning, .failure(.providerNotRunning): return .openOmniFocus
    case .failure(.permissionDenied): return .allowInAutomation
    case .failure(.timedOut), .failure(.other): return .refresh
    case .failure(.mappingInvalid): return .showDataFolder
    case .failure(.invalidSnapshot), .failure(.partialSnapshot): return nil
    }
  }

  static func step(_ line: TagGroupsLine) -> NextStep? {
    switch line {
    case .missing, .invalid: .showDataFolder
    case .found, .notCountedYet, .liveUnavailable, .demoUnavailable: nil
    }
  }

  /// The OmniFocus line's step, then its Tag groups line's; two equal steps are one button. None
  /// while Live could not be opened, whatever the Tag groups line says (PR #136 round 1).
  static func steps(omniFocus: OmniFocusLine, tagGroups: TagGroupsLine) -> [NextStep] {
    let steps = [step(omniFocus), step(tagGroups)].compactMap(\.self)
      .reduce(into: [NextStep]()) { steps, step in
        if !steps.contains(step) { steps.append(step) }
      }
    return shown(steps, omniFocus: omniFocus)
  }

  /// A row's steps as shown: none in any row while `Live data could not be opened.`, which the
  /// OmniFocus line says (u12-approved.md, 3; PR #136 round 1).
  static func shown(_ steps: [NextStep], omniFocus: OmniFocusLine) -> [NextStep] {
    omniFocus == .unavailable ? [] : steps
  }

  /// `Vault not read yet` takes the step of what holds it back, the OmniFocus line's, or
  /// `Refresh`; none while it is read, and none in any row when Live could not be opened
  /// (u12-approved.md, 2 and 3).
  static func steps(vault: VaultLine, omniFocus: OmniFocusLine) -> [NextStep] {
    switch vault {
    case .notChosen, .unreadable, .tooLarge: shown([.choose], omniFocus: omniFocus)
    case .notReadYet: shown([step(omniFocus) ?? .refresh], omniFocus: omniFocus)
    case .notReadInDemo, .reading, .folder: []
    }
  }

  static func steps(_ line: WorkbookLine) -> [NextStep] {
    guard case .reason(let reason) = line else { return [] }
    switch reason {
    case .fileMissing: return [.choose]
    case .permissionDenied: return [.allowInFilesAndFolders]
    case .notDownloaded, .tooLarge, .unreadable: return [.showInFinder(.workbook)]
    case .mappingMissing, .mappingInvalid: return [.showDataFolder]
    case .notStored: return [.refresh]
    case .leftAlone: return []
    }
  }

  static func steps(_ line: TimeLogLine) -> [NextStep] {
    guard case .reason(let reason) = line else { return [] }
    switch reason {
    case .folderMissing, .unreadable: return [.choose]
    case .permissionDenied: return [.allowInFilesAndFolders]
    case .noExport, .someNotRead, .problemDays: return [.showInFinder(.timeLog)]
    case .mappingMissing, .mappingInvalid, .unknownLine: return [.showDataFolder]
    case .notStored: return [.refresh]
    case .leftAlone: return []
    }
  }

  static func steps(_ line: BackupLine) -> [NextStep] {
    guard case .problem(let problem) = line else { return [] }
    switch problem {
    case .folderMissing, .insideVault, .insideCheckout, .dataFolder, .cannotCheck, .noSpace:
      return [.choose]
    case .notAllowed: return [.allowInFilesAndFolders]
    case .unfinished: return [.backUpNow]
    case .damaged: return []
    }
  }
}

/// One row of Data or Backup (`design/screens/settings.md` § Settings, Data group): the name with
/// what it gives, the state, and the buttons, under the state when the row has a problem or a
/// next step, else in the trailing column (PR #136 round 1).
struct SourceRow<Content: View>: View {
  let row: SettingsRow
  let name: Text
  let gives: Text?
  /// The status bar names it: the `●`, and the state in primary text at medium weight.
  let needsALook: Bool
  /// In the order of its lines; the first is the tab's accent when `accented`.
  let steps: [NextStep]
  /// Its own buttons, in every state: `Choose…`, `Back Up Now`, `Show in Finder`.
  let own: [NextStep]
  let accented: Bool
  let marked: Bool
  let focus: FocusState<SettingsRow?>.Binding
  let act: (NextStep) -> Void
  let enabled: (NextStep) -> Bool
  @ViewBuilder let state: () -> Content

  var body: some View {
    // A row with no button takes the landing's focus itself while marked, so a key reaches the
    // form and clears the mark (PR #136 round 1).
    if steps.isEmpty, own.isEmpty {
      content.focusable(marked).focusEffectDisabled().focused(focus, equals: row)
    } else {
      content
    }
  }

  private var content: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      VStack(alignment: .leading, spacing: 1) {
        name
        if let gives { gives.font(.caption).foregroundStyle(.tertiary) }
      }
      .frame(width: 172, alignment: .leading)
      .overlay(alignment: .topLeading) {
        if needsALook { NeedsALookMark() }
      }
      VStack(alignment: .leading, spacing: 6) {
        VStack(alignment: .leading, spacing: 2, content: state)
          .foregroundStyle(needsALook ? HierarchicalShapeStyle.primary : .secondary)
          .fontWeight(needsALook ? .medium : nil)
        if underState { buttons(steps + own.filter { !steps.contains($0) }) }
      }
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      if !underState, !own.isEmpty { buttons(own) }
    }
    .padding(.vertical, 2)
    .background {
      if marked { RoundedRectangle(cornerRadius: 6).fill(Tokens.selection).padding(-4) }
    }
    .id(row)
  }

  /// A row with a problem has its buttons under the sentence, the next step first
  /// (`design/screens/settings.md` § Settings, Data group).
  private var underState: Bool { needsALook || !steps.isEmpty }

  private func buttons(_ list: [NextStep]) -> some View {
    HStack(spacing: 8) {
      ForEach(Array(list.enumerated()), id: \.element) { index, step in
        let button = Button {
          act(step)
        } label: {
          step.label
        }
        .disabled(!enabled(step))
        if index > 0 {
          button
        } else if accented, !steps.isEmpty {
          first(button.buttonStyle(.borderedProminent), step)
        } else {
          first(button, step)
        }
      }
    }
  }

  /// The landing focuses the row's first button; `focusable()` lets it take focus without Full
  /// Keyboard Access, and ↵ or Space then presses it, as Week's `+ N more` (`WeekView.swift`).
  private func first(_ button: some View, _ step: NextStep) -> some View {
    button
      .focusable()
      .focused(focus, equals: row)
      .onKeyPress(keys: [.return, .space]) { _ in
        guard enabled(step) else { return .ignored }
        act(step)
        return .handled
      }
  }
}

/// The `●` in a row's margin (`design/screens/settings.md` § From the status bar to the row, 3);
/// the row's sentence and the tab's count say it to VoiceOver.
struct NeedsALookMark: View {
  var body: some View {
    Text(verbatim: "●").font(.system(size: 7)).offset(x: -11, y: 4).accessibilityHidden(true)
  }
}

/// A tab's landing (`design/screens/settings.md` § SwiftUI (the tabs)): on a target among its own
/// rows it scrolls to the row, marks it, focuses its first button and clears the target. The
/// mark goes at the next click or key, and with the tab or the window.
struct LandsOnRow: ViewModifier {
  let tab: SettingsTab
  let model: AppModel
  let proxy: ScrollViewProxy
  @Binding var marked: SettingsRow?
  let focus: FocusState<SettingsRow?>.Binding

  func body(content: Content) -> some View {
    content
      .onChange(of: model.settingsTarget, initial: true) { _, target in
        guard tab.takes(target), let target else { return }
        proxy.scrollTo(target, anchor: .center)
        marked = target
        focus.wrappedValue = target
        model.settingsTarget = nil
      }
      .simultaneousGesture(TapGesture().onEnded { marked = nil })
      .onKeyPress { _ in
        marked = nil
        return .ignored
      }
      .onDisappear { marked = nil }
  }
}
