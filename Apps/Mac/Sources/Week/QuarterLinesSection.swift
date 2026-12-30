import Foundation
import MoonShineCore

/// Section 2 of the quarterly review as words (R1c, `design/screens/quarterly-review.md` § Layout
/// 2): today's lines by tier over the reviewed quarter, with sessions, tasks, hours, the budget
/// and one fact. Every number is Core's; nothing joins Hours and Budget.
struct QuarterLinesSection {
  struct Group: Identifiable {
    let id: LineTier.Kind
    let name: String
    let rows: [Row]
  }

  struct Row: Identifiable {
    let id: LineID
    let name: String
    let weeks: [QuarterLine.Week]
    /// `14 · 1.1 / week`, or the count alone with no known day.
    let sessions: String
    let tasks: String
    /// Time's words, `—` with no hours, `no data` or `not read` (owner, 2026-12-14, C1).
    let hours: String
    let perWeek: String
    /// Time's budget words, the weekly part and the floor on their own lines.
    let budget: [String]
    let fact: String?
    let isPaused: Bool
  }

  /// What the Hours column can say for the whole quarter.
  enum HoursState: Equatable {
    case data
    case noData
    case notRead
  }

  let groups: [Group]
  let hoursState: HoursState
  /// The last read of the stored hours did not succeed (U-3): Time's note under the table.
  let unreadable: Bool

  init(
    _ overview: Overview, review: PeriodReview, unreadable: Bool, locale: Locale
  ) {
    self.unreadable = unreadable
    let zone = overview.workspace.timeZone
    var hours: PeriodHours?
    var dataDays = 0
    if let quarter = review.period.days {
      let built = PeriodHours(
        columns: [quarter], entries: overview.logged.entries, lines: overview.workspace.lines,
        readDays: LoggedTime.readDays(workspace: overview.workspace, now: overview.now),
        today: LocalDay(containing: overview.now, timeZone: zone) ?? quarter.upperBound)
      hours = built
      dataDays = built.dataDays(in: quarter)
    }
    let state: HoursState =
      if hours?.states.first ?? .notRead == .notRead { .notRead } else if dataDays == 0 {
        .noData
      } else { .data }
    hoursState = state
    let minutes = Dictionary(
      (hours?.lineGroups.flatMap(\.rows) ?? []).compactMap { row -> (LineID, Int)? in
        guard case .line(let line) = row.kind, let total = row.total else { return nil }
        return (line.id, total)
      }, uniquingKeysWith: { first, _ in first })
    let year = review.period.year
    let quarter = QuarterReviewScreen.label(review.period.key, year: year)
    let grouped = Dictionary(grouping: review.lines, by: \.kind)
    groups = LineTier.Kind.allCases.compactMap { kind in
      guard let lines = grouped[kind] else { return nil }
      return Group(
        id: kind, name: TimeTableRow.tier(kind, locale),
        rows: lines.map { quarterLine in
          let line = quarterLine.line
          let total = minutes[line.id]
          return Row(
            id: line.id, name: [line.emoji, line.name].compactMap { $0 }.joined(separator: " "),
            weeks: quarterLine.weeks,
            sessions: Self.sessions(quarterLine, locale),
            tasks: quarterLine.tasks == 0 ? "—" : "\(quarterLine.tasks)",
            hours: Self.hours(total, state: state, locale),
            // The Year review's `Avg / week · Q3` rule, equal by construction (R1-Yb, PR #104).
            perWeek: Self.hours(
              review.period.days.flatMap { hours?.perWeek([total], in: $0) }, state: state,
              locale),
            budget: TimeWeekScreen.budgetParts(line, locale),
            fact: quarterLine.fact.map {
              Self.fact($0, year: year, quarter: quarter, underWay: review.underWay, locale)
            },
            isPaused: kind == .paused)
        })
    }
  }

  /// `14 · 1.1 / week`: sessions over their own known days (owner, 2026-12-17, R1c decision 2);
  /// the count alone with none.
  static func sessions(_ line: QuarterLine, _ locale: Locale) -> String {
    guard line.sessionDays > 0 else { return "\(line.sessions)" }
    let average = (Double(line.sessions) * 7 / Double(line.sessionDays)).formatted(
      .number.precision(.fractionLength(1)).locale(locale))
    return "\(line.sessions) · " + TodayFormat.localized("\(average) / week", locale)
  }

  /// Time's words for minutes, by the quarter's state: never `0` for no data.
  static func hours(_ minutes: Int?, state: HoursState, _ locale: Locale) -> String {
    switch state {
    case .notRead: TodayFormat.localized("not read", locale)
    case .noData: TodayFormat.localized("no data", locale)
    case .data:
      minutes.flatMap { $0 > 0 ? TimeWeekScreen.length($0, locale) : nil } ?? "—"
    }
  }

  /// One fact, in the words of `design/copy.md` § Quarterly review (R1c); while the quarter is
  /// under way, no activity is `so far` (U-16).
  static func fact(
    _ fact: QuarterLine.Fact, year: Int, quarter: String, underWay: Bool = false,
    _ locale: Locale
  ) -> String {
    let day = { QuarterReviewScreen.day($0, year: year, locale) }
    let week = { (week: ISOWeek) in TodayFormat.localized("W\(week.week)", locale) }
    switch fact {
    case .paused(let last?):
      return TodayFormat.localized("paused on purpose · last activity \(day(last))", locale)
    case .paused(nil): return TodayFormat.localized("paused on purpose", locale)
    case .noActivity:
      return underWay
        ? TodayFormat.localized("no activity in \(quarter) so far", locale)
        : TodayFormat.localized("no activity in \(quarter)", locale)
    case .quietSince(let last): return TodayFormat.localized("quiet since \(day(last))", locale)
    case .fewerSessions(let from, let to, let back?):
      return TodayFormat.localized(
        "fewer sessions in \(week(from))–\(week(to)), back to usual since \(week(back))", locale)
    case .fewerSessions(let from, _, nil):
      return TodayFormat.localized("fewer sessions since \(week(from))", locale)
    }
  }
}
