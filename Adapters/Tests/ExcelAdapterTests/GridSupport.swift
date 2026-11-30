import Foundation

@testable import ExcelAdapter

/// Invented months, with their facts taken from a calendar, not from the code under test:
/// (name, first weekday with Monday = 0, length).
enum Months {
  static let mondayThirty = ("2031-09", 0, 30)
  static let sundayLeap = ("2032-02", 6, 29)
  static let saturdayShort = ("2031-02", 5, 28)
  static let sundayLong = ("2033-05", 6, 31)
  static let januaryLong = ("2031-01", 2, 31)
  static let octoberLong = ("2031-10", 2, 31)
}

/// `A`, `B`, … `Z`, `AA`, …, for a 1-based column.
func columnName(_ column: Int) -> String {
  var rest = column
  var name = ""
  while rest > 0 {
    let digit = (rest - 1) % 26
    name = String(UnicodeScalar(UInt8(65 + digit))) + name
    rest = (rest - 1) / 26
  }
  return name
}

func ref(_ column: Int, _ row: Int) -> String { columnName(column) + String(row) }

/// Cells as `<c>` elements.
enum Cells {
  static func number(_ ref: String, _ value: String, type: String? = nil) -> String {
    let attribute = type.map { #" t="\#($0)""# } ?? ""
    return #"<c r="\#(ref)"\#(attribute)><v>\#(value)</v></c>"#
  }

  /// A formula; `attributes` go on `<f>`, `cached` is `<v>`, `type` is `<c>`'s `t`.
  static func formula(
    _ ref: String, _ text: String, cached: String?, attributes: String = "", type: String? = nil
  ) -> String {
    let cellType = type.map { #" t="\#($0)""# } ?? ""
    let value = cached.map { "<v>\($0)</v>" } ?? ""
    let formula = text.isEmpty ? "<f\(attributes)/>" : "<f\(attributes)>\(text)</f>"
    return #"<c r="\#(ref)"\#(cellType)>\#(formula)\#(value)</c>"#
  }

  static func shared(_ ref: String, _ text: String, si: Int, range: String? = nil, cached: String?)
    -> String
  {
    let rangeAttribute = range.map { #" ref="\#($0)""# } ?? ""
    return formula(
      ref, text, cached: cached, attributes: #" t="shared"\#(rangeAttribute) si="\#(si)""#)
  }

  static func sharedString(_ ref: String, _ index: String) -> String {
    #"<c r="\#(ref)" t="s"><v>\#(index)</v></c>"#
  }

  static func inline(_ ref: String, _ text: String) -> String {
    #"<c r="\#(ref)" t="inlineStr"><is><t xml:space="preserve">\#(text)</t></is></c>"#
  }
}

/// A worksheet part holding these cells, grouped into rows by their reference's digits.
func worksheetXML(_ cells: [String], namespace: String = mainNamespace) -> String {
  var rows: [Int: [String]] = [:]
  for cell in cells {
    let start = cell.range(of: #"r=""#)!.upperBound
    let reference = cell[start...].prefix { $0 != "\"" }
    let row = Int(reference.drop { $0.isLetter }) ?? 0
    rows[row, default: []].append(cell)
  }
  let body = rows.keys.sorted().map { #"<row r="\#($0)">\#(rows[$0]!.joined())</row>"# }
  return declaration + #"<worksheet xmlns="\#(namespace)"><sheetData>"# + body.joined()
    + "</sheetData></worksheet>"
}

/// The column of `day` in a month's grid: layout A from column C, or layout B's Monday-first
/// weeks of 7 day columns and a total column.
func dayColumn(_ day: Int, firstWeekday: Int, weeks: Bool) -> Int {
  guard weeks else { return 2 + day }
  let index = firstWeekday + day - 1
  return 3 + 8 * (index / 7) + index % 7
}

/// Row 1 of a month: the day numbers `1…length` in their columns.
func dayRow(firstWeekday: Int, length: Int, weeks: Bool) -> [String] {
  (1...length).map {
    Cells.number(ref(dayColumn($0, firstWeekday: firstWeekday, weeks: weeks), 1), String($0))
  }
}

/// A month's day-to-column map, called as `c(day)`.
struct DayColumns {
  let firstWeekday: Int
  let weeks: Bool

  func callAsFunction(_ day: Int) -> Int {
    dayColumn(day, firstWeekday: firstWeekday, weeks: weeks)
  }
}

/// A month sheet: its day row and the cells `cells` places through the day-to-column map.
func monthSheet(
  _ month: (String, Int, Int), weeks: Bool, cells: (_ column: DayColumns) -> [String] = { _ in [] }
) -> String {
  let columns = DayColumns(firstWeekday: month.1, weeks: weeks)
  return worksheetXML(dayRow(firstWeekday: month.1, length: month.2, weeks: weeks) + cells(columns))
}

let worksheetType = relationshipsNamespace + "/worksheet"
let sharedStringsType = relationshipsNamespace + "/sharedStrings"

/// The shared-strings part with these items.
func sharedStringsXML(_ items: [String]) -> String {
  let body = items.map { #"<si><t xml:space="preserve">\#($0)</t></si>"# }.joined()
  return declaration + #"<sst xmlns="\#(mainNamespace)" count="\#(items.count)">"# + body + "</sst>"
}

/// A relationships part with these (id, type, target).
func relationshipsXML(_ items: [(id: String, type: String, target: String)]) -> String {
  let body = items.map {
    #"<Relationship Id="\#($0.id)" Type="\#($0.type)" Target="\#($0.target)"/>"#
  }
  return declaration
    + #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">"#
    + body.joined() + "</Relationships>"
}

/// A workbook of these sheets, each `(name, worksheet XML)`, in `xl/worksheets/sheetN.xml`; the
/// shared-strings part `strings`, if any, at `xl/sharedStrings.xml`, named by a relationship to
/// `stringsTarget`; `extra` relationships of the workbook part; or parts given whole.
func gridWorkbook(
  _ sheets: [(String, String)], strings: String? = nil,
  stringsTarget: String = "sharedStrings.xml",
  extra: [(id: String, type: String, target: String)] = [], adding: [Part] = [],
  workbookPart: String? = nil, workbookRelationships: String? = nil
) throws -> Data {
  var relationships = sheets.indices.map {
    (id: "rId\($0 + 1)", type: worksheetType, target: "worksheets/sheet\($0 + 1).xml")
  }
  var parts = [
    Part("_rels/.rels", packageRelationships([(officeDocument, "xl/workbook.xml")])),
    Part("xl/workbook.xml", workbookPart ?? workbookXML(names: sheets.map(\.0))),
  ]
  for (index, sheet) in sheets.enumerated() {
    parts.append(Part("xl/worksheets/sheet\(index + 1).xml", sheet.1))
  }
  if let strings {
    relationships.append((id: "rIdStrings", type: sharedStringsType, target: stringsTarget))
    parts.append(Part("xl/sharedStrings.xml", strings))
  }
  parts.append(
    Part(
      "xl/_rels/workbook.xml.rels",
      workbookRelationships ?? relationshipsXML(relationships + extra)))
  return try zip(parts + adding)
}

struct Missing: Error {}

func onlyGrid(_ data: Data, limits: WorkbookLimits = WorkbookLimits()) throws -> Result<
  SheetGrid, SheetProblem
> {
  let grid = try WorkbookReader.grid(data: data, limits: limits)
  guard grid.sheets.count == 1 else { throw Missing() }
  return grid.sheets[0].read
}

/// The row `number` of a read grid.
func row(_ read: Result<SheetGrid, SheetProblem>, _ number: Int) throws -> GridRow {
  let grid = try read.get()
  guard let row = grid.rows.first(where: { $0.number == number }) else { throw Missing() }
  return row
}
