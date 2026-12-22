import Foundation

/// Where MoonShine keeps its data: `<base>/MoonShine/`, the base being Application Support,
/// passed in by the app and the measurement tool only (tests pass a temporary folder). It holds
/// raw data, like `data/` (CLAUDE.md rule 5).
public enum DataFolder {
  /// The app's store: written by its import path and its command bus, in one process (ADR-0011,
  /// amendments of 2026-11-05 and 2026-12-22).
  public static let appStore = "MoonShine.sqlite"
  /// `moonshine-import full`'s own store, never the app's.
  public static let measurementStore = "moonshine-import.sqlite"
  /// The owner's meta tag groups (S4-4c-2), read by `MappingFile`.
  public static let mapping = "mapping.yaml"
  /// The workbook's mapping file (X4), read by `WorkbookMappingFile`; the owner writes it.
  public static let workbookMapping = "excel-mapping.yaml"
  /// aTimeLogger's mapping file (AT), read by `TimeLogMappingFile`; the owner writes it.
  public static let timeLogMapping = "atimelogger-mapping.yaml"

  public static func url(base: URL) -> URL {
    base.appending(path: "MoonShine", directoryHint: .isDirectory)
  }

  /// Creates the folder if it is missing and returns it, before any store opens inside it.
  /// Throws when something other than a folder stands at its path.
  public static func create(base: URL) throws -> URL {
    let folder = url(base: base)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
  }

  public static func appStorePath(in folder: URL) -> String {
    folder.appending(path: appStore).path(percentEncoded: false)
  }

  public static func measurementStorePath(in folder: URL) -> String {
    folder.appending(path: measurementStore).path(percentEncoded: false)
  }

  public static func mappingFile(in folder: URL) -> URL {
    folder.appending(path: mapping)
  }

  /// Where a copy of the store is made before it is placed (BK); gone when the copy is.
  static func backupStaging(in folder: URL) -> URL {
    folder.appending(path: "backup-staging", directoryHint: .isDirectory)
  }

  public static func workbookMappingFile(in folder: URL) -> URL {
    folder.appending(path: workbookMapping)
  }

  public static func timeLogMappingFile(in folder: URL) -> URL {
    folder.appending(path: timeLogMapping)
  }
}
