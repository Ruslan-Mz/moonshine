import CoreXLSX
import Foundation
import InputGuards

/// A month sheet's month, from its name `YYYY-MM` (`docs/discovery/excel-contract.md`).
public struct SheetMonth: Hashable, Comparable, Sendable {
  public let year: Int
  public let month: Int

  public init(year: Int, month: Int) {
    self.year = year
    self.month = month
  }

  /// Exactly seven ASCII bytes `DDDD-DD`, the year in 2000…2099 and the month in 01…12: no
  /// other digits, no space, no other dash.
  init?(sheetName name: String) {
    let bytes = Array(name.utf8)
    let digits = [0, 1, 2, 3, 5, 6]
    guard bytes.count == 7, bytes[4] == UInt8(ascii: "-"),
      digits.allSatisfy({ (0x30...0x39).contains(bytes[$0]) })
    else { return nil }
    let value = { (range: Range<Int>) in range.reduce(0) { $0 * 10 + Int(bytes[$1] - 0x30) } }
    let year = value(0..<4)
    let month = value(5..<7)
    guard (2000...2099).contains(year), (1...12).contains(month) else { return nil }
    self.init(year: year, month: month)
  }

  /// Dashes a mistyped month may hold: U+2010…U+2015, the minus sign, the small hyphen-minus.
  static let dashes: Set<Unicode.Scalar> = Set(
    (0x2010...0x2015).compactMap(Unicode.Scalar.init) + ["\u{2212}", "\u{FE63}"])

  /// Not a month, but digits, a dash and digits once the name is NFKC-folded (full-width digits
  /// and dashes), dash look-alikes are read as `-`, format characters (U+200B) are dropped and
  /// spaces are trimmed: most likely a mistyped month.
  static func isNearMonth(_ name: String) -> Bool {
    guard name.utf8.count <= 64 else { return false }
    var scalars = String.UnicodeScalarView()
    for scalar in name.precomposedStringWithCompatibilityMapping.unicodeScalars
    where scalar.properties.generalCategory != .format {
      scalars.append(dashes.contains(scalar) ? "-" : scalar)
    }
    let folded = String(scalars).trimmingCharacters(in: .whitespaces)
    let parts = folded.split(separator: "-", omittingEmptySubsequences: false)
    return parts.count == 2
      && parts.allSatisfy { !$0.isEmpty && $0.utf8.allSatisfy { (0x30...0x39).contains($0) } }
  }

  public static func < (lhs: SheetMonth, rhs: SheetMonth) -> Bool {
    (lhs.year, lhs.month) < (rhs.year, rhs.month)
  }
}

/// The workbook's sheets, sorted into months and counts.
public struct WorkbookSheetList: Equatable, Sendable {
  /// Ascending.
  public let months: [SheetMonth]
  /// Names that look like a month but are not one (`2026-5`, a trailing space).
  public let nearMonthSheets: Int
  /// The summary sheets, and every other name.
  public let otherSheets: Int
  public let entries: Int
  public let fileBytes: Int

  public init(
    months: [SheetMonth], nearMonthSheets: Int, otherSheets: Int, entries: Int, fileBytes: Int
  ) {
    self.months = months
    self.nearMonthSheets = nearMonthSheets
    self.otherSheets = otherSheets
    self.entries = entries
    self.fileBytes = fileBytes
  }
}

/// The sheet list of an `.xlsx` workbook (X1a) and its month sheets' grids (X1b).
public enum WorkbookReader {
  public static func sheetList(
    file: URL, limits: WorkbookLimits = WorkbookLimits()
  ) throws(WorkbookReadError) -> WorkbookSheetList {
    try sheetList(data: try bounded(file, limits: limits), limits: limits)
  }

  static func bounded(_ file: URL, limits: WorkbookLimits) throws(WorkbookReadError) -> Data {
    do {
      return try BoundedFile.read(file, maxBytes: limits.maxFileBytes)
    } catch {
      switch error {
      case .fileMissing: throw .fileMissing
      case .fileUnreadable: throw .fileUnreadable
      case .fileTooLarge: throw .fileTooLarge
      case .permissionDenied: throw .permissionDenied
      }
    }
  }

  /// The archive checked and the workbook part parsed.
  struct Opened {
    let checked: WorkbookArchive.Checked
    let file: XLSXFile
    /// The workbook part's entry path.
    let document: String
    let workbook: Workbook
  }

  /// CoreXLSX is called only for the package relationships, the workbook part and the shared
  /// strings, never for its relationship helpers, which trap on an empty path or a repeated
  /// sheet id.
  static func openWorkbook(_ data: Data, limits: WorkbookLimits) throws(WorkbookReadError) -> Opened
  {
    let checked = try WorkbookArchive.check(data, limits: limits)
    try requireParseable(relationshipsPath, checked, missing: .packageRelationships)
    let file: XLSXFile
    do {
      file = try XLSXFile(data: data, bufferSize: UInt32(limits.chunkBytes))
    } catch {
      throw .notAnArchive
    }
    let documents: [String]
    do {
      documents = try file.parseDocumentPaths()
    } catch {
      throw .packageRelationships
    }
    guard documents.count == 1 else { throw .documentCount }
    let document = entryPath(documents[0])
    try requireParseable(document, checked, missing: .workbookPart)
    let workbooks: [Workbook]
    do {
      workbooks = try file.parseWorkbooks()
    } catch {
      throw .workbookPart
    }
    guard workbooks.count == 1 else { throw .documentCount }
    return Opened(checked: checked, file: file, document: document, workbook: workbooks[0])
  }

  static func sheetList(
    data: Data, limits: WorkbookLimits
  ) throws(WorkbookReadError) -> WorkbookSheetList {
    try sheetList(try openWorkbook(data, limits: limits), fileBytes: data.count, limits: limits)
  }

  static func sheetList(
    _ opened: Opened, fileBytes: Int, limits: WorkbookLimits
  ) throws(WorkbookReadError) -> WorkbookSheetList {
    let sheets = opened.workbook.sheets.items
    guard sheets.count <= limits.maxSheets else { throw .tooManySheets }
    var months = Set<SheetMonth>()
    var near = 0
    var other = 0
    for sheet in sheets {
      if let name = sheet.name, let month = SheetMonth(sheetName: name) {
        guard months.insert(month).inserted else { throw .duplicateMonth }
      } else if let name = sheet.name, SheetMonth.isNearMonth(name) {
        near += 1
      } else {
        other += 1
      }
    }
    return WorkbookSheetList(
      months: months.sorted(), nearMonthSheets: near, otherSheets: other,
      entries: opened.checked.entries, fileBytes: fileBytes)
  }

  /// The month sheets' grids (X1b), from one bounded read.
  public static func grid(
    file: URL, limits: WorkbookLimits = WorkbookLimits()
  ) throws(WorkbookReadError) -> WorkbookGrid {
    try grid(data: try bounded(file, limits: limits), limits: limits)
  }

  /// The workbook part's relationships are read by X1b's own pass, so a type CoreXLSX does not
  /// know is counted, never a failure (owner, 2026-11-30). A sheet that is not a month is never
  /// opened.
  static func grid(data: Data, limits: WorkbookLimits) throws(WorkbookReadError) -> WorkbookGrid {
    let opened = try openWorkbook(data, limits: limits)
    let list = try sheetList(opened, fileBytes: data.count, limits: limits)
    let path = relationshipsPath(of: opened.document)
    try requireParseable(path, opened.checked, missing: .workbookRelationships)
    guard
      let relationships = PartRelationship.read(
        try WorkbookArchive.part(path, in: data, limits: limits))
    else { throw .workbookRelationships }
    let sheets = opened.workbook.sheets.items
    guard Set(sheets.map(\.relationship)).count == sheets.count else {
      throw .duplicateSheetRelationship
    }
    let others = relationships.values.filter { $0.type != worksheetType }
    let known = others.filter { Relationship.SchemaType(rawValue: $0.type) != nil }.count
    let strings = try sharedStrings(relationships, opened)
    var parts: [(month: SheetMonth, path: String?)] = []
    for sheet in sheets {
      guard let name = sheet.name, let month = SheetMonth(sheetName: name) else { continue }
      let target = relationships[sheet.relationship].flatMap {
        $0.type == worksheetType && !$0.external ? resolve($0.target, from: opened.document) : nil
      }
      parts.append((month, target))
    }
    // Two months on one part would each take its cells.
    let paths = parts.compactMap(\.path)
    guard Set(paths).count == paths.count else { throw .duplicateSheetRelationship }
    var months: [MonthSheet] = []
    for part in parts.sorted(by: { $0.month < $1.month }) {
      let read = try monthSheet(part.path, part.month, data, opened.checked, strings, limits)
      months.append(MonthSheet(month: part.month, read: read))
    }
    return WorkbookGrid(
      sheetList: list, sheets: months, knownOtherRelationships: known,
      unknownRelationships: others.count - known)
  }

  static func monthSheet(
    _ path: String?, _ month: SheetMonth, _ data: Data, _ checked: WorkbookArchive.Checked,
    _ strings: [String]?, _ limits: WorkbookLimits
  ) throws(WorkbookReadError) -> Result<SheetGrid, SheetProblem> {
    guard let path, checked.files.contains(path) else { return .failure(.worksheetMissing) }
    guard checked.parseable.contains(path) else { return .failure(.worksheetNotAllowed) }
    guard let cells = WorksheetCells.read(try WorkbookArchive.part(path, in: data, limits: limits))
    else { return .failure(.worksheetMalformed) }
    return SheetRead.grid(cells, month: month, strings: strings, limits: limits)
  }

  /// The table named by the workbook's one `sharedStrings` relationship, which must be the part
  /// `parseSharedStrings()` opens; nil when there is no such relationship.
  static func sharedStrings(
    _ relationships: [String: PartRelationship], _ opened: Opened
  ) throws(WorkbookReadError) -> [String]? {
    let named = relationships.values.filter {
      $0.type == Relationship.SchemaType.sharedStrings.rawValue
    }
    guard let only = named.first else { return nil }
    guard named.count == 1, !only.external,
      resolve(only.target, from: opened.document) == sharedStringsPath
    else { throw .sharedStrings }
    try requireParseable(sharedStringsPath, opened.checked, missing: .sharedStrings)
    let table: SharedStrings?
    do {
      table = try opened.file.parseSharedStrings()
    } catch {
      throw .sharedStrings
    }
    guard let table else { throw .sharedStrings }
    // CoreXLSX's item has no phonetic runs, so their text never joins a label.
    return table.items.map { $0.text ?? $0.richText.compactMap(\.text).joined() }
  }

  static let worksheetType = Relationship.SchemaType.worksheet.rawValue
  static let sharedStringsPath = "xl/sharedStrings.xml"

  /// `xl/workbook.xml` → `xl/_rels/workbook.xml.rels`.
  static func relationshipsPath(of part: String) -> String {
    let components = part.split(separator: "/", omittingEmptySubsequences: false)
    let folder = components.dropLast().joined(separator: "/")
    return (folder.isEmpty ? "" : folder + "/") + "_rels/" + (components.last ?? "") + ".rels"
  }

  /// The entry a relationship's target names, as CoreXLSX's `Relationship.path(from:)` resolves
  /// it: a rooted target from the archive's root, any other from the source part's folder. `..`
  /// is not resolved, and the pre-read refused every entry that holds it.
  static func resolve(_ target: String, from source: String) -> String {
    if target.hasPrefix("/") { return entryPath(target) }
    let folder = source.split(separator: "/", omittingEmptySubsequences: false).dropLast()
    return folder.isEmpty ? target : folder.joined(separator: "/") + "/" + target
  }

  static let relationshipsPath = "_rels/.rels"

  /// The entry CoreXLSX's `parseEntry` opens for `path`: a rooted path loses its leading `/`.
  static func entryPath(_ path: String) -> String {
    let parsed = Path(path)
    return parsed.isRoot ? parsed.components.joined(separator: "/") : path
  }

  /// A part CoreXLSX will open must have passed the pre-read's XML rules; a part that is not
  /// there at all is `missing`.
  static func requireParseable(
    _ path: String, _ checked: WorkbookArchive.Checked, missing: WorkbookReadError
  ) throws(WorkbookReadError) {
    guard checked.files.contains(path) else { throw missing }
    guard checked.parseable.contains(path) else { throw .xmlNotAllowed }
  }
}
