import Foundation
import MoonShineCore
import Testing

@testable import ExcelAdapter

/// X1b's grid as Core's snapshot (X3), on invented workbooks.
@Suite struct ExcelTimeSourceTests {
  @Test func aWorkbookFileBecomesItsRowsAndCells() async throws {
    let name = Months.mondayThirty.0
    let sheet = monthSheet(Months.mondayThirty, weeks: false) { c in
      [
        Cells.inline("A3", "📚 Books"),
        Cells.inline("A4", "  Novel"), Cells.number(ref(c(1), 4), "45"),
        Cells.inline(ref(c(2), 4), "-"),
        Cells.formula(ref(c(3), 4), "B4", cached: "7"),
      ]
    }
    let folder = try temporaryFolder()
    let file = folder.appending(path: "hours.xlsx")
    try gridWorkbook([(name, sheet)]).write(to: file)
    let snapshot = await ExcelTimeSource(file: file).workbook()
    #expect(
      snapshot
        == .read([
          WorkbookMonth(
            month: CalendarMonth(year: 2031, month: 9)!,
            read: .success([
              WorkbookRow(number: 3, label: "📚 Books", days: [:]),
              WorkbookRow(
                number: 4, label: "  Novel", days: [1: .minutes(45), 2: .text], derivedCells: 1),
            ]))
        ]))
  }

  @Test func aMissingFileIsNotRead() async throws {
    let file = try temporaryFolder().appending(path: "none.xlsx")
    #expect(await ExcelTimeSource(file: file).workbook() == .notRead(.fileMissing))
  }

  @Test func everyReadErrorHasItsKind() {
    for error in WorkbookReadError.allCases {
      let expected: WorkbookUnread =
        switch error {
        case .fileMissing: .fileMissing
        case .fileUnreadable: .fileUnreadable
        case .fileTooLarge: .fileTooLarge
        default: .workbookInvalid
        }
      #expect(ExcelTimeSource.snapshot(.failure(error)) == .notRead(expected), "\(error)")
    }
  }

  @Test func everySheetProblemAndCellCarriesOver() {
    let list = WorkbookSheetList(
      months: [], nearMonthSheets: 0, otherSheets: 0, entries: 0, fileBytes: 0)
    let month = SheetMonth(year: 2031, month: 3)
    let failed = SheetProblem.allCases.map { MonthSheet(month: month, read: .failure($0)) }
    let read = ExcelTimeSource.snapshot(
      .success(
        WorkbookGrid(
          sheetList: list, sheets: failed, knownOtherRelationships: 0, unknownRelationships: 0)))
    #expect(
      read
        == .read(
          WorkbookSheetUnread.allCases.map {
            WorkbookMonth(month: CalendarMonth(year: 2031, month: 3)!, read: .failure($0))
          }))
    #expect(SheetProblem.allCases.map(\.rawValue) == WorkbookSheetUnread.allCases.map(\.rawValue))
    let cells: [Int: DayCell] = [
      1: .minutes(5), 2: .notWholeNumber, 3: .text, 4: .otherValue, 5: .noCachedValue,
    ]
    let grid = SheetGrid(
      layout: .calendarDays, rows: [GridRow(number: 9, label: nil, days: cells, derivedCells: 2)])
    let one = ExcelTimeSource.snapshot(
      .success(
        WorkbookGrid(
          sheetList: list, sheets: [MonthSheet(month: month, read: .success(grid))],
          knownOtherRelationships: 0, unknownRelationships: 0)))
    let expected: [Int: WorkbookCell] = [
      1: .minutes(5), 2: .notWholeNumber, 3: .text, 4: .otherValue, 5: .noCachedValue,
    ]
    #expect(
      one
        == .read([
          WorkbookMonth(
            month: CalendarMonth(year: 2031, month: 3)!,
            read: .success([WorkbookRow(number: 9, label: nil, days: expected, derivedCells: 2)]))
        ]))
  }

  func temporaryFolder() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(
      path: "excel-time-source-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
  }
}
