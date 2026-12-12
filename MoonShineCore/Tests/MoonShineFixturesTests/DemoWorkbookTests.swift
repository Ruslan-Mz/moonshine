import Foundation
import MoonShineCore
import Testing

@testable import MoonShineFixtures

/// X5: Demo's invented workbook gives `design/demo-data.md` § Draft-5's Week 40 numbers.
@Suite struct DemoWorkbookTests {
  static let keys: [LineKey] = [
    "core", "calisthenics", "ai", "research", "violin", "math", "family",
  ]
  let lines = Dictionary(uniqueKeysWithValues: keys.map { ($0, LineID.generate()) })

  func entries() throws -> [TimeEntry] {
    let mapping = try #require(DemoWorkbook.mapping)
    let read = WorkbookRows.read(DemoWorkbook.snapshot, mapping: mapping, lines: lines)
    guard case .read(let months, let unmapped) = read else {
      Issue.record("the Demo workbook was not read")
      return []
    }
    #expect(unmapped == 1)
    let clean = months.filter(\.isClean).count
    #expect(clean == 2)
    return months.flatMap { month -> [TimeEntry] in
      if case .read(let rows) = month.outcome { rows.entries } else { [] }
    }
  }

  func week(_ entries: [TimeEntry]) -> TimeWeek {
    TimeWeek(
      days: TimeWeek.days(
        of: ISOWeek(year: 2026, week: 40), calendar: DemoVault.calendar),
      entries: entries, lines: [])
  }

  @Test func everyRowReadsCleanAndTrackedFollowsTheDemoTable() throws {
    let week = week(try entries())
    // demo-data.md: 1385 · 1385 · 1390 · 1285, and Woodwork's 30 min on Tuesday.
    #expect(week.tracked == [1385, 1415, 1390, 1285, nil, nil, nil])
    #expect(week.trackedWeek == 5475)
    #expect(week.notMapped?.week == 30)
    #expect(week.clockWeek == nil)
    #expect(week.lifeOps.count == 7)
  }

  @Test func theLinesWeeksFollowTheDemoTable() throws {
    let entries = try entries()
    func minutes(_ key: LineKey) -> Int {
      entries.filter { $0.subject == .line(lines[key]!) }.map(\.minutes).reduce(0, +)
    }
    // 🤖 21 h 40 min, 🔬 7 h 59 min, 🧘 6 h 55 min, 👨‍👩‍👧 6 h 10 min.
    #expect(minutes("ai") == 1300)
    #expect(minutes("research") == 479)
    #expect(minutes("core") == 415)
    #expect(minutes("family") == 370)
  }

  /// Every row's four days, against `design/demo-data.md` § Week 40 so far and § Demo's workbook
  /// (PR #97 round 1): a swap of two rows on one day fails here.
  @Test func everyRowsDaysFollowTheDemoTable() throws {
    let table: [String: [Int]] = [
      "Core practice": [120, 95, 120, 80], "Calisthenics": [60, 30, 45, 15],
      "Eval toolkit": [250, 245, 250, 225], "Paper reading": [90, 120, 60, 60],
      "Drift paper": [90, 120, 150, 119], "Violin": [35, 20, 40, 80], "Math": [45, 0, 30, 15],
      "Family": [60, 140, 60, 110], "Sleep": [420, 400, 410, 400], "Food": [80, 85, 80, 65],
      "Cooking": [35, 30, 40, 30], "Hygiene": [20, 20, 20, 10], "House": [15, 0, 30, 0],
      "Transport": [50, 60, 45, 65], "Inbox": [15, 20, 10, 11], "Woodwork": [0, 30, 0, 0],
    ]
    let days = TimeWeek.days(of: ISOWeek(year: 2026, week: 40), calendar: DemoVault.calendar)
    var read: [String: [Int]] = [:]
    for entry in try entries() {
      let item = try #require(entry.sourceKey?.item)
      let index = try #require(days.firstIndex(of: entry.day))
      read[item, default: [0, 0, 0, 0]][index] += entry.minutes
    }
    #expect(read == table)
  }

  @Test func itsStampsNeverChange() async {
    let workbook = DemoWorkbook()
    #expect(await workbook.stamps() == (await workbook.stamps()))
    #expect(await workbook.read() != .unavailable(.mappingInvalid))
  }
}
