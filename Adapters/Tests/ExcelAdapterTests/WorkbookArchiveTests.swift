import Foundation
import Testing
import ZIPFoundation

@testable import ExcelAdapter

/// The bounded pre-read (X1a): every entry is opened, counted in real bytes and scanned before
/// CoreXLSX sees the archive. Every archive here is built in memory from invented bytes.
@Suite struct WorkbookArchiveTests {
  func check(_ parts: [Part]) throws -> WorkbookArchive.Checked {
    try WorkbookArchive.check(try zip(parts), limits: small)
  }

  func expect(_ kind: WorkbookReadError, _ parts: [Part]) throws {
    let data = try zip(parts)
    #expect(throws: kind) { try WorkbookArchive.check(data, limits: small) }
  }

  /// Parseable or not, without an error.
  func isParseable(_ part: Part) throws -> Bool {
    let checked = try check([part])
    #expect(checked.files == [part.path])
    return checked.parseable.contains(part.path)
  }

  let xml = Data((declaration + "<a/>").utf8)

  @Test func theFixtureIsCheckedWhole() throws {
    let parts = try fixtureParts()
    let checked = try WorkbookArchive.check(try zip(parts), limits: WorkbookLimits())
    #expect(checked.entries == 7)
    #expect(checked.files == Set(parts.map(\.path)))
    #expect(checked.parseable == checked.files)
  }

  @Test func bytesThatAreNotAZIPAreNotAnArchive() {
    for data in [Data(), Data("not an archive".utf8)] {
      #expect(throws: WorkbookReadError.notAnArchive) {
        try WorkbookArchive.check(data, limits: small)
      }
    }
  }

  @Test func entriesUpToTheLimitPassAndOneMoreIsRefused() throws {
    let parts = (1...20).map { Part("p\($0).bin", Data([1])) }
    #expect(try check(parts).entries == 20)
    try expect(.tooManyEntries, parts + [Part("p21.bin", Data([1]))])
  }

  @Test func aLinkEntryIsRefused() throws {
    try expect(.unsupportedEntry, [Part("xl/link", Data("../../elsewhere".utf8), type: .symlink)])
  }

  static let badPaths = [
    "../x", "/x", "a\\b", "a/./b", "a/../b", "a//b", ".", "a/\u{0}b",
    String(repeating: "p", count: 65),
  ]

  @Test(arguments: badPaths) func aPathThatClimbsOrIsMalformedIsRefused(_ path: String) throws {
    try expect(.unsupportedEntry, [Part(path, Data([1]))])
  }

  @Test func aPathOfSixtyFourBytesPasses() throws {
    let path = String(repeating: "p", count: 64)
    #expect(try check([Part(path, Data([1]))]).files == [path])
  }

  @Test func aRepeatedPathIsRefused() throws {
    try expect(.unsupportedEntry, [Part("xl/a.xml", xml), Part("xl/a.xml", xml)])
  }

  /// `archive[path]` compares with `String ==`, so two spellings of one name are one path.
  @Test func twoCanonicallyEquivalentPathsAreRepeated() throws {
    try expect(.unsupportedEntry, [Part("xl/caf\u{E9}.xml", xml), Part("xl/cafe\u{301}.xml", xml)])
  }

  @Test func aFolderEntryIsCountedButIsNoFile() throws {
    let checked = try check([Part("xl/", Data(), type: .directory), Part("xl/a.xml", xml)])
    #expect(checked.entries == 2)
    #expect(checked.files == ["xl/a.xml"])
  }

  @Test func anEntryOfExactlyTheLimitPasses() throws {
    #expect(try check([Part("big.bin", Data(count: 4096))]).files == ["big.bin"])
  }

  /// The header says 10 bytes; inflating gives 4,097. Only counting the real bytes catches it.
  @Test func anEntryLargerThanItsHeaderSaysIsTooLarge() throws {
    var data = try zip([Part("big.bin", Data(count: 4097))])
    patch(&data, signature: 0x0403_4B50, offset: 22, value: 10)
    patch(&data, signature: 0x0201_4B50, offset: 24, value: 10)
    let archive = try Archive(data: data, accessMode: .read)
    #expect(Array(archive).map(\.uncompressedSize) == [10])
    #expect(throws: WorkbookReadError.entryTooLarge) {
      try WorkbookArchive.check(data, limits: small)
    }
  }

  @Test func entriesThatEachFitButTogetherDoNotAreTooLarge() throws {
    try expect(.archiveTooLarge, (1...5).map { Part("p\($0).bin", Data(count: 4000)) })
  }

  @Test func aFlippedByteFailsItsChecksum() throws {
    var data = try zip([Part("a.bin", Data("an invented payload".utf8), method: .none)])
    let range = try #require(data.range(of: Data("payload".utf8)))
    data[range.lowerBound] ^= 0x01
    #expect(throws: WorkbookReadError.corruptEntry) {
      try WorkbookArchive.check(data, limits: small)
    }
  }

  // MARK: What CoreXLSX may parse

  @Test func plainUTF8XMLIsParseable() throws {
    #expect(try isParseable(Part("a.xml", xml)))
    #expect(try isParseable(Part("a.xml", "<a/>")))
    #expect(try isParseable(Part("a.xml", "<?xml version='1.0' encoding='utf-8'?><a/>")))
    #expect(try isParseable(Part("a.xml", "<?xml version = \"1.0\"\n encoding = \"UTF-8\" ?><a/>")))
    #expect(try isParseable(Part("a.xml", Data([0xEF, 0xBB, 0xBF]) + xml)))
  }

  /// Stored, so each 4-byte chunk is exactly 4 bytes: the declaration spans many of them.
  @Test func aDeclarationSplitAcrossChunksIsRead() throws {
    #expect(try isParseable(Part("a.xml", declaration + "<a/>", method: .none)))
  }

  static let refused: [(String, Data)] = [
    ("a DTD", Data((declaration + "<!DOCTYPE a><a/>").utf8)),
    ("an entity", Data((declaration + "<a><!ENTITY b \"c\"></a>").utf8)),
    ("a NUL", Data((declaration + "<a>\u{0}</a>").utf8)),
    ("a UTF-16 BOM", Data([0xFF, 0xFE, 0x3C, 0x00, 0x61, 0x00, 0x2F, 0x00, 0x3E, 0x00])),
    ("an EBCDIC head", Data([0x4C, 0x6F, 0xA7, 0x94, 0x93, 0x40, 0xA5, 0x85])),
    ("UTF-16 declared", Data("<?xml version=\"1.0\" encoding=\"UTF-16\"?><a/>".utf8)),
    ("IBM037 declared", Data("<?xml version='1.0' encoding = 'IBM037'?><a/>".utf8)),
    (
      "an unclosed declaration",
      Data(("<?xml version=\"1.0\"" + String(repeating: " ", count: 300)).utf8)
    ),
    ("an unknown pseudo-attribute", Data("<?xml version=\"1.0\" charset=\"UTF-8\"?><a/>".utf8)),
    (
      "a repeated encoding",
      Data("<?xml version=\"1.0\" encoding=\"UTF-8\" encoding=\"UTF-8\"?><a/>".utf8)
    ),
    ("an unquoted value", Data("<?xml version=1.0?><a/>".utf8)),
    ("a space first", Data((" " + declaration + "<a/>").utf8)),
    ("no bytes", Data()),
    (
      "over the XML limit",
      Data((declaration + "<a>" + String(repeating: "x", count: 2048) + "</a>").utf8)
    ),
  ]

  @Test(arguments: refused.indices) func aPartThatIsNotPlainXMLIsNotParseable(_ index: Int) throws {
    let (_, data) = Self.refused[index]
    #expect(try !isParseable(Part("a.xml", data)))
  }

  /// `<!DOCTYPE` starts at byte 3, so with 4-byte chunks it spans three of them.
  @Test func aDTDAcrossThreeChunksIsFound() throws {
    #expect(try !isParseable(Part("a.xml", "<a><!DOCTYPE b></a>", method: .none)))
  }

  /// CoreXLSX opens whatever path a relationship names, so the scan does not go by extension.
  @Test func everyEntryIsScannedWhateverItsName() throws {
    for path in ["xl/w.dat", "xl/workbook.XML", "image.png"] {
      #expect(try !isParseable(Part(path, declaration + "<!DOCTYPE a><a/>")))
    }
    #expect(try isParseable(Part("xl/w.dat", xml)))
  }
}
