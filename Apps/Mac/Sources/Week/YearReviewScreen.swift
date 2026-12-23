import Foundation
import MoonShineCore

/// A chosen cell of the year table: a row by what it counts, so a reload that adds a row keeps
/// the choice on its own (as `TimeCell`; A5), and a column, 0…11 the months, then Year, Budget,
/// Avg / week and Avg / week · Q<n>.
struct YearCell: Hashable {
  static let year = 12
  static let budget = 13
  static let average = 14
  static let quarter = 15
  let row: TimeWeek.Row.Kind
  let column: Int

  var isMonth: Bool { column < Self.year }
}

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

  /// An artifact of the next year note: its line's emoji and its title.
  struct NextRow: Identifiable {
    let id: ArtifactID
    let emoji: String?
    let title: String
  }

  /// One of "Questions for this review": its words and the note it is answered in, with the
  /// link's words (nil: shown without a link).
  struct Question: Identifiable {
    let id: Int
    let text: String
    let note: NoteID?
    let link: String?
  }

  let year: Int
  let review: YearReview
  let rows: [Row]
  let empty: Empty?
  /// Section 3 (R1-Yc): the next year's setup.
  let setup: YearSetup
  let tiers: [QuarterReviewScreen.Tier]
  let nextRows: [NextRow]
  let questions: [Question]
  let hours: PeriodHours
  let table: [TableRow]
  let bands: [Band]
  /// The days of the year with hours: what Avg / week divides by.
  let dataDays: Int
  /// The year's last ended quarter with data days: the Avg / week · Q<n> column's; nil → no
  /// column and no footnote part, never `0` (R1-Yb, A2, A3).
  let quarter: ReviewPeriod?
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
    quarter = ReviewPeriod.lastEndedQuarter(of: year, today: hours.today).flatMap { quarter in
      (quarter.days.map { hours.dataDays(in: $0) } ?? 0) > 0 ? quarter : nil
    }

    let setup = overview.yearSetup(of: year)
    self.setup = setup
    tiers = QuarterReviewScreen.tiers(setup.tiers, locale)
    let lines = overview.workspace.lines
    nextRows = setup.artifacts.map { artifact in
      let line = artifact.lineIDs.first.flatMap { id in lines.first { $0.id == id } }
      return NextRow(id: artifact.id, emoji: line?.emoji, title: artifact.title)
    }
    let titles = Dictionary(
      overview.workspace.notes.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
    let budget = overview.workspace.budgetNoteID
    // (2) only when the stored hours were read (A2).
    let asked = setup.questions.filter { question in
      if case .noHours = question.kind { !unreadable } else { true }
    }
    questions = asked.enumerated().map { index, question in
      let link = question.note.map { note in
        note == budget
          ? TodayFormat.localized("Open budget note", locale)
          : TodayFormat.localized("Open \(titles[note] ?? "")", locale)
      }
      return Question(
        id: index, text: Self.question(question.kind, year: year, locale), note: question.note,
        link: link)
    }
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

  // MARK: Next year's setup

  private var nextYear: String { String(year + 1) }

  /// `2027 setup`.
  var setupTitle: String { TodayFormat.localized("\(nextYear) setup", locale) }

  /// `what next year is about · decided in Год_2027`.
  var setupCaption: String {
    let about = TodayFormat.localized("what next year is about", locale)
    guard let note = setup.note else { return about }
    return "\(about) · \(TodayFormat.localized("decided in \(note.title)", locale))"
  }

  var tiersCaption: String { TodayFormat.localized("Lines by tier · budget note", locale) }

  /// `2027 artifacts · 4 · from Год_2027`; nil without the note.
  var nextCaption: String? {
    setup.note.map {
      TodayFormat.localized("\(nextYear) artifacts · \(nextRows.count) · from \($0.title)", locale)
    }
  }

  /// `No 2027 year note yet`, or, when the last read rejected notes, one row per path (C3;
  /// owner, 2026-12-17); none with the note, or while the vault was not read.
  var noNextNoteTexts: [String] {
    guard setup.note == nil, empty != .vaultNotRead else { return [] }
    guard !setup.rejected.isEmpty else {
      return [TodayFormat.localized("No \(nextYear) year note yet", locale)]
    }
    return setup.rejected.map { path in
      TodayFormat.localized(
        "No \(nextYear) year note read — a note or folder could not be read: \(path)", locale)
    }
  }

  var noQuestionsText: String {
    TodayFormat.localized("No questions for this review", locale)
  }

  /// Each question in the words of `design/screens/year-review.md` § 3; (2) and (3) in the
  /// quarterly review's words, as their rules are its own.
  static func question(_ kind: YearQuestion.Kind, year: Int, _ locale: Locale) -> String {
    switch kind {
    case .notCarried(let artifact):
      let status = Self.status(artifact.status, locale)
      return TodayFormat.localized(
        "\(artifact.title) — \(status), not carried to \(String(year + 1)): carry, reshape or drop?",
        locale)
    case .noHours(let line):
      return QuarterReviewScreen.question(
        .noHours(line), reviewed: .quarter(year: year, quarter: 4), locale)
    case .tooManyActive(let above): return QuarterReviewScreen.active(above, locale)
    case .problem(let problem, let note): return Self.problem(problem, note.title, locale)
    }
  }

  /// `Год_2027: line guitar is not in the budget note`.
  static func problem(_ problem: NoteProblem, _ note: String, _ locale: Locale) -> String {
    switch problem {
    case .notRead:
      TodayFormat.localized(
        "\(note): could not be read on the last import — showing what was read before", locale)
    case .duplicateID(let lines) where lines.isEmpty:
      TodayFormat.localized("\(note): an artifact id appears more than once", locale)
    case .duplicateID(let lines) where lines.count == 1:
      TodayFormat.localized(
        "\(note): an artifact id appears more than once (line \(lines[0]))", locale)
    case .duplicateID(let lines):
      TodayFormat.localized(
        "\(note): an artifact id appears more than once (lines \(lines.map(String.init).joined(separator: ", ")))",
        locale)
    case .unresolvedServes(let key):
      TodayFormat.localized("\(note): serves \(key) names no year artifact", locale)
    case .unresolvedFocus(let line?):
      TodayFormat.localized("\(note): a focus link on line \(line) names no year artifact", locale)
    case .unresolvedFocus(nil):
      TodayFormat.localized("\(note): a focus link names no year artifact", locale)
    case .unknownLine(let key):
      TodayFormat.localized("\(note): line \(key.rawValue) is not in the budget note", locale)
    }
  }

  // MARK: Lines over the year

  var linesTitle: String { TodayFormat.localized("Lines over the year", locale) }

  /// `hours from the workbook and aTimeLogger · from 4 May · December so far, to Sun 27 Dec`: the
  /// sources the year's shown figures hold (U-9), `from` only when the hours start inside the
  /// year, `so far` only while a month of it runs (O2).
  var linesCaption: String {
    // Not read is never reported as none (C1 c; round 1).
    if hours.states.allSatisfy({ $0 == .notRead }) {
      return TodayFormat.localized("this year's hours were not read", locale)
    }
    // Data days can start before any entry of the year: then no source holds a figure (U-9,
    // critic finding 1).
    let names = Self.sourceNames(yearSources, locale)
    guard let start = dataStart, !names.isEmpty else {
      return TodayFormat.localized("no hours yet", locale)
    }
    let list = names.formatted(.list(type: .and).locale(locale))
    var parts = [TodayFormat.localized("hours from \(list)", locale)]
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

  /// The sources of the year's shown figures, in its read days through today (U-9).
  private var yearSources: Set<TimeEntrySource> {
    guard let read = hours.readDays, let days = ReviewPeriod.year(year).days else { return [] }
    let start = Swift.max(read.lowerBound, days.lowerBound)
    let end = Swift.min(read.upperBound, days.upperBound, hours.today)
    return start <= end ? hours.sources(in: start...end) : []
  }

  /// Each source's name in the caption, in a fixed order, each once: typed and dictated entries
  /// share one name, and the timer, Health and calendar are MoonShine's (owner, 2026-12-22,
  /// decision 1). An estimate is never shown, so never named.
  static func sourceNames(_ sources: Set<TimeEntrySource>, _ locale: Locale) -> [String] {
    enum Name: Int, CaseIterable { case workbook, timeLog, typed, moonShine }
    var names = Set<Name>()
    for source in sources {
      switch source {
      case .excel: names.insert(.workbook)
      case .atimelogger: names.insert(.timeLog)
      case .manual, .dictation: names.insert(.typed)
      case .timer, .health, .calendar: names.insert(.moonShine)
      case .omnifocusEstimate: break
      }
    }
    return Name.allCases.filter(names.contains).map { name in
      switch name {
      case .workbook: TodayFormat.localized("hours source workbook", locale)
      case .timeLog: "aTimeLogger"
      case .typed: TodayFormat.localized("hours source typed entries", locale)
      case .moonShine: "MoonShine"
      }
    }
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
    let weeks = Self.weeks(dataDays, locale)
    if let header = quarterHeader, let days = quarter?.days.map({ hours.dataDays(in: $0) }) {
      // `Q3: 92 days = 13.1` (`year-review.md` § 2); the days' plural from their own key.
      let count = TodayFormat.localized("\(days) days", locale)
      return TodayFormat.localized(
        "Avg / week = the hours ÷ the weeks with data (since \(dayMonth(start)): \(weeks); \(header): \(count) = \(Self.weeks(days, locale))). Cells are h:mm; empty means no hours.",
        locale)
    }
    return TodayFormat.localized(
      "Avg / week = the hours ÷ the weeks with data (since \(dayMonth(start)): \(weeks)). Cells are h:mm; empty means no hours.",
      locale)
  }

  /// `34`, `13.1`: days as weeks, one decimal at most.
  private static func weeks(_ days: Int, _ locale: Locale) -> String {
    (Double(days) / 7).formatted(.number.precision(.fractionLength(0...1)).locale(locale))
  }

  /// `Q3`, the second line of the last column's header; nil without the column.
  var quarterHeader: String? {
    guard case .quarter(_, let number)? = quarter else { return nil }
    return "Q\(number)"
  }

  /// A row's Avg / week over the quarter (`PeriodHours.perWeek(_:in:)`), in words; empty without
  /// minutes.
  func quarterPerWeek(_ columns: [Int?]) -> String {
    guard let days = quarter?.days else { return "" }
    return TimeWeekScreen.length(hours.perWeek(columns, in: days), locale)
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

  // MARK: Selection and inspector (R1-Yb)

  /// The rows a cell can be chosen in, by what they count: Time's rule, totals left out.
  var selectableRows: [TimeWeek.Row.Kind] {
    table.compactMap { row in if case .data(let data) = row.kind { data.kind } else { nil } }
  }

  /// The months with hours or running, then Year, Budget and the averages: a band or a month
  /// after today is never chosen, so no cell says "no hours" for months not read (A1).
  var selectableColumns: [Int] {
    let months = hours.states.indices.filter { [.data, .running].contains(hours.states[$0]) }
    let quarter = self.quarter == nil ? [] : [YearCell.quarter]
    return months + [YearCell.year, YearCell.budget, YearCell.average] + quarter
  }

  /// The cell the arrows lead to: the first row and the first month with hours when nothing is
  /// chosen, clamped at the edges, never into a band.
  func moved(_ cell: YearCell?, rows: Int = 0, columns: Int = 0) -> YearCell? {
    let kinds = selectableRows
    let indices = selectableColumns
    guard let firstKind = kinds.first, let lastKind = kinds.last, let start = indices.first
    else { return nil }
    guard let cell, let row = kinds.firstIndex(of: cell.row),
      let column = indices.firstIndex(of: cell.column)
    else { return YearCell(row: rows < 0 ? lastKind : firstKind, column: start) }
    let nextRow = min(max(row + rows, 0), kinds.count - 1)
    let nextColumn = min(max(column + columns, 0), indices.count - 1)
    return YearCell(row: kinds[nextRow], column: indices[nextColumn])
  }

  /// A click: the chosen cell again → nothing chosen, so the inspector shows the year note and
  /// its artifacts again (U-7); any other cell → that cell.
  static func toggled(_ chosen: YearCell?, by cell: YearCell) -> YearCell? {
    chosen == cell ? nil : cell
  }

  /// The chosen cell's row, while the table still has it.
  func row(_ cell: YearCell?) -> PeriodHours.Row? {
    guard let cell else { return nil }
    for row in table { if case .data(let data) = row.kind, data.kind == cell.row { return data } }
    return nil
  }

  /// `🤖 AI/ML · November 2026`; Year, Budget and the averages: `🤖 AI/ML · 2026`.
  func detailTitle(_ cell: YearCell) -> String {
    let name = TimeWeekScreen.name(cell.row, locale)
    guard cell.isMonth else { return "\(name) · \(year)" }
    return "\(name) · \(Self.monthName(cell.column + 1, short: false, locale)) \(year)"
  }

  /// `134:30 · workbook · 30 days`: a line per side, MoonShine's too when a day has both, so
  /// the items never pass for the cell (A7); the month's data days on the last.
  func sources(_ detail: TimeWeek.Detail, column: Int) -> [String] {
    var parts: [String] = []
    if let native = detail.native, native > 0 {
      parts.append(TodayFormat.localized("\(TimeWeekScreen.cell(native)) · MoonShine", locale))
    }
    if let workbook = detail.workbook, workbook > 0 {
      parts.append(TodayFormat.localized("\(TimeWeekScreen.cell(workbook)) · workbook", locale))
    }
    let days =
      hours.columns.indices.contains(column) ? hours.dataDays(in: hours.columns[column]) : 0
    if days > 0, let last = parts.popLast() {
      parts.append("\(last) · \(TodayFormat.localized("\(days) days", locale))")
    }
    return parts
  }

  /// A Year cell's twelve months: `not read` and `no data` as the bands say, `·` for a month
  /// with no hours, nothing after today (C1 c, A1).
  func months(_ row: PeriodHours.Row) -> [(name: String, value: String)] {
    hours.states.enumerated().map { index, state in
      let value =
        switch state {
        case .notRead: TodayFormat.localized("not read", locale)
        case .noData: TodayFormat.localized("no data", locale)
        case .future: ""
        case .data, .running: row.columns[index].map { TimeWeekScreen.cell($0) } ?? "·"
        }
      return (Self.monthName(index + 1, short: false, locale), value)
    }
  }

  /// The year note as MoonShine read it, for the inspector with nothing chosen (owner,
  /// 2026-12-16, Q2): nil while the vault was not read.
  var inspectorNote: NoteRef? { empty == .vaultNotRead ? nil : review.note }

  /// `year: 2026`, `status: active`.
  var inspectorFields: [String] {
    ["year: \(year)", review.note?.status.map { "status: \($0)" }].compactMap { $0 }
  }

  var inspectorArtifacts: [QuarterReviewScreen.InspectorArtifact] {
    review.artifacts.map { QuarterReviewScreen.inspectorArtifact($0.artifact) }
  }

  /// A line paused on purpose: its row in `paused` text, the emoji at 50 % (§ 2).
  static func isPaused(_ kind: TimeWeek.Row.Kind) -> Bool {
    if case .line(let line) = kind { line.state == .paused } else { false }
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
