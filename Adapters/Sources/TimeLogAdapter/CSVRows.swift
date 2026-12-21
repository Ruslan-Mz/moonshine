/// A strict reader of comma-separated rows (RFC 4180), one row at a time, so nothing after the row
/// the caller stops at is read: a quoted field may hold commas, doubled quotes and line breaks;
/// a row ends at LF or CRLF.
struct CSVRows {
  /// Fields of one row; more is no export.
  static let maxFields = 64
  struct Malformed: Error {}

  private let bytes: [UInt8]
  private var position = 0

  /// `text` without its byte-order mark.
  init(_ text: String) { bytes = Array(text.utf8) }

  /// The next row's fields; nil at the end. A quote inside a bare field, text after a closing quote,
  /// an open quote at the end and a lone CR are malformed.
  mutating func next() throws(Malformed) -> [String]? {
    guard position < bytes.count else { return nil }
    var fields: [String] = []
    while true {
      fields.append(peek() == UInt8(ascii: "\"") ? try quoted() : try bare())
      guard fields.count <= Self.maxFields else { throw Malformed() }
      let end = peek()
      position += 1
      switch end {
      case UInt8(ascii: ","): continue
      case nil, UInt8(ascii: "\n"): return fields
      case UInt8(ascii: "\r") where peek() == UInt8(ascii: "\n"):
        position += 1
        return fields
      default: throw Malformed()
      }
    }
  }

  private func peek() -> UInt8? { position < bytes.count ? bytes[position] : nil }

  private mutating func bare() throws(Malformed) -> String {
    let start = position
    while let byte = peek(), !",\r\n".utf8.contains(byte) {
      guard byte != UInt8(ascii: "\"") else { throw Malformed() }
      position += 1
    }
    return String(decoding: bytes[start..<position], as: UTF8.self)
  }

  private mutating func quoted() throws(Malformed) -> String {
    let quote = UInt8(ascii: "\"")
    var field: [UInt8] = []
    position += 1
    while let byte = peek() {
      position += 1
      if byte == quote {
        guard peek() == quote else { return String(decoding: field, as: UTF8.self) }
        position += 1
      }
      field.append(byte)
    }
    throw Malformed()
  }
}
