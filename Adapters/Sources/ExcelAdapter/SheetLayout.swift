extension SheetMonth {
  /// Days in the month, by the Gregorian rule.
  var length: Int {
    switch month {
    case 2: return year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28
    case 4, 6, 9, 11: return 30
    default: return 31
    }
  }

  /// The weekday of its first day, Monday = 0: days from 1970-01-01, a Thursday, by the civil
  /// calendar's arithmetic (no `Calendar`, so no locale).
  var firstWeekday: Int {
    let shiftedYear = month <= 2 ? year - 1 : year
    let era = shiftedYear / 400
    let yearOfEra = shiftedYear - era * 400
    let dayOfYear = (153 * ((month + 9) % 12) + 2) / 5
    let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
    let days = era * 146_097 + dayOfEra - 719_468
    return ((days + 3) % 7 + 7) % 7
  }
}

/// The day columns, found by structure from row 1 and checked against the sheet's month
/// (`docs/discovery/excel-contract.md` § Workbook shape; question 21). Never by the sheet's name
/// beyond its month.
enum LayoutRule {
  /// The grid starts at column C: A is the label, B the monthly sum.
  static let firstColumn = 3

  /// `days` maps each column from C whose row-1 cell holds a day number (1…31) to that number.
  /// A shape is found only when those columns are exactly a layout's: so B's total columns and
  /// its positions outside the month hold none, and no column after the grid holds one.
  static func layout(of days: [Int: Int], month: SheetMonth) -> Result<SheetLayout, SheetProblem> {
    let count = days.count
    guard count > 0, Set(days.values).count == count, days.values.max() == count else {
      return .failure(.layoutNotFound)
    }
    if days.allSatisfy({ $0.key == firstColumn + $0.value - 1 }) {
      return count == month.length ? .success(.calendarDays) : .failure(.monthMismatch)
    }
    // Layout B: weeks of 7 day columns and a total column; day 1 at its weekday in the first.
    if let first = days.first(where: { $0.value == 1 })?.key,
      (firstColumn..<firstColumn + 7).contains(first)
    {
      let offset = first - firstColumn
      let weeks = days.allSatisfy { column, day in
        let index = offset + day - 1
        return column == firstColumn + 8 * (index / 7) + index % 7
      }
      if weeks {
        return offset == month.firstWeekday && count == month.length
          ? .success(.weeksWithTotals) : .failure(.monthMismatch)
      }
    }
    return .failure(.layoutNotFound)
  }
}
