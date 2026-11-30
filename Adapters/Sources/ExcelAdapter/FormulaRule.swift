/// The formula-cell rule (`docs/discovery/excel-contract.md`, the amendments of 2026-11-29 and
/// 2026-11-30): which formula cells of a day column are minutes typed as arithmetic.
enum FormulaRule {
  /// Only ASCII digits, `.`, `+ - * / ( )` and spaces, with at least one digit. A leading `=` is
  /// not in the set: the stored text has none.
  static func isArithmeticOnly(_ text: String) -> Bool {
    var digit = false
    for byte in text.utf8 {
      if (0x30...0x39).contains(byte) {
        digit = true
      } else if !Array(".+-*/() ".utf8).contains(byte) {
        return false
      }
    }
    return digit
  }

  struct Class: Equatable {
    /// An entered value: its cached value is read. Otherwise derived, skipped and counted.
    let entered: Bool
    /// A follower of a shared formula whose master was found.
    var resolved = false
    /// A follower whose master was not found.
    var fallback = false

    static let derived = Class(entered: false)
  }

  /// A sheet's shared masters and its formulas over several cells, collected before any cell is
  /// classed: a master may come after its followers.
  struct Sheet {
    /// Share id → whether its master's text is arithmetic-only, classed once per master, so a
    /// follower costs a lookup, not a scan of that text (PR #85 round 1).
    var masters: [Int: Bool] = [:]
    /// Share ids that two masters claim.
    var ambiguous: Set<Int> = []
    /// The ranges of array formulas and data tables over several cells.
    var ranges: [CellRange] = []

    init(_ cells: [CellRef: RawCell], limits: WorkbookLimits) throws(SheetProblem) {
      for cell in cells.values {
        guard let formula = cell.formula else { continue }
        if formula.type == "shared", !formula.text.isEmpty, let id = formula.shareID {
          let entered = FormulaRule.isArithmeticOnly(formula.text)
          if masters.updateValue(entered, forKey: id) != nil { ambiguous.insert(id) }
        }
        if let range = formula.range, range.first != range.last {
          ranges.append(range)
          guard ranges.count <= limits.maxArrayFormulas else { throw .tooManyArrayFormulas }
        }
      }
    }

    /// How a day cell is read; nil when it holds no formula and lies in no range above.
    func classify(_ cell: RawCell, at reference: CellRef) -> Class? {
      guard let formula = cell.formula else {
        return ranges.contains { $0.contains(reference) } ? .derived : nil
      }
      let own = Class(entered: FormulaRule.isArithmeticOnly(formula.text))
      switch formula.type {
      case nil, "normal": return own
      case "shared":
        guard formula.text.isEmpty else { return own }
        guard let id = formula.shareID, !ambiguous.contains(id), let entered = masters[id] else {
          return Class(entered: false, fallback: true)
        }
        return Class(entered: entered, resolved: true)
      case "array":
        // A one-cell array is classed by its text; one over several cells is derived (owner,
        // 2026-11-30), and its other cells, which hold no formula, by the lookup above.
        guard let range = formula.range, range.first == reference, range.last == reference else {
          return .derived
        }
        return own
      default: return .derived
      }
    }
  }
}
