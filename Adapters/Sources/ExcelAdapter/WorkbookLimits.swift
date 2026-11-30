import InputGuards

/// The workbook reader's bounds (X1a). Orders of magnitude, not the owner's figures: a sheet holds
/// about a hundred item rows and a few hundred minute cells (`docs/discovery/excel-contract.md`
/// § Volume), so every default is far above a real workbook. Tests pass small ones.
public struct WorkbookLimits: Equatable, Sendable {
  /// The `.xlsx` file itself.
  public let maxFileBytes: Int
  /// Entries in the archive.
  public let maxEntries: Int
  /// Real decompressed bytes of one entry, whatever its header declares.
  public let maxEntryBytes: Int
  /// Real decompressed bytes of all entries together.
  public let maxTotalBytes: Int
  /// Real bytes of a part a parser reads (CoreXLSX, or X1b's own pass over the worksheets and the
  /// workbook's relationships): CoreXLSX's XML tree is several times the part.
  public let maxXMLPartBytes: Int
  /// Element nesting in a part a parser reads: XMLCoder builds its tree recursively, so a deep
  /// part would overflow the stack (PR #81 round 1).
  public let maxXMLDepth: Int
  /// Elements in a part a parser reads.
  public let maxXMLElements: Int
  /// Children of one element: XMLCoder's merge copies its storage per child, so its time grows
  /// with the square of this (PR #81 round 1).
  public let maxXMLChildren: Int
  /// The UTF-8 bytes of an entry's path.
  public let maxPathBytes: Int
  /// Sheets in the workbook: a check on the result, not a memory bound (`maxXMLPartBytes` is).
  public let maxSheets: Int
  /// Bytes per decompressed chunk.
  public let chunkBytes: Int
  /// Array formulas and data tables over several cells in one sheet (X1b): each cell is looked
  /// up in every range.
  public let maxArrayFormulas: Int

  public init(
    maxFileBytes: Int = 32 << 20, maxEntries: Int = 1_000, maxEntryBytes: Int = 64 << 20,
    maxTotalBytes: Int = 256 << 20, maxXMLPartBytes: Int = 8 << 20, maxXMLDepth: Int = 64,
    maxXMLElements: Int = 100_000, maxXMLChildren: Int = 10_000, maxPathBytes: Int = 255,
    maxSheets: Int = 500, chunkBytes: Int = 64 << 10, maxArrayFormulas: Int = 256
  ) {
    // The caller's constants, never data from the file.
    precondition(maxFileBytes > 0 && maxFileBytes <= BoundedFile.maxLimit, "maxFileBytes")
    precondition(
      maxEntries > 0 && maxPathBytes > 0 && maxSheets > 0 && maxArrayFormulas > 0, "counts")
    precondition(maxXMLDepth > 0 && maxXMLElements > 0 && maxXMLChildren > 0, "XML shape")
    precondition(
      maxXMLPartBytes > 0 && maxXMLPartBytes <= maxEntryBytes && maxEntryBytes <= maxTotalBytes
        && maxTotalBytes <= 1 << 40, "byte limits")
    precondition(chunkBytes > 0 && chunkBytes <= min(maxEntryBytes, 1 << 30), "chunkBytes")
    self.maxFileBytes = maxFileBytes
    self.maxEntries = maxEntries
    self.maxEntryBytes = maxEntryBytes
    self.maxTotalBytes = maxTotalBytes
    self.maxXMLPartBytes = maxXMLPartBytes
    self.maxXMLDepth = maxXMLDepth
    self.maxXMLElements = maxXMLElements
    self.maxXMLChildren = maxXMLChildren
    self.maxPathBytes = maxPathBytes
    self.maxSheets = maxSheets
    self.chunkBytes = chunkBytes
    self.maxArrayFormulas = maxArrayFormulas
  }
}
