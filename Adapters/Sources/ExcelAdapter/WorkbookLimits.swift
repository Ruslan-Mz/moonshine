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
  /// Real bytes of a part CoreXLSX parses: its XML tree is several times the part.
  public let maxXMLPartBytes: Int
  /// The UTF-8 bytes of an entry's path.
  public let maxPathBytes: Int
  /// Sheets in the workbook: a check on the result, not a memory bound (`maxXMLPartBytes` is).
  public let maxSheets: Int
  /// Bytes per decompressed chunk.
  public let chunkBytes: Int

  public init(
    maxFileBytes: Int = 32 << 20, maxEntries: Int = 1_000, maxEntryBytes: Int = 64 << 20,
    maxTotalBytes: Int = 256 << 20, maxXMLPartBytes: Int = 8 << 20, maxPathBytes: Int = 255,
    maxSheets: Int = 500, chunkBytes: Int = 64 << 10
  ) {
    // The caller's constants, never data from the file.
    precondition(maxFileBytes > 0 && maxFileBytes <= BoundedFile.maxLimit, "maxFileBytes")
    precondition(maxEntries > 0 && maxPathBytes > 0 && maxSheets > 0, "counts")
    precondition(
      maxXMLPartBytes > 0 && maxXMLPartBytes <= maxEntryBytes && maxEntryBytes <= maxTotalBytes
        && maxTotalBytes <= 1 << 40, "byte limits")
    precondition(chunkBytes > 0 && chunkBytes <= min(maxEntryBytes, 1 << 30), "chunkBytes")
    self.maxFileBytes = maxFileBytes
    self.maxEntries = maxEntries
    self.maxEntryBytes = maxEntryBytes
    self.maxTotalBytes = maxTotalBytes
    self.maxXMLPartBytes = maxXMLPartBytes
    self.maxPathBytes = maxPathBytes
    self.maxSheets = maxSheets
    self.chunkBytes = chunkBytes
  }
}
