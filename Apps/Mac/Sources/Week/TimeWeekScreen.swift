import Foundation
import MoonShineCore

/// Time's Week mode as data (X5; `design/screens/time.md` § Week): the shown week's table from
/// Core's `TimeWeek` over the logged entries the app already read, its columns, and its words.
/// Every figure is Core's; this only formats.
struct TimeWeekScreen {
  struct Column: Identifiable {
    let day: LocalDay
    let date: Date
    let isToday: Bool
    var id: LocalDay { day }
  }

  /// One line under the totals, in this order.
  enum Note: Equatable {
    case noHours
    /// The last read of the stored hours did not succeed or held unreadable rows (U-3).
    case unreadable
    /// No entry of the week has clock times.
    case noClockTimes
    /// Clock times exist, but the day's wake does not yet (LT2b).
    case notTrackedNeedsWake
  }

  let navigation: WeekNavigation
  let week: ISOWeek
  let table: TimeWeek
  let columns: [Column]
  let isCurrent: Bool
  let timeZone: TimeZone
  let notes: [Note]

  /// `week` nil is this week; one outside the bounds is clamped to them. ‹ stops at the first
  /// whole week the app reads (`LoggedTime.readDays`), › at this week.
  init(_ overview: Overview, week shown: ISOWeek?, unreadable: Bool) {
    let calendar = overview.calendar
    let current = ISOWeek(containing: overview.now, calendar: calendar)
    let readDays = LoggedTime.readDays(workspace: overview.workspace, now: overview.now)
    let first = readDays.flatMap { TimeWeek.firstWholeWeek(readDays: $0, calendar: calendar) }
    navigation = WeekNavigation(
      current: current, earliest: first ?? current, latest: current, calendar: calendar)
    let week = navigation.clamped(shown)
    self.week = week
    isCurrent = week == current
    timeZone = overview.workspace.timeZone
    let days = TimeWeek.days(of: week, calendar: calendar)
    table = TimeWeek(
      days: days, entries: overview.logged.entries, lines: overview.workspace.lines)
    let today = LocalDay(containing: overview.now, timeZone: timeZone)
    columns = days.compactMap { day in
      day.interval(in: overview.workspace.timeZone).map {
        Column(day: day, date: $0.start, isToday: day == today)
      }
    }
    notes = Self.notes(table, unreadable: unreadable)
  }

  static func notes(_ table: TimeWeek, unreadable: Bool) -> [Note] {
    guard table.hasEntries else { return [unreadable ? .unreadable : .noHours] }
    var notes: [Note] = [table.clockWeek == nil ? .noClockTimes : .notTrackedNeedsWake]
    if unreadable { notes.append(.unreadable) }
    return notes
  }

  // MARK: Words

  /// A cell: `5:40`; empty for none or zero.
  static func cell(_ minutes: Int?) -> String {
    guard let minutes, minutes > 0 else { return "" }
    let (hours, rest) = minutes.quotientAndRemainder(dividingBy: 60)
    return "\(hours):" + (rest < 10 ? "0\(rest)" : "\(rest)")
  }

  /// The Week column and the totals: `21 h 40 min`; empty for none or zero.
  static func length(_ minutes: Int?, _ locale: Locale) -> String {
    guard let minutes, minutes > 0 else { return "" }
    return ActivityWords.length(minutes, locale)
  }

  /// Only numbers the owner set (CLAUDE.md rule 8): `6 h / week`, `floor 3 h/day`, both joined
  /// by ` · `. Hours are rounded to whole minutes first; one that rounds to none shows nothing.
  static func budget(_ line: Line, _ locale: Locale) -> String {
    var parts: [String] = []
    if let week = minutes(line.budgetHoursPerWeek).map({ ActivityWords.length($0, locale) }) {
      parts.append(TodayFormat.localized("\(week) / week", locale))
    }
    if let floor = minutes(line.floorHoursPerDay).map({ ActivityWords.length($0, locale) }) {
      parts.append(TodayFormat.localized("floor \(floor)/day", locale))
    }
    return parts.joined(separator: " · ")
  }

  /// Whole minutes, nil for none, zero, a negative or a value past a year of minutes.
  static func minutes(_ hours: Double?) -> Int? {
    guard let hours, hours.isFinite else { return nil }
    let minutes = (hours * 60).rounded()
    guard minutes >= 1, minutes <= 525_600 else { return nil }
    return Int(minutes)
  }

  /// `Week 40 · 28 Sep – 4 Oct · so far · Tracked 90 h 45 min · by the clock 90 h · in parallel
  /// 45 min`; the clock totals only when they exist.
  func subtitle(_ locale: Locale) -> String {
    var parts = [TodayFormat.localized("Week \(week.week) · \(range(locale))", locale)]
    if isCurrent { parts.append(TodayFormat.localized("so far", locale)) }
    if let tracked = table.trackedWeek.map({ ActivityWords.length($0, locale) }) {
      parts.append(TodayFormat.localized("Tracked \(tracked)", locale))
    }
    if let clock = table.clockWeek {
      let byTheClock = Self.amount(clock.byTheClock, locale)
      let inParallel = Self.amount(clock.inParallel, locale)
      parts.append(TodayFormat.localized("by the clock \(byTheClock)", locale))
      parts.append(TodayFormat.localized("in parallel \(inParallel)", locale))
    }
    return parts.joined(separator: " · ")
  }

  /// A clock total that exists, `0 min` included: in parallel can be nothing.
  static func amount(_ minutes: Int, _ locale: Locale) -> String {
    minutes > 0 ? ActivityWords.length(minutes, locale) : TodayFormat.localized("\(0) min", locale)
  }

  /// A total row's cell: `0:00` where a clock total exists and is zero, else `cell`.
  static func total(_ minutes: Int?) -> String {
    minutes == 0 ? "0:00" : cell(minutes)
  }

  /// `28 Sep – 4 Oct`.
  func range(_ locale: Locale) -> String {
    guard let first = columns.first?.date, let last = columns.last?.date else { return "" }
    let style = Date.FormatStyle(
      locale: locale, calendar: TodayFormat.calendar(timeZone), timeZone: timeZone
    ).day().month(.abbreviated)
    return "\(first.formatted(style)) – \(last.formatted(style))"
  }

  /// A day header's forms, longest first, for `ViewThatFits`: `Mon 28`, and today
  /// `Thu 1 · so far` then `Thu 1`. Today shows the full form only where it fits its column,
  /// its track fill and `help` carrying the rest (PR #97 round 1; U-6, owner 2026-12-14).
  func headerForms(_ column: Column, _ locale: Locale) -> [String] {
    let day = dayName(column, locale)
    return column.isToday ? [help(column, locale), day] : [day]
  }

  /// The header's tooltip and VoiceOver label: always the full form.
  func help(_ column: Column, _ locale: Locale) -> String {
    let day = dayName(column, locale)
    guard column.isToday else { return day }
    return "\(day) · \(TodayFormat.localized("so far", locale))"
  }

  /// `Thu 1`.
  private func dayName(_ column: Column, _ locale: Locale) -> String {
    "\(WeekFormat.weekdayInText(column.date, timeZone: timeZone, locale: locale)) "
      + WeekFormat.dayNumber(column.date, timeZone: timeZone, locale: locale)
  }

  /// A row's name: the line's emoji and name, a category's default name or its key.
  static func name(_ kind: TimeWeek.Row.Kind, _ locale: Locale) -> String {
    switch kind {
    case .line(let line): [line.emoji, line.name].compactMap { $0 }.joined(separator: " ")
    case .removedLines: TodayFormat.localized("Lines no longer listed", locale)
    case .notMapped: TodayFormat.localized("Not mapped", locale)
    case .lifeOps(nil): TodayFormat.localized("Uncategorised", locale)
    case .lifeOps(let key?): category(key, locale)
    }
  }

  /// `design/copy.md` § Life ops categories; a key the mapping names beyond them, as written.
  static func category(_ key: LifeCategoryKey, _ locale: Locale) -> String {
    switch key {
    case .sleep: TodayFormat.localized("Sleep", locale)
    case .food: TodayFormat.localized("Food", locale)
    case .cooking: TodayFormat.localized("Cooking", locale)
    case .hygiene: TodayFormat.localized("Hygiene", locale)
    case .house: TodayFormat.localized("House", locale)
    case .transport: TodayFormat.localized("Transport", locale)
    case .errands: TodayFormat.localized("Errands", locale)
    case .inbox: TodayFormat.localized("Inbox", locale)
    default: key.rawValue
    }
  }

  // MARK: Inspector

  /// `🤖 AI/ML · Mon 28 Sep`, or `🤖 AI/ML · Week 40` for the Week column.
  func detailTitle(_ kind: TimeWeek.Row.Kind, _ column: Column?, _ locale: Locale) -> String {
    let when: String
    if let column {
      let style = Date.FormatStyle(
        locale: locale, calendar: TodayFormat.calendar(timeZone), timeZone: timeZone
      ).weekday(.abbreviated).day().month(.abbreviated)
      when = column.date.formatted(style)
    } else {
      when = TodayFormat.localized("Week \(week.week)", locale)
    }
    return "\(Self.name(kind, locale)) · \(when)"
  }

  /// `5 h 40 min · workbook`, a side per part; both sides when the cell has two.
  static func sources(_ detail: TimeWeek.Detail, _ locale: Locale) -> [String] {
    var parts: [String] = []
    if let native = detail.native, native > 0 {
      let length = ActivityWords.length(native, locale)
      parts.append(TodayFormat.localized("\(length) · MoonShine", locale))
    }
    if let workbook = detail.workbook, workbook > 0 {
      let length = ActivityWords.length(workbook, locale)
      parts.append(TodayFormat.localized("\(length) · workbook", locale))
    }
    return parts
  }

  /// `design/copy.md` § Two sources, without the choices (Time reconcile brings them).
  static func twoSources(_ detail: TimeWeek.Detail, tolerance: Int, _ locale: Locale) -> String? {
    guard detail.twoSources, let native = detail.native, let difference = detail.difference else {
      return nil
    }
    let differ = ActivityWords.length(difference, locale)
    let counted = ActivityWords.length(native, locale)
    // `the 10-min tolerance`, as `design/copy.md` writes it (PR #97 round 1).
    return TodayFormat.localized(
      "They differ by \(differ), more than the \(tolerance)-min tolerance. MoonShine’s \(counted) is counted until you choose; the two are never added.",
      locale)
  }

  /// `Group › Item`; a group's header names its section only when the cell has several.
  static func groupTitle(_ group: TimeWeek.ItemGroup, manySections: Bool) -> String? {
    let parts = (manySections ? [group.section, group.group] : [group.group]).compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " › ")
  }
}
