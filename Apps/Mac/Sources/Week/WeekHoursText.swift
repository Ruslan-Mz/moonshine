import Foundation
import MoonShineCore

/// The shown week's hours as Markdown, for the planning chat (U-15; the hours part of
/// `design/screens/weekly-review.md` § The copied text). Every figure is Core's (`TimeWeek`) in
/// Time's words; names are escaped; no ids and no links. WR-3 reuses its parts and extends By
/// line with its own columns and rows (PR #137 round 1).
enum WeekHoursText {
  /// A source whose last read did not go through, as the status bar says it, with the day that
  /// bounds the weeks that can hold its hours; nil when its mapping file was not read (decision A).
  enum Read: Hashable {
    /// The workbook holds no hours after `until`.
    case workbook(WorkbookReason, until: LocalDay?)
    /// aTimeLogger holds none before `from`.
    case timeLog(TimeLogReason, from: LocalDay?)
    /// The hours themselves were not read in this run, or the last attempt could not read the
    /// store, so newer hours from the phone may be missing (PR #137 round 1, the owner's
    /// decision; U-17): whatever OmniFocus' note says, since the hours are read without it.
    /// `last` is when the last pass that read a source ended, nil with none in this run (PR #141
    /// round 1, the owner's decision).
    case notImported(last: Date?, from: LocalDay?)
  }

  /// The status bar's notes, with the dates of the mapping files as U-9 reads them (Line
  /// detail's Sources), and the passes over the hours in this run.
  @MainActor static func reads(_ model: AppModel) -> [Read] {
    reads(
      LiveNote.notes(model), sources: model.lineWorkbook, live: model.source == .live,
      passEnded: model.hoursPass != nil, lastReadAt: model.hoursUpdated?.finishedAt,
      storeUnreadable: model.hoursStoreUnreadable)
  }

  /// In Live, first whether the hours were not read; then the notes' workbook and aTimeLogger
  /// reasons, in their order, each with its mapping file's date; nil when that file was not read.
  static func reads(
    _ notes: [LiveNote], sources: LineDetailScreen.WorkbookSource, live: Bool,
    passEnded: Bool, lastReadAt: Date?, storeUnreadable: Bool
  ) -> [Read] {
    var until: LocalDay?
    if case .success(let mapping)? = sources.mapping { until = mapping.until }
    var from: LocalDay?
    if case .success(let mapping)? = sources.timeLog?.mapping { from = mapping.from }
    let imported: [Read] =
      live && (!passEnded || storeUnreadable)
      ? [.notImported(last: lastReadAt, from: from)] : []
    return imported
      + notes.compactMap { note in
        switch note {
        case .workbook(let reason): .workbook(reason, until: until)
        case .timeLog(let reason): .timeLog(reason, from: from)
        default: nil
        }
      }
  }

  static func text(_ screen: TimeWeekScreen, reads: [Read], demo: Bool, locale: Locale) -> String {
    let table = screen.table
    var lines = [title(screen, locale), state(screen, reads: reads, demo: demo, locale)]
    guard table.hasEntries else {
      // An unread week has said so in its second line.
      if !screen.notes.contains(.unreadable) {
        lines += ["", localized("No hours stored for this week.", locale)]
      }
      return lines.joined(separator: "\n")
    }
    lines += ["", "### " + localized("By line", locale), ""] + byLine(screen, locale)
    let quiet = table.lineGroups.filter { $0.kind != .paused }.flatMap(\.rows)
      .filter { $0.week == nil }.map { escaped(TimeWeekScreen.name($0.kind, locale)) }
    if !quiet.isEmpty {
      lines += ["", localized("Nothing this week: \(quiet.joined(separator: ", ")).", locale)]
    }
    let activities = activities(table, locale)
    if !activities.isEmpty {
      lines += ["", "### " + localized("Activities", locale), ""] + activities
    }
    lines += nights(table.nights, locale)
    return lines.joined(separator: "\n")
  }

  /// What the status bar says after ⇧⌘C: counts only.
  static func copied(_ week: Int, lines: Int, _ locale: Locale) -> String {
    localized("Week \(week) copied, \(lines) lines", locale)
  }

  /// A write the clipboard refused (decision 3).
  static func notCopied(_ week: Int, _ locale: Locale) -> String {
    localized("Week \(week) was not copied — press ⇧⌘C again", locale)
  }

  /// Every line, blank ones included: the text ends without a line break.
  static func lineCount(_ text: String) -> Int {
    text.split(separator: "\n", omittingEmptySubsequences: false).count
  }

  // MARK: Parts

  /// `## Week 1 · 4 – 10 January 2027`.
  static func title(_ screen: TimeWeekScreen, _ locale: Locale) -> String {
    guard let first = screen.columns.first?.date, let last = screen.columns.last?.date else {
      return "## " + localized("Week \(screen.week.week)", locale)
    }
    let range = WeekFormat.range(
      first, last, timeZone: screen.timeZone, locale: locale, oneMonth: true)
    return "## " + localized("Week \(screen.week.week) · \(range)", locale)
  }

  /// `As of Sunday 10 January, 19:30, the week still running. Hours up to Sun 18:55.`, then what
  /// could not be read and whether the hours are Demo's.
  static func state(_ screen: TimeWeekScreen, reads: [Read], demo: Bool, _ locale: Locale)
    -> String
  {
    let zone = screen.timeZone
    let style = Date.FormatStyle(
      locale: locale, calendar: TodayFormat.calendar(zone), timeZone: zone
    ).weekday(.wide).day().month(.wide)
    let when =
      "\(screen.now.formatted(style)), \(TodayFormat.time(screen.now, timeZone: zone, locale: locale))"
    let asOf =
      screen.isCurrent
      ? localized("As of \(when), the week still running.", locale)
      : localized("As of \(when).", locale)
    var sentences = [asOf.prefix(1).uppercased(with: locale) + asOf.dropFirst()]
    if let until = screen.table.clockedUntil {
      sentences.append(localized("Hours up to \(point(until, locale)).", locale))
    }
    let days = screen.table.days
    let shown = reads.filter { holdsHours($0, days.first, days.last) }
    for case .notImported(let last, _) in shown where !demo {
      guard let last else {
        sentences.append(
          localized(
            "No import since MoonShine opened: newer hours from the phone may be missing.", locale))
        continue
      }
      let at =
        "\(WeekFormat.weekdayInText(last, timeZone: zone, locale: locale)) "
        + TodayFormat.time(last, timeZone: zone, locale: locale)
      sentences.append(
        localized(
          "The hours were last read on \(at): newer hours from the phone may be missing.", locale
        ))
    }
    if screen.notes.contains(.unreadable) {
      sentences.append(
        screen.table.hasEntries
          ? localized("Stored hours can't be read — totals may be short", locale) + "."
          : localized("Hours could not be read.", locale))
    }
    for read in shown {
      let words: LocalizedStringResource
      switch read {
      case .workbook(let reason, _): words = WorkbookWords.shortWords(reason)
      case .timeLog(let reason, _): words = TimeLogWords.shortWords(reason)
      case .notImported: continue
      }
      sentences.append(string(words, locale) + ".")
    }
    if demo { sentences.append(localized("Demo data: the hours are invented.", locale)) }
    return sentences.joined(separator: " ")
  }

  /// Whether the week can hold the source's hours: the workbook's not after its last day,
  /// aTimeLogger's not before its first.
  static func holdsHours(_ read: Read, _ first: LocalDay?, _ last: LocalDay?) -> Bool {
    switch read {
    case .workbook(_, let until): until.flatMap { day in first.map { $0 <= day } } ?? true
    case .timeLog(_, let from), .notImported(_, let from):
      from.flatMap { day in last.map { $0 >= day } } ?? true
    }
  }

  /// The table by line and day: the lines with hours in Time's order, then Sleep, Life ops
  /// without Sleep and Leaks, Leaks and Not mapped, then Time's two totals; `h:mm` everywhere.
  static func byLine(_ screen: TimeWeekScreen, _ locale: Locale) -> [String] {
    let table = screen.table
    let weekdays = screen.columns.map {
      WeekFormat.weekdayInText($0.date, timeZone: screen.timeZone, locale: locale)
    }
    let header =
      [localized("Line", locale)] + weekdays
      + [localized("Week", locale), localized("Budget", locale)]
    var rows = [
      row(header), row(["---"] + Array(repeating: "---:", count: weekdays.count + 1) + ["---"]),
    ]
    func add(_ name: String, _ days: [Int?], _ week: Int?, budget: String = "") {
      let cells = days.map(TimeWeekScreen.cell) + [TimeWeekScreen.cell(week), budget]
      rows.append(row([name] + cells))
    }
    for line in table.lineGroups.flatMap(\.rows) where line.week != nil {
      guard case .line(let workspaceLine) = line.kind else { continue }
      add(
        escaped(TimeWeekScreen.name(line.kind, locale)), line.days, line.week,
        budget: TimeWeekScreen.budget(workspaceLine, locale))
    }
    if let removed = table.removedLines {
      add(TimeWeekScreen.name(removed.kind, locale), removed.days, removed.week)
    }
    func bold(_ name: String) -> String { "**\(name)**" }
    let sleep = table.lifeOps.first { $0.kind == .lifeOps(.sleep) }
    let leaks = table.lifeOps.first { $0.kind == .lifeOps(.leaks) }
    if let sleep { add(bold(TimeWeekScreen.category(.sleep, locale)), sleep.days, sleep.week) }
    if let lifeOps = table.lifeOpsTotal(excluding: [.sleep, .leaks]) {
      add(bold(localized("Life ops", locale)), lifeOps.days, lifeOps.week)
    }
    if let leaks { add(bold(TimeWeekScreen.category(.leaks, locale)), leaks.days, leaks.week) }
    if let notMapped = table.notMapped {
      add(bold(localized("Not mapped", locale)), notMapped.days, notMapped.week)
    }
    add(bold(localized("Tracked", locale)), table.tracked, table.trackedWeek)
    if let clock = table.clockWeek {
      rows.append(
        row(
          [bold(localized("By the clock", locale))]
            + table.clock.map { $0.map { TimeWeekScreen.total($0.byTheClock) } ?? "" }
            + [TimeWeekScreen.total(clock.byTheClock), ""]))
    }
    return rows
  }

  /// `- Life ops: Food 7:10 · Transport 4:20`, then each line and Life ops category with two
  /// activities or more, as Time opens its rows, then Not mapped whenever it has hours.
  static func activities(_ table: TimeWeek, _ locale: Locale) -> [String] {
    var items: [String] = []
    func item(_ name: String, _ parts: [String]) {
      items.append("- \(name): " + parts.joined(separator: " · "))
    }
    let quiet: [TimeWeek.Row.Kind] = [.lifeOps(.sleep), .lifeOps(.leaks)]
    let categories = table.lifeOps.filter { !quiet.contains($0.kind) && $0.week != nil }
    if !categories.isEmpty {
      item(
        localized("Life ops", locale),
        categories.map {
          "\(escaped(TimeWeekScreen.name($0.kind, locale))) \(TimeWeekScreen.cell($0.week))"
        })
    }
    func parts(_ row: TimeWeek.Row, always: Bool = false) {
      let parts = table.parts(row.kind)
      guard parts.count > 1 || (always && !parts.isEmpty) else { return }
      item(
        escaped(TimeWeekScreen.name(row.kind, locale)),
        parts.map {
          "\(escaped(TimeWeekScreen.partName($0.name, locale))) \(TimeWeekScreen.cell($0.week))"
        })
    }
    for row in table.lineGroups.flatMap(\.rows) where row.week != nil { parts(row) }
    for row in table.lifeOps { parts(row) }
    if let notMapped = table.notMapped { parts(notMapped, always: true) }
    return items
  }

  /// `### Nights`, `- Mon 22:40–06:05`, and how many days have Sleep without clock times; none
  /// when the week has no Sleep.
  static func nights(_ nights: TimeWeek.Nights, _ locale: Locale) -> [String] {
    guard !nights.items.isEmpty || nights.daysWithoutClock > 0 else { return [] }
    var lines = ["", "### " + localized("Nights", locale), ""]
    lines += nights.items.map { night in
      "- \(weekday(night.start, locale)) \(clock(night.start))–\(clock(night.end))"
    }
    if nights.daysWithoutClock > 0 {
      if !nights.items.isEmpty { lines.append("") }
      lines.append(localized("Without clock times: \(nights.daysWithoutClock) days.", locale))
    }
    return lines
  }

  // MARK: Words

  /// `Sun 18:55`, on the entry's day and clock in its own zone.
  static func point(_ point: TimeWeek.ClockPoint, _ locale: Locale) -> String {
    "\(weekday(point, locale)) \(clock(point))"
  }

  /// `Sun`, `вс`: the entry's day in its own zone.
  static func weekday(_ point: TimeWeek.ClockPoint, _ locale: Locale) -> String {
    guard let start = point.day.interval(in: point.timeZone)?.start else { return "" }
    return WeekFormat.weekdayInText(start, timeZone: point.timeZone, locale: locale)
  }

  /// `06:05`; `24:00` at the day's end.
  static func clock(_ point: TimeWeek.ClockPoint) -> String {
    point.isDayEnd ? "24:00" : AddTimeWords.clock(point.date, point.timeZone)
  }

  /// A name as text, never as Markdown (plan C4): a backslash before each character GFM acts on
  /// inside a line, and before what would start a block where the name starts an item (`#`, `-`,
  /// `+`, `>`, and the `.` or `)` after leading digits; PR #137 round 1). Line breaks, controls
  /// and bidi controls become spaces, so a name never starts a line or turns around the text
  /// after it; tag characters, which no one sees, go, but a flag's own (round 1).
  static func escaped(_ name: String) -> String {
    var text = String.UnicodeScalarView()
    var start = true
    var digits = false
    var flag = false
    for scalar in name.unicodeScalars {
      let kind = scalar.properties.generalCategory
      if [.control, .lineSeparator, .paragraphSeparator].contains(kind)
        || scalar.properties.isBidiControl
      {
        text.append(" ")
        continue
      }
      let tag = (0xE0000...0xE007F).contains(scalar.value)
      if tag && !flag { continue }
      flag = scalar.value == 0x1F3F4 || (flag && tag)
      if marks.contains(scalar) || (start && blockMarks.contains(scalar))
        || (digits && (scalar == "." || scalar == ")"))
      {
        text.append("\\")
      }
      text.append(scalar)
      if scalar != " " {
        digits = (start || digits) && ("0"..."9").contains(scalar)
        start = false
      }
    }
    return String(text)
  }

  private static let marks: Set<Unicode.Scalar> = [
    "\\", "`", "*", "_", "[", "]", "|", "~", "<", "&",
  ]
  private static let blockMarks: Set<Unicode.Scalar> = ["#", "-", "+", ">"]

  private static func row(_ cells: [String]) -> String {
    "| " + cells.joined(separator: " | ") + " |"
  }

  private static func localized(_ value: String.LocalizationValue, _ locale: Locale) -> String {
    TodayFormat.localized(value, locale)
  }

  private static func string(_ resource: LocalizedStringResource, _ locale: Locale) -> String {
    var resource = resource
    resource.locale = locale
    return String(localized: resource)
  }
}
