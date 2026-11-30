/// The month sheets' grids (X1b): each month's day columns, found by structure and checked
/// against the month, and the cells of its rows, classed by the formula-cell rule
/// (`docs/discovery/excel-contract.md`, the amendment of 2026-11-29). Row kinds are X3's.
public struct WorkbookGrid: Equatable, Sendable {
  /// X1a's counts, from the same read.
  public let sheetList: WorkbookSheetList
  /// Every month sheet, ascending.
  public let sheets: [MonthSheet]
  /// The workbook part's relationships that are not worksheets, counted by whether CoreXLSX
  /// knows their type, never named (owner, 2026-11-30).
  public let knownOtherRelationships: Int
  public let unknownRelationships: Int

  public init(
    sheetList: WorkbookSheetList, sheets: [MonthSheet], knownOtherRelationships: Int,
    unknownRelationships: Int
  ) {
    self.sheetList = sheetList
    self.sheets = sheets
    self.knownOtherRelationships = knownOtherRelationships
    self.unknownRelationships = unknownRelationships
  }
}

public struct MonthSheet: Equatable, Sendable {
  public let month: SheetMonth
  /// A sheet that cannot be read keeps what is stored from it; the other sheets are read
  /// (`docs/specs/phase-2-plan.md` § Rules this phase adds).
  public let read: Result<SheetGrid, SheetProblem>

  public init(month: SheetMonth, read: Result<SheetGrid, SheetProblem>) {
    self.month = month
    self.read = read
  }
}

/// `docs/discovery/excel-contract.md` § Workbook shape.
public enum SheetLayout: String, Equatable, Sendable {
  /// Layout A: one column per calendar day.
  case calendarDays
  /// Layout B: Monday-first weeks, a total column after each.
  case weeksWithTotals
}

/// Why one month sheet was not read: a kind only.
public enum SheetProblem: String, Error, Equatable, Sendable, CaseIterable {
  /// No worksheet relationship, another type, or no such part.
  case worksheetMissing
  /// The part did not pass the pre-read's XML rules.
  case worksheetNotAllowed
  /// Not well-formed, or a cell, a reference, a share id or a label index that breaks the rules.
  case worksheetMalformed
  /// More array formulas and data tables over several cells than `maxArrayFormulas`.
  case tooManyArrayFormulas
  /// Row 1 holds neither layout.
  case layoutNotFound
  /// A layout, but not the one of the sheet's month (its length or its first weekday).
  case monthMismatch
}

public struct SheetGrid: Equatable, Sendable {
  public let layout: SheetLayout
  /// Rows 3 onward with a label, a day cell or a derived cell, in order.
  public let rows: [GridRow]

  public init(layout: SheetLayout, rows: [GridRow]) {
    self.layout = layout
    self.rows = rows
  }
}

public struct GridRow: Equatable, Sendable {
  public let number: Int
  /// Column A, spaces kept; nil when it holds no text.
  public let label: String?
  /// Day of the month → its cell. Derived cells are not here.
  public let days: [Int: DayCell]
  /// Derived formula cells of the day columns, skipped on purpose; fallbacks included.
  public let derivedCells: Int
  /// Followers of a shared formula whose master was found, entered or derived.
  public let resolvedFollowers: Int
  /// Followers whose master was not found: derived.
  public let fallbacks: Int

  public init(
    number: Int, label: String?, days: [Int: DayCell], derivedCells: Int = 0,
    resolvedFollowers: Int = 0, fallbacks: Int = 0
  ) {
    self.number = number
    self.label = label
    self.days = days
    self.derivedCells = derivedCells
    self.resolvedFollowers = resolvedFollowers
    self.fallbacks = fallbacks
  }

  /// The contract's item rule, a label indented with spaces (`excel-contract.md` § Row kinds),
  /// for the live check's counts until X3's row kinds.
  public var isIndented: Bool { label?.first == " " }
}

/// A day cell, as its value or the kind of value it is not. X3 checks the minutes.
public enum DayCell: Equatable, Sendable {
  /// A whole number, an entered value or the cached value of an arithmetic-only formula.
  case minutes(Int)
  /// A number that is not whole, or outside ±1 000 000, or not in plain decimal notation.
  case notWholeNumber
  /// Text: no data (`excel-contract.md` § Row kinds).
  case text
  /// A boolean, an error, a date, or a type the reader does not know.
  case otherValue
  /// An arithmetic-only formula with no cached value: a problem, never zero.
  case noCachedValue
}
