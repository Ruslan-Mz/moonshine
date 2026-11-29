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
