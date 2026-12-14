import Foundation
import MoonShineCore

/// The year review as data (R1-Y; `design/screens/year-review.md` draft-1): the year's words,
/// section 1 (each year artifact with the quarter steps that serve it) and section 2 (lines
/// over the year by month). Every fact and figure is Core's (`Overview.yearReview(of:)`,
/// `PeriodHours`); this only formats. Read-only: decisions go into the year note.
struct YearReviewScreen {
  struct Step: Identifiable {
    let id: ArtifactID
    /// `Q3`, `Q3 → Q4`, `Q4 → Q1 2027`.
    let quarters: String
    let title: String
    let outcome: YearStep.Outcome
    let outcomeText: String
  }

  struct Row: Identifiable {
    let id: ArtifactID
    let emoji: String?
    let title: String
    let key: String
    let status: ArtifactStatus
    let statusText: String
    let steps: [Step]
  }

  /// Why section 1 has no rows (A7).
  enum Empty: Equatable {
    case vaultNotRead
    case noNote
    case noArtifacts
  }

  /// A run of months drawn as one band: before the read, or before the first day with hours.
  struct Band: Identifiable, Hashable {
    let months: ClosedRange<Int>
    let state: PeriodHours.State
    var id: Int { months.lowerBound }
  }

  /// One row of the hours table, by its position.
  struct TableRow: Identifiable {
    enum Kind {
      case header(String)
      case data(PeriodHours.Row)
      case total(String, PeriodHours.Total)
    }

    let id: Int
    let kind: Kind
  }

  let year: Int
  let review: YearReview
  let rows: [Row]
  let empty: Empty?
  let hours: PeriodHours
  let table: [TableRow]
  let bands: [Band]
  /// The days of the year with hours: what Avg / week divides by.
  let dataDays: Int
  let unreadable: Bool
  private let locale: Locale

  init(
    _ overview: Overview, year: Int, hours: PeriodHours, unreadable: Bool, locale: Locale
  ) {
    let review = overview.yearReview(of: year)
    self.year = year
    self.review = review
    self.hours = hours
    self.unreadable = unreadable
    self.locale = locale
    rows = review.artifacts.map { item in
      Row(
        id: item.artifact.id, emoji: item.line?.emoji, title: item.artifact.title,
        key: item.artifact.key, status: item.artifact.status,
        statusText: Self.status(item.artifact.status, locale),
        steps: item.steps.map { step in
          Step(
            id: step.artifact.id, quarters: Self.quarters(step, year: year),
            title: step.artifact.title, outcome: step.outcome,
            outcomeText: Self.outcome(step.outcome, locale))
        })
    }
    empty =
      if VaultLine.vaultNotRead(overview.workspace) {
        .vaultNotRead
      } else if review.note == nil {
        .noNote
      } else if rows.isEmpty {
        .noArtifacts
      } else {
        nil
      }
    table = Self.table(hours, locale)
    bands = Self.bands(hours.states)
    dataDays = ReviewPeriod.year(year).days.map { hours.dataDays(in: $0) } ?? 0
  }

  /// The months of `year` as `PeriodHours` columns, from the logged entries the app read.
  static func hours(_ overview: Overview, year: Int) -> PeriodHours? {
    let zone = overview.workspace.timeZone
    guard let today = LocalDay(containing: overview.now, timeZone: zone) else { return nil }
    let months = (1...12).compactMap { month -> ClosedRange<LocalDay>? in
      guard let days = CalendarMonth(year: year, month: month)?.days, let first = days.first,
        let last = days.last
      else { return nil }
      return first...last
    }
    return PeriodHours(
      columns: months, entries: overview.logged.entries, lines: overview.workspace.lines,
      readDays: LoggedTime.readDays(workspace: overview.workspace, now: overview.now),
      today: today)
  }

  // MARK: Words

  /// `2026 review`; the toolbar's words need no hours, so they are static.
  static func title(_ year: Int, _ locale: Locale) -> String {
    TodayFormat.localized("\(String(year)) review", locale)
  }

  /// `2026 · 53 ISO weeks · read-only — decisions go into the year note`; the weeks computed.
  static func subtitle(_ year: Int, calendar: Calendar, _ locale: Locale) -> String {
    [
      String(year),
      ReviewPeriod.isoWeekCount(year: year, calendar: calendar).map {
        TodayFormat.localized("\($0) ISO weeks", locale)
      },
      TodayFormat.localized("read-only — decisions go into the year note", locale),
    ].compactMap { $0 }.joined(separator: " · ")
  }

  /// `Open Год_2027`.
  static func openNote(_ note: NoteRef, _ locale: Locale) -> String {
    TodayFormat.localized("Open \(note.title)", locale)
  }

  /// `2026 artifacts — what happened`.
  var artifactsTitle: String {
    TodayFormat.localized("\(String(year)) artifacts — what happened", locale)
  }

  /// `5 year artifacts from Год_2026 · status as written in the note · under each, the quarter
  /// steps that serve it`; nil without rows.
  var artifactsCaption: String? {
    guard let note = review.note, !rows.isEmpty else { return nil }
    return [
      TodayFormat.localized("\(rows.count) year artifacts from \(note.title)", locale),
      TodayFormat.localized(
        "status as written in the note · under each, the quarter steps that serve it", locale),
    ].joined(separator: " · ")
  }

  var emptyText: String? {
    switch empty {
    case .vaultNotRead:
      TodayFormat.localized("The vault was not read — the status bar says why", locale)
    case .noNote: TodayFormat.localized("No year note for \(String(year))", locale)
    case .noArtifacts: TodayFormat.localized("The year note lists no artifacts", locale)
    case nil: nil
    }
  }

  var noQuarterStep: String { TodayFormat.localized("no quarter step", locale) }

  /// As written in the note (`design/copy.md` § Year review).
  static func status(_ status: ArtifactStatus, _ locale: Locale) -> String {
    switch status {
    case .planned: TodayFormat.localized("planned", locale)
    case .inProgress: TodayFormat.localized("in progress", locale)
    case .done: TodayFormat.localized("done", locale)
    case .dropped: TodayFormat.localized("dropped on purpose", locale)
    }
  }

  static func outcome(_ outcome: YearStep.Outcome, _ locale: Locale) -> String {
    switch outcome {
    case .done: TodayFormat.localized("done", locale)
    case .carried: TodayFormat.localized("carried", locale)
    case .dropped: TodayFormat.localized("dropped on purpose", locale)
    case .toDecide: TodayFormat.localized("to decide", locale)
    case .inFocus: TodayFormat.localized("in focus", locale)
    }
  }

  /// A carry is drawn once: its first quarter, its last, and where the last carries to.
  static func quarters(_ step: YearStep, year: Int) -> String {
    var parts = ["Q\(step.first)"]
    if step.last != step.first { parts.append("Q\(step.last)") }
    if case .carried(let key) = step.outcome {
      parts.append(QuarterReviewScreen.label(key, year: year))
    }
    return parts.joined(separator: " → ")
  }

  // MARK: Lines over the year

  var linesTitle: String { TodayFormat.localized("Lines over the year", locale) }

  /// `hours from the workbook · from 4 May · December so far, to Sun 27 Dec`: `from` only when
  /// the hours start inside the year, `so far` only while a month of it runs (O2).
  var linesCaption: String {
    // Not read is never reported as none (C1 c; round 1).
    if hours.states.allSatisfy({ $0 == .notRead }) {
      return TodayFormat.localized("this year's hours were not read", locale)
    }
    guard let start = dataStart else {
      return TodayFormat.localized("no hours from the workbook yet", locale)
    }
    var parts = [TodayFormat.localized("hours from the workbook", locale)]
    if start.month != 1 || start.day != 1 {
      parts.append(TodayFormat.localized("from \(dayMonth(start))", locale))
    }
    if let running = hours.states.firstIndex(of: .running) {
      let month = Self.monthName(running + 1, short: false, locale)
      let today = weekdayDayMonth(hours.today)
      parts.append(TodayFormat.localized("\(month) so far, to \(today)", locale))
    }
    return parts.joined(separator: " · ")
  }

  /// The first day of the year with hours, inside the read; nil when the year has none.
  var dataStart: LocalDay? {
    guard dataDays > 0, let first = hours.firstDataDay, let read = hours.readDays,
      let days = ReviewPeriod.year(year).days
    else { return nil }
    return Swift.max(first, read.lowerBound, days.lowerBound)
  }

  /// `Avg / week = the hours ÷ the weeks with data (since 4 May: 34). Cells are h:mm; empty
  /// means no hours.`; nil without data days.
  var footnote: String? {
    guard let start = dataStart else { return nil }
    let weeks = (Double(dataDays) / 7).formatted(
      .number.precision(.fractionLength(0...1)).locale(locale))
    return TodayFormat.localized(
      "Avg / week = the hours ÷ the weeks with data (since \(dayMonth(start)): \(weeks)). Cells are h:mm; empty means no hours.",
      locale)
  }

  /// Avg / week of a row over the year's data days, in words; empty without minutes.
  func perWeek(_ minutes: Int?) -> String {
    TimeWeekScreen.length(PeriodHours.perWeek(minutes, days: dataDays), locale)
  }

  /// The Avg / week header's second line, `from 4 May`; nil when the hours fill the year from
  /// its first day, or there are none.
  var averageSince: String? {
    guard let start = dataStart, start.month != 1 || start.day != 1 else { return nil }
    return TodayFormat.localized("from \(dayMonth(start))", locale)
  }

  /// `May`, `сен`: the stand-alone name's first three letters, as `design/copy.md` § Year review
  /// writes the headers (`май`, `июн`, `сен`, `ноя`), never ICU's `сент`; `November`, `ноябрь`
  /// in full.
  static func monthName(_ month: Int, short: Bool, _ locale: Locale) -> String {
    let names = DateFormatter()
    names.locale = locale
    names.calendar = TodayFormat.calendar(.gmt)
    guard let symbols = names.standaloneMonthSymbols, symbols.indices.contains(month - 1) else {
      return "\(month)"
    }
    return short ? String(symbols[month - 1].prefix(3)) : symbols[month - 1]
  }

  /// A band's header: `Jan–Apr`, or one month.
  func bandHeader(_ band: Band) -> String {
    let first = Self.monthName(band.months.lowerBound, short: true, locale)
    guard band.months.count > 1 else { return first }
    return "\(first)–\(Self.monthName(band.months.upperBound, short: true, locale))"
  }

  func bandText(_ band: Band) -> String {
    band.state == .notRead
      ? TodayFormat.localized("not read", locale) : TodayFormat.localized("no data", locale)
  }

  /// `4 May`, the label in no zone.
  private func dayMonth(_ day: LocalDay) -> String {
    Self.format(day, Date.FormatStyle(locale: locale).day().month(.wide))
  }

  /// `Sun 27 Dec`, `вс 27 дек`: Week's weekday words in running text, no comma, and no
  /// abbreviation dot, as `design/copy.md` writes it.
  private func weekdayDayMonth(_ day: LocalDay) -> String {
    guard let noon = Self.noon(day) else { return day.description }
    let weekday = WeekFormat.weekdayInText(noon, timeZone: .gmt, locale: locale)
    var date = Self.format(day, Date.FormatStyle(locale: locale).day().month(.abbreviated))
    if date.hasSuffix(".") { date.removeLast() }
    return "\(weekday) \(date)"
  }

  private static func format(_ day: LocalDay, _ style: Date.FormatStyle) -> String {
    var style = style
    style.calendar = TodayFormat.calendar(.gmt)
    style.timeZone = .gmt
    return noon(day)?.formatted(style) ?? day.description
  }

  /// The label in no zone, as Lines writes a logged day.
  private static func noon(_ day: LocalDay) -> Date? {
    let parts = DateComponents(year: day.year, month: day.month, day: day.day, hour: 12)
    return TodayFormat.calendar(.gmt).date(from: parts)
  }

  /// Runs of months before the read or before the first day with hours.
  static func bands(_ states: [PeriodHours.State]) -> [Band] {
    var bands: [Band] = []
    for (index, state) in states.enumerated() where state == .notRead || state == .noData {
      let month = index + 1
      if let last = bands.last, last.state == state, last.months.upperBound == month - 1 {
        bands[bands.count - 1] = Band(months: last.months.lowerBound...month, state: state)
      } else {
        bands.append(Band(months: month...month, state: state))
      }
    }
    return bands
  }

  /// The tiers, removed lines, Life ops, Not mapped, then `Lines` · `Life ops` · `Tracked`.
  static func table(_ hours: PeriodHours, _ locale: Locale) -> [TableRow] {
    var kinds: [TableRow.Kind] = []
    for group in hours.lineGroups {
      kinds.append(.header(TimeTableRow.tier(group.kind, locale)))
      kinds += group.rows.map(TableRow.Kind.data)
    }
    if let removed = hours.removedLines { kinds.append(.data(removed)) }
    if !hours.lifeOps.isEmpty {
      kinds.append(.header(TodayFormat.localized("Life ops", locale)))
      kinds += hours.lifeOps.map(TableRow.Kind.data)
    }
    if let notMapped = hours.notMapped { kinds.append(.data(notMapped)) }
    let totals: [(String.LocalizationValue, PeriodHours.Total?)] = [
      ("Lines", hours.lines), ("Life ops", hours.lifeOpsTotal), ("Tracked", hours.tracked),
    ]
    for (name, total) in totals {
      if let total { kinds.append(.total(TodayFormat.localized(name, locale), total)) }
    }
    return kinds.enumerated().map { TableRow(id: $0.offset, kind: $0.element) }
  }
}
