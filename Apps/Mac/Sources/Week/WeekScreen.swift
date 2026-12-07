import Foundation
import MoonShineCore

/// What Week shows, as values (`design/screens/week.md`). Dates are formatted in `timeZone`,
/// the workspace's zone.
struct WeekScreen: Equatable {
  /// A task card: in a day column, or compact in the No plan tray.
  struct Card: Identifiable, Hashable {
    let id: TaskItemID
    let title: String
    let emoji: String?
    /// Nil for Life ops.
    let lineName: String?
    let estimateMinutes: Int?
    let due: Due?
    let isCompleted: Bool
  }

  /// A due date inside the week: amber only for a deadline (CLAUDE.md rule 8).
  struct Due: Hashable {
    let date: Date
    let hasTime: Bool
    let isDeadline: Bool
  }

  /// One term of a day's header; zero terms are left out (owner, 2026-11-27).
  enum Summary: Hashable {
    case done(Int)
    case estimate(Int)
  }

  struct Day: Identifiable, Hashable {
    let start: Date
    let isToday: Bool
    let isPast: Bool
    let cards: [Card]
    let summary: [Summary]
    var id: Date { start }

    /// More than this many cards end in `+ N more` (`week.md` § Layout).
    static let cardsShown = 6

    var shown: [Card] { Array(cards.prefix(Self.cardsShown)) }
    var more: [Card] { Array(cards.dropFirst(Self.cardsShown)) }
  }

  /// A line's cell in the strip.
  struct Cell: Identifiable, Hashable {
    let id: LineID
    let emoji: String?
    let name: String
    /// Nil on a future week: the cell shows the average only (owner, 2026-11-28).
    let thisWeek: WeekCounts?
    /// Nil when none of the four weeks before is known: no `avg` (owner, 2026-11-28).
    let average: WeekAverage?
    let hasRhythm: Bool
    let hasProgress: Bool
    /// The line's last activity as Lines words it, as of now (U-3).
    let last: LastActivity
    let lastEvent: ActivityEvent?

    /// No completion in the store, so no series applies: the cell reads its last activity as
    /// Lines does, `3 days ago` with logged time (owner, 2026-12-07, Q3), else `no completions
    /// since …` (`copy.md`).
    var showsLast: Bool { !hasRhythm && !hasProgress }
  }

  let week: Int
  let navigation: WeekNavigation
  /// The shown week holds today: only then does the strip read `Week in progress`.
  let isCurrent: Bool
  let firstDay: Date
  let lastDay: Date
  /// Today, the last day of the partial week's legend.
  let today: Date
  let cells: [Cell]
  let days: [Day]
  let noPlan: [Card]
  /// The start of the task provider's completion window, nil when not known.
  let completedSince: Date?
  let timeZone: TimeZone

  /// `week` nil is this week; a week outside the navigation's bounds is clamped to them.
  init(_ overview: Overview, week shown: ISOWeek? = nil) {
    let navigation = WeekNavigation(overview)
    let start = navigation.clamped(shown).horizon(calendar: overview.calendar)?.start
    let week = overview.week(containing: start ?? overview.now)
    self.navigation = navigation
    isCurrent = week.week == navigation.current
    let workspace = overview.workspace
    let lines = Dictionary(
      workspace.lines.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let defaultTimes = workspace.defaultTimes
    var range: DateInterval?
    if let first = week.days.first, let last = week.days.last {
      range = DateInterval(start: first.day.start, end: last.day.end)
    }

    func card(_ item: WeekItem) -> Card {
      var line: Line?
      if case .line(let id) = item.task.line { line = lines[id] }
      let due = item.task.effectiveDueAt.flatMap { date -> Due? in
        // Half-open, as Core's weeks: a due date at next Monday 00:00 is next week's.
        guard !item.isCompleted, let range, range.start <= date, date < range.end else {
          return nil
        }
        return Due(
          date: date, hasTime: !defaultTimes.isDateOnly(date, kind: .due),
          isDeadline: item.hasDueBadge)
      }
      return Card(
        id: item.task.id, title: item.task.title,
        emoji: line == nil ? "🧺" : line?.emoji,
        lineName: line?.name, estimateMinutes: item.task.estimateMinutes, due: due,
        isCompleted: item.isCompleted)
    }

    let todayStart = overview.calendar.startOfDay(for: overview.now)
    self.week = week.week.week
    firstDay = week.days.first?.day.start ?? todayStart
    lastDay = week.days.last?.day.start ?? todayStart
    today = overview.now
    // The strip is the screen's choice, as Lines' sections are (owner, 2026-11-27): no cell for
    // Life ops, which is not a line, nor for a paused line, whose cards still show in the days.
    cells = week.header.compactMap { header in
      guard case .line(let id) = header.line, let line = lines[id], line.state != .paused
      else { return nil }
      return Cell(
        id: id, emoji: line.emoji, name: line.name, thisWeek: header.thisWeek,
        average: header.previousAverage, hasRhythm: header.hasRhythm,
        hasProgress: header.hasProgress, last: header.last, lastEvent: header.lastEvent)
    }
    days = week.days.map { day in
      let isToday = day.day.contains(overview.now)
      let isPast = day.day.end <= todayStart
      var summary: [Summary] = []
      if (isPast || isToday) && day.doneCount > 0 { summary.append(.done(day.doneCount)) }
      if !isPast && day.estimateMinutes > 0 { summary.append(.estimate(day.estimateMinutes)) }
      return Day(
        start: day.day.start, isToday: isToday, isPast: isPast, cards: day.items.map(card),
        summary: summary)
    }
    noPlan = week.noPlan.map(card)
    completedSince = workspace.completedSince
    timeZone = workspace.timeZone
  }
}
