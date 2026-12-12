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

  @Test func itsStampsNeverChange() async {
    let workbook = DemoWorkbook()
    #expect(await workbook.stamps() == (await workbook.stamps()))
    #expect(await workbook.read() != .unavailable(.mappingInvalid))
  }
}
