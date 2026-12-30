import AppKit
import Foundation
import MoonShineCore
import ObsidianAdapter
import OmniFocusAdapter
import SQLiteStore

extension AppEnvironment {
  /// Live: OmniFocus through the bridge and the vault folder `vault` names, into
  /// `<base>/MoonShine/MoonShine.sqlite`. Nil in a test host, read from the process before
  /// anything is opened or started (CLAUDE.md rule 5), and when the folder, the store or the
  /// bridge script is missing. The meta tag groups come from `mapping.yaml` in the folder
  /// (`LiveMapping`). The hours workbook is the file `workbook` names, with the mapping file
  /// `excel-mapping.yaml` in the same folder (X4b); aTimeLogger's exports are the folder `timeLog`
  /// names, with `atimelogger-mapping.yaml` there too (AT).
  static func live(
    base: URL, vault: VaultFolder, workbook: WorkbookFile, timeLog: TimeLogExports
  ) -> AppEnvironment? {
    guard !AppModel.isTestHost,
      let script = Bundle.main.url(forResource: "snapshot", withExtension: "js"),
      let folder = try? DataFolder.create(base: base),
      let store = try? SQLiteStore(path: DataFolder.appStorePath(in: folder))
    else { return nil }
    // Captures read and not confirmed for a week go; one never read stays (plan revision 2
    // § 3.6). A purge that fails is tried again at the next open.
    let cutoff = Date().addingTimeInterval(-Capture.keptAfterReading)
    Task { _ = try? await store.purgeCaptures(interpretedBefore: cutoff) }
    let mapping = LiveMapping(
      Result { () throws(MappingFileError) in
        try MappingFile.read(file: DataFolder.mappingFile(in: folder))
      },
      tasks: OmniFocusBridge(script: script))
    return make(
      tasks: mapping.tasks, notes: BookmarkedVault(folder: vault), store: store,
      importer: mapping.importer, vaultTimeZone: localTimeZone,
      workbook: liveWorkbook(workbook, folder: folder),
      workbookMapping: WorkbookMappingReader {
        WorkbookMappingFile.forImport(file: DataFolder.workbookMappingFile(in: folder))
      },
      timeLog: BookmarkedTimeLog(
        folder: timeLog, mappingFile: DataFolder.timeLogMappingFile(in: folder)),
      timeLogMapping: TimeLogMappingReader {
        TimeLogMappingFile.forImport(file: DataFolder.timeLogMappingFile(in: folder))
      },
      mapping: mapping.state,
      clock: .system, source: MacChangeSignals(), omniFocusReading: RunningOmniFocus.now,
      close: { try? store.close() },
      copying: .live(StoreCopier(store: store, dataFolder: folder)))
  }

  /// What the data folder's `Show in Finder` selects (U-12): the folder and its three mapping
  /// files, in the order the rows name them, by `DataFolder`'s names. Nothing is created or read.
  static func dataFolderFiles(base: URL) -> DataFolderFiles {
    let folder = DataFolder.url(base: base)
    return DataFolderFiles(
      folder: folder,
      mappingFiles: [
        DataFolder.mappingFile(in: folder), DataFolder.workbookMappingFile(in: folder),
        DataFolder.timeLogMappingFile(in: folder),
      ])
  }

  /// Live's hours workbook: the chosen file and the data folder's mapping file.
  static func liveWorkbook(_ file: WorkbookFile, folder: URL) -> any TimeSource {
    BookmarkedWorkbook(file: file, mappingFile: DataFolder.workbookMappingFile(in: folder))
  }
}

/// The Mac's zone now, the one the bridge reads in its own process (`bridge/snapshot.js`). The
/// cached system zone is reset first, so a running app follows a zone change.
@Sendable func localTimeZone() -> TimeZone {
  NSTimeZone.resetSystemTimeZone()
  return .current
}

/// OmniFocus' state now: the change signals' first reading, and ⌘R's resync.
enum RunningOmniFocus {
  @Sendable static func now() -> OmniFocusState {
    let running = NSRunningApplication.runningApplications(
      withBundleIdentifier: OmniFocusBridge.bundleIdentifier)
    if running.isEmpty { return .notRunning }
    return running.contains(where: \.isActive) ? .frontmost : .background
  }
}
