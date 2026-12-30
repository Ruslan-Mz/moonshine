import MoonShineCore
import SwiftUI

/// The widths the narrowest Line detail needs: two cards side by side; the inspector at its
/// minimum beside it.
enum LineDetailColumns {
  static let padding: CGFloat = 20
  static let cardSpacing: CGFloat = 12
  static let inspectorMinimum: CGFloat = 280
  static let inspectorIdeal: CGFloat = 360

  static var minimumWidth: CGFloat {
    2 * MetricCard.minimumWidth + cardSpacing + 2 * padding
  }
}

/// The screen Line detail goes back to: its back button, the button's help and the title name
/// it (HZ-2: Horizons opens Line detail too).
enum BackTo {
  case lines, horizons

  var label: Text { self == .lines ? Text("Lines") : Text("Horizons") }
  var help: Text { self == .lines ? Text("Back to Lines (⌘[)") : Text("Back to Horizons (⌘[)") }

  func title(_ name: String) -> Text {
    self == .lines ? Text("Lines › \(name)") : Text("Horizons › \(name)")
  }
}

/// Line detail pushed from Lines or Horizons: its own back button, with ⌘[ (rule 9).
struct LineDetailDestination: View {
  let overview: Overview
  let workbook: LineDetailScreen.WorkbookSource
  let id: LineID
  @Binding var path: [LineID]
  var back: BackTo = .lines

  var body: some View {
    let screen = LineDetailScreen(overview, line: id, workbook: workbook)
    Group {
      if let screen {
        LineDetailView(screen: screen, back: back)
      } else {
        // A line that left the workspace while its detail was open.
        ContentUnavailableView("This line is not in the data shown.", systemImage: "tray")
      }
    }
    // ⌘↵'s project (`OpenCommands`).
    .focusedSceneValue(\.lineProject, OpenCommands.target(screen))
    .navigationBarBackButtonHidden()
    .toolbar {
      ToolbarItem(placement: .navigation) {
        Button {
          if !path.isEmpty { path.removeLast() }
        } label: {
          Label {
            back.label
          } icon: {
            Image(systemName: "chevron.left")
          }
        }
        .keyboardShortcut("[", modifiers: .command)
        .help(back.help)
      }
    }
  }
}

/// `design/screens/line-detail.md`, draft-1 for S4-2b: header, the two cards, Projects, Next
/// actions; the inspector holds the parent and the last completions. A double-click on a row
/// opens it in OmniFocus, the toolbar opens the line's first project, the parent card its note
/// in Obsidian (S4-5).
struct LineDetailView: View {
  let screen: LineDetailScreen
  var back: BackTo = .lines
  @Environment(\.openTarget) private var openTarget
  /// Shown by default, as Today's rail; ⌃⌘I hides it (`InspectorCommands`).
  @SceneStorage("lineDetail.inspectorShown") private var inspectorShown = true

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        header
        HStack(alignment: .top, spacing: LineDetailColumns.cardSpacing) {
          MetricCard(kind: .rhythm, metric: screen.rhythm, hours: nil, screen: screen)
          MetricCard(kind: .progress, metric: screen.progress, hours: screen.hours, screen: screen)
        }
        AheadSection(screen: screen)
        projects
        nextActions
      }
      .padding(LineDetailColumns.padding)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(minWidth: LineDetailColumns.minimumWidth)
    .navigationTitle(back.title(screen.title))
    .navigationSubtitle(LinesView.joined([Text("Line detail")] + screen.counts.map(Self.count)))
    .inspector(isPresented: $inspectorShown) {
      LineDetailInspector(screen: screen)
        .inspectorColumnWidth(
          min: LineDetailColumns.inspectorMinimum, ideal: LineDetailColumns.inspectorIdeal)
    }
    .toolbar {
      // The line's first project, as ⌘↵: a folder or tag perspective is not on the
      // allowlist, and the store keeps no folder ids (owner, 2026-11-25).
      Button {
        if let project = OpenCommands.target(screen) { openTarget(project) }
      } label: {
        Label("Open in OmniFocus", systemImage: "arrow.up.forward.app")
      }
      .help(Text("Open in OmniFocus"))
      .disabled(OpenCommands.target(screen) == nil)
      Button {
        inspectorShown.toggle()
      } label: {
        Label("Inspector", systemImage: "sidebar.trailing")
      }
      .help(Text("Show or hide the inspector (⌃⌘I)"))
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 8) {
        if let emoji = screen.emoji { Text(verbatim: emoji).font(.system(size: 34)) }
        Text(verbatim: screen.name).font(.system(size: 24, weight: .bold))
      }
      HStack(spacing: 6) {
        Text(verbatim: screen.block)
        Text(verbatim: "·")
        StateText(state: screen.state, isFoundation: screen.isFoundation)
        if screen.budget != .none {
          Text(verbatim: "·")
          BudgetText(budget: screen.budget, oneLine: true)
        }
        Text(verbatim: "·")
        LineDetailLastText(screen: screen, prefixed: true)
      }
      .foregroundStyle(.secondary)
      // The first open milestone, past due included (U-5; owner, 2026-12-10, answer 4).
      if let nearest = screen.ahead.nearest {
        HStack(spacing: 6) {
          Text("next milestone \(nearest.title)")
          Text(verbatim: "·")
          MilestoneDateText(milestone: nearest, screen: screen)
        }
        .foregroundStyle(.secondary)
      }
    }
  }

  private var projects: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Projects").font(.headline)
      if screen.projects.isEmpty {
        Text("No projects").foregroundStyle(.secondary)
      } else {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
          GridRow {
            Text("Project")
            Text("Kind")
            Text("Next actions").gridColumnAlignment(.trailing)
            Text("Remaining")
          }
          .font(.caption).foregroundStyle(.secondary)
          Divider()
          ForEach(screen.projects) { row in
            GridRow {
              Label {
                Text(verbatim: row.title).lineLimit(1)
              } icon: {
                Image(systemName: "folder").foregroundStyle(.secondary)
              }
              switch row.kind {
              case .repeatingSessions: Text("repeating sessions")
              case .oneOffTasks: Text("one-off tasks")
              }
              Text(row.nextActions, format: .number).monospacedDigit()
              remaining(row.remainingMinutes)
            }
            .opensOnDoubleClick(.project(row.id))
          }
        }
      }
    }
  }

  private func remaining(_ minutes: Int) -> some View {
    Group {
      if let estimate = TodayFormat.estimate(minutes) {
        EstimateText.text(estimate, total: true)
      } else {
        Text(verbatim: "—")
      }
    }
    .foregroundStyle(.secondary)
    .monospacedDigit()
  }

  private var nextActions: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Next actions (\(screen.nextActions.count))").font(.headline)
      if screen.nextActions.isEmpty {
        Text("No next actions").foregroundStyle(.secondary)
      } else {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
          ForEach(screen.nextActions) { row in
            GridRow {
              Text(verbatim: row.title).lineLimit(1)
              Text(verbatim: row.project ?? "").foregroundStyle(.secondary).lineLimit(1)
              EstimateText(minutes: row.estimateMinutes)
              LineDetailWhenText(when: row.when, today: screen.today, timeZone: screen.timeZone)
            }
            .opensOnDoubleClick(.task(row.id))
          }
        }
      }
    }
  }

  private static func count(_ count: LineDetailScreen.Count) -> Text {
    switch count {
    case .projects(let n): Text("\(n) projects")
    case .nextActions(let n): Text("\(n) next actions")
    }
  }
}

extension LineDetailScreen {
  /// `🎻 Violin`.
  var title: String { [emoji, name].compactMap { $0 }.joined(separator: " ") }
}

/// `design/components.md` § LineStateLabel, in words only.
struct StateText: View {
  let state: LineState
  let isFoundation: Bool

  var body: some View {
    switch state {
    case .paused: Text("paused on purpose")
    case _ where isFoundation: Text("foundation")
    case .active: Text("active")
    case .maintenance: Text("maintenance")
    }
  }
}

/// The line's last activity in one phrase (owner, 2026-11-16): a known last completion is its
/// date, so a paused line reads `last activity 14 July` in the header, with "last" once.
private struct LineDetailLastText: View {
  let screen: LineDetailScreen
  /// `last activity today` in the header; the bare words in the inspector.
  let prefixed: Bool

  var body: some View {
    switch screen.last {
    case .paused(nil): Text(verbatim: "—")
    case .noCompletions: words
    case .paused, .today, .yesterday, .daysAgo, .quiet:
      if prefixed {
        HStack(spacing: 6) {
          Text("last activity")
          words
        }
      } else {
        words
      }
    }
  }

  private var words: LastActivityText {
    LastActivityText(
      last: screen.last, event: screen.lastEvent, today: screen.today, timeZone: screen.timeZone)
  }
}

/// `today` / `Fri` / `12 Oct` / `no date`, or the due badge of Today (`WhenText`); a date of
/// another year shows its year.
private struct LineDetailWhenText: View {
  let when: LineDetailFormat.When
  let today: Date
  let timeZone: TimeZone
  @Environment(\.locale) private var locale

  var body: some View {
    switch when {
    case .due(let due, let urgent, let showsTime):
      let date =
        showsTime
        ? TodayFormat.time(due, timeZone: timeZone, locale: locale)
        : TodayFormat.dueDate(due, today: today, timeZone: timeZone, locale: locale)
      switch TodayFormat.dueStyle(isUrgent: urgent) {
      case .deadline:
        Text("Due \(date)")
          .fontWeight(.semibold)
          .foregroundStyle(Tokens.dueText)
          .padding(.horizontal, 5)
          .background(Tokens.dueFill, in: RoundedRectangle(cornerRadius: 4))
      case .plain:
        Text("due \(date)").foregroundStyle(.secondary)
      }
    case .today: Text("today")
    case .weekday(let date):
      Text(verbatim: LineDetailFormat.weekday(date, timeZone: timeZone, locale: locale))
    case .date(let date):
      Text(verbatim: TodayFormat.dueDate(date, today: today, timeZone: timeZone, locale: locale))
    case .none: Text("no date").foregroundStyle(.secondary)
    }
  }
}

/// Ahead (U-5, `design/screens/line-detail.md` § Ahead): milestones with their steps, then
/// the next dated tasks. Neutral words; amber only for a hard date (CLAUDE.md rule 8).
private struct AheadSection: View {
  let screen: LineDetailScreen
  @Environment(\.locale) private var locale

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Ahead").font(.headline)
      if screen.ahead.isEmpty {
        Text("Nothing dated in the next 8 weeks").foregroundStyle(.secondary)
      }
      ForEach(screen.ahead.milestones) { milestone in
        VStack(alignment: .leading, spacing: 4) {
          row(milestone)
            .opensOnDoubleClick(milestone.id.openTarget)
          ForEach(milestone.steps) { step in
            stepRow(step)
              .padding(.leading, 22)
              .opensOnDoubleClick(.task(step.id))
          }
        }
      }
      if !screen.ahead.next.isEmpty {
        Text("Next").font(.subheadline).foregroundStyle(.secondary).padding(.top, 4)
        ForEach(screen.ahead.next) { item in
          HStack(spacing: 8) {
            Text(verbatim: item.title).lineLimit(1)
            Spacer(minLength: 8)
            nextDate(item).foregroundStyle(.secondary).monospacedDigit()
          }
          .opensOnDoubleClick(.task(item.id))
        }
      }
    }
  }

  private func row(_ milestone: LineDetailScreen.Ahead.Milestone) -> some View {
    HStack(spacing: 8) {
      Image(systemName: "flag").foregroundStyle(.secondary).accessibilityHidden(true)
      Text(verbatim: milestone.title).fontWeight(.semibold).lineLimit(1)
      Spacer(minLength: 8)
      if !milestone.steps.isEmpty {
        Text("\(milestone.done) of \(milestone.steps.count)")
          .foregroundStyle(.secondary)
          .monospacedDigit()
          .accessibilityHidden(true)
      }
      MilestoneDateText(milestone: milestone, screen: screen)
    }
    .accessibilityElement(children: .combine)
    .accessibilityValue(
      milestone.steps.isEmpty
        ? Text(verbatim: "") : Text("\(milestone.done) of \(milestone.steps.count) done"))
  }

  private func stepRow(_ step: LineDetailScreen.Ahead.Step) -> some View {
    HStack(spacing: 8) {
      Image(systemName: step.isDone ? "checkmark.circle" : "circle")
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
      Text(verbatim: step.title)
        .lineLimit(1)
        .foregroundStyle(step.isDone ? .secondary : .primary)
      Spacer(minLength: 8)
      Text(verbatim: day(step.due)).foregroundStyle(.secondary).monospacedDigit()
    }
    .font(.callout)
    .accessibilityElement(children: .combine)
  }

  private func nextDate(_ item: LineDetailScreen.Ahead.Next) -> Text {
    switch item.kind {
    case .due: Text("due \(day(item.date))")
    case .planned: Text("planned \(day(item.date))")
    }
  }

  private func day(_ date: Date) -> String {
    LineDetailFormat.aheadDay(
      date, today: screen.today, timeZone: screen.timeZone, locale: locale)
  }
}

/// A milestone's day and words: `Fri 16 Oct · in 15 days`. The day is in the amber due badge
/// only for a hard date in its last days or past it while open (owner, 2026-12-10, answer 3).
private struct MilestoneDateText: View {
  let milestone: LineDetailScreen.Ahead.Milestone
  let screen: LineDetailScreen
  @Environment(\.locale) private var locale

  var body: some View {
    let day = LineDetailFormat.aheadDay(
      milestone.due, today: screen.today, timeZone: screen.timeZone, locale: locale)
    HStack(spacing: 6) {
      if milestone.isUrgent {
        Text(verbatim: day)
          .fontWeight(.semibold)
          .foregroundStyle(Tokens.dueText)
          .padding(.horizontal, 5)
          .background(Tokens.dueFill, in: RoundedRectangle(cornerRadius: 4))
      } else {
        Text(verbatim: day).foregroundStyle(.secondary)
      }
      Text(verbatim: "·").foregroundStyle(.secondary)
      Text(verbatim: LineDetailFormat.aheadWords(milestone.daysLeft, locale: locale))
        .foregroundStyle(.secondary)
    }
    .monospacedDigit()
  }
}

/// The Sources card, which holds the parent card (U-4), and the last 10 completions.
private struct LineDetailInspector: View {
  let screen: LineDetailScreen
  @Environment(\.locale) private var locale

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        LineSourcesCard(screen: screen)
        Text("Last 10 completions").font(.headline)
        if screen.completions.isEmpty {
          // The line's own last-activity words: `no completions since 6 July`, or `—`.
          LineDetailLastText(screen: screen, prefixed: false).foregroundStyle(.secondary)
        } else {
          Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
            ForEach(screen.completions) { row in
              GridRow {
                day(row.completedAt).foregroundStyle(.secondary).monospacedDigit()
                Text(verbatim: row.title).lineLimit(2)
                switch row.kind {
                case .session: Text("session").foregroundStyle(Tokens.rhythm)
                case .oneOff: Text("task").foregroundStyle(Tokens.progress)
                }
              }
              .font(.callout)
              .opensOnDoubleClick(.task(row.id))
            }
          }
        }
      }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private func day(_ date: Date) -> Text {
    if TodayFormat.calendar(screen.timeZone).isDate(date, inSameDayAs: screen.today) {
      return Text("Today")
    }
    return Text(
      verbatim: LineDetailFormat.completionDay(date, timeZone: screen.timeZone, locale: locale))
  }
}
