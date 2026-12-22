/// Why a cell or a row of a read month was not imported: a kind only. Any of them makes the
/// month not clean, so a later import removes nothing of it (`docs/specs/phase-2-plan.md` § Rules
/// this phase adds).
public enum WorkbookRowProblem: String, Error, Equatable, Sendable, CaseIterable {
  /// A header row (a section or a group) holds a cell that is neither text nor zero: minutes
  /// other than zero, a number that is not whole, a formula with no cached value or another
  /// value. Sums are formulas, so a header holds none of them.
  case headerValue
  /// A row with no label, or only spaces, holds a cell of the kinds `headerValue` names.
  case unlabelledCells
  /// The row's target is a line the budget note does not hold.
  case unknownLine
  /// Two cells give one key (`SourceKey`): neither is imported.
  case duplicateKey
  /// A day the sheet's month does not have.
  case dayNotInMonth
  /// A count of derived cells below zero or above 31, the most day columns a month has.
  case countOutOfRange
  case notWholeNumber, noCachedValue, otherValue
  /// Minutes below 1 or above 1440 (zero is no entry, not a problem).
  case minutesOutOfRange
  /// Any other refusal of `TimeEntry.validated`.
  case entryRefused
}

/// A row recognised and not imported on purpose: not a skipped row.
public enum WorkbookIgnoredRow: String, Equatable, Sendable, CaseIterable {
  case indicator, totals, context
  /// A row with no label above the indicators that holds only text, zeros or no cell.
  case unlabelled
  /// An item row whose target is `ignore`.
  case mapping
}

/// One read month's entries and counts.
public struct WorkbookMonthRows: Equatable, Sendable {
  public let entries: [TimeEntry]
  public let problems: [WorkbookRowProblem: Int]
  public let ignored: [WorkbookIgnoredRow: Int]
  public let sectionHeaders: Int
  public let groupHeaders: Int
  /// Derived cells of item rows, ignored ones included: what the owner's own sums still hold.
  public let derivedCellsInItemRows: Int
  /// Minute cells of days after the mapping's `until`: not imported, and no problem.
  public let afterEnd: Int

  public init(
    entries: [TimeEntry], problems: [WorkbookRowProblem: Int], ignored: [WorkbookIgnoredRow: Int],
    sectionHeaders: Int, groupHeaders: Int, derivedCellsInItemRows: Int, afterEnd: Int = 0
  ) {
    self.entries = entries
    self.problems = problems
    self.ignored = ignored
    self.sectionHeaders = sectionHeaders
    self.groupHeaders = groupHeaders
    self.derivedCellsInItemRows = derivedCellsInItemRows
    self.afterEnd = afterEnd
  }
}

public struct WorkbookMonthImport: Equatable, Sendable {
  public enum Outcome: Equatable, Sendable {
    case notRead(WorkbookSheetUnread)
    /// The month is before the mapping's first version: nothing of it is imported.
    case noMappingVersion
    case read(WorkbookMonthRows)
  }

  public let month: CalendarMonth
  public let outcome: Outcome

  public init(month: CalendarMonth, outcome: Outcome) {
    self.month = month
    self.outcome = outcome
  }

  /// Read with no problem: only such a month may remove what it no longer has.
  public var isClean: Bool {
    if case .read(let rows) = outcome { rows.problems.isEmpty } else { false }
  }
}

public enum WorkbookImport: Equatable, Sendable {
  case notRead(WorkbookUnread)
  /// Months in the snapshot's order; `unmappedLabels` counts distinct unmapped (section, group,
  /// item) labels over the whole workbook, never naming one.
  case read(months: [WorkbookMonthImport], unmappedLabels: Int)
}

/// The workbook's rows into time entries (spec X3): row kinds by label, the mapping, and every
/// minute cell through `TimeEntry.validated` with its cell's `SourceKey`.
public enum WorkbookRows {
  public static func read(
    _ snapshot: WorkbookSnapshot, mapping: WorkbookMapping, lines: [LineKey: LineID]
  ) -> WorkbookImport {
    let months: [WorkbookMonth]
    switch snapshot {
    case .notRead(let kind): return .notRead(kind)
    case .read(let read): months = read
    }
    guard Set(months.map(\.month)).count == months.count else { return .notRead(.workbookInvalid) }
    var unmapped = Set<[String?]>()
    let imported = months.map { month in
      WorkbookMonthImport(
        month: month.month,
        outcome: outcome(month, mapping: mapping, lines: lines, unmapped: &unmapped))
    }
    return .read(months: imported, unmappedLabels: unmapped.count)
  }

  private static func outcome(
    _ sheet: WorkbookMonth, mapping: WorkbookMapping, lines: [LineKey: LineID],
    unmapped: inout Set<[String?]>
  ) -> WorkbookMonthImport.Outcome {
    let rows: [WorkbookRow]
    switch sheet.read {
    case .failure(let kind): return .notRead(kind)
    case .success(let read): rows = read
    }
    guard mapping.hasVersion(for: sheet.month) else { return .noMappingVersion }
    var month = MonthRead(month: sheet.month, until: mapping.until)
    let markers = mapping.matched
    var section: String?
    var group: String?
    var inIndicators = false
    for row in rows {
      let derived = (0...31).contains(row.derivedCells) ? row.derivedCells : 0
      if derived != row.derivedCells { month.problem(.countOutOfRange) }
      let label = row.label.map(WorkbookText.matchForm) ?? ""
      // Every row from the first indicator down is one, a row without a label included. The
      // markers and the section list apply only to rows that are not indented: an indented row
      // is always an item.
      let indented = row.label?.first == " "
      if inIndicators || (!indented && markers.indicators.contains(label)) {
        inIndicators = true
        month.ignored[.indicator, default: 0] += 1
      } else if label.isEmpty {
        if month.valuesUpToEnd(row) > 0 {
          month.problem(.unlabelledCells)
        } else {
          month.ignored[.unlabelled, default: 0] += 1
        }
      } else if !indented && WorkbookText.starts(label, with: markers.totals) {
        month.ignored[.totals, default: 0] += 1
      } else if !indented && WorkbookText.starts(label, with: markers.context) {
        month.ignored[.context, default: 0] += 1
      } else if indented {
        month.derivedCells += derived
        let rule = mapping.rule(in: sheet.month, section: section, group: group, item: label)
        let subject: TimeSubject
        switch rule {
        case .target(.ignore):
          month.ignored[.mapping, default: 0] += 1
          continue
        case .noVersion:
          // The month's version was checked above; refused, never imported, if it is not there.
          month.problem(.entryRefused)
          continue
        case .unmapped:
          unmapped.insert([
            section.map(WorkbookText.matchForm), group.map(WorkbookText.matchForm), label,
          ])
          subject = .unmapped
        case .target(.lifeOps(let category)): subject = .lifeOps(category)
        case .target(.line(let key)):
          guard let id = lines[key] else {
            // A row with values, every one after the workbook's last day, imports nothing; any
            // other row, one with no value at all included, is a problem (PR #113 round 2).
            let values = row.days.values.count(where: Self.isValue)
            if values == 0 || month.valuesUpToEnd(row) > 0 { month.problem(.unknownLine) }
            continue
          }
          subject = .line(id)
        }
        month.cells(row, subject: subject, section: section, group: group)
      } else {
        if markers.sections.contains(label) {
          section = row.label
          group = nil
          month.sectionHeaders += 1
        } else {
          group = row.label
          month.groupHeaders += 1
        }
        for _ in 0..<month.valuesUpToEnd(row) { month.problem(.headerValue) }
      }
    }
    return .read(month.finished())
  }

  /// A cell a header row or an unlabelled row may not hold: anything but text and zero.
  private static func isValue(_ cell: WorkbookCell) -> Bool {
    switch cell {
    case .text, .minutes(0): false
    case .minutes, .notWholeNumber, .noCachedValue, .otherValue: true
    }
  }

  /// One month while its rows are read: each item cell is a candidate until every row is seen,
  /// so two cells with one key can both be refused.
  private struct MonthRead {
    let month: CalendarMonth
    let until: LocalDay?
    var candidates: [(key: SourceKey?, value: Result<TimeEntry, WorkbookRowProblem>)] = []
    var problems: [WorkbookRowProblem: Int] = [:]
    var ignored: [WorkbookIgnoredRow: Int] = [:]
    var sectionHeaders = 0
    var groupHeaders = 0
    var derivedCells = 0
    var afterEnd = 0

    init(month: CalendarMonth, until: LocalDay?) {
      self.month = month
      self.until = until
    }

    mutating func problem(_ kind: WorkbookRowProblem) { problems[kind, default: 0] += 1 }

    /// The row's value cells (`isValue`) on or before the workbook's last day; those after it
    /// are counted in `afterEnd` (PR #113 round 1). A day the month lacks counts as before it.
    mutating func valuesUpToEnd(_ row: WorkbookRow) -> Int {
      var count = 0
      for (day, cell) in row.days where WorkbookRows.isValue(cell) {
        if let until, let local = LocalDay(year: month.year, month: month.month, day: day),
          local > until
        {
          afterEnd += 1
        } else {
          count += 1
        }
      }
      return count
    }

    /// The row's cells by day. A zero, a text cell and no cell give nothing and collide with
    /// nothing.
    mutating func cells(_ row: WorkbookRow, subject: TimeSubject, section: String?, group: String?)
    {
      for (day, cell) in row.days.sorted(by: { $0.key < $1.key }) {
        guard let local = LocalDay(year: month.year, month: month.month, day: day) else {
          problem(.dayNotInMonth)
          continue
        }
        // After the workbook's last day nothing is imported, whatever the cell holds.
        if let until, local > until {
          if WorkbookRows.isValue(cell) { afterEnd += 1 }
          continue
        }
        let key = SourceKey.workbook(
          day: local, section: section, group: group, item: row.label ?? "")
        let value: Result<TimeEntry, WorkbookRowProblem>
        switch cell {
        case .text, .minutes(0): continue
        case .notWholeNumber: value = .failure(.notWholeNumber)
        case .noCachedValue: value = .failure(.noCachedValue)
        case .otherValue: value = .failure(.otherValue)
        case .minutes(let minutes):
          do {
            value = .success(
              try TimeEntry.validated(
                day: local, clock: nil, minutes: minutes, subject: subject, source: .excel,
                sourceKey: key))
          } catch {
            value = .failure(Self.kind(of: error))
          }
        }
        candidates.append((key, value))
      }
    }

    /// Every refusal of `validated`, by kind; only the minutes' range and a bidi control in the
    /// item's label are reachable from a cell.
    static func kind(of problem: TimeEntryProblem) -> WorkbookRowProblem {
      switch problem {
      case .minutesOutOfRange: .minutesOutOfRange
      case .clockNotWholeMinutes, .endNotAfterStart, .minutesDisagreeWithClock, .startNotOnDay,
        .crossesMidnight, .dayNotInZone, .clockOnWorkbookEntry, .workbookKeyMissing,
        .workbookKeyOnOtherSource, .sourceKeyDayDiffers, .unmappedSubjectForSource,
        .activityMissing, .activityInvalid, .activityOnOtherSource,
        .uncategorisedLifeOpsForSource, .lifeOpsFromEstimate, .zoneWithoutIdentifier,
        .timeLogWithoutClock, .timeLogKeyMissing, .timeLogKeyOnOtherSource,
        .timeLogKeyStartDiffers:
        .entryRefused
      }
    }

    mutating func finished() -> WorkbookMonthRows {
      var seen: [SourceKey: Int] = [:]
      for candidate in candidates {
        if let key = candidate.key { seen[key, default: 0] += 1 }
      }
      var entries: [TimeEntry] = []
      for candidate in candidates {
        if let key = candidate.key, seen[key, default: 0] > 1 {
          problem(.duplicateKey)
          continue
        }
        switch candidate.value {
        case .success(let entry): entries.append(entry)
        case .failure(let kind): problem(kind)
        }
      }
      return WorkbookMonthRows(
        entries: entries, problems: problems, ignored: ignored, sectionHeaders: sectionHeaders,
        groupHeaders: groupHeaders, derivedCellsInItemRows: derivedCells, afterEnd: afterEnd)
    }
  }
}
