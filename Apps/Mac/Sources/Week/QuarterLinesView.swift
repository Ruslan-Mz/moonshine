import MoonShineCore
import SwiftUI

/// Section 2 of the quarterly review (R1c, `design/screens/quarterly-review.md` § Layout 2):
/// rows under tier headers, a fact sub-line under the sparkline, Hours, Avg / week and Budget
/// side by side and never joined. Paused lines in the paused colour, as Lines.
struct QuarterLinesCard: View {
  let screen: QuarterReviewScreen

  /// Widths in pt (§ Layout 2; Hours and Avg / week as the year review measured them).
  private enum Width {
    static let line: CGFloat = 148
    static let weeks: CGFloat = 184
    static let sessions: CGFloat = 120
    static let tasks: CGFloat = 64
    static let hours: CGFloat = 80
    static let perWeek: CGFloat = 72
    static let budget: CGFloat = 108
  }

  var body: some View {
    let section = screen.lines
    VStack(alignment: .leading, spacing: 10) {
      Text(verbatim: screen.linesTitle).font(.system(size: 13, weight: .semibold))
      if screen.empty == .vaultNotRead, let empty = screen.emptyText {
        Text(verbatim: empty).foregroundStyle(.secondary)
      } else if section.groups.isEmpty {
        Text("No lines in the budget note").foregroundStyle(.secondary)
      } else {
        if let now = screen.budgetNoteNowText {
          Text(verbatim: now).font(.system(size: 11)).foregroundStyle(.tertiary)
        }
        table(section)
        if section.unreadable {
          Text("Stored hours can't be read — totals may be short")
            .font(.system(size: 11)).foregroundStyle(.secondary)
        }
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Tokens.card, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.cardBorder))
  }

  private func table(_ section: QuarterLinesSection) -> some View {
    // 8 pt between columns: 776 + 6 × 8 = 824 fits the 832 pt left at the default window with
    // the inspector shown (PR #105 round 1).
    Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 6) {
      GridRow {
        Text("Line").frame(width: Width.line, alignment: .leading)
        Text(verbatim: "").frame(width: Width.weeks)
        Text("Sessions · avg / week").frame(width: Width.sessions, alignment: .leading)
        Text("Tasks done").frame(width: Width.tasks, alignment: .trailing)
        Text("Hours").frame(width: Width.hours, alignment: .trailing)
        Text("Avg / week").frame(width: Width.perWeek, alignment: .trailing)
        Text("Budget").frame(width: Width.budget, alignment: .leading)
      }
      .font(.system(size: 11)).foregroundStyle(.tertiary)
      ForEach(section.groups) { group in
        GridRow {
          Text(verbatim: group.name).font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary).gridCellColumns(7).padding(.top, 6)
        }
        ForEach(group.rows) { row in
          GridRow {
            Text(verbatim: row.name).lineLimit(1)
            QuarterSparkline(weeks: row.weeks, label: screen.weeksLabel)
            Text(verbatim: row.sessions)
            Text(verbatim: row.tasks).gridColumnAlignment(.trailing)
            Text(verbatim: row.hours).gridColumnAlignment(.trailing)
            Text(verbatim: row.perWeek).gridColumnAlignment(.trailing)
            VStack(alignment: .leading, spacing: 0) {
              ForEach(row.budget, id: \.self) { Text(verbatim: $0) }
            }
          }
          .font(.system(size: 12))
          .foregroundStyle(row.isPaused ? Tokens.paused : .primary)
          if let fact = row.fact {
            GridRow {
              Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
              Text(verbatim: fact).font(.system(size: 11)).foregroundStyle(.secondary)
                .gridCellColumns(6)
            }
          }
        }
      }
    }
  }
}

/// One rhythm/progress pair per ISO week meeting the quarter, 4 pt bars 1 pt apart and 4 pt
/// between weeks, so 14 weeks fit 184 pt (R1c). A partial week sits on Lines' dashed backdrop;
/// an unknown or future week draws no bars over a dotted baseline. Never summed (O1).
struct QuarterSparkline: View {
  let weeks: [QuarterLine.Week]
  let label: String

  var body: some View {
    let heights = LinesFormat.bars(
      weeks.flatMap { week in
        week.isKnown && !week.isFuture ? [week.counts.rhythm, week.counts.progress] : [0, 0]
      })
    HStack(alignment: .bottom, spacing: 4) {
      ForEach(Array(weeks.enumerated()), id: \.offset) { index, week in
        let shown = week.isKnown && !week.isFuture
        HStack(alignment: .bottom, spacing: 1) {
          bar(shown ? heights[2 * index] : 0, Tokens.rhythm)
          bar(shown ? heights[2 * index + 1] : 0, Tokens.progress)
        }
        .frame(height: LinesFormat.chartHeight, alignment: .bottom)
        .overlay(alignment: .bottom) {
          if !shown {
            Rectangle().stroke(style: StrokeStyle(lineWidth: 1, dash: [1, 2]))
              .foregroundStyle(.tertiary).frame(height: 0.5)
          }
        }
        .background {
          if week.isPartial && shown {
            RoundedRectangle(cornerRadius: 2)
              .fill(Tokens.chipFill)
              .strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
              .padding(-1)
          }
        }
      }
    }
    .overlay(alignment: .bottom) {
      Rectangle().fill(.tertiary).frame(height: 0.5)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: label))
  }

  private func bar(_ height: Double, _ color: Color) -> some View {
    Rectangle().fill(color).frame(width: 4, height: height)
  }
}
