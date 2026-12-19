import MoonShineCore

/// Demo's hours workbook (X5, R1-Yd): an invented sheet for each month of May–December 2026,
/// whose rows carry `design/demo-data.md` § Year review's month totals and § Draft-5's "Week 40 so
/// far" days, and its mapping. Synthetic data. A workbook holds no clock times, so Demo shows no
/// clock totals and no two-sources cell until TM1 writes timer entries (owner, 2026-12-12).
public struct DemoWorkbook: TimeSource {
  public init() {}

  /// Never changes, so the import reads the sheets once.
  public func stamps() async -> WorkbookStamps {
    let stamp = FileStamp(modifiedNanoseconds: 1, size: 1, inode: 1)
    return WorkbookStamps(workbook: stamp, mapping: stamp)
  }

  public func read() async -> WorkbookInput {
    guard let mapping = Self.mapping else { return .unavailable(.mappingInvalid) }
    return .read(mapping: mapping, snapshot: Self.snapshot)
  }

  private struct Item {
    let label: String
    /// Nil: no rule names it.
    let target: WorkbookTarget?
    /// Minutes, May to December.
    let months: [Int]
    /// Minutes on week 40's Monday to Thursday (28 Sep – 1 Oct).
    let week: [Int]
    /// The item's last day of 2026, when its hours stop before the sheets' last day.
    let last: (month: Int, day: Int)?
  }

  private enum Row {
    case header(String)
    case item(Item)
  }

  /// One item: its months as `design/demo-data.md` writes them (`h:mm`, `·` none).
  private static func item(
    _ label: String, _ target: WorkbookTarget?, _ months: String,
    week: [Int] = [0, 0, 0, 0], last: (month: Int, day: Int)? = nil
  ) -> Row {
    let minutes = months.split(separator: " ").map { word in
      let parts = word.split(separator: ":").compactMap { Int($0) }
      return parts.count == 2 ? parts[0] * 60 + parts[1] : 0
    }
    return .item(Item(label: label, target: target, months: minutes, week: week, last: last))
  }

  /// Sections are `Lines` and `Life`; every other header is a group.
  private static let rows: [Row] = [
    .header("Lines"),
    .header("Practice"),
    item(
      "Core practice", .line("core"), "48:45 56:05 55:40 51:45 57:45 60:50 59:55 50:30",
      week: [120, 95, 120, 80]),
    item(
      "Calisthenics", .line("calisthenics"), "16:00 19:55 21:35 15:40 19:00 20:35 20:55 16:15",
      week: [60, 30, 45, 15]),
    .header("AI/ML"),
    item(
      "Eval toolkit", .line("ai"), "81:35 95:00 102:05 58:55 99:45 106:00 104:30 72:40",
      week: [250, 245, 250, 225]),
    item(
      "Paper reading", .line("ai"), "30:50 28:30 27:55 21:40 30:00 32:35 30:00 21:35",
      week: [90, 120, 60, 60]),
    .header("Research"),
    item(
      "Drift paper", .line("research"), "26:10 31:30 36:10 27:10 38:30 41:35 36:45 28:20",
      week: [90, 120, 150, 119]),
    .header("Creative"),
    item(
      "Violin", .line("violin"), "16:20 18:20 18:05 11:25 12:35 18:05 18:55 15:00",
      week: [35, 20, 40, 80]),
    item("Violin lesson", .line("violin"), "4:00 4:00 3:00 · 4:00 5:00 4:00 3:00"),
    // Its September on 1–2 Sep: the 2 Sep play-through stays its last activity.
    item("Piano", .line("piano"), "3:30 3:00 2:30 3:00 0:30 · · ·", last: (9, 2)),
    // Paused since 14 Jul (`design/demo-data.md` § Year review).
    item("Calligraphy", .line("calligraphy"), "2:30 2:00 1:00 · · · · ·", last: (7, 14)),
    .header("Languages"),
    // Its September on 1–2 Sep: quiet since the 2 Sep completion.
    item("Italian", .line("italian"), "9:20 9:00 8:00 7:00 0:40 · · ·", last: (9, 2)),
    // Last on 30 Jun: on 1 Oct, 🇯🇵 Japanese is quiet for 93 days.
    item("Kana", .line("japanese"), "2:00 1:30 · · · · · ·", last: (6, 30)),
    .header("Science"),
    item(
      "Math", .line("math"), "12:35 15:00 14:45 10:50 15:45 17:05 15:00 11:30",
      week: [45, 0, 30, 15]),
    .header("Home"),
    item(
      "Family", .line("family"), "44:20 49:50 56:25 63:50 45:10 46:40 47:30 51:20",
      week: [60, 140, 60, 110]),
    .header("Life"),
    .header("Daily"),
    item(
      "Sleep", .lifeOps(.sleep), "196:00 207:55 221:20 225:40 207:55 217:00 210:00 194:40",
      week: [420, 400, 410, 400]),
    item(
      "Food", .lifeOps(.food), "36:25 39:00 42:20 44:20 39:00 40:20 38:15 37:55",
      week: [80, 85, 80, 65]),
    item(
      "Cooking", .lifeOps(.cooking), "15:25 15:40 17:05 18:45 16:30 17:05 16:50 17:05",
      week: [35, 30, 40, 30]),
    item(
      "Hygiene", .lifeOps(.hygiene), "8:25 9:00 9:20 9:20 9:00 9:20 9:00 8:05",
      week: [20, 20, 20, 10]),
    item(
      "House", .lifeOps(.house), "7:10 6:20 5:45 8:40 7:00 7:55 6:20 8:10",
      week: [15, 0, 30, 0]),
    item(
      "Transport", .lifeOps(.transport), "24:15 26:00 25:30 16:05 27:20 28:15 26:00 19:55",
      week: [50, 60, 45, 65]),
    item(
      "Inbox", .lifeOps(.inbox), "6:30 7:00 6:30 5:05 7:40 7:15 7:00 5:40",
      week: [15, 20, 10, 11]),
    .header("Hobby"),
    // No rule names it: Not mapped.
    item("Woodwork", nil, "· 2:00 3:00 4:00 0:30 · 1:30 1:00", week: [0, 30, 0, 0]),
  ]

  public static let mapping: WorkbookMapping? = {
    var group: String?
    var rules: [WorkbookItemRule] = []
    for row in rows {
      switch row {
      case .header(let label): group = label
      case .item(let item):
        if let target = item.target {
          rules.append(WorkbookItemRule(item: item.label, group: group, target: target))
        }
      }
    }
    let markers = WorkbookMarkers(
      context: "Context:", totals: "Total", indicators: ["Indicators"],
      sections: ["Lines", "Life"])
    guard let from = CalendarMonth(year: 2026, month: 5) else { return nil }
    return try? WorkbookMapping.validated(
      markers: markers,
      versions: [WorkbookMappingVersion(from: from, groups: [], items: rules)])
  }()

  /// The sheets' first and last days: Mon 4 May and Sun 27 Dec, the year review's day.
  private static let first = (month: 5, day: 4)
  private static let lastDay = (month: 12, day: 27)
  /// Week 40's days, Monday to Thursday: three in September, then 1 October.
  private static let week40: [(month: Int, day: Int)] = [(9, 28), (9, 29), (9, 30), (10, 1)]

  public static let snapshot = WorkbookSnapshot.read((5...12).compactMap(sheet))

  private static func sheet(_ month: Int) -> WorkbookMonth? {
    guard let calendarMonth = CalendarMonth(year: 2026, month: month) else { return nil }
    var sheet: [WorkbookRow] = []
    for row in rows {
      let number = sheet.count + 1
      switch row {
      case .header(let label): sheet.append(WorkbookRow(number: number, label: label, days: [:]))
      case .item(let item):
        var cells: [Int: WorkbookCell] = [:]
        for (day, minutes) in days(of: item, in: month) where minutes > 0 {
          cells[day] = .minutes(minutes)
        }
        // Items are indented, as the owner's sheet has them.
        sheet.append(WorkbookRow(number: number, label: " " + item.label, days: cells))
      }
    }
    sheet.append(WorkbookRow(number: sheet.count + 1, label: "Total", days: [:]))
    return WorkbookMonth(month: calendarMonth, read: .success(sheet))
  }

  /// The item's minutes by day of `month`: week 40's days as the Draft-5 table has them, and the
  /// rest of the month's total spread evenly over its other days between the sheets' first and
  /// last days and up to the item's own last day, a minute more on the first days for the
  /// remainder.
  private static func days(of item: Item, in month: Int) -> [Int: Int] {
    var minutes: [Int: Int] = [:]
    var left = item.months[month - 5]
    for (index, day) in week40.enumerated() where day.month == month {
      minutes[day.day] = item.week[index]
      left -= item.week[index]
    }
    let length = [31, 30, 31, 31, 30, 31, 30, 31][month - 5]
    let open = (1...length).filter { day in
      let date = (month: month, day: day)
      return minutes[day] == nil && date >= first && date <= lastDay
        && (item.last.map { date <= $0 } ?? true)
    }
    guard left > 0, !open.isEmpty else { return minutes }
    for (index, day) in open.enumerated() {
      minutes[day] = left / open.count + (index < left % open.count ? 1 : 0)
    }
    return minutes
  }
}
