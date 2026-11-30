import Foundation

/// A cell reference, 1-based, within Excel's bounds: column `A`…`XFD` (16 384), row 1…1 048 576.
struct CellRef: Hashable {
  let column: Int
  let row: Int

  /// Upper-case ASCII letters, then digits without a leading zero.
  init?(_ text: Substring) {
    let bytes = Array(text.utf8)
    var index = 0
    var column = 0
    while index < bytes.count, index < 4, (0x41...0x5A).contains(bytes[index]) {
      column = column * 26 + Int(bytes[index] - 0x40)
      index += 1
    }
    let digits = bytes[index...]
    guard (1...3).contains(index), column <= 16_384, (1...7).contains(digits.count),
      digits.first != 0x30, digits.allSatisfy({ (0x30...0x39).contains($0) })
    else { return nil }
    let row = digits.reduce(0) { $0 * 10 + Int($1 - 0x30) }
    guard row <= 1_048_576 else { return nil }
    self.column = column
    self.row = row
  }
}

/// `A1` or `A1:B2`, its first cell above and left of its last.
struct CellRange: Equatable {
  let first: CellRef
  let last: CellRef

  init?(_ text: String) {
    let parts = text.split(separator: ":", omittingEmptySubsequences: false)
    guard (1...2).contains(parts.count), let first = CellRef(parts[0]),
      let last = CellRef(parts[parts.count - 1]), first.column <= last.column,
      first.row <= last.row
    else { return nil }
    self.first = first
    self.last = last
  }

  func contains(_ cell: CellRef) -> Bool {
    (first.column...last.column).contains(cell.column) && (first.row...last.row).contains(cell.row)
  }
}

struct RawFormula: Equatable {
  /// `t`: absent, `normal`, `shared`, `array`, `dataTable` or anything else.
  var type: String?
  var shareID: Int?
  /// `ref`, read for an array formula and a data table only: the formulas whose other cells hold
  /// only a cached value.
  var range: CellRange?
  var text = ""

  static let rangeTypes: Set<String> = ["array", "dataTable"]
}

/// One `<c>`, as stored: nothing in it is interpreted yet.
struct RawCell: Equatable {
  var type: String?
  var formula: RawFormula?
  var value: String?
  var inline: String?
}

/// The cells of a worksheet part (X1b), in one streaming pass of the parser `XMLShape` uses, on a
/// part the pre-read already passed. CoreXLSX's `Cell` cannot give a formula's `t` or `si`
/// (owner, 2026-11-30: X1b reads worksheets itself).
enum WorksheetCells {
  /// nil when the part is not well-formed, or a cell has no valid reference, repeats one, holds
  /// a second `<v>`, `<f>` or `<is>`, or a share id or array range that breaks the rules.
  static func read(_ data: Data) -> [CellRef: RawCell]? {
    let parser = XMLParser(data: data)
    parser.shouldProcessNamespaces = true
    parser.shouldResolveExternalEntities = false
    let reader = Reader()
    parser.delegate = reader
    guard parser.parse(), !reader.failed else { return nil }
    return reader.cells
  }

  /// A non-negative decimal integer without a leading zero, of at most 9 digits: a share id or a
  /// shared-string index.
  static func index(_ text: String) -> Int? {
    let bytes = text.utf8
    guard (1...9).contains(bytes.count), bytes.allSatisfy({ (0x30...0x39).contains($0) }),
      bytes.count == 1 || bytes.first != 0x30
    else { return nil }
    return Int(text)
  }

  static let mainNamespace = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
  static let cellPath = ["worksheet", "sheetData", "row"]

  private final class Reader: NSObject, XMLParserDelegate {
    var cells: [CellRef: RawCell] = [:]
    var failed = false
    /// The open elements, outermost first; one of another namespace as "".
    var path: [String] = []
    var current: (CellRef, RawCell)?
    var children: Set<String> = []
    /// Text being collected for `<v>`, `<f>` or a `<t>` of `<is>`.
    var buffer: String?

    func fail(_ parser: XMLParser) {
      failed = true
      parser.abortParsing()
    }

    func parser(
      _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]
    ) {
      let name = namespaceURI == WorksheetCells.mainNamespace ? elementName : ""
      defer { path.append(name) }
      if name == "c", path == WorksheetCells.cellPath {
        guard let text = attributeDict["r"], let reference = CellRef(text[...]) else {
          return fail(parser)
        }
        current = (reference, RawCell(type: attributeDict["t"]))
        children = []
      } else if current != nil, path.count == 4, ["v", "f", "is"].contains(name) {
        guard children.insert(name).inserted else { return fail(parser) }
        if name == "f" {
          var formula = RawFormula(type: attributeDict["t"])
          if let id = attributeDict["si"] {
            guard let value = WorksheetCells.index(id) else { return fail(parser) }
            formula.shareID = value
          }
          if RawFormula.rangeTypes.contains(formula.type ?? ""), let range = attributeDict["ref"] {
            guard let value = CellRange(range) else { return fail(parser) }
            formula.range = value
          }
          current?.1.formula = formula
        }
        if name == "is" { current?.1.inline = "" } else { buffer = "" }
      } else if current != nil, name == "t", path.count >= 5, path[4] == "is",
        path.count == 5 || (path.count == 6 && path[5] == "r")
      {
        buffer = ""
      }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
      buffer? += string
    }

    func parser(
      _ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?
    ) {
      guard let name = path.popLast() else { return }
      if let text = buffer {
        switch name {
        case "v": current?.1.value = text
        case "f": current?.1.formula?.text = text
        default: current?.1.inline? += text
        }
        buffer = nil
      }
      if name == "c", path == WorksheetCells.cellPath, let (reference, cell) = current {
        guard cells.updateValue(cell, forKey: reference) == nil else { return fail(parser) }
        current = nil
      }
    }
  }
}

/// A relationships part (`Id`, `Type`, `Target`), read by X1b's own pass (owner, 2026-11-30):
/// CoreXLSX decodes `Type` as a closed list, so one relationship of a newer type would fail the
/// whole workbook.
struct PartRelationship: Equatable {
  let type: String
  let target: String
  let external: Bool

  static let namespace = "http://schemas.openxmlformats.org/package/2006/relationships"

  /// By `Id`; nil when the part is not well-formed, a relationship lacks `Id`, `Type` or
  /// `Target`, or an `Id` repeats.
  static func read(_ data: Data) -> [String: PartRelationship]? {
    let parser = XMLParser(data: data)
    parser.shouldProcessNamespaces = true
    parser.shouldResolveExternalEntities = false
    let reader = Reader()
    parser.delegate = reader
    guard parser.parse(), !reader.failed else { return nil }
    return reader.items
  }

  private final class Reader: NSObject, XMLParserDelegate {
    var items: [String: PartRelationship] = [:]
    var failed = false
    var depth = 0
    var inRoot = false

    func parser(
      _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]
    ) {
      defer { depth += 1 }
      let ours = namespaceURI == PartRelationship.namespace
      if depth == 0 { inRoot = ours && elementName == "Relationships" }
      guard inRoot, depth == 1, ours, elementName == "Relationship" else { return }
      guard let id = attributeDict["Id"], let type = attributeDict["Type"],
        let target = attributeDict["Target"], !id.isEmpty, !type.isEmpty, !target.isEmpty,
        items[id] == nil
      else {
        failed = true
        return parser.abortParsing()
      }
      items[id] = PartRelationship(
        type: type, target: target, external: attributeDict["TargetMode"] == "External")
    }

    func parser(
      _ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?
    ) {
      depth -= 1
    }
  }
}
