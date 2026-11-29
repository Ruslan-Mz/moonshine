import Foundation
import Testing

@testable import ExcelAdapter

/// The sheet list (X1a). Every sheet name here is invented.
@Suite struct WorkbookReaderTests {
  let folder: URL

  init() throws {
    folder = FileManager.default.temporaryDirectory.appending(
      path: "workbook-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  var file: URL { folder.appending(path: "hours.xlsx") }

  func list(_ data: Data) throws(WorkbookReadError) -> WorkbookSheetList {
    try WorkbookReader.sheetList(data: data, limits: small)
  }

  func expect(_ kind: WorkbookReadError, _ data: Data) {
    #expect(throws: kind) { try list(data) }
  }

  func names(_ names: [String?]) throws -> Data {
    try workbook(replacing: ["xl/workbook.xml": workbookXML(names: names)])
  }

  @Test func theFixtureGivesItsMonthsInOrderAndCountsTheRest() throws {
    let data = try workbook()
    let read = try list(data)
    #expect(read.months == [SheetMonth(year: 2031, month: 3), SheetMonth(year: 2031, month: 4)])
    #expect(read.nearMonthSheets == 0)
    #expect(read.otherSheets == 1)
    #expect(read.entries == 7)
    #expect(read.fileBytes == data.count)
  }

  @Test func theFileIsReadThroughTheBoundedRead() throws {
    let data = try workbook()
    try data.write(to: file)
    #expect(try WorkbookReader.sheetList(file: file, limits: small) == list(data))
  }

  @Test func aMissingFileIsMissing() {
    #expect(throws: WorkbookReadError.fileMissing) {
      try WorkbookReader.sheetList(file: file, limits: small)
    }
  }

  @Test func aLinkIsUnreadable() throws {
    let target = folder.appending(path: "elsewhere.xlsx")
    try workbook().write(to: target)
    try FileManager.default.createSymbolicLink(at: file, withDestinationURL: target)
    #expect(throws: WorkbookReadError.fileUnreadable) {
      try WorkbookReader.sheetList(file: file, limits: small)
    }
  }

  @Test func aFileOverItsLimitIsTooLarge() throws {
    try workbook().write(to: file)
    let tight = WorkbookLimits(
      maxFileBytes: 100, maxEntryBytes: 4096, maxTotalBytes: 16384, maxXMLPartBytes: 2048,
      chunkBytes: 4)
    #expect(throws: WorkbookReadError.fileTooLarge) {
      try WorkbookReader.sheetList(file: file, limits: tight)
    }
  }

  @Test func anArchiveErrorStopsTheRead() throws {
    expect(.notAnArchive, Data("not an archive".utf8))
    expect(.unsupportedEntry, try workbook(adding: [Part("xl/workbook.xml", "<a/>")]))
  }

  // MARK: Sheet names

  @Test func onlyAStrictYearAndMonthIsAMonth() throws {
    let read = try list(try names(["2031-04", "2000-01", "2099-12", "Summary"]))
    #expect(
      read.months == [
        SheetMonth(year: 2000, month: 1), SheetMonth(year: 2031, month: 4),
        SheetMonth(year: 2099, month: 12),
      ])
    #expect(read.otherSheets == 1)
  }

  /// A mistyped month is counted apart, so it does not hide among the summary sheets.
  @Test func namesThatLookLikeAMonthAreNearMonths() throws {
    let near = [
      "2031-13", "2031-00", "2031-4", "\u{FF12}\u{FF10}\u{FF13}\u{FF11}-04", "2031-04 ", " 2031-04",
      "1999-12", "2100-01",
      // Dash look-alikes and a format character (PR #81 round 1).
      "2031\u{2013}04", "2031\u{2212}04", "2031\u{FE63}04", "2031-04\u{200B}",
    ]
    let read = try WorkbookReader.sheetList(
      data: try names(near + ["2031-04-01", "April", nil]), limits: WorkbookLimits())
    #expect(read.months.isEmpty)
    #expect(read.nearMonthSheets == near.count)
    #expect(read.otherSheets == 3)
  }

  @Test func twoSheetsOfOneMonthAreRefused() throws {
    expect(.duplicateMonth, try names(["2031-04", "Summary", "2031-04"]))
  }

  @Test func sheetsUpToTheLimitPassAndOneMoreIsRefused() throws {
    let ten = (1...10).map { "Sheet \($0)" }
    #expect(try list(try names(ten)).otherSheets == 10)
    expect(.tooManySheets, try names(ten + ["Sheet 11"]))
  }

  // MARK: The workbook's structure, by stage

  @Test func withoutPackageRelationshipsTheReadStops() throws {
    expect(.packageRelationships, try workbook(removing: ["_rels/.rels"]))
  }

  @Test func anUnknownRelationshipTypeStopsTheRead() throws {
    let rels = packageRelationships([
      (officeDocument, "xl/workbook.xml"), ("http://example.invalid/unknown", "x.xml"),
    ])
    expect(.packageRelationships, try workbook(replacing: ["_rels/.rels": rels]))
  }

  @Test func notExactlyOneWorkbookDocumentStopsTheRead() throws {
    let none = packageRelationships([])
    let two = packageRelationships([
      (officeDocument, "xl/workbook.xml"), (officeDocument, "xl/b.xml"),
    ])
    expect(.documentCount, try workbook(replacing: ["_rels/.rels": none]))
    // The second document is missing, so only the count can refuse it before CoreXLSX parses
    // the first (PR #81 round 1).
    expect(.documentCount, try workbook(replacing: ["_rels/.rels": two]))
  }

  /// CoreXLSX traps on an empty path in its relationship helpers; the sheet list never calls them.
  @Test func anEmptyTargetIsAMissingWorkbookPart() throws {
    let rels = packageRelationships([(officeDocument, "")])
    expect(.workbookPart, try workbook(replacing: ["_rels/.rels": rels]))
  }

  @Test func aMissingOrMalformedWorkbookPartStopsTheRead() throws {
    expect(.workbookPart, try workbook(removing: ["xl/workbook.xml"]))
    expect(.workbookPart, try workbook(replacing: ["xl/workbook.xml": declaration + "<workbook>"]))
  }

  @Test func aRootedTargetNamesTheSamePart() throws {
    let rels = packageRelationships([(officeDocument, "/xl/workbook.xml")])
    #expect(try list(try workbook(replacing: ["_rels/.rels": rels])).months.count == 2)
  }

  /// The part CoreXLSX would open must have passed the XML rules, whatever its name.
  @Test func aWorkbookPartThatIsNotPlainXMLIsRefused() throws {
    let dtd = declaration + "<!DOCTYPE workbook><workbook/>"
    for target in ["xl/w.dat", "xl/workbook.XML"] {
      let rels = packageRelationships([(officeDocument, target)])
      let part = Part(target, dtd)
      expect(.xmlNotAllowed, try workbook(replacing: ["_rels/.rels": rels], adding: [part]))
    }
    let large = workbookXML(names: (1...10).map { String(repeating: "n", count: 200) + "\($0)" })
    expect(.xmlNotAllowed, try workbook(replacing: ["xl/workbook.xml": large]))
    expect(.xmlNotAllowed, try workbook(replacing: ["xl/workbook.xml": dtd]))
  }

  @Test func packageRelationshipsThatAreNotPlainXMLAreRefused() throws {
    let rels = packageRelationships([(officeDocument, "xl/workbook.xml")])
    let dtd = rels.replacingOccurrences(of: "\n", with: "\n<!DOCTYPE r>")
    expect(.xmlNotAllowed, try workbook(replacing: ["_rels/.rels": dtd]))
    expect(.xmlNotAllowed, try workbook(replacing: ["_rels/.rels": nested(9)]))
    expect(.xmlNotAllowed, try workbook(replacing: ["xl/workbook.xml": nested(9)]))
  }

  /// No case carries a value: the description is the kind's name and nothing else.
  @Test func everyErrorIsItsKindOnly() {
    for error in WorkbookReadError.allCases {
      #expect(String(describing: error) == error.rawValue)
      #expect(String(reflecting: error) == "ExcelAdapter.WorkbookReadError.\(error.rawValue)")
    }
  }
}
