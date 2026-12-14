import MoonShineCore
import SwiftUI

/// When the rail scrolls to now (U-1, U-2): each time Today appears, and once more when the
/// calendar's events first arrive after that (Live reads them later); never on a later change
/// of the events, so a refresh does not move the rail while it is being read.
struct RailScroll: Equatable {
  private var awaitsEvents = false

  /// Always scrolls; remembers whether the events are still to come.
  mutating func appeared(eventCount: Int?) -> Bool {
    awaitsEvents = eventCount == nil
    return true
  }

  /// Scrolls only for the events' first arrival after an appearance.
  mutating func eventsChanged(to count: Int?) -> Bool {
    guard awaitsEvents, count != nil else { return false }
    awaitsEvents = false
    return true
  }
}

/// `design/screens/today.md` § Right rail: Day, Quarter focus, Touched today, Quiet lines,
/// Paused on purpose. "Open in OmniFocus" and "Open quarter note" go through the opener (S4-5).
struct TodayRail: View {
  let screen: TodayScreen
  let rail: DayRail
  let now: Date
  let calendars: [CalendarInfo]
  let selected: TaskItemID?
  let reveal: (TaskItemID) -> Void
  @State private var scroll = RailScroll()
  @Environment(\.openQuarterReview) private var openQuarterReview

  var body: some View {
    ScrollViewReader { proxy in
      content
        // On open, and each time Today appears again, now sits in the rail's upper third
        // (U-1); never on the minute tick, so the rail does not move while being read.
        .onAppear {
          if scroll.appeared(eventCount: rail.load.eventCount) { scrollToNow(proxy) }
        }
        // And once when the calendar's events first arrive after that (Live reads them
        // later), never on a later change (U-2, PR #84 round 2).
        .onChange(of: rail.load.eventCount) { _, count in
          if scroll.eventsChanged(to: count) { scrollToNow(proxy) }
        }
    }
  }

  private func scrollToNow(_ proxy: ScrollViewProxy) {
    proxy.scrollTo(RailAnchor.now, anchor: Self.nowAnchor)
  }

  /// Now in the rail's upper third.
  static let nowAnchor = UnitPoint(x: 0, y: 1.0 / 3)

  private var content: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 22) {
        // At the top of the rail, above the day's timeline (`quarterly-review.md`; PR #103
        // round 1).
        if let invite = screen.reviewInvite, let openQuarterReview {
          let label = QuarterReviewScreen.label(invite.key, year: nil)
          Button("Open \(label) review") { openQuarterReview() }.buttonStyle(.link)
        }
        if screen.railIsEmpty && !rail.isShown {
          Text("Nothing on the rail today").foregroundStyle(.secondary)
        }
        if rail.isShown {
          DayRailView(
            rail: rail, now: now, screen: screen, calendars: calendars, selected: selected,
            reveal: reveal)
          CalendarAccessRow()
        }
        if let focus = screen.quarterFocus { QuarterFocusCard(focus: focus) }
        if !screen.touched.isEmpty { touched }
        if !screen.quiet.isEmpty || !screen.noActivity.isEmpty { quiet }
        if !screen.paused.isEmpty { paused }
      }
      .font(.system(size: 12))
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  /// Rhythm and progress in their own columns, never summed (decision O1).
  private var touched: some View {
    RailSection("Touched today") {
      Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
        GridRow {
          Text("Line")
          Text("Rhythm")
          Text("Progress")
        }
        .font(.system(size: 11))
        .foregroundStyle(.tertiary)
        ForEach(screen.touched) { row in
          GridRow {
            LineName(emoji: row.emoji, name: row.name)
            CountText(kind: .sessions, value: row.sessions)
            CountText(kind: .tasks, value: row.tasks)
          }
        }
      }
    }
  }

  private var quiet: some View {
    RailSection("Quiet lines") {
      VStack(alignment: .leading, spacing: 10) {
        ForEach(screen.quiet) {
          QuietLineCard(line: $0, today: screen.day, timeZone: screen.timeZone)
        }
        ForEach(screen.noActivity) {
          NoActivityCard(line: $0, today: screen.day, timeZone: screen.timeZone)
        }
        Text(
          "Quiet: an active line with no completed task and no logged time for \(Overview.quietAfterDays) days or more. Foundation, maintenance and paused lines are never quiet."
        )
        .font(.system(size: 11))
        .foregroundStyle(.tertiary)
        .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private var paused: some View {
    RailSection("Paused on purpose") {
      VStack(alignment: .leading, spacing: 6) {
        ForEach(screen.paused) { line in
          HStack(spacing: 6) {
            if let emoji = line.emoji { Text(verbatim: emoji).opacity(0.5) }
            Text(verbatim: line.name)
          }
          .foregroundStyle(Tokens.paused)
        }
      }
    }
  }
}

private struct RailSection<Content: View>: View {
  let title: LocalizedStringKey
  @ViewBuilder let content: Content

  init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
    self.title = title
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(title).font(.system(size: 12, weight: .semibold))
      content
    }
  }
}

/// A line's emoji and name; Life ops in the UI language.
private struct LineName: View {
  let emoji: String?
  let name: String?

  var body: some View {
    if let name {
      Text(verbatim: [emoji, name].compactMap { $0 }.joined(separator: " ")).lineLimit(1)
    } else {
      Text("\(Text(verbatim: emoji ?? "🧺")) Life ops").lineLimit(1)
    }
  }
}

/// `1 session`, `0 tasks` as `—` in tertiary (`design/screens/today.md` § Right rail).
private struct CountText: View {
  enum Kind { case sessions, tasks }

  let kind: Kind
  let value: Int

  var body: some View {
    if value == 0 {
      Text(verbatim: "—").foregroundStyle(.tertiary)
    } else {
      switch kind {
      case .sessions: Text("\(value) sessions").foregroundStyle(Tokens.rhythm)
      case .tasks: Text("\(value) tasks").foregroundStyle(Tokens.progress)
      }
    }
  }
}

/// `design/components.md` § QuarterFocusCard: a neutral done / not-done glyph, no bars and no
/// percentages.
private struct QuarterFocusCard: View {
  let focus: TodayScreen.QuarterFocus
  @Environment(\.openTarget) private var openTarget
  @Environment(\.openQuarterReview) private var openQuarterReview

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline) {
        Text("Q\(focus.quarter) focus").font(.system(size: 13, weight: .semibold))
        Spacer(minLength: 6)
        Text("\(focus.done) of \(focus.rows.count) quarter artifacts done")
          .foregroundStyle(.tertiary)
      }
      ForEach(focus.rows) { row in
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Image(systemName: row.isDone ? "checkmark.circle" : "circle")
            .foregroundStyle(.secondary)
            .accessibilityLabel(row.isDone ? Text("Completed") : Text("Not completed"))
          if let emoji = row.emoji { Text(verbatim: emoji) }
          Text(verbatim: row.title).font(.system(size: 12.5)).lineLimit(2)
        }
      }
      HStack(spacing: 12) {
        Button("Open quarter note") { openTarget(.note(focus.note)) }
        // The default quarter, as ⌘7 (owner, 2026-12-14, R1b decisions 3).
        if let openQuarterReview { Button("Open quarter review") { openQuarterReview() } }
      }
      .buttonStyle(.link)
    }
    .padding(14)
    .background(Tokens.card, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.cardBorder))
  }
}

/// `design/components.md` § QuietLineCard: a fact, then a next step.
private struct QuietLineCard: View {
  let line: TodayScreen.Quiet
  let today: Date
  let timeZone: TimeZone
  @Environment(\.locale) private var locale

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline) {
        LineName(emoji: line.emoji, name: line.name).fontWeight(.semibold)
        Spacer(minLength: 6)
        Label("quiet for \(line.days) days", systemImage: "moon")
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      Group {
        switch line.last {
        case .task(let title, let date):
          Text(
            "Last: \(title), \(TodayFormat.lastDate(date, today: today, timeZone: timeZone, locale: locale))"
          )
        case .logged(let logged):
          Text(
            verbatim: ActivityWords.quietLast(
              logged, today: today, timeZone: timeZone, locale: locale))
        }
      }
      .foregroundStyle(.secondary)
      Divider()
      NextStepBlock(label: "Suggested next step", next: line.next)
    }
    .padding(14)
    .background(Tokens.card, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.cardBorder))
  }
}

/// `design/components.md` § NoActivityCard: dashed border, no fill.
private struct NoActivityCard: View {
  let line: TodayScreen.NoActivity
  let today: Date
  let timeZone: TimeZone
  @Environment(\.locale) private var locale

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      LineName(emoji: line.emoji, name: line.name).fontWeight(.semibold)
      // With the window start known, the fact is bounded by it (S4-4c-3). Its own line, as
      // QuietLineCard's `Last:`, and it wraps: the date is the news, never truncated.
      Group {
        if let since = line.since {
          Text(
            "no completions since \(TodayFormat.lastDate(since, today: today, timeZone: timeZone, locale: locale))"
          )
        } else {
          Text("no activity yet")
        }
      }
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
      NextStepBlock(label: "First step", next: line.next)
    }
    .padding(14)
    .overlay(
      RoundedRectangle(cornerRadius: 10)
        .strokeBorder(Tokens.checkboxStroke, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
  }
}

/// The next step and its estimate, or `no next action` when the line has none.
private struct NextStepBlock: View {
  let label: LocalizedStringKey
  let next: TodayScreen.NextStep?
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      if let next {
        Text(label).font(.system(size: 11)).foregroundStyle(.tertiary)
        Text(next.title).font(.system(size: 13))
        if let estimate = TodayFormat.estimate(next.estimateMinutes) {
          EstimateText.text(estimate, total: true).foregroundStyle(.secondary)
        }
        Button("Open in OmniFocus") { openTarget(.task(next.id)) }
          .buttonStyle(.link)
      } else {
        Text("no next action").foregroundStyle(.secondary)
      }
    }
  }
}
