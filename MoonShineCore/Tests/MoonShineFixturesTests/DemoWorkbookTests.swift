import Foundation
import MoonShineCore
import Testing

@testable import MoonShineFixtures

/// X5 and R1-Yd: Demo's invented workbook gives `design/demo-data.md` § Draft-5's Week 40 numbers
/// and § Year review's May–December months.
@Suite struct DemoWorkbookTests {
  static let keys: [LineKey] = [
    "core", "calisthenics", "ai", "research", "violin", "piano", "calligraphy", "italian",
    "japanese", "math", "family",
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
    // May to December, one sheet each.
    #expect(months.filter(\.isClean).count == 8)
    return months.flatMap { month -> [TimeEntry] in
      if case .read(let rows) = month.outcome { rows.entries } else { [] }
    }
  }

  static let week40 = TimeWeek.days(
    of: ISOWeek(year: 2026, week: 40), calendar: DemoVault.calendar)
  /// Demo's clock is Thu 1 Oct: the Draft-5 table's days, Monday to Thursday.
  static let soFar = Array(week40.prefix(4))

  func week(_ entries: [TimeEntry]) -> TimeWeek {
    TimeWeek(
      days: Self.week40, entries: entries.filter { Self.soFar.contains($0.day) }, lines: [])
  }

  static func day(_ month: Int, _ day: Int) throws -> LocalDay {
    try #require(LocalDay(year: 2026, month: month, day: day))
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
    let entries = try entries().filter { Self.soFar.contains($0.day) }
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
    var read: [String: [Int]] = [:]
    for entry in try entries() {
      guard let index = Self.soFar.firstIndex(of: entry.day) else { continue }
      let item = try #require(entry.sourceKey?.item)
      read[item, default: [0, 0, 0, 0]][index] += entry.minutes
    }
    #expect(read == table)
  }

  /// R1-Yd: every item's month totals, May to December, as `design/demo-data.md` § Year review's
  /// "Workbook items by month" writes them (`h:mm`; `·` none).
  @Test func everyItemsMonthsFollowTheYearTable() throws {
    let table: [String: String] = [
      "Core practice": "48:45 56:05 55:40 51:45 57:45 60:50 59:55 50:30",
      "Calisthenics": "16:00 19:55 21:35 15:40 19:00 20:35 20:55 16:15",
      "Eval toolkit": "81:35 95:00 102:05 58:55 99:45 106:00 104:30 72:40",
      "Paper reading": "30:50 28:30 27:55 21:40 30:00 32:35 30:00 21:35",
      "Drift paper": "26:10 31:30 36:10 27:10 38:30 41:35 36:45 28:20",
      "Violin": "16:20 18:20 18:05 11:25 12:35 18:05 18:55 15:00",
      "Violin lesson": "4:00 4:00 3:00 · 4:00 5:00 4:00 3:00",
      "Piano": "3:30 3:00 2:30 3:00 0:30 · · ·",
      "Calligraphy": "2:30 2:00 1:00 · · · · ·",
      "Italian": "9:20 9:00 8:00 7:00 0:40 · · ·",
      "Kana": "2:00 1:30 · · · · · ·",
      "Math": "12:35 15:00 14:45 10:50 15:45 17:05 15:00 11:30",
      "Family": "44:20 49:50 56:25 63:50 45:10 46:40 47:30 51:20",
      "Sleep": "196:00 207:55 221:20 225:40 207:55 217:00 210:00 194:40",
      "Food": "36:25 39:00 42:20 44:20 39:00 40:20 38:15 37:55",
      "Cooking": "15:25 15:40 17:05 18:45 16:30 17:05 16:50 17:05",
      "Hygiene": "8:25 9:00 9:20 9:20 9:00 9:20 9:00 8:05",
      "House": "7:10 6:20 5:45 8:40 7:00 7:55 6:20 8:10",
      "Transport": "24:15 26:00 25:30 16:05 27:20 28:15 26:00 19:55",
      "Inbox": "6:30 7:00 6:30 5:05 7:40 7:15 7:00 5:40",
      "Woodwork": "· 2:00 3:00 4:00 0:30 · 1:30 1:00",
    ]
    func minutes(_ text: String) -> [Int] {
      text.split(separator: " ").map { word in
        let parts = word.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : 0
      }
    }
    var read: [String: [Int]] = [:]
    for entry in try entries() {
      let item = try #require(entry.sourceKey?.item)
      try #require((5...12).contains(entry.day.month) && entry.day.year == 2026)
      read[item, default: Array(repeating: 0, count: 8)][entry.day.month - 5] += entry.minutes
    }
    #expect(read == table.mapValues(minutes))
    // The table's Tracked row: 5049:05.
    #expect(read.values.joined().reduce(0, +) == 302_945)
  }

  /// R1-Yd: the days the hours go on keep the Demo facts of 1 Oct as `design/demo-data.md` writes
  /// them. Nothing before Mon 4 May or after Sun 27 Dec; no item's day empty and no day's total, every item together, over 1440 minutes; 🇯🇵 Kana's
  /// last day 30 Jun (`quiet for 93 days`); ✒️ Calligraphy's 14 Jul; 🇮🇹 and 🎹 September on 1–2
  /// Sep, so the 2 Sep completion stays their last activity.
  @Test func theDaysKeepTheDemoFacts() throws {
    let entries = try entries()
    var perDay: [String: [LocalDay: Int]] = [:]
    for entry in entries {
      let item = try #require(entry.sourceKey?.item)
      perDay[item, default: [:]][entry.day, default: 0] += entry.minutes
    }
    let days = entries.map(\.day)
    #expect(days.min() == (try Self.day(5, 4)))
    #expect(days.max() == (try Self.day(12, 27)))
    #expect(perDay.values.allSatisfy { $0.values.allSatisfy { $0 >= 1 } })
    let dayTotals = Dictionary(entries.map { ($0.day, $0.minutes) }, uniquingKeysWith: +)
    #expect(dayTotals.values.allSatisfy { (1...1_440).contains($0) })
    #expect(perDay["Kana"]?.keys.max() == (try Self.day(6, 30)))
    #expect(perDay["Calligraphy"]?.keys.max() == (try Self.day(7, 14)))
    #expect(perDay["Italian"]?.keys.max() == (try Self.day(9, 2)))
    #expect(perDay["Piano"]?.keys.max() == (try Self.day(9, 2)))
  }

  @Test func itsStampsNeverChange() async {
    let workbook = DemoWorkbook()
    #expect(await workbook.stamps() == (await workbook.stamps()))
    #expect(await workbook.read() != .unavailable(.mappingInvalid))
  }
}
