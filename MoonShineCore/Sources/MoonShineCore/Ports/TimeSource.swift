/// The owner's hours workbook (Excel today; spec X3) and its mapping file (X4). Read-only:
/// MoonShine never writes either.
public protocol TimeSource: Sendable {
  /// Both files' stamps now, from a stat each: nothing is opened or read.
  func stamps() async -> WorkbookStamps
  /// One read of the mapping file, then of the workbook. It never throws: what cannot be read is
  /// `.unavailable` or a `.notRead` snapshot, and everything stored from it is kept
  /// (`docs/specs/phase-2-plan.md` § Rules this phase adds).
  func read() async -> WorkbookInput
}

/// A file as a stat saw it. Equal stamps mean the import has nothing new to read (spec X4).
public struct FileStamp: Hashable, Sendable {
  public let modifiedNanoseconds: Int64
  public let size: Int64
  public let inode: UInt64

  public init(modifiedNanoseconds: Int64, size: Int64, inode: UInt64) {
    self.modifiedNanoseconds = modifiedNanoseconds
    self.size = size
    self.inode = inode
  }
}

/// Each file's stamp; nil when it could not be taken (not chosen, missing, only in the cloud, a
/// stat refused). A nil stamp never matches, so the import reads and says why.
public struct WorkbookStamps: Hashable, Sendable {
  public let workbook: FileStamp?
  public let mapping: FileStamp?

  public init(workbook: FileStamp?, mapping: FileStamp?) {
    self.workbook = workbook
    self.mapping = mapping
  }
}

/// Why the workbook's hours were not read: a kind only.
public enum WorkbookUnavailable: Error, Hashable, Sendable {
  /// No workbook chosen (Settings → Data, X4b).
  case notChosen
  case mappingMissing
  /// The mapping file cannot be read or breaks its rules (`WorkbookMappingFileError`).
  case mappingInvalid
  case workbook(WorkbookUnread)
}

public enum WorkbookInput: Equatable, Sendable {
  case unavailable(WorkbookUnavailable)
  case read(mapping: WorkbookMapping, snapshot: WorkbookSnapshot)
}

/// The workbook's month sheets as rows of labels and day cells. Row kinds and the mapping are
/// Core's (`WorkbookRows`), so the snapshot carries no meaning beyond the grid.
public enum WorkbookSnapshot: Equatable, Sendable {
  case notRead(WorkbookUnread)
  /// Month sheets, each month at most once.
  case read([WorkbookMonth])
}

/// Why the workbook was not read at all: a kind only.
public enum WorkbookUnread: String, Equatable, Sendable, CaseIterable {
  case fileMissing, fileUnreadable, fileTooLarge
  /// The open or the stat was refused: a folder macOS guards (X4).
  case permissionDenied
  /// A file a File Provider keeps only in the cloud; never opened, since an open downloads it.
  case notDownloaded
  /// The archive, its parts, its sheet list, or a snapshot that breaks its own rules.
  case workbookInvalid
}

public struct WorkbookMonth: Equatable, Sendable {
  public let month: CalendarMonth
  /// A sheet that cannot be read keeps what is stored from its month.
  public let read: Result<[WorkbookRow], WorkbookSheetUnread>

  public init(month: CalendarMonth, read: Result<[WorkbookRow], WorkbookSheetUnread>) {
    self.month = month
    self.read = read
  }
}

/// Why one month sheet was not read: a kind only (`docs/discovery/excel-contract.md` § Reader
/// limits).
public enum WorkbookSheetUnread: String, Error, Equatable, Sendable, CaseIterable {
  case worksheetMissing, worksheetNotAllowed, worksheetMalformed, tooManyArrayFormulas
  case layoutNotFound, monthMismatch
}

/// One row of a month sheet, in sheet order.
public struct WorkbookRow: Equatable, Sendable {
  public let number: Int
  /// Column A with its spaces kept; nil when it holds no text.
  public let label: String?
  /// Day of the month → its cell. Derived formula cells are not here.
  public let days: [Int: WorkbookCell]
  /// Derived formula cells of the day columns, skipped on purpose and counted.
  public let derivedCells: Int

  public init(number: Int, label: String?, days: [Int: WorkbookCell], derivedCells: Int = 0) {
    self.number = number
    self.label = label
    self.days = days
    self.derivedCells = derivedCells
  }
}

/// A day cell, as its value or the kind of value it is not.
public enum WorkbookCell: Equatable, Sendable {
  case minutes(Int)
  case notWholeNumber
  /// Text: no data.
  case text
  case otherValue
  /// An arithmetic-only formula with no cached value.
  case noCachedValue
}
