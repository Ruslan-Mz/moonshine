import Foundation
import Testing

@testable import MoonShineCore

/// Row kinds, the mapping and the cells (spec X3), on an invented workbook with the owner's
/// shape: sections, a group renamed and regrouped at a version boundary, item overrides, an
/// item rule within one group, a derived row marked `ignore`, context, totals and indicator
/// rows, and an indicator zone with no section label above it.
@Suite struct WorkbookRowsTests {
  static let markers = WorkbookMarkers(
    context: "📝", totals: "TOTAL", indicators: ["SIGNALS", "⏰ Wake"],
    sections: ["🌳 CRAFT", "🏠 HOME"])
  static let june = CalendarMonth(year: 2031, month: 6)!
  static let july = CalendarMonth(year: 2031, month: 7)!

  let ids: [LineKey: LineID] = [
    "violin": LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!),
    "piano": LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000002")!),
    "reading": LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000003")!),
  ]

  static let mapping = try! WorkbookMapping.validated(
    markers: markers,
    versions: [
      WorkbookMappingVersion(
        from: CalendarMonth(year: 2031, month: 1)!,
        groups: [
          WorkbookGroupRule(group: "🎻 Music", target: .line("violin")),
          WorkbookGroupRule(group: "📚 Books", target: .line("reading")),
          WorkbookGroupRule(group: "🍳 Kitchen", section: "🏠 HOME", target: .lifeOps("cooking")),
          WorkbookGroupRule(group: "🧹 Chores", target: .lifeOps(nil)),
          WorkbookGroupRule(group: "👻 Haunt", target: .line("ghost-line")),
        ],
        items: [
          WorkbookItemRule(item: "Scales", target: .line("piano")),
          WorkbookItemRule(item: "Warm-up", group: "🎻 Music", target: .ignore),
          WorkbookItemRule(item: "24h rest", target: .ignore),
        ]),
      // July: "🎻 Music" renamed "🎼 Practice" inside the new section; "Scales" moves.
      WorkbookMappingVersion(
        from: july,
        groups: [
          WorkbookGroupRule(group: "🎼 Practice", section: "🌳 CRAFT", target: .line("violin"))
        ],
        items: [WorkbookItemRule(item: "Scales", target: .line("violin"))]),
    ])

  func row(_ number: Int, _ label: String?, _ days: [Int: WorkbookCell] = [:], derived: Int = 0)
    -> WorkbookRow
  {
    WorkbookRow(number: number, label: label, days: days, derivedCells: derived)
  }

  func entry(
    _ month: CalendarMonth, _ day: Int, _ minutes: Int, _ subject: TimeSubject,
    section: String? = nil, group: String?, item: String
  ) throws -> TimeEntry {
    let local = LocalDay(year: month.year, month: month.month, day: day)!
    return try TimeEntry.validated(
      day: local, clock: nil, minutes: minutes, subject: subject, source: .excel,
      sourceKey: SourceKey.workbook(day: local, section: section, group: group, item: item))
  }

  func read(_ months: [WorkbookMonth]) -> WorkbookImport {
    WorkbookRows.read(.read(months), mapping: Self.mapping, lines: ids)
  }

  /// The rows of the one month read, or a failed expectation.
  func rows(_ months: [WorkbookMonth]) throws -> WorkbookMonthRows {
    guard case .read(let imported, _) = read(months), imported.count == 1,
      case .read(let rows) = imported[0].outcome
    else { throw Unexpected() }
    return rows
  }

  struct Unexpected: Error {}

  /// A June sheet with one mapped group above `items`.
  func june(_ items: [WorkbookRow]) -> [WorkbookMonth] {
    [WorkbookMonth(month: Self.june, read: .success([row(1, "📚 Books")] + items))]
  }

  // MARK: The shape

  let juneRows: [WorkbookRow] = [
    WorkbookRow(number: 3, label: "🎻 Music", days: [:]),
    WorkbookRow(number: 4, label: "  Scales", days: [1: .minutes(30), 2: .minutes(0), 3: .text]),
    WorkbookRow(number: 5, label: "  Etude", days: [1: .minutes(20)]),
    WorkbookRow(number: 6, label: "  Warm-up", days: [1: .minutes(10)]),
    WorkbookRow(number: 7, label: "📚 Books", days: [:]),
    WorkbookRow(number: 8, label: "  Novel", days: [2: .minutes(45)]),
    WorkbookRow(number: 9, label: "🧪 Lab", days: [:]),
    WorkbookRow(number: 10, label: "  Probe", days: [4: .minutes(25)]),
    WorkbookRow(number: 11, label: "  24h rest", days: [:], derivedCells: 30),
    WorkbookRow(number: 12, label: "📝 a note", days: [1: .minutes(5)]),
    WorkbookRow(number: 13, label: "TOTAL", days: [1: .minutes(999)]),
    // The indicator zone starts at an indicator row, with no section label above it.
    WorkbookRow(number: 14, label: "⏰ Wake", days: [1: .minutes(420)]),
    WorkbookRow(number: 15, label: "Steps", days: [1: .minutes(8000)]),
    WorkbookRow(number: 16, label: "  Scales", days: [2: .minutes(60)]),
  ]

  let julyRows: [WorkbookRow] = [
    WorkbookRow(number: 3, label: "🌳 CRAFT", days: [1: .minutes(0)]),
    WorkbookRow(number: 4, label: "🎼 Practice", days: [:]),
    WorkbookRow(number: 5, label: "  Scales", days: [5: .minutes(40)]),
    WorkbookRow(number: 6, label: "🏠 HOME", days: [:]),
    WorkbookRow(number: 7, label: "🍳 Kitchen", days: [:]),
    WorkbookRow(number: 8, label: "  Soup", days: [6: .minutes(50)]),
    WorkbookRow(number: 9, label: "🧹 Chores", days: [2: .text]),
    WorkbookRow(number: 10, label: "  Dust", days: [7: .minutes(15)]),
    WorkbookRow(number: 11, label: "🧪 Lab", days: [:]),
    WorkbookRow(number: 12, label: "  Probe", days: [8: .minutes(5)]),
    WorkbookRow(number: 13, label: "SIGNALS", days: [:]),
    WorkbookRow(number: 14, label: "  Probe", days: [9: .minutes(5)]),
  ]

  @Test func aMonthWithoutSectionsHasGroupsOnly() throws {
    let rows = try rows([WorkbookMonth(month: Self.june, read: .success(juneRows))])
    let june = Self.june
    #expect(
      rows.entries == [
        try entry(june, 1, 30, .line(ids["piano"]!), group: "🎻 Music", item: "Scales"),
        try entry(june, 1, 20, .line(ids["violin"]!), group: "🎻 Music", item: "Etude"),
        try entry(june, 2, 45, .line(ids["reading"]!), group: "📚 Books", item: "Novel"),
        try entry(june, 4, 25, .unmapped, group: "🧪 Lab", item: "Probe"),
      ])
    #expect(rows.problems.isEmpty)
    #expect(rows.ignored == [.mapping: 2, .context: 1, .totals: 1, .indicator: 3])
    #expect(rows.sectionHeaders == 0 && rows.groupHeaders == 3)
    #expect(rows.derivedCellsInItemRows == 30)
  }

  @Test func aLaterMonthUsesItsVersionAndItsSections() throws {
    let rows = try rows([WorkbookMonth(month: Self.july, read: .success(julyRows))])
    let july = Self.july
    #expect(
      rows.entries == [
        try entry(
          july, 5, 40, .line(ids["violin"]!), section: "🌳 CRAFT", group: "🎼 Practice",
          item: "Scales"),
        try entry(
          july, 6, 50, .lifeOps("cooking"), section: "🏠 HOME", group: "🍳 Kitchen", item: "Soup"),
        try entry(july, 7, 15, .lifeOps(nil), section: "🏠 HOME", group: "🧹 Chores", item: "Dust"),
        try entry(july, 8, 5, .unmapped, section: "🏠 HOME", group: "🧪 Lab", item: "Probe"),
      ])
    #expect(rows.problems.isEmpty)
    #expect(rows.ignored == [.indicator: 2])
    #expect(rows.sectionHeaders == 2 && rows.groupHeaders == 4)
  }

  @Test func unmappedLabelsAreCountedDistinctOverTheWorkbook() {
    let both = read([
      WorkbookMonth(month: Self.june, read: .success(juneRows)),
      WorkbookMonth(month: Self.july, read: .success(julyRows)),
    ])
    guard case .read(let months, let unmapped) = both else {
      Issue.record("not read")
      return
    }
    // "Probe" under "🧪 Lab", and under "🏠 HOME" / "🧪 Lab": two labels, one each month.
    #expect(unmapped == 2)
    #expect(months.map(\.isClean) == [true, true])
  }

  // MARK: Matching

  @Test func aMarkerMatchesAcrossAVariationSelectorAndNFD() throws {
    let rows = try rows(
      june([
        row(2, "📝\u{FE0F} morning", [1: .minutes(5)]),
        row(3, "  Novel", [1: .minutes(10)]),
        row(4, "\u{23F0}\u{FE0F} Wake", [1: .minutes(400)]),
        row(5, "  Novel", [2: .minutes(10)]),
      ]))
    #expect(rows.ignored == [.context: 1, .indicator: 2])
    #expect(rows.entries.count == 1)
  }

  @Test func anNFDLabelMatchesAnNFCMarker() throws {
    let mapping = try WorkbookMapping.validated(
      markers: WorkbookMarkers(
        context: "R\u{E9}sum\u{E9}", totals: "TOTAL", indicators: ["SIGNALS"],
        sections: ["\u{C9}COLE"]),
      versions: [
        WorkbookMappingVersion(
          from: Self.june, groups: [WorkbookGroupRule(group: "Caf\u{E9}", target: .ignore)],
          items: [])
      ])
    let imported = WorkbookRows.read(
      .read([
        WorkbookMonth(
          month: Self.june,
          read: .success([
            row(2, "Re\u{301}sume\u{301} of the week", [1: .minutes(5)]),
            row(3, "E\u{301}COLE"),
            row(4, "Cafe\u{301}"),
            row(5, "  Espresso", [1: .minutes(5)]),
          ]))
      ]), mapping: mapping, lines: ids)
    guard case .read(let months, _) = imported, case .read(let rows) = months.first?.outcome
    else {
      Issue.record("not read")
      return
    }
    #expect(rows.ignored == [.context: 1, .mapping: 1])
    #expect(rows.sectionHeaders == 1 && rows.groupHeaders == 1)
  }

  // MARK: Problems

  /// The cells a header row or an unlabelled row may not hold, one kind each.
  let valueCells: [WorkbookCell] = [
    .minutes(30), .minutes(-5), .notWholeNumber, .noCachedValue, .otherValue,
  ]

  @Test func everyValueButTextAndZeroInAHeaderRowIsAProblem() throws {
    for cell in valueCells {
      let rows = try rows([
        WorkbookMonth(
          month: Self.june,
          read: .success([row(2, "📚 Books", [1: cell, 2: .minutes(0), 3: .text])]))
      ])
      #expect(rows.problems == [.headerValue: 1], "\(cell)")
    }
    let quiet = try self.rows([
      WorkbookMonth(
        month: Self.june, read: .success([row(2, "📚 Books", [2: .minutes(0), 3: .text])]))
    ])
    #expect(quiet.problems.isEmpty)
  }

  @Test func aValueInAnUnlabelledRowIsAProblem() throws {
    for cell in valueCells {
      let rows = try rows(june([row(2, nil, [1: cell, 2: .text]), row(3, "   ", [2: cell])]))
      #expect(rows.problems == [.unlabelledCells: 2], "\(cell)")
      #expect(rows.entries.isEmpty)
      #expect(rows.ignored.isEmpty, "\(cell)")
    }
  }

  @Test func anUnlabelledRowOfTextOrZerosIsIgnoredAndCounted() throws {
    // The weekday row near the top, and short notes just above the indicators.
    let rows = try rows(
      june([
        row(2, nil, [1: .text, 2: .text, 3: .text]), row(3, "  Novel", [1: .minutes(10)]),
        row(4, "  ", [1: .text, 2: .minutes(0)]), row(5, nil, derived: 3),
        row(6, "SIGNALS"),
      ]))
    #expect(rows.problems.isEmpty)
    #expect(rows.ignored == [.unlabelled: 3, .indicator: 1])
    #expect(rows.entries.count == 1)
  }

  @Test func anIndentedRowIsAnItemWhateverItsLabel() throws {
    let rows = try rows(
      june([
        row(2, "  SIGNALS", [1: .minutes(10)]), row(3, "  📝 a note", [1: .minutes(5)]),
        row(4, "  TOTAL", [1: .minutes(15)]), row(5, "  🌳 CRAFT", [1: .minutes(20)]),
        row(6, "  Novel", [2: .minutes(25)]),
      ]))
    #expect(rows.problems.isEmpty)
    #expect(rows.ignored.isEmpty)
    #expect(rows.sectionHeaders == 0 && rows.groupHeaders == 1)
    // The indented indicator label started no zone: the rows below it are still items.
    #expect(rows.entries.map(\.minutes) == [10, 5, 15, 20, 25])
  }

  @Test func aMarkerMatchesWholeCharactersWithOrWithoutFE0F() throws {
    for context in ["🧑", "🧑\u{FE0F}"] {
      let mapping = try WorkbookMapping.validated(
        markers: WorkbookMarkers(context: context, totals: "TOTAL", indicators: ["SIGNALS"]),
        versions: [WorkbookMappingVersion(from: Self.june, groups: [], items: [])])
      let imported = WorkbookRows.read(
        .read([
          WorkbookMonth(
            month: Self.june,
            read: .success([
              row(2, "🧑\u{200D}🍳 Cooking"), row(3, "🧑\u{FE0F} morning"), row(4, "🧑 evening"),
              row(5, "🧑🏽 Coach"),
            ]))
        ]), mapping: mapping, lines: ids)
      guard case .read(let months, _) = imported, case .read(let rows) = months.first?.outcome
      else {
        Issue.record("not read")
        continue
      }
      #expect(rows.ignored == [.context: 2], "\(context.unicodeScalars.count)")
      #expect(rows.groupHeaders == 2, "\(context.unicodeScalars.count)")
    }
  }

  @Test func aTargetLineTheBudgetNoteLacksImportsNothing() throws {
    let rows = try rows([
      WorkbookMonth(
        month: Self.june,
        read: .success([row(2, "👻 Haunt"), row(3, "  Boo", [1: .minutes(5), 2: .minutes(6)])]))
    ])
    #expect(rows.problems == [.unknownLine: 1])
    #expect(rows.entries.isEmpty)
  }

  @Test func twoCellsWithOneKeyImportNeither() throws {
    let rows = try rows(
      june([
        row(2, "  Novel", [1: .minutes(20), 2: .minutes(5)]), row(3, "  Novel ", [1: .minutes(30)]),
      ]))
    #expect(rows.problems == [.duplicateKey: 2])
    #expect(
      rows.entries == [
        try entry(Self.june, 2, 5, .line(ids["reading"]!), group: "📚 Books", item: "Novel")
      ])
  }

  @Test func aZeroOrTextCellCollidesWithNothing() throws {
    let rows = try rows(
      june([row(2, "  Novel", [1: .minutes(20)]), row(3, "  Novel", [1: .minutes(0), 2: .text])]))
    #expect(rows.problems.isEmpty)
    #expect(rows.entries.count == 1)
  }

  @Test func everyCellKindIsItsOwnProblem() throws {
    let rows = try rows(
      june([
        row(
          2, "  Novel",
          [
            1: .notWholeNumber, 2: .noCachedValue, 3: .otherValue, 4: .minutes(1441),
            5: .minutes(-5), 6: .minutes(1440), 7: .minutes(1),
          ])
      ]))
    #expect(
      rows.problems == [
        .notWholeNumber: 1, .noCachedValue: 1, .otherValue: 1, .minutesOutOfRange: 2,
      ])
    #expect(rows.entries.map(\.minutes) == [1440, 1])
  }

  @Test func aDayTheMonthLacksIsAProblem() throws {
    let rows = try rows(
      june([row(2, "  Novel", [0: .minutes(5), 31: .minutes(5), 30: .minutes(5)])]))
    #expect(rows.problems == [.dayNotInMonth: 2])
    #expect(rows.entries.count == 1)
  }

  @Test func aCountOutsideTheMonthsColumnsIsAProblem() throws {
    let rows = try rows(
      june([
        row(2, "  Novel", derived: -1), row(3, "  Essay", derived: Int.max),
        row(4, "  Poem", derived: 32), row(5, "  Letter", derived: 31),
      ]))
    #expect(rows.problems == [.countOutOfRange: 3])
    #expect(rows.derivedCellsInItemRows == 31)
  }

  @Test func twoCellsOfOneKeyCollideWhenEitherWouldGiveAProblem() throws {
    let rows = try rows(
      june([row(2, "  Novel", [1: .minutes(20)]), row(3, "  Novel ", [1: .notWholeNumber])]))
    #expect(rows.problems == [.duplicateKey: 2])
    #expect(rows.entries.isEmpty)
  }

  // MARK: Kinds and scope

  @Test func anUnlabelledRowInTheIndicatorZoneIsAnIndicatorRow() throws {
    let rows = try rows(
      june([
        row(2, "  Novel", [1: .minutes(10)]), row(3, "SIGNALS"),
        row(4, "Steps", [1: .minutes(8000)]), row(5, nil, [1: .minutes(30)]),
      ]))
    #expect(rows.problems.isEmpty)
    #expect(rows.ignored == [.indicator: 3])
  }

  @Test func aTotalsRowIsMatchedByItsPrefix() throws {
    let rows = try rows(june([row(2, "TOTAL of the day", [1: .minutes(600)])]))
    #expect(rows.problems.isEmpty)
    #expect(rows.ignored == [.totals: 1])
    #expect(rows.groupHeaders == 1)
  }

  @Test func anItemDirectlyBelowASectionHasNoGroup() throws {
    let rows = try rows([
      WorkbookMonth(
        month: Self.july,
        read: .success([
          row(3, "🌳 CRAFT"), row(4, "🎼 Practice"), row(5, "  Scales", [5: .minutes(40)]),
          row(6, "🏠 HOME"), row(7, "  Novel", [6: .minutes(10)]),
        ]))
    ])
    #expect(
      rows.entries.last
        == (try entry(Self.july, 6, 10, .unmapped, section: "🏠 HOME", group: nil, item: "Novel")))
  }

  @Test func oneUnmappedLabelInManyCellsAndMonthsCountsOnce() {
    let probe = [row(2, "🧪 Lab"), row(3, "  Probe", [1: .minutes(5), 2: .minutes(6)])]
    let imported = read([
      WorkbookMonth(month: Self.june, read: .success(probe)),
      WorkbookMonth(month: Self.july, read: .success(probe)),
    ])
    guard case .read(let months, let unmapped) = imported else {
      Issue.record("not read")
      return
    }
    #expect(unmapped == 1)
    #expect(months.map(\.isClean) == [true, true])
  }

  @Test func everyProblemKindLeavesTheMonthNotClean() {
    let cases: [(WorkbookRowProblem, [WorkbookRow])] = [
      (.headerValue, [row(2, "📚 Books", [1: .noCachedValue])]),
      (.unlabelledCells, [row(2, nil, [1: .otherValue])]),
      (.unknownLine, [row(2, "👻 Haunt"), row(3, "  Boo", [1: .minutes(5)])]),
      (
        .duplicateKey,
        [row(2, "📚 Books"), row(3, "  A", [1: .minutes(5)]), row(4, "  A", [1: .minutes(5)])]
      ),
      (.dayNotInMonth, [row(2, "📚 Books"), row(3, "  A", [31: .minutes(5)])]),
      (.countOutOfRange, [row(2, "📚 Books"), row(3, "  A", derived: -2)]),
      (.notWholeNumber, [row(2, "📚 Books"), row(3, "  A", [1: .notWholeNumber])]),
      (.noCachedValue, [row(2, "📚 Books"), row(3, "  A", [1: .noCachedValue])]),
      (.otherValue, [row(2, "📚 Books"), row(3, "  A", [1: .otherValue])]),
      (.minutesOutOfRange, [row(2, "📚 Books"), row(3, "  A", [1: .minutes(2000)])]),
    ]
    for (kind, rows) in cases {
      let imported = read([WorkbookMonth(month: Self.june, read: .success(rows))])
      guard case .read(let months, _) = imported, let month = months.first,
        case .read(let read) = month.outcome
      else {
        Issue.record("\(kind) not read")
        continue
      }
      #expect(read.problems[kind] != nil, "\(kind)")
      #expect(!month.isClean, "\(kind)")
    }
  }

  // MARK: Not read

  @Test func whatWasNotReadPassesThrough() {
    #expect(
      WorkbookRows.read(.notRead(.fileTooLarge), mapping: Self.mapping, lines: ids)
        == .notRead(.fileTooLarge))
    let imported = read([WorkbookMonth(month: Self.june, read: .failure(.monthMismatch))])
    #expect(
      imported
        == .read(
          months: [WorkbookMonthImport(month: Self.june, outcome: .notRead(.monthMismatch))],
          unmappedLabels: 0))
    if case .read(let months, _) = imported { #expect(months.map(\.isClean) == [false]) }
  }

  @Test func aMonthBeforeTheFirstVersionIsNotImported() {
    let december = CalendarMonth(year: 2030, month: 12)!
    let imported = read([
      WorkbookMonth(
        month: december, read: .success([row(2, "📚 Books"), row(3, "  Novel", [1: .minutes(5)])]))
    ])
    #expect(
      imported
        == .read(
          months: [WorkbookMonthImport(month: december, outcome: .noMappingVersion)],
          unmappedLabels: 0))
  }

  @Test func aMonthListedTwiceIsNotAWorkbook() {
    let month = WorkbookMonth(month: Self.june, read: .success([]))
    #expect(read([month, month]) == .notRead(.workbookInvalid))
  }

  /// Plan test 15 (spec AT, owner 2026-12-21): after `until` nothing is imported, and the cells
  /// are counted, not problems.
  @Test func nothingAfterTheWorkbooksLastDayIsImported() throws {
    let mapping = try WorkbookMapping.validated(
      markers: Self.markers, versions: Self.mapping.versions,
      until: LocalDay(year: 2031, month: 6, day: 15))
    let month = WorkbookMonth(
      month: Self.june,
      read: .success([
        row(1, "🎻 Music"),
        row(2, "  Etudes", [15: .minutes(30), 16: .minutes(20), 20: .otherValue, 21: .text]),
      ]))
    let imported = WorkbookRows.read(.read([month]), mapping: mapping, lines: ids)
    guard case .read(let months, _) = imported, case .read(let rows) = months[0].outcome
    else { throw Unexpected() }
    #expect(rows.entries.map(\.day) == [LocalDay(year: 2031, month: 6, day: 15)!])
    #expect(rows.afterEnd == 2)
    #expect(rows.problems.isEmpty)
  }

  /// PR #113 round 2: values on or before `until` stay problems in a header, an unlabelled row
  /// and a line-less item, and a line-less item with no value at all is still `unknownLine`.
  @Test func valuesUpToTheWorkbooksLastDayStayProblems() throws {
    let mapping = try WorkbookMapping.validated(
      markers: Self.markers, versions: Self.mapping.versions,
      until: LocalDay(year: 2031, month: 6, day: 15))
    let month = WorkbookMonth(
      month: Self.june,
      read: .success([
        row(1, "🎻 Music", [15: .minutes(5)]),
        row(2, nil, [3: .minutes(10)]),
        row(3, "👻 Haunt", [:]),
        row(4, "  Wail", [15: .minutes(15), 20: .minutes(5)]),
        row(5, "  Moan", [2: .text, 4: .minutes(0)]),
      ]))
    let imported = WorkbookRows.read(.read([month]), mapping: mapping, lines: ids)
    guard case .read(let months, _) = imported, case .read(let rows) = months[0].outcome
    else { throw Unexpected() }
    #expect(rows.problems == [.headerValue: 1, .unlabelledCells: 1, .unknownLine: 2])
  }

  /// PR #113 round 1: after `until`, a header's or an unlabelled row's value is no problem
  /// either, nor is an item whose line is gone when all its values are after it.
  @Test func noRowAfterTheWorkbooksLastDayMakesTheMonthNotClean() throws {
    let mapping = try WorkbookMapping.validated(
      markers: Self.markers, versions: Self.mapping.versions,
      until: LocalDay(year: 2031, month: 6, day: 15))
    let month = WorkbookMonth(
      month: Self.june,
      read: .success([
        row(1, "🎻 Music", [20: .minutes(5)]),
        row(2, "  Etudes", [3: .minutes(10)]),
        row(3, nil, [25: .minutes(10)]),
        row(4, "👻 Haunt", [:]),
        row(5, "  Wail", [16: .minutes(15)]),
      ]))
    let imported = WorkbookRows.read(.read([month]), mapping: mapping, lines: ids)
    guard case .read(let months, _) = imported, case .read(let rows) = months[0].outcome
    else { throw Unexpected() }
    #expect(rows.problems.isEmpty)
    #expect(rows.afterEnd == 3)
    #expect(rows.entries.count == 1)
  }
}
