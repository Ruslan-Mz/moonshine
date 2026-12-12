import MoonShineCore

/// Demo's hours workbook (X5; `design/demo-data.md` § Draft-5, "Week 40 so far"): an invented
/// September and October 2026 sheet whose rows carry the week's minutes, Monday to Thursday, and
/// its mapping. Synthetic data. A workbook holds no clock times, so Demo shows no clock totals
/// and no two-sources cell until TM1 writes timer entries (owner, 2026-12-12).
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

  private enum Row {
    case header(String)
    /// The label, its target (nil: no rule names it) and its minutes Monday to Thursday.
    case item(String, WorkbookTarget?, [Int])
  }

  /// Sections are `Lines` and `Life`; every other header is a group.
  private static let rows: [Row] = [
    .header("Lines"),
    .header("Practice"),
    .item("Core practice", .line("core"), [120, 95, 120, 80]),
    .item("Calisthenics", .line("calisthenics"), [60, 30, 45, 15]),
    .header("AI/ML"),
    .item("Eval toolkit", .line("ai"), [250, 245, 250, 225]),
    .item("Paper reading", .line("ai"), [90, 120, 60, 60]),
    .header("Research"),
    .item("Drift paper", .line("research"), [90, 120, 150, 119]),
    .header("Creative"),
    .item("Violin", .line("violin"), [35, 20, 40, 80]),
    .header("Science"),
    .item("Math", .line("math"), [45, 0, 30, 15]),
    .header("Home"),
    .item("Family", .line("family"), [60, 140, 60, 110]),
    .header("Life"),
    .header("Daily"),
    .item("Sleep", .lifeOps(.sleep), [420, 400, 410, 400]),
    .item("Food", .lifeOps(.food), [80, 85, 80, 65]),
    .item("Cooking", .lifeOps(.cooking), [35, 30, 40, 30]),
    .item("Hygiene", .lifeOps(.hygiene), [20, 20, 20, 10]),
    .item("House", .lifeOps(.house), [15, 0, 30, 0]),
    .item("Transport", .lifeOps(.transport), [50, 60, 45, 65]),
    .item("Inbox", .lifeOps(.inbox), [15, 20, 10, 11]),
    .header("Hobby"),
    // No rule names it: Not mapped.
    .item("Woodwork", nil, [0, 30, 0, 0]),
  ]

  public static let mapping: WorkbookMapping? = {
    var group: String?
    var rules: [WorkbookItemRule] = []
    for row in rows {
      switch row {
      case .header(let label): group = label
      case .item(let label, let target, _):
        if let target { rules.append(WorkbookItemRule(item: label, group: group, target: target)) }
      }
    }
    let markers = WorkbookMarkers(
      context: "Context:", totals: "Total", indicators: ["Indicators"],
      sections: ["Lines", "Life"])
    guard let from = CalendarMonth(year: 2026, month: 9) else { return nil }
    return try? WorkbookMapping.validated(
      markers: markers,
      versions: [WorkbookMappingVersion(from: from, groups: [], items: rules)])
  }()

  /// Week 40 is Mon 28 Sep … Sun 4 Oct: three September days, then 1 October.
  public static let snapshot = WorkbookSnapshot.read(
    [sheet(9, days: [28, 29, 30], first: 0), sheet(10, days: [1], first: 3)].compactMap { $0 })

  private static func sheet(_ month: Int, days: [Int], first: Int) -> WorkbookMonth? {
    guard let calendarMonth = CalendarMonth(year: 2026, month: month) else { return nil }
    var sheet: [WorkbookRow] = []
    for row in rows {
      let number = sheet.count + 1
      switch row {
      case .header(let label): sheet.append(WorkbookRow(number: number, label: label, days: [:]))
      case .item(let label, _, let minutes):
        var cells: [Int: WorkbookCell] = [:]
        for (offset, day) in days.enumerated() where minutes[first + offset] > 0 {
          cells[day] = .minutes(minutes[first + offset])
        }
        // Items are indented, as the owner's sheet has them.
        sheet.append(WorkbookRow(number: number, label: " " + label, days: cells))
      }
    }
    sheet.append(WorkbookRow(number: sheet.count + 1, label: "Total", days: [:]))
    return WorkbookMonth(month: calendarMonth, read: .success(sheet))
  }
}
