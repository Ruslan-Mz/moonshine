import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// U-12: each status note's row and tab, the rows that need a look, ⌥⌘,'s walk, the accent and
/// each row's next steps, as values (`design/screens/settings.md` § From the status bar to the
/// row, § The next step as a button).
@MainActor struct SettingsRowTests {
  static let workbookReasons: [WorkbookReason] = [
    .fileMissing, .permissionDenied, .notDownloaded, .tooLarge, .unreadable, .mappingMissing,
    .mappingInvalid, .notStored, .leftAlone,
  ]
  static let timeLogReasons: [TimeLogReason] = [
    .folderMissing, .permissionDenied, .unreadable, .mappingMissing, .mappingInvalid, .notStored,
    .noExport, .someNotRead, .leftAlone, .problemDays, .unknownLine,
  ]
  static let vaultReasons: [LiveNote.VaultReason] = [
    .notChosen, .unreadable, .tooLarge, .notReadYet,
  ]
  static let backupProblems: [StoreCopyProblem] = [
    .folderMissing, .notAllowed, .insideVault, .insideCheckout, .dataFolder, .cannotCheck,
    .noSpace, .damaged, .unfinished,
  ]

  /// Every `LiveNote`, each reason spelled out (`design/screens/settings.md` § Acceptance).
  static let everyNote: [LiveNote] =
    [.notRunning, .omniFocusUnreadable, .importUnfinished, .mappingInvalid]
    + vaultReasons.map { .vault($0) } + workbookReasons.map { .workbook($0) }
    + timeLogReasons.map { .timeLog($0) } + [.loggedTimeUnreadable, .backupUnfinished]

  // MARK: Rows and tabs

  @Test func everyNoteHasItsRowAndItsTab() {
    #expect(Self.everyNote.count == 30)
    let rows: [SettingsRow] =
      Array(repeating: .omniFocus, count: 4) + Array(repeating: .vault, count: 4)
      + Array(repeating: .workbook, count: 9) + Array(repeating: .timeLog, count: 11)
      + [.dataFolder, .backup]
    #expect(Self.everyNote.map(\.row) == rows)
    #expect(
      SettingsRow.allCases.map(\.tab) == [
        .data, .data, .data, .data, .data, .backup, .assistant, .assistant, .assistant,
        .assistant,
      ])
  }

  @Test func theRowsThatNeedALookAreTheNotesRowsOnceEachInTheirOrder() {
    let notes: [LiveNote] = [
      .notRunning, .mappingInvalid, .vault(.notReadYet), .workbook(.notStored),
      .timeLog(.noExport), .loggedTimeUnreadable, .backupUnfinished,
    ]
    #expect(
      SettingsRow.needingALook(notes) == [
        .omniFocus, .vault, .workbook, .timeLog, .dataFolder, .backup,
      ])
    #expect(
      SettingsRow.needingALook([.workbook(.notStored), .importUnfinished, .workbook(.leftAlone)])
        == [.workbook, .omniFocus])
    #expect(SettingsRow.needingALook([]).isEmpty)
  }

  /// The count is the tab's rows in the list; Rules and Calendars have none of the status bar's
  /// rows (Calendars counts its access, below).
  @Test func eachTabCountsItsRows() {
    let rows = SettingsRow.needingALook([
      .notRunning, .mappingInvalid, .loggedTimeUnreadable, .backupUnfinished,
    ])
    #expect(SettingsTab.data.count(rows) == 2)
    #expect(SettingsTab.backup.count(rows) == 1)
    #expect(SettingsTab.rules.count(rows) == 0)
    #expect(SettingsTab.calendars.count(rows) == 0)
    #expect(SettingsTab.allCases == [.data, .calendars, .rules, .assistant, .backup])
  }

  /// Log by text's way in (LT4b): the consent is a row to land on that no count holds, and none of
  /// the Assistant's rows is in the status bar's list (LT3d).
  @Test func theAssistantsRowsAreLandedOnInTheirTab() {
    let model = AppModel(environment: nil, isTestHost: true)
    for row in [
      SettingsRow.assistantConsent, .assistantKey, .assistantModel, .assistantLines,
    ] {
      model.lookAt(row)
      #expect(model.settingsTab == .assistant)
      #expect(model.settingsTarget == row)
      #expect(SettingsTab.assistant.takes(row))
      #expect(!SettingsTab.data.takes(row))
      #expect(!Self.everyNote.map(\.row).contains(row))
    }
    #expect(SettingsTab.assistant.count([.assistantKey, .backup, .assistantModel]) == 2)
  }

  /// Demo has no note, so no row needs a look and no tab counts one.
  @Test func demoHasNothingToLookAt() {
    let notes = LiveNote.notes(
      source: .demo, workspace: nil, vault: .notReadInDemo, omniFocusNote: .failure(.timedOut),
      mapping: .invalid, workbook: .notReadInDemo, loggedTimeUnreadable: true,
      backup: .liveOnly)
    #expect(SettingsRow.needingALook(notes).isEmpty)
  }

  /// A tab acts on, and clears, only a target among its own rows (critic 4).
  @Test func aTabTakesOnlyATargetOfItsOwn() {
    #expect(SettingsTab.data.takes(.omniFocus))
    #expect(SettingsTab.data.takes(.dataFolder))
    #expect(SettingsTab.backup.takes(.backup))
    #expect(!SettingsTab.data.takes(.backup))
    #expect(!SettingsTab.backup.takes(.workbook))
    #expect(!SettingsTab.rules.takes(.omniFocus))
    #expect(!SettingsTab.data.takes(nil))
  }

  // MARK: ⌥⌘, and the landing

  @Test func whatNeedsALookGoesThroughTheRowsAndWraps() {
    let rows: [SettingsRow] = [.omniFocus, .workbook, .backup]
    #expect(SettingsRow.next(after: nil, in: rows) == .omniFocus)
    #expect(SettingsRow.next(after: .omniFocus, in: rows) == .workbook)
    #expect(SettingsRow.next(after: .workbook, in: rows) == .backup)
    #expect(SettingsRow.next(after: .backup, in: rows) == .omniFocus)
    #expect(SettingsRow.next(after: .omniFocus, in: []) == nil)
    #expect(SettingsRow.next(after: nil, in: []) == nil)
  }

  /// The row looked at was fixed meanwhile: ⌥⌘, goes on to the next listed after it, in the
  /// notes' order, and wraps only past the last (PR #136 round 1).
  @Test func afterAFixedRowWhatNeedsALookGoesOn() {
    #expect(SettingsRow.next(after: .workbook, in: [.vault, .timeLog]) == .timeLog)
    #expect(SettingsRow.next(after: .vault, in: [.omniFocus, .workbook, .backup]) == .workbook)
    #expect(SettingsRow.next(after: .timeLog, in: [.omniFocus, .workbook]) == .omniFocus)
    #expect(SettingsRow.next(after: .backup, in: [.vault]) == .vault)
    #expect(
      SettingsRow.allCases == [
        .omniFocus, .vault, .workbook, .timeLog, .dataFolder, .backup, .assistantConsent,
        .assistantKey, .assistantModel, .assistantLines,
      ])
  }

  /// The model's own list, which the `●`, the counts and ⌥⌘, read: a Live model with no vault
  /// chosen and nothing opened has the vault's note (PR #136 round 1).
  @Test func theModelsRowsAreItsNotesRows() {
    let model = AppModel(
      isTestHost: false, settings: CountingSettings("live"), environments: { _ in nil })
    #expect(LiveNote.notes(model) == [.vault(.notChosen)])
    #expect(model.rowsNeedingALook == [.vault])
    #expect(model.lookAtNext() == .vault)
    #expect(model.settingsTarget == .vault)
    #expect(model.settingsTab == .data)
  }

  /// Denied or events-only calendar access: the Calendars tab counts it, apart from the status
  /// bar's rows (`settings-calendars.md` § Layout; PR #136 round 1).
  @Test func theCalendarsTabCountsAnAccessThatNeedsALook() {
    #expect(CalendarAccessLine.allCases.filter(\.needsALook) == [.denied, .eventsOnly])
    #expect(CalendarAccessLine.count(.denied) == 1)
    #expect(CalendarAccessLine.count(.writeOnly) == 1)
    for access in [CalendarAccess.granted, .notDetermined, .restricted] {
      #expect(CalendarAccessLine.count(access) == 0, "\(access)")
    }
    #expect(CalendarAccessLine.count(nil) == 0)
  }

  /// A note's click and ⌥⌘, set the same three: the tab, the target and the row looked at.
  @Test func aNoteAndWhatNeedsALookSendTheOwnerTheSameWay() {
    let model = AppModel(environment: nil, isTestHost: true)
    #expect(model.settingsTab == .data)
    #expect(model.settingsTarget == nil)
    #expect(model.lastLooked == nil)
    model.lookAt(.backup)
    #expect(model.settingsTab == .backup)
    #expect(model.settingsTarget == .backup)
    #expect(model.lastLooked == .backup)
    let rows: [SettingsRow] = [.omniFocus, .workbook, .backup]
    #expect(model.lookAtNext(in: rows) == .omniFocus)
    #expect(model.settingsTab == .data)
    #expect(model.settingsTarget == .omniFocus)
    #expect(model.lastLooked == .omniFocus)
    #expect(model.lookAtNext(in: rows) == .workbook)
    // A click on the workbook's note: ⌥⌘, goes on from it.
    model.lookAt(.workbook)
    #expect(model.lookAtNext(in: rows) == .backup)
    #expect(model.settingsTab == .backup)
    #expect(model.lookAtNext(in: rows) == .omniFocus)
  }

  /// With no row to look at, ⌥⌘, changes nothing; in Demo the model has none.
  @Test func withNothingToLookAtWhatNeedsALookDoesNothing() {
    let model = AppModel(environment: nil, isTestHost: true)
    model.settingsTab = .rules
    #expect(model.lookAtNext(in: []) == nil)
    #expect(model.lookAtNext() == nil)
    #expect(model.rowsNeedingALook.isEmpty)
    #expect(model.settingsTab == .rules)
    #expect(model.settingsTarget == nil)
    #expect(model.lastLooked == nil)
  }

  /// Closing Settings forgets the row looked at and the target, never the tab, so ⌥⌘, starts
  /// again at the first row and ⌘, opens the tab used last (u12-approved.md, 1).
  @Test func closingSettingsStartsAgainAtTheFirstRow() {
    let model = AppModel(environment: nil, isTestHost: true)
    let rows: [SettingsRow] = [.omniFocus, .workbook, .backup]
    model.lookAt(.workbook)
    model.lookAt(.backup)
    model.settingsClosed()
    #expect(model.lastLooked == nil)
    #expect(model.settingsTarget == nil)
    #expect(model.settingsTab == .backup)
    #expect(model.lookAtNext(in: rows) == .omniFocus)
  }

  /// One accent per tab: the row looked at while it needs a look there, otherwise the tab's
  /// first (decision 4).
  @Test func theAccentIsOnTheRowLookedAtWhileItNeedsALook() {
    let rows: [SettingsRow] = [.omniFocus, .workbook, .backup]
    #expect(SettingsRow.accented(tab: .data, needingALook: rows, lastLooked: nil) == .omniFocus)
    #expect(
      SettingsRow.accented(tab: .data, needingALook: rows, lastLooked: .workbook) == .workbook)
    // ⌥⌘, moved on to Backup: Data's accent falls back to its first row.
    #expect(
      SettingsRow.accented(tab: .data, needingALook: rows, lastLooked: .backup) == .omniFocus)
    #expect(
      SettingsRow.accented(tab: .backup, needingALook: rows, lastLooked: .workbook) == .backup)
    // The row he was sent to no longer needs a look.
    #expect(
      SettingsRow.accented(tab: .data, needingALook: [.omniFocus, .timeLog], lastLooked: .workbook)
        == .omniFocus)
    #expect(SettingsRow.accented(tab: .backup, needingALook: [.omniFocus], lastLooked: nil) == nil)
    #expect(SettingsRow.accented(tab: .rules, needingALook: rows, lastLooked: .omniFocus) == nil)
  }

  // MARK: The next step

  @Test func theOmniFocusLinesStep() {
    #expect(NextStep.step(OmniFocusLine.note(.notRunning)) == .openOmniFocus)
    #expect(NextStep.step(OmniFocusLine.note(.failure(.providerNotRunning))) == .openOmniFocus)
    #expect(NextStep.step(OmniFocusLine.note(.failure(.permissionDenied))) == .allowInAutomation)
    #expect(NextStep.step(OmniFocusLine.note(.failure(.timedOut))) == .refresh)
    #expect(NextStep.step(OmniFocusLine.note(.failure(.other))) == .refresh)
    #expect(NextStep.step(OmniFocusLine.note(.failure(.mappingInvalid))) == .showDataFolder)
    for line in [
      OmniFocusLine.note(.failure(.invalidSnapshot)), .note(.failure(.partialSnapshot)),
      .notReadInDemo, .lastImport(nil), .lastImport(.seconds(4)), .notReadYet, .reading,
      .unavailable,
    ] {
      #expect(NextStep.step(line) == nil, "\(line)")
    }
  }

  @Test func theTagGroupsLinesStep() {
    #expect(NextStep.step(TagGroupsLine.missing) == .showDataFolder)
    #expect(NextStep.step(TagGroupsLine.invalid) == .showDataFolder)
    for line in [
      TagGroupsLine.found(4, of: 6), .notCountedYet, .liveUnavailable, .demoUnavailable,
    ] {
      #expect(NextStep.step(line) == nil, "\(line)")
    }
  }

  /// The row's lines from top to bottom; two equal steps are one button (critic 2).
  @Test func theOmniFocusRowsStepsFollowItsLines() {
    #expect(
      NextStep.steps(omniFocus: .note(.notRunning), tagGroups: .missing) == [
        .openOmniFocus, .showDataFolder,
      ])
    #expect(
      NextStep.steps(omniFocus: .note(.failure(.mappingInvalid)), tagGroups: .invalid) == [
        .showDataFolder
      ])
    #expect(NextStep.steps(omniFocus: .lastImport(nil), tagGroups: .missing) == [.showDataFolder])
    #expect(NextStep.steps(omniFocus: .lastImport(nil), tagGroups: .found(4, of: 6)).isEmpty)
    #expect(NextStep.steps(omniFocus: .unavailable, tagGroups: .liveUnavailable).isEmpty)
  }

  /// `Live data could not be opened.`: no row has a step, whatever its own line says, as when
  /// the store opens and cannot be read (PR #136 round 1).
  @Test func liveNotOpenedGivesNoRowAStep() {
    for tagGroups in [TagGroupsLine.missing, .invalid] {
      #expect(NextStep.steps(omniFocus: .unavailable, tagGroups: tagGroups).isEmpty)
    }
    let steps = [
      NextStep.steps(WorkbookLine.reason(.notStored)),
      NextStep.steps(TimeLogLine.reason(.noExport)),
      NextStep.steps(BackupLine.problem(.unfinished)),
    ]
    for row in steps {
      #expect(!row.isEmpty)
      #expect(NextStep.shown(row, omniFocus: .unavailable).isEmpty)
      #expect(NextStep.shown(row, omniFocus: .lastImport(nil)) == row)
    }
  }

  /// A row can have a step and no note: no `●`, so no accent (critic 2).
  @Test func aStepWithoutANoteHasNoMarkAndNoAccent() {
    let notes = LiveNote.notes(
      source: .live, workspace: StatusBarTests.workspace(), vault: .folder("Invented"),
      omniFocusNote: nil, mapping: .missing, workbook: .file("Invented"),
      loggedTimeUnreadable: false, backup: .notChosen)
    let rows = SettingsRow.needingALook(notes)
    #expect(!rows.contains(.omniFocus))
    #expect(NextStep.steps(omniFocus: .lastImport(nil), tagGroups: .missing) == [.showDataFolder])
    #expect(SettingsRow.accented(tab: .data, needingALook: rows, lastLooked: nil) == nil)
  }

  @Test func aVaultNotChosenUnreadableOrTooLargeIsChosenAgain() {
    for line in [VaultLine.notChosen, .unreadable, .tooLarge(20_000)] {
      #expect(NextStep.steps(vault: line, omniFocus: .lastImport(nil)) == [.choose], "\(line)")
    }
    for line in [VaultLine.notReadInDemo, .folder("Invented")] {
      #expect(NextStep.steps(vault: line, omniFocus: .lastImport(nil)).isEmpty, "\(line)")
    }
  }

  /// `Vault not read yet` takes the step of what holds it back, `Refresh` when that has none;
  /// none while it is read, and none when Live could not be opened (u12-approved.md, 2 and 3).
  @Test func aVaultNotReadYetTakesTheStepOfWhatHoldsItBack() {
    #expect(NextStep.steps(vault: .notReadYet, omniFocus: .note(.notRunning)) == [.openOmniFocus])
    #expect(
      NextStep.steps(vault: .notReadYet, omniFocus: .note(.failure(.permissionDenied))) == [
        .allowInAutomation
      ])
    #expect(
      NextStep.steps(vault: .notReadYet, omniFocus: .note(.failure(.timedOut))) == [.refresh])
    #expect(
      NextStep.steps(vault: .notReadYet, omniFocus: .note(.failure(.mappingInvalid))) == [
        .showDataFolder
      ])
    // Chosen after the last good import: the next import reads it.
    #expect(NextStep.steps(vault: .notReadYet, omniFocus: .lastImport(.seconds(4))) == [.refresh])
    #expect(NextStep.steps(vault: .notReadYet, omniFocus: .notReadYet) == [.refresh])
    #expect(NextStep.steps(vault: .reading, omniFocus: .reading).isEmpty)
    #expect(NextStep.steps(vault: .reading, omniFocus: .lastImport(nil)).isEmpty)
    #expect(NextStep.steps(vault: .notReadYet, omniFocus: .unavailable).isEmpty)
    #expect(NextStep.steps(vault: .notChosen, omniFocus: .unavailable).isEmpty)
  }

  @Test func theWorkbooksSteps() {
    let steps: [NextStep?] = [
      .choose, .allowInFilesAndFolders, .showInFinder(.workbook), .showInFinder(.workbook),
      .showInFinder(.workbook), .showDataFolder, .showDataFolder, .refresh, nil,
    ]
    for (reason, step) in zip(Self.workbookReasons, steps) {
      let expected = step.map { [$0] } ?? []
      #expect(NextStep.steps(WorkbookLine.reason(reason)) == expected, "\(reason)")
    }
    for line in [
      WorkbookLine.notReadInDemo, .notChosen, .notReadYet, .reading, .file("Invented"),
    ] {
      #expect(NextStep.steps(line).isEmpty, "\(line)")
    }
  }

  @Test func theExportsSteps() {
    let steps: [NextStep?] = [
      .choose, .allowInFilesAndFolders, .choose, .showDataFolder, .showDataFolder, .refresh,
      .showInFinder(.timeLog), .showInFinder(.timeLog), nil, .showInFinder(.timeLog),
      .showDataFolder,
    ]
    for (reason, step) in zip(Self.timeLogReasons, steps) {
      #expect(NextStep.steps(TimeLogLine.reason(reason)) == (step.map { [$0] } ?? []), "\(reason)")
    }
    for line in [
      TimeLogLine.notReadInDemo, .notChosen, .notReadYet, .reading,
      .folder("Invented", removed: 2),
    ] {
      #expect(NextStep.steps(line).isEmpty, "\(line)")
    }
  }

  @Test func theBackupsSteps() {
    let steps: [NextStep?] = [
      .choose, .allowInFilesAndFolders, .choose, .choose, .choose, .choose, .choose, nil,
      .backUpNow,
    ]
    for (problem, step) in zip(Self.backupProblems, steps) {
      let expected = step.map { [$0] } ?? []
      #expect(NextStep.steps(BackupLine.problem(problem)) == expected, "\(problem)")
    }
    for line in [
      BackupLine.liveOnly, .liveUnavailable, .notChosen, .copying("Invented"),
      .noCopyYet("Invented"),
    ] {
      #expect(NextStep.steps(line).isEmpty, "\(line)")
    }
  }

  @Test func eachStepOpensItsTarget() {
    #expect(NextStep.allowInFilesAndFolders.target == .filesAndFoldersSettings)
    #expect(NextStep.allowInAutomation.target == .automationSettings)
    #expect(NextStep.openOmniFocus.target == .omniFocusApp)
    #expect(NextStep.showInFinder(.workbook).target == .reveal(.workbook))
    #expect(NextStep.showInFinder(.timeLog).target == .reveal(.timeLog))
    #expect(NextStep.showInFinder(.dataFolder).target == .reveal(.dataFolder))
    #expect(NextStep.showDataFolder.target == .reveal(.dataFolder))
    for step in [NextStep.choose, .refresh, .backUpNow] {
      #expect(step.target == nil, "\(step)")
    }
  }
}
