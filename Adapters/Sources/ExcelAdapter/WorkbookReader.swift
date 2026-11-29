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

/// The sheet list of an `.xlsx` workbook (X1a). The grid and its layouts are X1b.
public enum WorkbookReader {
  public static func sheetList(
    file: URL, limits: WorkbookLimits = WorkbookLimits()
  ) throws(WorkbookReadError) -> WorkbookSheetList {
    let data: Data
    do {
      data = try BoundedFile.read(file, maxBytes: limits.maxFileBytes)
    } catch {
      switch error {
      case .fileMissing: throw .fileMissing
      case .fileUnreadable: throw .fileUnreadable
      case .fileTooLarge: throw .fileTooLarge
      }
    }
    return try sheetList(data: data, limits: limits)
  }

  /// CoreXLSX is called only for the package relationships and the workbook part, never for
  /// its relationship helpers, which trap on an empty path or a repeated sheet id.
  static func sheetList(
    data: Data, limits: WorkbookLimits
  ) throws(WorkbookReadError) -> WorkbookSheetList {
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
    try requireParseable(entryPath(documents[0]), checked, missing: .workbookPart)
    let workbooks: [Workbook]
    do {
      workbooks = try file.parseWorkbooks()
    } catch {
      throw .workbookPart
    }
    guard workbooks.count == 1 else { throw .documentCount }
    let sheets = workbooks[0].sheets.items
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
      entries: checked.entries, fileBytes: data.count)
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
