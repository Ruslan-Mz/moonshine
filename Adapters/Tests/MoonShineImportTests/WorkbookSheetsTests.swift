import ExcelAdapter
import Foundation
import Testing

@testable import moonshine_import

#if os(macOS)

  /// `workbook-sheets` (X1a): the owner's live check, counts and error kinds only, to his own
  /// terminal only. The months here are invented.
  @Suite struct WorkbookSheetsTests {
    let read = WorkbookSheetList(
      months: [SheetMonth(year: 2031, month: 3), SheetMonth(year: 2031, month: 4)],
      nearMonthSheets: 1, otherSheets: 4, entries: 17, fileBytes: 123_456)

    @Test func theLineCountsSheetsAndEntriesAndRoundsTheSize() {
      #expect(
        MoonShineImport.workbookLine(read)
          == "workbook: month sheets 2 · near-month sheets 1 · other sheets 4 · archive entries 17"
          + " · file ~10^5 bytes")
    }

    @Test func theLineNamesNoMonth() {
      let line = MoonShineImport.workbookLine(read)
      #expect(!line.contains("2031"))
      #expect(!line.contains("123456") && !line.contains("123,456"))
    }

    @Test func aSmallFileIsRoundedToo() {
      let tiny = WorkbookSheetList(
        months: [], nearMonthSheets: 0, otherSheets: 0, entries: 1, fileBytes: 7)
      #expect(MoonShineImport.workbookLine(tiny).hasSuffix("file ~10^0 bytes"))
    }

    /// X1b: the grid line, counts only; the cell counts over indented rows (owner, 2026-11-30).
    @Test func theGridLineCountsLayoutsProblemsAndItemRowCells() {
      let item = GridRow(
        number: 5, label: "  Walk",
        days: [1: .minutes(30), 2: .notWholeNumber, 3: .noCachedValue, 4: .otherValue, 5: .text],
        derivedCells: 2, resolvedFollowers: 2, fallbacks: 1)
      let other = GridRow(number: 6, label: " Run", days: [:], derivedCells: 1)
      let summary = GridRow(
        number: 40, label: "Total", days: [1: .notWholeNumber], derivedCells: 30,
        resolvedFollowers: 29, fallbacks: 3)
      let march = SheetMonth(year: 2031, month: 3)
      let grid = WorkbookGrid(
        sheetList: read,
        sheets: [
          MonthSheet(
            month: march, read: .success(SheetGrid(layout: .calendarDays, rows: [item, summary]))),
          MonthSheet(
            month: march, read: .success(SheetGrid(layout: .weeksWithTotals, rows: [other]))),
          MonthSheet(month: march, read: .failure(.layoutNotFound)),
          MonthSheet(month: march, read: .failure(.worksheetMissing)),
          MonthSheet(month: march, read: .failure(.layoutNotFound)),
        ],
        knownOtherRelationships: 3, unknownRelationships: 1)
      #expect(
        MoonShineImport.gridLine(grid)
          == "grid: layout A 1 · layout B 1 · not read 3 (worksheetMissing 1, layoutNotFound 2)"
          + " · other relationships 3 known, 1 unknown · item rows 2: derived cells 3"
          + " · resolved followers 2 · fallbacks 1 · not whole numbers 1 · no cached value 1"
          + " · other values 1")
      #expect(!MoonShineImport.gridLine(grid).contains("2031"))
      #expect(!MoonShineImport.gridLine(grid).contains("Walk"))
    }

    @Test func aGridWithEverySheetReadNamesNoProblem() {
      let grid = WorkbookGrid(
        sheetList: read, sheets: [], knownOtherRelationships: 0, unknownRelationships: 0)
      #expect(
        MoonShineImport.gridLine(grid)
          == "grid: layout A 0 · layout B 0 · not read 0 · other relationships 0 known, 0 unknown"
          + " · item rows 0: derived cells 0 · resolved followers 0 · fallbacks 0"
          + " · not whole numbers 0 · no cached value 0 · other values 0")
    }

    @Test func everyReadErrorIsDescribedByItsKindOnly() {
      for error in WorkbookReadError.allCases {
        #expect(MoonShineImport.describe(error) == "workbook: \(error.rawValue)")
      }
    }

    @Test func workbookSheetsRefusesOutputThatIsNotATerminal() throws {
      let pipe = Pipe()
      let refusal = try #require(
        MoonShineImport.workbookRefusal(output: pipe.fileHandleForWriting.fileDescriptor))
      #expect(refusal.contains("owner's own terminal"))
    }

    @Test func workbookSheetsRefusesOutputRedirectedToAFile() throws {
      let url = FileManager.default.temporaryDirectory
        .appending(path: "sheets-\(UUID().uuidString).txt")
      #expect(FileManager.default.createFile(atPath: url.path, contents: nil))
      defer { try? FileManager.default.removeItem(at: url) }
      let file = try FileHandle(forWritingTo: url)
      defer { try? file.close() }
      #expect(MoonShineImport.workbookRefusal(output: file.fileDescriptor) != nil)
    }
  }

#endif
