/// The owner's hours workbook (Excel today; spec X3). Read-only: MoonShine never writes it.
public protocol TimeSource: Sendable {
  /// One read of the workbook. It never throws: a workbook that cannot be read is `.notRead`, and
  /// everything stored from it is kept (`docs/specs/phase-2-plan.md` § Rules this phase adds).
  func workbook() async -> WorkbookSnapshot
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
