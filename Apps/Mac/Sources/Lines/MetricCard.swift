import MoonShineCore
import SwiftUI

/// `design/components.md` § MetricCard: this week's count, eight weekly bars with the current
/// one at half opacity in a dashed outline, and the mean of the four weeks before it as a
/// dashed rule, never a third series. Drawn with shapes, as the sparkline is. The progress card
/// of a line with logged time adds an hours strip on the same weeks (U-4).
struct MetricCard: View {
  enum Kind {
    case rhythm, progress
  }

  let kind: Kind
  let metric: LineDetailScreen.Metric
  /// The hours strip; nil on Rhythm and for a line without logged time in the weeks.
  let hours: LineDetailScreen.Hours?
  /// The weeks, and the dates of `Mon–Thu`.
  let screen: LineDetailScreen
  @Environment(\.locale) private var locale
  /// Measured for `ChartRuleLabel.shift` (U-6): the bars' row, the strip's, and `n so far`.
  @State private var barsWidth: CGFloat = 0
  @State private var stripWidth: CGFloat = 0
  @State private var soFarWidth: CGFloat?

  static let chartHeight: CGFloat = 96
  /// Each strip's height when the card holds two (U-4).
  static let stripHeight: CGFloat = 64
  /// Two cards side by side fit the narrowest Line detail.
  static let minimumWidth: CGFloat = 230
  /// Between two weeks' bars, in every chart and the hints' columns.
  static let barSpacing: CGFloat = 8

  private var color: Color { kind == .rhythm ? Tokens.rhythm : Tokens.progress }
  private var barsHeight: CGFloat { hours == nil ? Self.chartHeight : Self.stripHeight }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 6) {
        RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
        switch kind {
        case .rhythm:
          Text("Rhythm").fontWeight(.semibold)
          Text("sessions per week").foregroundStyle(.secondary)
        case .progress:
          Text("Progress").fontWeight(.semibold)
          Text("tasks done per week").foregroundStyle(.secondary)
        }
      }
      .font(.callout)
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(metric.thisWeek, format: .number).font(.system(size: 30, weight: .bold))
          .monospacedDigit()
        context.font(.caption).foregroundStyle(.secondary)
      }
      chart
    }
    .padding(14)
    .frame(minWidth: Self.minimumWidth, maxWidth: .infinity, alignment: .leading)
    .background(Tokens.card, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.cardBorder))
  }

  /// `this week so far · Mon–Thu`.
  private var context: Text {
    guard let start = screen.weekStart else { return Text("this week so far") }
    let days = LineDetailFormat.daysSoFar(
      from: start, to: screen.today, timeZone: screen.timeZone, locale: locale)
    return Text("this week so far · \(days)")
  }

  private var chart: some View {
    let top = Double(max(metric.values.max() ?? 0, Int(metric.average.rounded(.up)), 1))
    let height = { (value: Double) in CGFloat(value / top) * barsHeight }
    let placement = ChartRuleLabel.placement(
      rule: metric.average, last: Double(metric.values.last ?? 0), top: top,
      chartHeight: barsHeight, lastBarLabel: ChartRuleLabel.labelsLastBar(kind))
    let shift = ChartRuleLabel.shift(
      width: barsWidth, count: metric.values.count, spacing: Self.barSpacing,
      lastLabelWidth: soFarWidth)
    return VStack(spacing: 4) {
      HStack(alignment: .bottom, spacing: Self.barSpacing) {
        ForEach(Array(metric.values.enumerated()), id: \.offset) { index, value in
          let isPartial = index == metric.values.count - 1
          bar(height: height(Double(value)), fill: color, isPartial: isPartial)
            .overlay(alignment: .top) {
              if isPartial {
                Text("\(value) so far").font(.caption2).foregroundStyle(.secondary)
                  .fixedSize().offset(y: -ChartRuleLabel.height)
                  .onGeometryChange(for: CGFloat.self, of: \.size.width) { soFarWidth = $0 }
              }
            }
        }
      }
      .frame(height: barsHeight, alignment: .bottom)
      .onGeometryChange(for: CGFloat.self, of: \.size.width) { barsWidth = $0 }
      .overlay(alignment: .bottom) {
        HorizontalRule().stroke(.secondary, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
          .frame(height: 1)
          .overlay(alignment: .bottomTrailing) {
            ruleLabel(
              Text("avg \(metric.average, format: .number.precision(.fractionLength(1)))"),
              placement, shift: shift)
          }
          .offset(y: -height(metric.average))
      }
      .overlay(alignment: .bottom) { Rectangle().fill(.tertiary).frame(height: 0.5) }
      if let hours { hoursStrip(hours).padding(.top, 6) }
      HStack(spacing: Self.barSpacing) {
        ForEach(screen.weeks, id: \.self) { week in
          Text("W\(week)").font(.caption2).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
        }
      }
    }
    .padding(.top, 14)
    .overlay { if let hours { weekHints(hours) } }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text("Last 8 weeks"))
    .accessibilityValue(
      Text(
        verbatim: hours.map {
          LineDetailFormat.chartValue(
            $0, tasks: metric.values, weeks: screen.weeks, locale: locale)
        } ?? ""))
  }

  /// A week's bar; the current one at half opacity in a dashed outline.
  private func bar(height: CGFloat, fill: Color, isPartial: Bool) -> some View {
    Rectangle().fill(fill)
      .frame(height: height)
      .opacity(isPartial ? 0.5 : 1)
      .overlay {
        if isPartial {
          Rectangle().strokeBorder(color, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
            .frame(height: max(height, 2))
        }
      }
  }

  /// Hours per week under the tasks (U-4), with the budget as a dotted rule: a fact, never a
  /// shortfall, in no other colour (CLAUDE.md rule 8). "h" sits next to logged minutes and the
  /// owner's own budget only.
  private func hoursStrip(_ hours: LineDetailScreen.Hours) -> some View {
    let top = Double(hours.top)
    let height = { (minutes: Int) in CGFloat(Double(minutes) / top) * Self.stripHeight }
    let thisWeek = ActivityWords.length(hours.minutes.last ?? 0, locale)
    let shift = ChartRuleLabel.shift(
      width: stripWidth, count: hours.minutes.count, spacing: Self.barSpacing,
      lastLabelWidth: nil)
    return VStack(alignment: .leading, spacing: 4) {
      Text("hours per week · \(thisWeek) this week so far")
        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
      HStack(alignment: .bottom, spacing: Self.barSpacing) {
        ForEach(Array(hours.minutes.enumerated()), id: \.offset) { index, minutes in
          bar(
            height: height(minutes), fill: color.opacity(0.55),
            isPartial: index == hours.minutes.count - 1)
        }
      }
      .frame(height: Self.stripHeight, alignment: .bottom)
      .onGeometryChange(for: CGFloat.self, of: \.size.width) { stripWidth = $0 }
      .overlay(alignment: .bottom) {
        if let budget = hours.budgetMinutes {
          let placement = ChartRuleLabel.placement(
            rule: Double(budget), last: Double(hours.minutes.last ?? 0), top: top,
            chartHeight: Self.stripHeight, lastBarLabel: ChartRuleLabel.labelsLastBar(nil))
          HorizontalRule().stroke(.secondary, style: StrokeStyle(lineWidth: 1, dash: [1, 2]))
            .frame(height: 1)
            .overlay(alignment: .bottomTrailing) {
              ruleLabel(
                Text("budget \(ActivityWords.length(budget, locale))"), placement, shift: shift)
            }
            .offset(y: -height(budget))
        }
      }
      .overlay(alignment: .bottom) { Rectangle().fill(.tertiary).frame(height: 0.5) }
    }
  }

  /// A rule's label (U-6, `ChartRuleLabel`): over the last column when that is clear, else left
  /// of it on its rule, on a patch of the card's colour so it reads over a bar (owner,
  /// 2026-12-14).
  private func ruleLabel(
    _ text: Text, _ placement: ChartRuleLabel.Placement, shift: CGFloat
  ) -> some View {
    text.font(.caption2).foregroundStyle(.secondary).fixedSize()
      .padding(.horizontal, 2)
      .background(Tokens.card, in: RoundedRectangle(cornerRadius: 2))
      .offset(x: placement == .beforeLastBar ? -shift : 0, y: -ChartRuleLabel.gap)
  }

  /// One column per week carries its tooltip, `6 h 40 min · 5 days · 1 task`, with an empty
  /// hint as U-2's: the chart's value already reads the weeks (the owner's live check confirms).
  private func weekHints(_ hours: LineDetailScreen.Hours) -> some View {
    HStack(spacing: Self.barSpacing) {
      ForEach(Array(hours.minutes.indices), id: \.self) { index in
        Color.clear.contentShape(Rectangle())
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .help(Text(verbatim: hint(hours, index)))
          .accessibilityHint(Text(verbatim: ""))
      }
    }
  }

  private func hint(_ hours: LineDetailScreen.Hours, _ index: Int) -> String {
    LineDetailFormat.weekHint(
      minutes: hours.minutes[index], days: hours.days[index],
      tasks: metric.values.indices.contains(index) ? metric.values[index] : 0, locale: locale)
  }
}

/// A line across the middle of its frame, for a dashed rule.
private struct HorizontalRule: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.move(to: CGPoint(x: rect.minX, y: rect.midY))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
    }
  }
}
