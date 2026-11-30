import Foundation
import Testing

@testable import ExcelAdapter

/// The grid (X1b): the formula-cell rule, the layouts, the sheet paths and the cells. Every
/// month, label and value here is invented.
@Suite struct WorkbookGridTests {
  /// Row 5 holds the cells under test, with an indented label.
  let label = Cells.inline("A5", "  Walk")

  /// The one month sheet's read, with `cells` in its day columns.
  func readSheet(
    _ month: (String, Int, Int) = Months.mondayThirty, weeks: Bool = false,
    limits: WorkbookLimits = WorkbookLimits(), _ cells: (_ column: DayColumns) -> [String]
  ) throws -> Result<SheetGrid, SheetProblem> {
    try onlyGrid(
      gridWorkbook([(month.0, monthSheet(month, weeks: weeks, cells: cells))]), limits: limits)
  }

  /// Row 5 of a layout-A sheet of `Months.mondayThirty`.
  func five(_ cells: (_ column: DayColumns) -> [String]) throws -> GridRow {
    try row(readSheet { [label] + cells($0) }, 5)
  }

  func expect(_ problem: SheetProblem, _ worksheet: String, month: String = "2031-09") throws {
    #expect(try onlyGrid(gridWorkbook([(month, worksheet)])) == .failure(problem))
  }

  // MARK: The formula-cell rule (the amendment's fixtures)

  @Test func anArithmeticOnlyFormulaIsAnEnteredValueReadFromItsCache() throws {
    let five = try five { c in
      [
        Cells.formula(ref(c(1), 5), "20+25", cached: "45"),
        Cells.formula(ref(c(2), 5), "2*60", cached: "120"),
        Cells.formula(ref(c(3), 5), "(10 + 5) * 2", cached: "30"),
        Cells.formula(ref(c(4), 5), "7.5*2-1/1", cached: "14"),
      ]
    }
    #expect(five.days == [1: .minutes(45), 2: .minutes(120), 3: .minutes(30), 4: .minutes(14)])
    #expect(five.derivedCells == 0)
  }

  @Test func aReferenceIsDerivedSkippedAndCounted() throws {
    let five = try five { c in [Cells.formula(ref(c(2), 5), "C5", cached: "45")] }
    #expect(five.days.isEmpty)
    #expect(five.derivedCells == 1)
    #expect(five.fallbacks == 0)
  }

  @Test func aFormulaThatIsNotArithmeticOnlyIsDerived() throws {
    let texts = ["SUM(20,25)", "2^5", "Minutes", "=20+25", "", "  ", "20+25%", "1E3"]
    let five = try five { c in
      texts.indices.map { Cells.formula(ref(c($0 + 1), 5), texts[$0], cached: "45") }
    }
    #expect(five.days.isEmpty)
    #expect(five.derivedCells == texts.count)
  }

  @Test func anArithmeticFormulaWithNoCachedValueIsAProblemNotZero() throws {
    let five = try five { c in [Cells.formula(ref(c(1), 5), "20+25", cached: nil)] }
    #expect(five.days == [1: .noCachedValue])
    #expect(five.derivedCells == 0)
  }

  @Test func aDerivedFormulaWithNoCachedValueIsOnlyDerived() throws {
    let five = try five { c in [Cells.formula(ref(c(1), 5), "C4", cached: nil)] }
    #expect(five.days.isEmpty)
    #expect(five.derivedCells == 1)
  }

  @Test func aFilledArithmeticRowIsEnteredValues() throws {
    let five = try five { c in
      [
        Cells.shared(ref(c(1), 5), "20+25", si: 0, range: "C5:E5", cached: "45"),
        Cells.shared(ref(c(2), 5), "", si: 0, cached: "45"),
        Cells.shared(ref(c(3), 5), "", si: 0, cached: "45"),
      ]
    }
    #expect(five.days == [1: .minutes(45), 2: .minutes(45), 3: .minutes(45)])
    #expect(five.resolvedFollowers == 2)
    #expect(five.derivedCells == 0)
  }

  @Test func aFilledReferenceRowIsDerivedCells() throws {
    let five = try five { c in
      [
        Cells.shared(ref(c(1), 5), "B5", si: 1, range: "C5:E5", cached: "10"),
        Cells.shared(ref(c(2), 5), "", si: 1, cached: "10"),
        Cells.shared(ref(c(3), 5), "", si: 1, cached: "10"),
      ]
    }
    #expect(five.days.isEmpty)
    #expect(five.derivedCells == 3)
    #expect(five.resolvedFollowers == 2)
    #expect(five.fallbacks == 0)
  }

  @Test func aFollowerWhoseMasterIsMissingIsDerivedAndAFallback() throws {
    let five = try five { c in [Cells.shared(ref(c(1), 5), "", si: 7, cached: "45")] }
    #expect(five.days.isEmpty)
    #expect(five.derivedCells == 1)
    #expect(five.fallbacks == 1)
    #expect(five.resolvedFollowers == 0)
  }

  @Test func aMasterLaterInTheSheetOrInColumnBStillResolvesItsFollowers() throws {
    let read = try readSheet { c in
      [
        label, Cells.shared(ref(c(1), 5), "", si: 2, cached: "2"),
        Cells.shared(ref(c(1), 6), "1+1", si: 2, range: "C5:C6", cached: "2"),
        Cells.inline("A7", "  Run"),
        Cells.shared("B7", "3*10", si: 3, range: "B7:D7", cached: "30"),
        Cells.shared(ref(c(1), 7), "", si: 3, cached: "30"),
      ]
    }
    #expect(try row(read, 5).days == [1: .minutes(2)])
    #expect(try row(read, 5).resolvedFollowers == 1)
    #expect(try row(read, 7).days == [1: .minutes(30)])
    #expect(try row(read, 7).resolvedFollowers == 1)
  }

  @Test func twoMastersForOneShareIdOrNoShareIdLeaveTheFollowerAFallback() throws {
    let five = try five { c in
      [
        Cells.shared(ref(c(1), 5), "1+1", si: 4, cached: "2"),
        Cells.shared(ref(c(2), 5), "2+2", si: 4, cached: "4"),
        Cells.shared(ref(c(3), 5), "", si: 4, cached: "4"),
        Cells.formula(ref(c(4), 5), "", cached: "4", attributes: #" t="shared""#),
      ]
    }
    #expect(five.days == [1: .minutes(2), 2: .minutes(4)])
    #expect(five.fallbacks == 2)
    #expect(five.derivedCells == 2)
  }

  /// Owner, 2026-11-30: a one-cell array is classed by its text; one over several cells is
  /// derived, and so are the other cells of its range, which hold only a value.
  @Test func aOneCellArrayFollowsItsTextAndAWiderOneIsDerived() throws {
    let read = try readSheet { c in
      let own = ref(c(1), 5)
      return [
        label,
        Cells.formula(own, "20+25", cached: "45", attributes: #" t="array" ref="\#(own)""#),
        Cells.formula(
          ref(c(2), 5), "C4", cached: "1", attributes: #" t="array" ref="\#(ref(c(2), 5))""#),
        Cells.inline("A6", "  Run"),
        Cells.formula(
          ref(c(1), 6), "20+25", cached: "45",
          attributes: #" t="array" ref="\#(ref(c(1), 6)):\#(ref(c(2), 6))""#),
        Cells.number(ref(c(2), 6), "45"),
        Cells.number(ref(c(3), 6), "15"),
      ]
    }
    #expect(try row(read, 5).days == [1: .minutes(45)])
    #expect(try row(read, 5).derivedCells == 1)
    #expect(try row(read, 6).days == [3: .minutes(15)])
    #expect(try row(read, 6).derivedCells == 2)
  }

  @Test func anArrayWithoutARangeAndOtherFormulaTypesAreDerived() throws {
    let five = try five { c in
      [
        Cells.formula(ref(c(1), 5), "20+25", cached: "45", attributes: #" t="array""#),
        Cells.formula(ref(c(2), 5), "20+25", cached: "45", attributes: #" t="dataTable""#),
        Cells.formula(ref(c(3), 5), "20+25", cached: "45", attributes: #" t="normal""#),
      ]
    }
    #expect(five.days == [3: .minutes(45)])
    #expect(five.derivedCells == 2)
  }

  @Test func anEnteredValueIsCheckedAsANumber() throws {
    let five = try five { c in
      [
        Cells.formula(ref(c(1), 5), "1/0", cached: "#DIV/0!", type: "e"),
        Cells.formula(ref(c(2), 5), "1+1", cached: "2", type: "str"),
        Cells.formula(ref(c(3), 5), "1+1", cached: "1", type: "b"),
        Cells.formula(ref(c(4), 5), "91/2", cached: "45.5"),
        Cells.formula(ref(c(5), 5), "0.1*30", cached: "3.0000000000000004"),
        Cells.formula(ref(c(6), 5), "5-10", cached: "-5"),
        Cells.formula(ref(c(7), 5), "40+5", cached: "4.5E1"),
      ]
    }
    #expect(
      five.days == [
        1: .otherValue, 2: .otherValue, 3: .otherValue, 4: .notWholeNumber, 5: .notWholeNumber,
        6: .minutes(-5), 7: .minutes(45),
      ])
  }

  // MARK: Cells without a formula

  @Test func plainCellsAreNumbersTextOrOtherValues() throws {
    let five = try five { c in
      [
        Cells.number(ref(c(1), 5), "30"), Cells.sharedString(ref(c(2), 5), "0"),
        Cells.inline(ref(c(3), 5), "-"), Cells.number(ref(c(4), 5), "x", type: "str"),
        Cells.number(ref(c(5), 5), "1", type: "b"), Cells.number(ref(c(6), 5), "#N/A", type: "e"),
        Cells.number(ref(c(7), 5), "2031-09-07", type: "d"),
        Cells.number(ref(c(8), 5), "45", type: "x"), #"<c r="\#(ref(c(9), 5))"/>"#,
        Cells.number(ref(c(10), 5), "45", type: "n"),
      ]
    }
    #expect(
      five.days == [
        1: .minutes(30), 2: .text, 3: .text, 4: .text, 5: .otherValue, 6: .otherValue,
        7: .otherValue, 8: .otherValue, 10: .minutes(45),
      ])
  }

  @Test func onlyPlainDecimalNumbersWithinBoundsAreMinutes() throws {
    let texts = [
      "0x1p3", "inf", "nan", "+5", "1e400", "2000000", "1.", ".5", "5 ",
      String(repeating: "1", count: 33),
    ]
    let five = try five { c in
      texts.indices.map { Cells.number(ref(c($0 + 1), 5), texts[$0]) }
        + [Cells.number(ref(c(20), 5), "1000000"), Cells.number(ref(c(21), 5), "-1000000")]
    }
    #expect(five.days.filter { $0.value == .notWholeNumber }.count == texts.count)
    #expect(five.days[20] == .minutes(1_000_000))
    #expect(five.days[21] == .minutes(-1_000_000))
  }

  // MARK: Layouts and the month

  @Test func layoutAIsOneColumnPerDayOfTheMonth() throws {
    let read = try readSheet { c in [label, Cells.number(ref(c(30), 5), "15")] }
    #expect(try read.get().layout == .calendarDays)
    #expect(try row(read, 5).days == [30: .minutes(15)])
  }

  @Test func layoutBIsMondayFirstWeeksWithTotals() throws {
    for month in [Months.mondayThirty, Months.sundayLeap, Months.saturdayShort, Months.sundayLong] {
      let read = try readSheet(month, weeks: true) { c in
        [label, Cells.number(ref(c(1), 5), "10"), Cells.number(ref(c(month.2), 5), "20")]
      }
      #expect(try read.get().layout == .weeksWithTotals)
      #expect(try row(read, 5).days == [1: .minutes(10), month.2: .minutes(20)])
    }
  }

  @Test func layoutBSkipsTotalColumnsAndCellsOutsideTheMonth() throws {
    // 2032-02 starts on a Sunday: columns C to H of the first week are outside the month, J is
    // the first total column.
    let read = try readSheet(Months.sundayLeap, weeks: true) { _ in
      [label, Cells.number("C5", "5"), Cells.number("H5", "6"), Cells.number("J5", "60")]
        + [Cells.formula("J1", "SUM(C1:I1)", cached: "0")]
    }
    #expect(try row(read, 5).days.isEmpty)
    #expect(try row(read, 5).derivedCells == 0)
  }

  @Test func columnsAfterTheGridAreNotRead() throws {
    let five = try five { c in [Cells.number(ref(c(30) + 1, 5), "5"), Cells.number("ZZ5", "6")] }
    #expect(five.days.isEmpty)
  }

  @Test func dayNumbersMayBeFormulasReadFromTheirCache() throws {
    let days = (1...30).map {
      Cells.formula(ref(2 + $0, 1), $0 == 1 ? "1" : "\(ref(1 + $0, 1))+1", cached: String($0))
    }
    let data = try gridWorkbook([("2031-09", worksheetXML(days + [label]))])
    #expect(try onlyGrid(data).get().layout == .calendarDays)
  }

  @Test func aLayoutThatIsNotTheMonthsIsAMismatch() throws {
    let (name, weekday, _) = Months.sundayLong
    try expect(
      .monthMismatch, worksheetXML(dayRow(firstWeekday: weekday, length: 30, weeks: false)),
      month: name)
    try expect(
      .monthMismatch, worksheetXML(dayRow(firstWeekday: weekday, length: 30, weeks: true)),
      month: name)
    try expect(
      .monthMismatch, worksheetXML(dayRow(firstWeekday: 0, length: 31, weeks: true)), month: name)
  }

  @Test func rowOneWithoutEitherLayoutIsNotFound() throws {
    try expect(.layoutNotFound, worksheetXML([]))
    let gap = dayRow(firstWeekday: 0, length: 30, weeks: false).enumerated().filter {
      $0.offset != 4
    }
    try expect(.layoutNotFound, worksheetXML(gap.map(\.element)))
    let shifted = (1...30).map { Cells.number(ref(3 + $0, 1), String($0)) }
    try expect(.layoutNotFound, worksheetXML(shifted))
    let text = (1...30).map { Cells.inline(ref(2 + $0, 1), String($0)) }
    try expect(.layoutNotFound, worksheetXML(text))
    let otherNamespace = worksheetXML(
      dayRow(firstWeekday: 0, length: 30, weeks: false), namespace: "urn:x")
    try expect(.layoutNotFound, otherNamespace)
  }

  @Test func theCalendarFactsComeFromTheGregorianRule() {
    #expect(SheetMonth(year: 2000, month: 1).firstWeekday == 5)
    #expect(SheetMonth(year: 2024, month: 1).firstWeekday == 0)
    #expect(SheetMonth(year: 2000, month: 2).length == 29)
    #expect(SheetMonth(year: 2032, month: 2).length == 29)
    #expect(SheetMonth(year: 2031, month: 2).length == 28)
    #expect(SheetMonth(year: 2031, month: 4).length == 30)
    #expect(SheetMonth(year: 2031, month: 12).length == 31)
    #expect(SheetMonth(year: 2099, month: 12).firstWeekday == 1)
  }

  // MARK: Rows and labels

  @Test func labelsKeepTheirSpacesFromEverySource() throws {
    let strings =
      declaration + #"<sst xmlns="\#(mainNamespace)">"#
      + #"<si><t xml:space="preserve">  Walk</t></si>"#
      + #"<si><r><t xml:space="preserve">  Re</t></r><r><t>ad</t></r><rPh sb="0" eb="1"><t>x</t></rPh></si>"#
      + "</sst>"
    let sheet = monthSheet(Months.mondayThirty, weeks: false) { _ in
      [
        Cells.sharedString("A5", "0"), Cells.sharedString("A6", "1"), Cells.inline("A7", " Run"),
        Cells.number("A8", "Swim", type: "str"), Cells.number("A9", "12"),
      ]
    }
    let read = try onlyGrid(gridWorkbook([("2031-09", sheet)], strings: strings))
    #expect(try row(read, 5).label == "  Walk")
    #expect(try row(read, 5).isIndented)
    #expect(try row(read, 6).label == "  Read")
    #expect(try row(read, 7).label == " Run")
    #expect(try row(read, 8).label == "Swim")
    #expect(try row(read, 8).isIndented == false)
    // A number in column A is no label, and the row holds nothing else.
    #expect(try !read.get().rows.contains { $0.number == 9 })
  }

  @Test func rowsOneAndTwoAreNotRows() throws {
    let read = try readSheet { c in
      [label, Cells.inline("A2", "  Week"), Cells.inline("A1", "  Day")]
    }
    #expect(try read.get().rows.map(\.number) == [5])
  }

  @Test func aRowWithOnlyDerivedCellsIsKept() throws {
    let read = try readSheet { c in [Cells.formula(ref(c(1), 4), "C3", cached: "1")] }
    #expect(try row(read, 4).derivedCells == 1)
    #expect(try row(read, 4).label == nil)
  }

  @Test func aLabelIndexThatBreaksTheRulesMakesTheSheetMalformed() throws {
    let strings = sharedStringsXML(["  Walk"])
    for index in ["1", "-1", "01", "x", ""] {
      let sheet = monthSheet(Months.mondayThirty, weeks: false) { _ in
        [Cells.sharedString("A5", index)]
      }
      #expect(
        try onlyGrid(gridWorkbook([("2031-09", sheet)], strings: strings))
          == .failure(.worksheetMalformed))
    }
    let noTable = monthSheet(Months.mondayThirty, weeks: false) { _ in
      [Cells.sharedString("A5", "0")]
    }
    #expect(try onlyGrid(gridWorkbook([("2031-09", noTable)])) == .failure(.worksheetMalformed))
  }

  @Test func aSharedStringDayCellIsTextWithoutALookup() throws {
    let five = try five { c in [Cells.sharedString(ref(c(1), 5), "99")] }
    #expect(five.days == [1: .text])
  }

  // MARK: The shared-strings table

  @Test func theTableMustBeThePartCoreXLSXReads() throws {
    let sheet = monthSheet(Months.mondayThirty, weeks: false)
    let strings = sharedStringsXML(["  Walk"])
    #expect(throws: WorkbookReadError.sharedStrings) {
      try WorkbookReader.grid(
        data: try gridWorkbook([("2031-09", sheet)], strings: strings, stringsTarget: "other.xml"),
        limits: WorkbookLimits())
    }
    let two = relationshipsXML([
      (id: "rId1", type: worksheetType, target: "worksheets/sheet1.xml"),
      (id: "rId2", type: sharedStringsType, target: "sharedStrings.xml"),
      (id: "rId3", type: sharedStringsType, target: "sharedStrings.xml"),
    ])
    let named = relationshipsXML([
      (id: "rId1", type: worksheetType, target: "worksheets/sheet1.xml"),
      (id: "rId2", type: sharedStringsType, target: "sharedStrings.xml"),
    ])
    for data in [
      try gridWorkbook([("2031-09", sheet)], strings: strings, workbookRelationships: two),
      try gridWorkbook([("2031-09", sheet)], workbookRelationships: named),
      try gridWorkbook([("2031-09", sheet)], strings: declaration + "<sst><si>"),
    ] {
      #expect(throws: WorkbookReadError.sharedStrings) {
        try WorkbookReader.grid(data: data, limits: WorkbookLimits())
      }
    }
    #expect(throws: WorkbookReadError.xmlNotAllowed) {
      try WorkbookReader.grid(
        data: try gridWorkbook([("2031-09", sheet)], strings: declaration + "<!DOCTYPE sst><sst/>"),
        limits: WorkbookLimits())
    }
  }

  // MARK: Sheet paths and the workbook's relationships

  func grid(_ data: Data) throws -> WorkbookGrid {
    try WorkbookReader.grid(data: data, limits: WorkbookLimits())
  }

  func refused(_ kind: WorkbookReadError, _ data: Data) {
    #expect(throws: kind) { try WorkbookReader.grid(data: data, limits: WorkbookLimits()) }
  }

  @Test func theFixturesMonthsAreReadInOrderAndItsSummaryIsNot() throws {
    let read = try grid(try workbook())
    #expect(
      read.sheets.map(\.month) == [
        SheetMonth(year: 2031, month: 3), SheetMonth(year: 2031, month: 4),
      ])
    #expect(read.sheets.map(\.read) == [.failure(.layoutNotFound), .failure(.layoutNotFound)])
    #expect(
      read.sheetList
        == (try WorkbookReader.sheetList(data: try workbook(), limits: WorkbookLimits())))
  }

  @Test func otherRelationshipsAreCountedByWhetherTheirTypeIsKnown() throws {
    let data = try gridWorkbook(
      [("2031-09", monthSheet(Months.mondayThirty, weeks: false))],
      extra: [
        (
          id: "rIdM",
          type: "http://schemas.microsoft.com/office/2017/06/relationships/rdSheetMetadata",
          target: "metadata.xml"
        ),
        (id: "rIdU", type: "http://example.invalid/unknown", target: "x.xml"),
        (id: "rIdS", type: relationshipsNamespace + "/styles", target: "styles.xml"),
      ])
    let read = try grid(data)
    #expect(read.unknownRelationships == 2)
    #expect(read.knownOtherRelationships == 1)
    #expect(try #require(read.sheets.first).read.get().layout == .calendarDays)
  }

  @Test func workbookRelationshipsThatBreakTheRulesStopTheRead() throws {
    let sheet = [("2031-09", monthSheet(Months.mondayThirty, weeks: false))]
    let duplicate = relationshipsXML([
      (id: "rId1", type: worksheetType, target: "worksheets/sheet1.xml"),
      (id: "rId1", type: worksheetType, target: "worksheets/sheet1.xml"),
    ])
    let noTarget =
      declaration
      + #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">"#
      + #"<Relationship Id="rId1" Type="\#(worksheetType)"/></Relationships>"#
    for rels in [duplicate, noTarget, declaration + "<Relationships>"] {
      refused(.workbookRelationships, try gridWorkbook(sheet, workbookRelationships: rels))
    }
    let parts = try fixtureParts().filter { $0.path != "xl/_rels/workbook.xml.rels" }
    refused(.workbookRelationships, try zip(parts))
    let dtd = declaration + "<!DOCTYPE r><Relationships/>"
    refused(.xmlNotAllowed, try gridWorkbook(sheet, workbookRelationships: dtd))
  }

  /// CoreXLSX's `parseWorksheetPathsAndNames` traps on this; the grid never calls it.
  @Test func twoSheetsWithOneRelationshipIdAreRefused() throws {
    let book =
      declaration
      + #"<workbook xmlns="\#(mainNamespace)" xmlns:r="\#(relationshipsNamespace)"><sheets>"#
      + #"<sheet name="2031-09" sheetId="1" r:id="rId1"/><sheet name="Summary" sheetId="2" r:id="rId1"/>"#
      + "</sheets></workbook>"
    let sheet = monthSheet(Months.mondayThirty, weeks: false)
    refused(
      .duplicateSheetRelationship,
      try gridWorkbook([("2031-09", sheet), ("Summary", sheet)], workbookPart: book))
  }

  @Test func twoMonthSheetsOnOnePartAreRefused() throws {
    let rels = relationshipsXML([
      (id: "rId1", type: worksheetType, target: "worksheets/sheet1.xml"),
      (id: "rId2", type: worksheetType, target: "/xl/worksheets/sheet1.xml"),
    ])
    let sheet = monthSheet(Months.januaryLong, weeks: false)
    refused(
      .duplicateSheetRelationship,
      try gridWorkbook(
        [(Months.januaryLong.0, sheet), (Months.octoberLong.0, sheet)], workbookRelationships: rels)
    )
  }

  @Test func aMonthSheetWithoutItsWorksheetIsThatSheetsProblem() throws {
    let good = monthSheet(Months.januaryLong, weeks: false)
    let rels = relationshipsXML([
      (id: "rId1", type: worksheetType, target: "worksheets/sheet1.xml"),
      (id: "rId2", type: relationshipsNamespace + "/chartsheet", target: "worksheets/sheet2.xml"),
      (id: "rId3", type: worksheetType, target: "worksheets/absent.xml"),
      (id: "rId5", type: worksheetType, target: "worksheets/sheet5.xml"),
    ])
    let external =
      #"<Relationship Id="rId6" Type="\#(worksheetType)" Target="worksheets/sheet6.xml" TargetMode="External"/>"#
    let names = ["2031-01", "2031-02", "2031-03", "2031-04", "2031-05", "2031-06"]
    let data = try gridWorkbook(
      names.map { ($0, good) },
      workbookRelationships: rels.replacingOccurrences(
        of: "</Relationships>", with: external + "</Relationships>"))
    let read = try grid(data).sheets.map(\.read)
    try #require(read.count == 6)
    #expect(try read[0].get().layout == .calendarDays)
    #expect(try read[4].get().layout == .calendarDays)
    #expect(read[1] == .failure(.worksheetMissing))
    #expect(read[2] == .failure(.worksheetMissing))
    #expect(read[3] == .failure(.worksheetMissing))
    #expect(read[5] == .failure(.worksheetMissing))
  }

  @Test func aWorksheetThatIsNotPlainXMLIsThatSheetsProblem() throws {
    let good = monthSheet(Months.januaryLong, weeks: false)
    let dtd = declaration + "<!DOCTYPE worksheet><worksheet/>"
    let read = try grid(
      try gridWorkbook([("2031-01", good), ("2031-02", dtd), ("2031-03", nested(70))])
    ).sheets
    try #require(read.count == 3)
    #expect(try read[0].read.get().layout == .calendarDays)
    #expect(read[1].read == .failure(.worksheetNotAllowed))
    #expect(read[2].read == .failure(.worksheetNotAllowed))
  }

  @Test func aSheetThatIsNotAMonthIsNeverOpened() throws {
    let dtd = declaration + "<!DOCTYPE worksheet><worksheet/>"
    let read = try grid(
      try gridWorkbook([
        ("Summary", dtd), ("2031-09", monthSheet(Months.mondayThirty, weeks: false)),
      ]))
    #expect(read.sheets.count == 1)
    #expect(read.sheetList.otherSheets == 1)
  }

  @Test func aRootedDocumentAndARootedTargetNameTheSameParts() throws {
    let sheet = monthSheet(Months.mondayThirty, weeks: false)
    let rels = relationshipsXML([
      (id: "rId1", type: worksheetType, target: "/xl/worksheets/sheet1.xml")
    ])
    var parts = [
      Part("_rels/.rels", packageRelationships([(officeDocument, "/xl/workbook.xml")])),
      Part("xl/workbook.xml", workbookXML(names: ["2031-09"])),
      Part("xl/worksheets/sheet1.xml", sheet), Part("xl/_rels/workbook.xml.rels", rels),
    ]
    #expect(try #require(grid(try zip(parts)).sheets.first).read.get().layout == .calendarDays)
    parts[0] = Part("_rels/.rels", packageRelationships([(officeDocument, "a/b/workbook.xml")]))
    parts[1].path = "a/b/workbook.xml"
    parts[3].path = "a/b/_rels/workbook.xml.rels"
    #expect(try #require(grid(try zip(parts)).sheets.first).read.get().layout == .calendarDays)
  }

  // MARK: The cell read

  @Test func aCellThatBreaksTheRulesMakesTheSheetMalformed() throws {
    let days = dayRow(firstWeekday: 0, length: 30, weeks: false)
    let bad = [
      #"<c r="c5"><v>1</v></c>"#, #"<c r="C0"><v>1</v></c>"#, #"<c r="C05"><v>1</v></c>"#,
      #"<c r="XFE5"><v>1</v></c>"#, #"<c r="C1048577"><v>1</v></c>"#, #"<c r=""><v>1</v></c>"#,
      #"<c r="C5"><v>1</v><v>2</v></c>"#, #"<c r="C5"><f>1</f><f>2</f><v>1</v></c>"#,
      #"<c r="C5" t="inlineStr"><is><t>a</t></is><is><t>b</t></is></c>"#,
      Cells.shared("C5", "", si: -1, cached: "1"),
      Cells.formula("C5", "", cached: "1", attributes: #" t="shared" si="01""#),
      Cells.formula("C5", "1+1", cached: "2", attributes: #" t="array" ref="C5:""#),
      Cells.formula("C5", "1+1", cached: "2", attributes: #" t="array" ref="D5:C5""#),
    ]
    for cell in bad {
      try expect(.worksheetMalformed, worksheetXML(days + [cell]))
    }
    try expect(
      .worksheetMalformed, worksheetXML(days + [Cells.number("C5", "1"), Cells.number("C5", "2")]))
    let noReference = worksheetXML(days).replacingOccurrences(
      of: "</sheetData>", with: #"<row r="5"><c><v>1</v></c></row></sheetData>"#)
    try expect(.worksheetMalformed, noReference)
    try expect(
      .worksheetMalformed, worksheetXML(days).replacingOccurrences(of: "</worksheet>", with: ""))
  }

  @Test func aCellOutsideARowOfTheSheetDataIsNotRead() throws {
    let days = dayRow(firstWeekday: 0, length: 30, weeks: false)
    let sheet = worksheetXML(days + [label]).replacingOccurrences(
      of: "</sheetData>",
      with: #"</sheetData><extLst><row r="5"><c r="C5"><v>9</v></c></row></extLst>"#)
    #expect(try row(onlyGrid(gridWorkbook([("2031-09", sheet)])), 5).days.isEmpty)
  }

  @Test func formulasOverSeveralCellsAreBoundedPerSheet() throws {
    let limits = WorkbookLimits(maxArrayFormulas: 1)
    let read = try readSheet(limits: limits) { c in
      [
        Cells.formula(ref(c(1), 5), "1+1", cached: "2", attributes: #" t="array" ref="C5:D5""#),
        Cells.formula(ref(c(1), 6), "1+1", cached: "2", attributes: #" t="array" ref="C6:D6""#),
      ]
    }
    #expect(read == .failure(.tooManyArrayFormulas))
    let one = try readSheet(limits: limits) { c in
      [Cells.formula(ref(c(1), 5), "1+1", cached: "2", attributes: #" t="array" ref="C5:D5""#)]
    }
    #expect(try one.get().layout == .calendarDays)
  }

  // MARK: Round 1 (PR #85)

  /// The other cells of a data table's range hold only cached values: derived, like an array's.
  @Test func aDataTableAndTheOtherCellsOfItsRangeAreDerived() throws {
    let five = try five { c in
      [
        Cells.formula(
          ref(c(1), 5), "", cached: "10", attributes: #" t="dataTable" ref="C5:E5" dt2D="0""#),
        Cells.number(ref(c(2), 5), "20"), Cells.number(ref(c(3), 5), "30"),
        Cells.number(ref(c(4), 5), "40"),
      ]
    }
    #expect(five.days == [4: .minutes(40)])
    #expect(five.derivedCells == 3)
  }

  @Test func oneCellArraysAreNotCountedAgainstTheBound() throws {
    let limits = WorkbookLimits(maxArrayFormulas: 1)
    let read = try readSheet(limits: limits) { c in
      [
        label,
        Cells.formula(ref(c(1), 5), "1+1", cached: "2", attributes: #" t="array" ref="C5""#),
        Cells.formula(ref(c(2), 5), "2+2", cached: "4", attributes: #" t="array" ref="D5""#),
        Cells.formula(ref(c(3), 5), "1+1", cached: "2", attributes: #" t="array" ref="E5:F5""#),
      ]
    }
    #expect(try row(read, 5).days == [1: .minutes(2), 2: .minutes(4)])
  }

  /// A part re-read in many chunks gives the same grid as in one.
  @Test func aGridReadInSmallChunksIsTheSame() throws {
    let sheet = monthSheet(Months.sundayLeap, weeks: true) { c in
      [
        Cells.sharedString("A5", "0"),
        Cells.shared(ref(c(1), 5), "20+25", si: 0, range: "I5:K5", cached: "45"),
        Cells.shared(ref(c(2), 5), "", si: 0, cached: "45"),
        Cells.formula(ref(c(3), 5), "C4", cached: "1"),
      ]
    }
    let data = try gridWorkbook(
      [(Months.sundayLeap.0, sheet)], strings: sharedStringsXML(["  Walk"]))
    let whole = try WorkbookReader.grid(data: data, limits: WorkbookLimits())
    let chunked = try WorkbookReader.grid(data: data, limits: WorkbookLimits(chunkBytes: 4))
    #expect(chunked == whole)
    #expect(try row(whole.sheets[0].read, 5).days == [1: .minutes(45), 2: .minutes(45)])
  }

  @Test func theGridOfAFileIsReadThroughTheBoundedRead() throws {
    let folder = FileManager.default.temporaryDirectory.appending(
      path: "grid-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = folder.appending(path: "hours.xlsx")
    let data = try gridWorkbook([("2031-09", monthSheet(Months.mondayThirty, weeks: false))])
    try data.write(to: file)
    #expect(
      try WorkbookReader.grid(file: file)
        == WorkbookReader.grid(data: data, limits: WorkbookLimits()))
    #expect(throws: WorkbookReadError.fileTooLarge) {
      try WorkbookReader.grid(file: file, limits: WorkbookLimits(maxFileBytes: data.count - 1))
    }
  }

  @Test func numberTextIsBoundedByBytesAndPrecision() throws {
    let five = try five { c in
      [
        Cells.number(ref(c(1), 5), "45." + String(repeating: "0", count: 29)),
        Cells.number(ref(c(2), 5), "45." + String(repeating: "0", count: 30)),
        Cells.number(ref(c(3), 5), "0.99999999999999999"),
        Cells.number(ref(c(4), 5), "1E-400"),
        Cells.number(ref(c(5), 5), "0.0E5"),
        Cells.number(ref(c(6), 5), "123456789012345"),
        Cells.number(ref(c(7), 5), "1234567.89012345E-1"),
      ]
    }
    #expect(
      five.days == [
        1: .minutes(45), 2: .notWholeNumber, 3: .notWholeNumber, 4: .notWholeNumber,
        5: .minutes(0), 6: .notWholeNumber, 7: .notWholeNumber,
      ])
  }

  @Test func referencesAtExcelsBoundsAreAccepted() {
    #expect(CellRef("XFD1048576"[...]).map { [$0.column, $0.row] } == [16_384, 1_048_576])
    #expect(CellRef("A1"[...]).map { [$0.column, $0.row] } == [1, 1])
    #expect(CellRange("C6:C5") == nil)
  }

  @Test func theDayRowStartsAtColumnC() throws {
    let read = try readSheet { _ in [Cells.number("A1", "2"), Cells.number("B1", "1")] }
    #expect(try read.get().layout == .calendarDays)
  }

  @Test func aPhoneticRunNeverJoinsAnInlineLabel() throws {
    let inline =
      #"<c r="A5" t="inlineStr"><is><t xml:space="preserve">  Ru</t><r><t>n</t></r>"#
      + #"<rPh sb="0" eb="1"><t>x</t></rPh></is></c>"#
    #expect(try row(readSheet { _ in [inline] }, 5).label == "  Run")
  }

  @Test func aRelationshipWithAnEmptyAttributeStopsTheRead() throws {
    let sheet = [("2031-09", monthSheet(Months.mondayThirty, weeks: false))]
    for (id, type, target) in [
      ("", worksheetType, "worksheets/sheet1.xml"), ("rId1", "", "worksheets/sheet1.xml"),
      ("rId1", worksheetType, ""),
    ] {
      let rels = relationshipsXML([(id: id, type: type, target: target)])
      refused(.workbookRelationships, try gridWorkbook(sheet, workbookRelationships: rels))
    }
  }

  /// No case carries a value.
  @Test func everySheetProblemIsItsKindOnly() {
    for problem in SheetProblem.allCases {
      #expect(String(describing: problem) == problem.rawValue)
    }
  }
}
