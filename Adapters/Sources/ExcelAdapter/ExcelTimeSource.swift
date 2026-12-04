import Foundation
import MoonShineCore

/// The workbook as Core's `TimeSource` (X3): X1b's grid, carried over cell by cell. Row kinds
/// and the mapping are Core's (`WorkbookRows`).
public struct ExcelTimeSource: TimeSource {
  public let file: URL
  public let limits: WorkbookLimits

  public init(file: URL, limits: WorkbookLimits = WorkbookLimits()) {
    self.file = file
    self.limits = limits
  }

  public func workbook() async -> WorkbookSnapshot {
    Self.snapshot(
      Result { () throws(WorkbookReadError) in try WorkbookReader.grid(file: file, limits: limits) }
    )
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
