import Foundation
import ZIPFoundation

@testable import ExcelAdapter

/// `fixtures/workbook/minimal/` at the repository root: the text parts of an invented workbook.
/// No `.xlsx` is committed; each test zips the parts it needs.
let fixtureWorkbook = URL(filePath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appending(path: "fixtures/workbook/minimal")

/// Small bounds, so every limit is reached with a few kilobytes. Chunks of 4 bytes split every
/// pattern the pre-read looks for.
let small = WorkbookLimits(
  maxFileBytes: 1 << 20, maxEntries: 20, maxEntryBytes: 4096, maxTotalBytes: 16384,
  maxXMLPartBytes: 2048, maxXMLDepth: 8, maxXMLElements: 200, maxXMLChildren: 50,
  maxPathBytes: 64, maxSheets: 10, chunkBytes: 4)

struct Part {
  var path: String
  var data: Data
  var type: Entry.EntryType = .file
  var method: CompressionMethod = .deflate

  init(
    _ path: String, _ data: Data, type: Entry.EntryType = .file,
    method: CompressionMethod = .deflate
  ) {
    self.path = path
    self.data = data
    self.type = type
    self.method = method
  }

  init(_ path: String, _ text: String, method: CompressionMethod = .deflate) {
    self.init(path, Data(text.utf8), method: method)
  }
}

struct NoArchiveData: Error {}

/// The parts zipped in memory, in order.
func zip(_ parts: [Part]) throws -> Data {
  let archive = try Archive(data: Data(), accessMode: .create)
  for part in parts {
    try archive.addEntry(
      with: part.path, type: part.type, uncompressedSize: Int64(part.data.count),
      compressionMethod: part.method,
      provider: { position, size in
        part.data.subdata(in: Int(position)..<Int(position) + size)
      })
  }
  guard let data = archive.data else { throw NoArchiveData() }
  return data
}

/// The fixture's parts, sorted by path.
func fixtureParts() throws -> [Part] {
  let root = fixtureWorkbook.standardizedFileURL.path(percentEncoded: false)
  let walker = FileManager.default.enumerator(
    at: fixtureWorkbook, includingPropertiesForKeys: [.isRegularFileKey])
  var parts: [Part] = []
  while let url = walker?.nextObject() as? URL {
    guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
      continue
    }
    let path = String(url.standardizedFileURL.path(percentEncoded: false).dropFirst(root.count))
    let relative = path.hasPrefix("/") ? String(path.dropFirst()) : path
    parts.append(Part(relative, try Data(contentsOf: url)))
  }
  return parts.sorted { $0.path < $1.path }
}

/// The fixture with some parts replaced, added or removed.
func workbook(
  replacing: [String: String] = [:], adding: [Part] = [], removing: Set<String> = []
) throws -> Data {
  var parts = try fixtureParts().filter { !removing.contains($0.path) }
  for index in parts.indices {
    if let text = replacing[parts[index].path] { parts[index].data = Data(text.utf8) }
  }
  return try zip(parts + adding)
}

let declaration = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>"# + "\n"
let mainNamespace = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
let relationshipsNamespace = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
let officeDocument = relationshipsNamespace + "/officeDocument"

/// A workbook part with these sheet names; nil is a sheet without a name.
func workbookXML(names: [String?]) -> String {
  let sheets = names.enumerated().map { index, name in
    let attribute = name.map { #"name="\#($0)" "# } ?? ""
    return #"<sheet \#(attribute)sheetId="\#(index + 1)" r:id="rId\#(index + 1)"/>"#
  }
  return declaration + #"<workbook xmlns="\#(mainNamespace)" xmlns:r="\#(relationshipsNamespace)">"#
    + "<sheets>\(sheets.joined())</sheets></workbook>"
}

/// `_rels/.rels` with these relationships, as (type, target).
func packageRelationships(_ items: [(type: String, target: String)]) -> String {
  let relationships = items.enumerated().map { index, item in
    #"<Relationship Id="rId\#(index + 1)" Type="\#(item.type)" Target="\#(item.target)"/>"#
  }
  return declaration
    + #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">"#
    + relationships.joined() + "</Relationships>"
}

let localHeader: UInt32 = 0x0403_4B50
let centralRecord: UInt32 = 0x0201_4B50

/// Where each occurrence of `signature` starts.
func offsets(of signature: UInt32, in data: Data) -> [Int] {
  let bytes = [UInt8](data)
  let mark = withUnsafeBytes(of: signature.littleEndian) { [UInt8]($0) }
  return bytes.indices.dropLast(3).filter { Array(bytes[$0..<$0 + 4]) == mark }
}

/// The 4-byte little-endian field at `offset`.
func field(_ data: Data, at offset: Int) -> UInt32 {
  (0..<4).reduce(0) { $0 | UInt32(data[data.startIndex + offset + $1]) << (8 * UInt32($1)) }
}

/// Overwrites the 4-byte little-endian field at `offset`.
func setField(_ data: inout Data, at offset: Int, _ value: UInt32) {
  for byte in 0..<4 {
    data[data.startIndex + offset + byte] = UInt8((value >> (8 * UInt32(byte))) & 0xFF)
  }
}

/// Overwrites the field at `offset` past every occurrence of `signature`.
func patch(_ data: inout Data, signature: UInt32, offset: Int, value: UInt32) {
  for start in offsets(of: signature, in: data) { setField(&data, at: start + offset, value) }
}

/// A part of `depth` nested elements.
func nested(_ depth: Int) -> String {
  declaration + String(repeating: "<a>", count: depth) + String(repeating: "</a>", count: depth)
}
