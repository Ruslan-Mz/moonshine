import Foundation
import InputGuards
import MoonShineCore
import Testing

@testable import ExcelAdapter

/// X1b's grid as Core's snapshot (X3), and the source's stamps and read (X4), on invented
/// workbooks and mappings.
@Suite struct ExcelTimeSourceTests {
  static let mapping = try! WorkbookMapping.validated(
    markers: WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: ["SIGNALS"]),
    versions: [
      WorkbookMappingVersion(
        from: CalendarMonth(year: 2031, month: 1)!,
        groups: [WorkbookGroupRule(group: "📚 Books", target: .lifeOps("reading"))], items: [])
    ])

  /// A source over `file`, with a mapping file beside it that the closure "reads".
  func source(
    _ file: URL, mapping: Result<WorkbookMapping, WorkbookUnavailable> = .success(mapping),
    status: (@Sendable (URL) -> FileStatus)? = nil
  ) -> ExcelTimeSource {
    ExcelTimeSource(
      file: file, mappingFile: file.deletingLastPathComponent().appending(path: "mapping.yaml"),
      readMapping: { _ in mapping }, limits: WorkbookLimits(), status: status ?? FileStatus.of)
  }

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
    let input = await source(file).read()
    #expect(
      input
        == .read(
          mapping: Self.mapping,
          snapshot: .read([
            WorkbookMonth(
              month: CalendarMonth(year: 2031, month: 9)!,
              read: .success([
                WorkbookRow(number: 3, label: "📚 Books", days: [:]),
                WorkbookRow(
                  number: 4, label: "  Novel", days: [1: .minutes(45), 2: .text], derivedCells: 1),
              ]))
          ])))
  }

  @Test func aMissingFileIsUnavailable() async throws {
    let file = try temporaryFolder().appending(path: "none.xlsx")
    #expect(await source(file).read() == .unavailable(.workbook(.fileMissing)))
  }

  @Test func aMappingThatCannotBeUsedComesFirst() async throws {
    let file = try temporaryFolder().appending(path: "none.xlsx")
    #expect(
      await source(file, mapping: .failure(.mappingInvalid)).read()
        == .unavailable(.mappingInvalid))
    #expect(
      await source(file, mapping: .failure(.mappingMissing)).read()
        == .unavailable(.mappingMissing))
  }

  /// The status is taken before any open: a readable workbook said to be only in the cloud is
  /// never read, since opening it would download it.
  @Test func aFileOnlyInTheCloudIsNeverOpened() async throws {
    let folder = try temporaryFolder()
    let file = folder.appending(path: "hours.xlsx")
    try gridWorkbook([
      (Months.mondayThirty.0, monthSheet(Months.mondayThirty, weeks: false) { _ in [] })
    ])
    .write(to: file)
    #expect(
      await source(file, status: { _ in .notDownloaded }).read()
        == .unavailable(.workbook(.notDownloaded)))
    #expect(
      await source(file, status: { _ in .unreadable(permission: true) }).read()
        == .unavailable(.workbook(.permissionDenied)))
    #expect(
      await source(file, status: { _ in .unreadable(permission: false) }).read()
        == .unavailable(.workbook(.fileUnreadable)))
  }

  @Test func aRefusedOpenIsAPermission() async throws {
    let folder = try temporaryFolder()
    let file = folder.appending(path: "hours.xlsx")
    try gridWorkbook([
      (Months.mondayThirty.0, monthSheet(Months.mondayThirty, weeks: false) { _ in [] })
    ])
    .write(to: file)
    let path = file.path(percentEncoded: false)
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: path) }
    #expect(
      await source(file).read()
        == .read(mapping: Self.mapping, snapshot: .notRead(.permissionDenied)))
  }

  @Test func theStampsAreBothFilesAndNilWhereThereIsNone() async throws {
    let folder = try temporaryFolder()
    let file = folder.appending(path: "hours.xlsx")
    try Data([1, 2, 3]).write(to: file)
    let none = await source(file).stamps()
    #expect(none.workbook?.size == 3)
    #expect(none.mapping == nil)
    try Data([4]).write(to: folder.appending(path: "mapping.yaml"))
    let both = await source(file).stamps()
    #expect(both.mapping?.size == 1)
    #expect(both.workbook == none.workbook)
    #expect(await source(file, status: { _ in .notDownloaded }).stamps().workbook == nil)
  }

  @Test func everyReadErrorHasItsKind() {
    for error in WorkbookReadError.allCases {
      let expected: WorkbookUnread =
        switch error {
        case .fileMissing: .fileMissing
        case .fileUnreadable: .fileUnreadable
        case .fileTooLarge: .fileTooLarge
        case .permissionDenied: .permissionDenied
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
