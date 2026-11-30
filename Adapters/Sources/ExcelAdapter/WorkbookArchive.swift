import Foundation
import ZIPFoundation

/// The bounded pre-read (X1a): every entry of the archive, before CoreXLSX opens any of them.
/// CoreXLSX extracts a part whole, with no cap, and inflating stops at the end of the stream,
/// not at the size the header declares; so only the real bytes, counted here, bound it. Both
/// read the same bytes, so what is checked is what is parsed.
enum WorkbookArchive {
  struct Checked: Equatable {
    let entries: Int
    /// Every file entry's path.
    let files: Set<String>
    /// The file entries a parser may read, CoreXLSX or X1b's own pass: plain UTF-8 XML without a
    /// DTD, within its limits.
    let parseable: Set<String>
  }

  static func check(_ data: Data, limits: WorkbookLimits) throws(WorkbookReadError) -> Checked {
    let archive: Archive
    do {
      archive = try Archive(data: data, accessMode: .read)
    } catch {
      throw .notAnArchive
    }
    var entries = 0
    var total = 0
    // What the entries' records say they read; never more than the file holds, so records that
    // share one local header cannot inflate its bytes again and again (PR #81 round 1).
    var compressed: UInt64 = 0
    // `entry.path`, compared with `String ==`: what `archive[path]` does inside CoreXLSX.
    var paths = Set<String>()
    var files = Set<String>()
    var parseable = Set<String>()
    for entry in archive {
      entries += 1
      guard entries <= limits.maxEntries else { throw .tooManyEntries }
      let path = entry.path
      guard entry.type != .symlink, isPlain(path, type: entry.type, limits: limits),
        paths.insert(path).inserted
      else { throw .unsupportedEntry }
      let (sum, overflow) = compressed.addingReportingOverflow(entry.compressedSize)
      guard !overflow, sum <= UInt64(data.count) else { throw .unsupportedEntry }
      compressed = sum
      guard entry.type == .file else { continue }
      var scan = PartScan(limits: limits)
      do {
        // This form of `extract` returns the checksum and leaves the comparison to the caller.
        let checksum = try archive.extract(entry, bufferSize: limits.chunkBytes) { chunk in
          total += chunk.count
          if total > limits.maxTotalBytes { throw WorkbookReadError.archiveTooLarge }
          try scan.feed(chunk)
        }
        guard checksum == entry.checksum else { throw WorkbookReadError.corruptEntry }
      } catch let error as WorkbookReadError {
        throw error
      } catch {
        // A checksum or inflate error; its text is never kept.
        throw .corruptEntry
      }
      files.insert(path)
      if scan.finish() { parseable.insert(path) }
    }
    return Checked(entries: entries, files: files, parseable: parseable)
  }

  /// One part's bytes again (X1b), from the bytes the pre-read checked: the checksum compared,
  /// and never more than `maxXMLPartBytes`. Call only for a path in `Checked.parseable`.
  static func part(
    _ path: String, in data: Data, limits: WorkbookLimits
  ) throws(WorkbookReadError) -> Data {
    let archive: Archive
    do {
      archive = try Archive(data: data, accessMode: .read)
    } catch {
      throw .notAnArchive
    }
    guard let entry = archive[path], entry.type == .file else { throw .corruptEntry }
    var bytes = Data()
    do {
      let checksum = try archive.extract(entry, bufferSize: limits.chunkBytes) { chunk in
        bytes.append(chunk)
        if bytes.count > limits.maxXMLPartBytes { throw WorkbookReadError.xmlNotAllowed }
      }
      guard checksum == entry.checksum else { throw WorkbookReadError.corruptEntry }
    } catch let error as WorkbookReadError {
      throw error
    } catch {
      throw .corruptEntry
    }
    return bytes
  }

  /// Relative, within its byte limit, no NUL or backslash, and no empty, `.` or `..` part. A
  /// folder's one trailing `/` is allowed.
  static func isPlain(_ path: String, type: Entry.EntryType, limits: WorkbookLimits) -> Bool {
    let bytes = path.utf8
    guard !bytes.isEmpty, bytes.count <= limits.maxPathBytes, !bytes.contains(0),
      !bytes.contains(UInt8(ascii: "\\")), bytes.first != UInt8(ascii: "/")
    else { return false }
    let body = type == .directory && path.hasSuffix("/") ? path.dropLast() : Substring(path)
    return body.split(separator: "/", omittingEmptySubsequences: false).allSatisfy {
      !$0.isEmpty && $0 != "." && $0 != ".."
    }
  }
}

/// One entry's bytes as they are inflated: counted, and scanned for what makes them unfit for
/// XMLParser, whatever the entry's name (CoreXLSX opens whatever a relationship names).
struct PartScan {
  static let patterns = [Array("<!DOCTYPE".utf8), Array("<!ENTITY".utf8)]
  /// The longest pattern less one: enough to find one split across chunks.
  static let tailBytes = 8
  /// A UTF-8 byte-order mark and 256 bytes, where an XML declaration must end.
  static let headBytes = 3 + 256

  let limits: WorkbookLimits
  private(set) var bytes = 0
  private var head: [UInt8] = []
  private var tail: [UInt8] = []
  /// The part's bytes while it may still be parseable, for the shape check.
  private var body = Data()
  /// A NUL, a DTD or an entity declaration was seen.
  private var marked = false

  init(limits: WorkbookLimits) {
    self.limits = limits
  }

  mutating func feed(_ chunk: Data) throws(WorkbookReadError) {
    bytes += chunk.count
    guard bytes <= limits.maxEntryBytes else { throw .entryTooLarge }
    if head.count < Self.headBytes { head += chunk.prefix(Self.headBytes - head.count) }
    guard !marked else { return }
    let window = tail + [UInt8](chunk)
    if window.contains(0) || Self.patterns.contains(where: { window.firstRange(of: $0) != nil }) {
      marked = true
      body = Data()
      return
    }
    tail = Array(window.suffix(Self.tailBytes))
    if bytes <= limits.maxXMLPartBytes {
      body.append(chunk)
    } else if !body.isEmpty {
      body = Data()
    }
  }

  /// Whether a parser may read the part, CoreXLSX or X1b's own pass: plain UTF-8 XML without a DTD, within its byte limit,
  /// and within the depth, element and child limits. Call once, after the last chunk.
  mutating func finish() -> Bool {
    defer { body = Data() }
    guard !marked, bytes <= limits.maxXMLPartBytes, Self.isPlainXMLHead(head) else { return false }
    return XMLShape.fits(body, limits: limits)
  }

  /// The first byte after an optional UTF-8 BOM is ASCII `<`, which refuses UTF-16, UTF-32 and
  /// EBCDIC heads, the encodings XMLParser detects from the first bytes; and a declaration, if
  /// any, reads by XML's grammar and names UTF-8 or no encoding.
  static func isPlainXMLHead(_ bytes: [UInt8]) -> Bool {
    var head = bytes[...]
    if head.starts(with: [0xEF, 0xBB, 0xBF]) { head = head.dropFirst(3) }
    guard head.first == UInt8(ascii: "<") else { return false }
    let open = Array("<?xml".utf8)
    let afterOpen = head.startIndex + open.count
    // `<?xml-stylesheet` and the like are processing instructions, not a declaration.
    guard head.starts(with: open), afterOpen < head.endIndex, isSpace(head[afterOpen]) else {
      return true
    }
    guard let end = head.firstRange(of: Array("?>".utf8)) else { return false }
    return declarationNamesUTF8(head[afterOpen..<end.lowerBound])
  }

  /// `version` first, then `encoding` and `standalone`, each once, each after a space, as
  /// `name = "value"` or `name = 'value'`. Anything else refuses.
  static func declarationNamesUTF8(_ body: ArraySlice<UInt8>) -> Bool {
    var rest = body
    var seen: [String] = []
    var encoding: String?
    while true {
      let trimmed = rest.drop(while: isSpace)
      if trimmed.isEmpty { break }
      guard trimmed.startIndex > rest.startIndex else { return false }
      let name = trimmed.prefix(while: { (0x61...0x7A).contains($0) })
      rest = trimmed.dropFirst(name.count).drop(while: isSpace)
      guard rest.first == UInt8(ascii: "=") else { return false }
      rest = rest.dropFirst().drop(while: isSpace)
      guard let quote = rest.first, quote == UInt8(ascii: "\"") || quote == UInt8(ascii: "'"),
        let close = rest.dropFirst().firstIndex(of: quote)
      else { return false }
      let key = String(decoding: name, as: UTF8.self)
      guard ["version", "encoding", "standalone"].contains(key), !seen.contains(key) else {
        return false
      }
      seen.append(key)
      if key == "encoding" {
        encoding = String(decoding: rest[(rest.startIndex + 1)..<close], as: UTF8.self)
      }
      rest = rest[(close + 1)...]
    }
    guard seen.first == "version" else { return false }
    return encoding.map { $0.lowercased() == "utf-8" } ?? true
  }

  static func isSpace(_ byte: UInt8) -> Bool {
    byte == 0x20 || byte == 0x09 || byte == 0x0D || byte == 0x0A
  }
}
