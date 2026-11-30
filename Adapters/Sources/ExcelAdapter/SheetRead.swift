/// One month sheet's cells into its grid (X1b): the layout from row 1, then each row from 3 with
/// its label (column A) and its day cells, classed by the formula-cell rule.
enum SheetRead {
  static func grid(
    _ cells: [CellRef: RawCell], month: SheetMonth, strings: [String]?, limits: WorkbookLimits
  ) -> Result<SheetGrid, SheetProblem> {
    var days: [Int: Int] = [:]
    for (reference, cell) in cells
    where reference.row == 1 && reference.column >= LayoutRule.firstColumn {
      if let day = dayNumber(cell) { days[reference.column] = day }
    }
    let layout: SheetLayout
    let formulas: FormulaRule.Sheet
    var rows: [Int: GridRow] = [:]
    do throws(SheetProblem) {
      layout = try LayoutRule.layout(of: days, month: month).get()
      formulas = try FormulaRule.Sheet(cells, limits: limits)
      for (reference, cell) in cells where reference.row >= 3 {
        var row = rows[reference.row] ?? GridRow(number: reference.row, label: nil, days: [:])
        if reference.column == 1 {
          row = row.with(label: try label(cell, strings: strings))
        } else if let day = days[reference.column] {
          row = row.adding(day, cell, formulas.classify(cell, at: reference))
        }
        rows[reference.row] = row
      }
    } catch {
      return .failure(error)
    }
    let kept = rows.values.filter { $0.label != nil || !$0.days.isEmpty || $0.derivedCells > 0 }
    return .success(SheetGrid(layout: layout, rows: kept.sorted { $0.number < $1.number }))
  }

  /// A row-1 cell's day number: a number 1…31, its cached value if it is a formula's
  /// (`docs/discovery/excel-contract.md` § Workbook shape).
  static func dayNumber(_ cell: RawCell) -> Int? {
    guard cell.type == nil || cell.type == "n", let text = cell.value,
      case .minutes(let day) = minutes(text), (1...31).contains(day)
    else { return nil }
    return day
  }

  /// Column A's text, spaces kept; nil when it holds none. A shared-string index that breaks the
  /// rules, is out of range or has no table makes the sheet malformed.
  static func label(_ cell: RawCell, strings: [String]?) throws(SheetProblem) -> String? {
    switch cell.type {
    case "s":
      guard let strings, let text = cell.value, let index = WorksheetCells.index(text),
        index < strings.count
      else { throw .worksheetMalformed }
      return strings[index]
    case "inlineStr": return cell.inline
    case "str": return cell.value
    default: return nil
    }
  }

  /// A day cell's value; nil when it holds none. `entered` is an arithmetic-only formula's: its
  /// cached value must be a number, and none at all is a problem, never zero.
  static func dayCell(_ cell: RawCell, entered: Bool) -> DayCell? {
    let numeric = cell.type == nil || cell.type == "n"
    if entered {
      guard let value = cell.value else { return .noCachedValue }
      return numeric ? minutes(value) : .otherValue
    }
    switch cell.type {
    case "s", "str": return cell.value == nil ? nil : .text
    case "inlineStr": return cell.inline == nil ? nil : .text
    default:
      guard let value = cell.value else { return nil }
      return numeric ? minutes(value) : .otherValue
    }
  }

  /// `-?digits(.digits)?([eE][+-]?digits)?`, at most 32 bytes, finite: whole and within
  /// ±1 000 000 is minutes, anything else not a whole number. `Double(String)` alone would take
  /// hex, `inf` and `nan`. At most 15 significant digits, Excel's own precision, and a mantissa
  /// that is not zero never reads as zero: a double would round `0.99999999999999999` to 1 and
  /// `1E-400` to 0 (PR #85 round 1).
  static func minutes(_ text: String) -> DayCell {
    let bytes = Array(text.utf8)
    var index = 0
    func skip(_ allowed: (UInt8) -> Bool) -> Int {
      let start = index
      while index < bytes.count, allowed(bytes[index]) { index += 1 }
      return index - start
    }
    func sign(_ signs: [UInt8]) {
      if index < bytes.count, signs.contains(bytes[index]) { index += 1 }
    }
    let isDigit = { (byte: UInt8) in (0x30...0x39).contains(byte) }
    guard (1...32).contains(bytes.count) else { return .notWholeNumber }
    sign([UInt8(ascii: "-")])
    guard skip(isDigit) > 0 else { return .notWholeNumber }
    if index < bytes.count, bytes[index] == UInt8(ascii: ".") {
      index += 1
      guard skip(isDigit) > 0 else { return .notWholeNumber }
    }
    // The mantissa's digits from its first non-zero one to its last.
    let significant = bytes[..<index].filter(isDigit).drop { $0 == 0x30 }.reversed()
      .drop { $0 == 0x30 }.count
    if index < bytes.count, bytes[index] | 0x20 == UInt8(ascii: "e") {
      index += 1
      sign([UInt8(ascii: "+"), UInt8(ascii: "-")])
      guard skip(isDigit) > 0 else { return .notWholeNumber }
    }
    guard index == bytes.count, significant <= 15, let value = Double(text), value.isFinite,
      value != 0 || significant == 0, value == value.rounded(), abs(value) <= 1_000_000
    else { return .notWholeNumber }
    return .minutes(Int(value))
  }
}

extension GridRow {
  func with(label: String?) -> GridRow {
    GridRow(
      number: number, label: label, days: days, derivedCells: derivedCells,
      resolvedFollowers: resolvedFollowers, fallbacks: fallbacks)
  }

  /// The row with one day cell read: an entered value or a plain value in `days`, a derived
  /// cell counted.
  func adding(_ day: Int, _ cell: RawCell, _ rule: FormulaRule.Class?) -> GridRow {
    var days = self.days
    let derived = rule.map { !$0.entered } ?? false
    if !derived, let value = SheetRead.dayCell(cell, entered: rule != nil) { days[day] = value }
    return GridRow(
      number: number, label: label, days: days, derivedCells: derivedCells + (derived ? 1 : 0),
      resolvedFollowers: resolvedFollowers + (rule?.resolved == true ? 1 : 0),
      fallbacks: fallbacks + (rule?.fallback == true ? 1 : 0))
  }
}
