import Foundation
import MoonShineCore
import ObsidianAdapter
import Testing

@testable import moonshine_import

#if os(macOS)

  /// `workbook` (X3): the owner's live check of the workbook's rows, counts and kinds only, to
  /// his own terminal only. The labels and months here are invented.
  @Suite struct WorkbookRowsLineTests {
    let march = CalendarMonth(year: 2031, month: 3)!
    let april = CalendarMonth(year: 2031, month: 4)!

    func entry(_ day: Int, _ subject: TimeSubject, item: String) throws -> TimeEntry {
      let local = LocalDay(year: 2031, month: 3, day: day)!
      return try TimeEntry.validated(
        day: local, clock: nil, minutes: 25, subject: subject, source: .excel,
        sourceKey: SourceKey.workbook(day: local, section: nil, group: "Secretgroup", item: item))
    }

    func imported() throws -> WorkbookImport {
      let line = TimeSubject.line(LineID(uuid: UUID()))
      let rows = WorkbookMonthRows(
        entries: [
          try entry(1, line, item: "Secretitem"), try entry(2, line, item: "Secretitem"),
          try entry(3, .lifeOps("food"), item: "Secretmeal"),
          try entry(4, .unmapped, item: "Secretprobe"),
        ],
        problems: [.unknownLine: 2, .headerValue: 1],
        ignored: [.indicator: 4, .unlabelled: 2, .mapping: 3],
        sectionHeaders: 2, groupHeaders: 9, derivedCellsInItemRows: 30)
      return .read(
        months: [
          WorkbookMonthImport(month: march, outcome: .read(rows)),
          WorkbookMonthImport(month: april, outcome: .notRead(.monthMismatch)),
          WorkbookMonthImport(
            month: CalendarMonth(year: 2030, month: 1)!, outcome: .noMappingVersion),
        ], unmappedLabels: 1)
    }

    @Test func theLinesCountMonthsEntriesRowsAndProblems() throws {
      #expect(
        MoonShineImport.rowsLines(
          try imported(), lines: .read([], complete: true), linesSkipped: 0)
          == [
            "vault lines: complete 0",
            "months: read 1 · clean 0 · not read 1 (monthMismatch 1) · no mapping version 1",
            "entries: lines 2 · life ops 1 · unmapped 1 · unmapped labels 1 · derived cells in item rows 30",
            "headers: sections 2 · groups 9 · ignored rows: indicators 4 · totals 0 · context 0"
              + " · unlabelled 2 · by mapping 3",
            "problems: 3 (headerValue 1, unknownLine 2)",
          ])
    }

    @Test func anIncompleteOrMissingLineReadMakesUnknownLinesNotConclusive() throws {
      let incomplete = MoonShineImport.rowsLines(
        try imported(), lines: .read([], complete: false), linesSkipped: 2)
      #expect(incomplete.first == "vault lines: incomplete 0 (skipped 2)")
      #expect(
        incomplete.last
          == "problems: 3 (headerValue 1, unknownLine 2) · unknownLine not conclusive:"
          + " the vault's lines are not complete")
      let missing = MoonShineImport.rowsLines(try imported(), lines: .unavailable, linesSkipped: 0)
      #expect(missing.first == "vault lines: unavailable")
      #expect(missing.last?.hasSuffix("not conclusive: the vault's lines are not complete") == true)
    }

    @Test func withoutAnUnknownLineNothingIsNotConclusive() throws {
      let line = TimeSubject.line(LineID(uuid: UUID()))
      let rows = WorkbookMonthRows(
        entries: [try entry(1, line, item: "Secretitem")], problems: [.headerValue: 1],
        ignored: [:], sectionHeaders: 0, groupHeaders: 1, derivedCellsInItemRows: 0)
      let imported = WorkbookImport.read(
        months: [WorkbookMonthImport(month: march, outcome: .read(rows))], unmappedLabels: 0)
      for lines in [VaultLines.unavailable, .read([], complete: false)] {
        #expect(
          MoonShineImport.rowsLines(imported, lines: lines, linesSkipped: 1).last
            == "problems: 1 (headerValue 1)")
      }
    }

    @Test func aWorkbookNotReadIsOneKind() {
      #expect(
        MoonShineImport.rowsLines(.notRead(.workbookInvalid), lines: .unavailable, linesSkipped: 0)
          == ["vault lines: unavailable", "months: the workbook was not read (workbookInvalid)"])
    }

    @Test func theLinesNameNoLabelAndNoMonth() throws {
      let text = MoonShineImport.rowsLines(
        try imported(), lines: .read([], complete: true), linesSkipped: 0
      ).joined(separator: "\n")
      for secret in ["Secret", "2031", "2030", "food"] { #expect(!text.contains(secret)) }
    }

    @Test func aMappingErrorNamesAKindOnly() {
      #expect(
        MoonShineImport.describe(WorkbookMappingFileError.invalid(.invalidValue, key: .to))
          == "workbook mapping: invalidValue at to")
      #expect(
        MoonShineImport.describe(WorkbookMappingFileError.refused(.duplicateRule))
          == "workbook mapping: duplicateRule")
    }

    @Test func aPipeIsRefusedBeforeAnythingIsRead() {
      let pipe = Pipe()
      #expect(
        MoonShineImport.rowsRefusal(output: pipe.fileHandleForWriting.fileDescriptor)?
          .hasSuffix("Nothing was read.") == true)
    }
  }

#endif
