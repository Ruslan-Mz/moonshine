import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// R1-Yb (`design/screens/year-review.md` § 2 and § Inspector): a month cell's detail, the last
/// ended quarter of the year shown, and the Avg / week columns, checked against
/// `design/demo-data.md` § Year review on an invented workbook built here, and on Demo's own
/// (R1-Yd). Invented data only.
@Suite struct PeriodHoursDetailTests {
  typealias W = TestWorld
  typealias Days = PeriodHoursTests

  func entry(
    _ subject: TimeSubject, _ m: Int, _ d: Int, _ minutes: Int, source: TimeEntrySource = .excel,
    group: String? = nil, item: String = "Item", year: Int = 2026
  ) throws -> TimeEntry {
    let day = try Days.day(m, d, year)
    return try TimeEntry.validated(
      day: day, clock: nil, minutes: minutes, subject: subject, source: source,
      sourceKey: source == .excel
        ? SourceKey.workbook(day: day, section: nil, group: group, item: item) : nil)
  }

  func year(
    _ entries: [TimeEntry], lines: [Line], today: LocalDay? = nil
  ) throws -> PeriodHours {
    let today = try today ?? Days.day(12, 27)
    return PeriodHours(
      columns: Days.months(), entries: entries, lines: lines,
      readDays: try Days.day(1, 1, 2025)...today, today: today)
  }

  /// `demo-data.md:327`: 🤖 AI/ML · November = Eval toolkit 104:30 + Paper reading 30:00 =
  /// 134:30, by workbook group, most minutes first, and nothing from another month (A4).
  @Test func aMonthCellListsItsOwnMonthsItems() throws {
    var world = W()
    let ai = world.line("ai")
    // An entry holds one day, at most 1440 minutes: 104:30 = 6270 over five days.
    let toolkit = try [1_440, 1_440, 1_440, 1_440, 510].enumerated().map { offset, minutes in
      try entry(.line(ai.id), 11, 2 + offset, minutes, group: "AI/ML", item: "Eval toolkit")
    }
    let entries =
      toolkit + [
        try entry(.line(ai.id), 11, 20, 600, group: "AI/ML", item: "Paper reading"),
        try entry(.line(ai.id), 11, 30, 1_200, group: "AI/ML", item: "Paper reading"),
        try entry(.line(ai.id), 10, 31, 999, group: "AI/ML", item: "Eval toolkit"),
        try entry(.line(ai.id), 12, 1, 77, group: "AI/ML", item: "Benchmarks"),
      ]
    let hours = try year(entries, lines: world.workspace.lines)
    let detail = try #require(hours.detail(.line(ai), column: 10))
    #expect(detail.workbook == 8_070)
    #expect(detail.native == nil)
    #expect(detail.groups.map(\.group) == ["AI/ML"])
    #expect(
      detail.groups.first?.items == [
        TimeWeek.Item(name: "Eval toolkit", minutes: 6_270),
        TimeWeek.Item(name: "Paper reading", minutes: 1_800),
      ])
    // The detail and the cell agree.
    let row = hours.lineGroups.flatMap(\.rows).first { $0.kind == .line(ai) }
    #expect(row?.columns[10] == 8_070)
    // A month without its minutes has no detail, and a column out of range none either.
    #expect(hours.detail(.line(ai), column: 5) == nil)
    #expect(hours.detail(.line(ai), column: 12) == nil)
    #expect(hours.detail(.line(ai), column: -1) == nil)
  }

  /// A day with both sides: the cell counts the native minutes, and the detail names both
  /// sides, so its items never pass for the cell (critic A7).
  @Test func aMonthWithBothSidesNamesBoth() throws {
    var world = W()
    let ai = world.line("ai")
    let entries = [
      try entry(.line(ai.id), 6, 3, 90, group: "AI/ML", item: "Eval toolkit"),
      try entry(.line(ai.id), 6, 3, 60, source: .manual),
      try entry(.line(ai.id), 6, 4, 30, group: "AI/ML", item: "Eval toolkit"),
    ]
    let hours = try year(entries, lines: world.workspace.lines)
    let row = hours.lineGroups.flatMap(\.rows).first { $0.kind == .line(ai) }
    #expect(row?.columns[5] == 90)
    let detail = try #require(hours.detail(.line(ai), column: 5))
    #expect(detail.native == 60)
    #expect(detail.workbook == 120)
    // A month is no day's pair: the two-sources mark is a day's only (PR #97 round 1).
    #expect(detail.twoSources == false)
  }

  /// Life ops and Not mapped have details too, each with its own minutes only.
  @Test func lifeOpsAndNotMappedHaveDetails() throws {
    var world = W()
    let ai = world.line("ai")
    let entries = [
      try entry(.lifeOps("sleep"), 5, 5, 420, group: "Daily", item: "Sleep"),
      try entry(.unmapped, 5, 6, 30, group: "Hobby", item: "Woodwork"),
      try entry(.line(ai.id), 5, 6, 45, group: "AI/ML", item: "Eval toolkit"),
    ]
    let hours = try year(entries, lines: world.workspace.lines)
    #expect(hours.detail(.lifeOps("sleep"), column: 4)?.workbook == 420)
    #expect(hours.detail(.notMapped, column: 4)?.groups.first?.items.first?.name == "Woodwork")
    #expect(hours.detail(.notMapped, column: 4)?.workbook == 30)
  }

  /// The last ended quarter is the shown year's own (A2): a past year → Q4; the current year
  /// in February → none; on 27 Dec → Q3; in January the year before shows its Q4.
  @Test func theLastEndedQuarterIsTheShownYears() throws {
    #expect(
      ReviewPeriod.lastEndedQuarter(of: 2025, today: try Days.day(12, 27))
        == .quarter(year: 2025, quarter: 4))
    #expect(ReviewPeriod.lastEndedQuarter(of: 2026, today: try Days.day(2, 10)) == nil)
    #expect(
      ReviewPeriod.lastEndedQuarter(of: 2026, today: try Days.day(12, 27))
        == .quarter(year: 2026, quarter: 3))
    #expect(
      ReviewPeriod.lastEndedQuarter(of: 2026, today: try Days.day(1, 10, 2027))
        == .quarter(year: 2026, quarter: 4))
    #expect(ReviewPeriod.lastEndedQuarter(of: 2027, today: try Days.day(1, 10, 2027)) == nil)
    // The quarter's last day is not yet over: it has not ended.
    #expect(
      ReviewPeriod.lastEndedQuarter(of: 2026, today: try Days.day(9, 30))
        == .quarter(year: 2026, quarter: 2))
    #expect(
      ReviewPeriod.lastEndedQuarter(of: 2026, today: try Days.day(10, 1))
        == .quarter(year: 2026, quarter: 3))
    // A future year has none.
    #expect(ReviewPeriod.lastEndedQuarter(of: 2028, today: try Days.day(10, 1)) == nil)
  }

  /// A quarter with no data day has no average, never 0 (A3); the rule is O7's first data day,
  /// any shown hour, so a native entry before the workbook starts counts (A4).
  @Test func aQuarterAverageNeedsDataDays() throws {
    var world = W()
    let ai = world.line("ai")
    let q3 = try Days.day(7, 1)...Days.day(9, 30)
    let late = try year(
      [try entry(.line(ai.id), 10, 4, 600)], lines: world.workspace.lines)
    let row = late.lineGroups.flatMap(\.rows).first { $0.kind == .line(ai) }
    #expect(late.dataDays(in: q3) == 0)
    #expect(late.perWeek(row?.columns ?? [], in: q3) == nil)
    let native = try year(
      [
        try entry(.line(ai.id), 6, 20, 60, source: .manual),
        try entry(.line(ai.id), 7, 10, 920),
      ], lines: world.workspace.lines)
    let nativeRow = native.lineGroups.flatMap(\.rows).first { $0.kind == .line(ai) }
    // 92 days from 1 Jul, since hours start 20 Jun: 920 × 7 ÷ 92 = 70.
    #expect(native.perWeek(nativeRow?.columns ?? [], in: q3) == 70)
  }

  /// `design/demo-data.md:276-318` on an invented workbook: each item's month total from the
  /// month's first day with data (May's from the 4th), today Sun 27 Dec. Year = sum of the
  /// months; Avg / week from 4 May over 238 days; Avg / week Q3 over 92 days (acceptance item 1).
  @Test func theDemoYearTablesFiguresHold() throws {
    var world = W()
    let keys = [
      "core", "calisthenics", "ai", "research", "violin", "italian", "japanese", "math",
      "family", "piano", "calligraphy",
    ]
    var line: [String: Line] = [:]
    for key in keys { line[key] = world.line(LineKey(stringLiteral: key)) }
    func minutes(_ text: String) -> Int {
      guard text != "·" else { return 0 }
      let parts = text.split(separator: ":").compactMap { Int($0) }
      return parts[0] * 60 + parts[1]
    }
    // Item, subject, May … Dec, as `demo-data.md` § Workbook items by month.
    let table: [(String, TimeSubject, [String])] = [
      (
        "Core practice", .line(line["core"]!.id),
        ["48:45", "56:05", "55:40", "51:45", "57:45", "60:50", "59:55", "50:30"]
      ),
      (
        "Calisthenics", .line(line["calisthenics"]!.id),
        ["16:00", "19:55", "21:35", "15:40", "19:00", "20:35", "20:55", "16:15"]
      ),
      (
        "Eval toolkit", .line(line["ai"]!.id),
        ["81:35", "95:00", "102:05", "58:55", "99:45", "106:00", "104:30", "72:40"]
      ),
      (
        "Paper reading", .line(line["ai"]!.id),
        ["30:50", "28:30", "27:55", "21:40", "30:00", "32:35", "30:00", "21:35"]
      ),
      (
        "Drift paper", .line(line["research"]!.id),
        ["26:10", "31:30", "36:10", "27:10", "38:30", "41:35", "36:45", "28:20"]
      ),
      (
        "Violin", .line(line["violin"]!.id),
        ["16:20", "18:20", "18:05", "11:25", "12:35", "18:05", "18:55", "15:00"]
      ),
      (
        "Violin lesson", .line(line["violin"]!.id),
        ["4:00", "4:00", "3:00", "·", "4:00", "5:00", "4:00", "3:00"]
      ),
      ("Piano", .line(line["piano"]!.id), ["3:30", "3:00", "2:30", "3:00", "0:30", "·", "·", "·"]),
      (
        "Calligraphy", .line(line["calligraphy"]!.id),
        ["2:30", "2:00", "1:00", "·", "·", "·", "·", "·"]
      ),
      (
        "Italian", .line(line["italian"]!.id),
        ["9:20", "9:00", "8:00", "7:00", "0:40", "·", "·", "·"]
      ),
      ("Kana", .line(line["japanese"]!.id), ["2:00", "1:30", "·", "·", "·", "·", "·", "·"]),
      (
        "Math", .line(line["math"]!.id),
        ["12:35", "15:00", "14:45", "10:50", "15:45", "17:05", "15:00", "11:30"]
      ),
      (
        "Family", .line(line["family"]!.id),
        ["44:20", "49:50", "56:25", "63:50", "45:10", "46:40", "47:30", "51:20"]
      ),
      (
        "Sleep", .lifeOps("sleep"),
        ["196:00", "207:55", "221:20", "225:40", "207:55", "217:00", "210:00", "194:40"]
      ),
      (
        "Food", .lifeOps("food"),
        ["36:25", "39:00", "42:20", "44:20", "39:00", "40:20", "38:15", "37:55"]
      ),
      (
        "Cooking", .lifeOps("cooking"),
        ["15:25", "15:40", "17:05", "18:45", "16:30", "17:05", "16:50", "17:05"]
      ),
      (
        "Hygiene", .lifeOps("hygiene"),
        ["8:25", "9:00", "9:20", "9:20", "9:00", "9:20", "9:00", "8:05"]
      ),
      (
        "House", .lifeOps("house"),
        ["7:10", "6:20", "5:45", "8:40", "7:00", "7:55", "6:20", "8:10"]
      ),
      (
        "Transport", .lifeOps("transport"),
        ["24:15", "26:00", "25:30", "16:05", "27:20", "28:15", "26:00", "19:55"]
      ),
      (
        "Inbox", .lifeOps("inbox"),
        ["6:30", "7:00", "6:30", "5:05", "7:40", "7:15", "7:00", "5:40"]
      ),
      ("Woodwork", .unmapped, ["·", "2:00", "3:00", "4:00", "0:30", "·", "1:30", "1:00"]),
    ]
    var entries: [TimeEntry] = []
    // Each month's total from its first day with data (4 May, then the 1st), at most a day's
    // 1440 minutes per entry.
    for (item, subject, months) in table {
      for (offset, text) in months.enumerated() {
        var left = minutes(text)
        var day = offset == 0 ? 4 : 1
        while left > 0 {
          let part = min(left, 1_440)
          entries.append(try entry(subject, offset + 5, day, part, item: item))
          left -= part
          day += 1
        }
      }
    }
    try expectTheYearTable(entries, line: line, lines: world.workspace.lines)
  }

  /// R1-Yd: Demo's own May–December workbook, read as the import reads it, gives the same 27 Dec
  /// figures (`design/demo-data.md:302-318`).
  @Test func demosOwnWorkbookGivesTheYearTable() throws {
    var world = W()
    let keys = [
      "core", "calisthenics", "ai", "research", "violin", "italian", "japanese", "math",
      "family", "piano", "calligraphy",
    ]
    var line: [String: Line] = [:]
    for key in keys { line[key] = world.line(LineKey(stringLiteral: key)) }
    let mapping = try #require(DemoWorkbook.mapping)
    let ids = Dictionary(
      uniqueKeysWithValues: line.map { (LineKey(stringLiteral: $0.key), $0.value.id) })
    guard
      case .read(let months, _) = WorkbookRows.read(
        DemoWorkbook.snapshot, mapping: mapping, lines: ids)
    else {
      Issue.record("the Demo workbook was not read")
      return
    }
    let entries = months.flatMap { month -> [TimeEntry] in
      if case .read(let rows) = month.outcome { rows.entries } else { [] }
    }
    try expectTheYearTable(entries, line: line, lines: world.workspace.lines)
  }

  /// The figures of `design/demo-data.md:302-318` at Sun 27 Dec 2026.
  func expectTheYearTable(
    _ entries: [TimeEntry], line: [String: Line], lines lineList: [Line]
  ) throws {
    let hours = try year(entries, lines: lineList)
    #expect(hours.firstDataDay == (try Days.day(5, 4)))
    let wholeYear = try Days.day(1, 1)...Days.day(12, 31)
    let q3 = try #require(ReviewPeriod.lastEndedQuarter(of: 2026, today: hours.today)?.days)
    #expect(hours.dataDays(in: wholeYear) == 238)
    #expect(hours.dataDays(in: q3) == 92)
    func figures(_ columns: [Int?], _ total: Int?) -> [String] {
      let average = PeriodHours.perWeek(total, days: hours.dataDays(in: wholeYear))
      return [total, average, hours.perWeek(columns, in: q3)].map { value in
        value.map { String(format: "%d:%02d", $0 / 60, $0 % 60) } ?? "—"
      }
    }
    // `demo-data.md:302-318`: Year, Avg / week from 4 May, Avg / week Q3.
    let expected: [String: [String]] = [
      "core": ["441:15", "12:59", "12:34"], "calisthenics": ["149:55", "4:25", "4:17"],
      "ai": ["943:35", "27:45", "25:54"], "research": ["266:10", "7:50", "7:45"],
      "violin": ["155:45", "4:35", "3:44"], "italian": ["34:00", "1:00", "1:12"],
      "japanese": ["3:30", "0:06", "—"], "math": ["112:30", "3:19", "3:09"],
      "family": ["405:05", "11:55", "12:35"], "piano": ["12:30", "0:22", "0:27"],
      "calligraphy": ["5:30", "0:10", "0:05"],
    ]
    for (key, figuresExpected) in expected {
      let row = try #require(
        hours.lineGroups.flatMap(\.rows).first { $0.kind == .line(line[key]!) })
      #expect(figures(row.columns, row.total) == figuresExpected, "\(key)")
    }
    let lines = try #require(hours.lines)
    let lifeOps = try #require(hours.lifeOpsTotal)
    let notMapped = try #require(hours.notMapped)
    let tracked = try #require(hours.tracked)
    #expect(figures(lines.columns, lines.total) == ["2529:45", "74:24", "71:41"])
    #expect(figures(lifeOps.columns, lifeOps.total) == ["2507:20", "73:45", "73:49"])
    #expect(figures(notMapped.columns, notMapped.total) == ["12:00", "0:21", "0:34"])
    #expect(figures(tracked.columns, tracked.total) == ["5049:05", "148:30", "146:04"])
    // Q3 hours as the quarterly review will show them (`demo-data.md:302-314`).
    let violin = try #require(
      hours.lineGroups.flatMap(\.rows).first { $0.kind == .line(line["violin"]!) })
    // Split for CI's Swift 6.3, which cannot type-check it as one expression in time.
    let q3Months: [Int?] = Array(violin.columns[6...8])
    let q3Minutes: Int = q3Months.compactMap { $0 }.reduce(0, +)
    #expect(q3Minutes == 2_945)
  }
}
