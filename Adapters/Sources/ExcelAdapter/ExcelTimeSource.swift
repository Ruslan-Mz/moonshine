import Foundation
import InputGuards
import MoonShineCore

/// The workbook and its mapping file as Core's `TimeSource` (X3, X4): X1b's grid, carried over
/// cell by cell. Row kinds and the mapping are Core's (`WorkbookRows`). The mapping file's reader
/// is the caller's (ObsidianAdapter's `WorkbookMappingFile.forImport`), so this target reads no
/// YAML.
public struct ExcelTimeSource: TimeSource {
  public let file: URL
  public let mappingFile: URL
  public let readMapping: @Sendable (URL) -> Result<WorkbookMapping, WorkbookUnavailable>
  public let limits: WorkbookLimits
  /// One `lstat`; tests pass their own.
  let status: @Sendable (URL) -> FileStatus

  public init(
    file: URL, mappingFile: URL,
    readMapping: @escaping @Sendable (URL) -> Result<WorkbookMapping, WorkbookUnavailable>,
    limits: WorkbookLimits = WorkbookLimits()
  ) {
    self.init(
      file: file, mappingFile: mappingFile, readMapping: readMapping, limits: limits,
      status: FileStatus.of)
  }

  init(
    file: URL, mappingFile: URL,
    readMapping: @escaping @Sendable (URL) -> Result<WorkbookMapping, WorkbookUnavailable>,
    limits: WorkbookLimits, status: @escaping @Sendable (URL) -> FileStatus
  ) {
    self.file = file
    self.mappingFile = mappingFile
    self.readMapping = readMapping
    self.limits = limits
    self.status = status
  }

  public func stamps() async -> WorkbookStamps {
    func stamp(_ file: URL) -> FileStamp? {
      guard case .present(let stamp) = status(file) else { return nil }
      return FileStamp(
        modifiedNanoseconds: stamp.modifiedNanoseconds, size: stamp.size, inode: stamp.inode)
    }
    return WorkbookStamps(workbook: stamp(file), mapping: stamp(mappingFile))
  }

  /// The mapping first: without it no row has a kind. Then the workbook's status, before any
  /// open: a file only in the cloud is never opened, since the open would download it.
  public func read() async -> WorkbookInput {
    let mapping: WorkbookMapping
    switch readMapping(mappingFile) {
    case .failure(let kind): return .unavailable(kind)
    case .success(let read): mapping = read
    }
    switch status(file) {
    case .missing: return .unavailable(.workbook(.fileMissing))
    case .notDownloaded: return .unavailable(.workbook(.notDownloaded))
    case .unreadable(permission: true): return .unavailable(.workbook(.permissionDenied))
    case .unreadable(permission: false): return .unavailable(.workbook(.fileUnreadable))
    case .present: break
    }
    let grid = Result { () throws(WorkbookReadError) in
      try WorkbookReader.grid(file: file, limits: limits)
    }
    return .read(mapping: mapping, snapshot: Self.snapshot(grid))
  }

  /// A read of the grid as a snapshot. The live check reads the grid itself, so it can print
  /// the reader's own error kind, and converts it here.
  public static func snapshot(_ read: Result<WorkbookGrid, WorkbookReadError>) -> WorkbookSnapshot {
    let grid: WorkbookGrid
    switch read {
    case .success(let read): grid = read
    case .failure(.fileMissing): return .notRead(.fileMissing)
    case .failure(.fileUnreadable): return .notRead(.fileUnreadable)
    case .failure(.fileTooLarge): return .notRead(.fileTooLarge)
    case .failure(.permissionDenied): return .notRead(.permissionDenied)
    case .failure: return .notRead(.workbookInvalid)
    }
    var months: [WorkbookMonth] = []
    for sheet in grid.sheets {
      guard let month = CalendarMonth(year: sheet.month.year, month: sheet.month.month) else {
        return .notRead(.workbookInvalid)
      }
      let rows = sheet.read.map { $0.rows.map(row) }.mapError(problem)
      months.append(WorkbookMonth(month: month, read: rows))
    }
    return .read(months)
  }

  static func row(_ row: GridRow) -> WorkbookRow {
    WorkbookRow(
      number: row.number, label: row.label, days: row.days.mapValues(cell),
      derivedCells: row.derivedCells)
  }

  static func cell(_ cell: DayCell) -> WorkbookCell {
    switch cell {
    case .minutes(let minutes): .minutes(minutes)
    case .notWholeNumber: .notWholeNumber
    case .text: .text
    case .otherValue: .otherValue
    case .noCachedValue: .noCachedValue
    }
  }

  static func problem(_ problem: SheetProblem) -> WorkbookSheetUnread {
    switch problem {
    case .worksheetMissing: .worksheetMissing
    case .worksheetNotAllowed: .worksheetNotAllowed
    case .worksheetMalformed: .worksheetMalformed
    case .tooManyArrayFormulas: .tooManyArrayFormulas
    case .layoutNotFound: .layoutNotFound
    case .monthMismatch: .monthMismatch
    }
  }
}
