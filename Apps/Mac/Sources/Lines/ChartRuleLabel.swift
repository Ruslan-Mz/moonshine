import CoreGraphics

/// Where a chart's rule label (`avg`, `budget`) sits, the same in all three of `MetricCard`'s
/// charts (U-6; `design/components.md` § MetricCard): over the last column, as before, only
/// when it is clear of what that column holds; otherwise left of it, on its own rule.
enum ChartRuleLabel {
  enum Placement: Equatable {
    case overLastBar
    case beforeLastBar
  }

  /// A caption2 label's height: the `so far` label's offset in `MetricCard`.
  static let height: CGFloat = 14
  /// The rule label's gap above its rule.
  static let gap: CGFloat = 3
  /// The dashed outline's least height, drawn even for an empty current week.
  static let outline: CGFloat = 2

  /// Rhythm and Progress label their current bar `n so far`; the hours strip (nil) does not.
  static func labelsLastBar(_ kind: MetricCard.Kind?) -> Bool {
    kind != nil
  }

  /// `rule` and `last` in the chart's units, `top` its highest unit, `chartHeight` in points.
  /// Over the last bar only when the label's bottom (rule + gap) is at or above the top of what
  /// the last column holds: the bar (at least its outline), plus its label when it has one.
  static func placement(
    rule: Double, last: Double, top: Double, chartHeight: CGFloat, lastBarLabel: Bool
  ) -> Placement {
    let points = { (value: Double) -> CGFloat in
      guard top > 0, value.isFinite, value > 0 else { return 0 }
      return CGFloat(min(value, top) / top) * chartHeight
    }
    let obstacle = max(points(last), outline) + (lastBarLabel ? height : 0)
    return points(rule) + gap >= obstacle ? .overLastBar : .beforeLastBar
  }

  /// How far left `beforeLastBar` moves the label: past the last column and one gap, and past
  /// the last bar's label when that is wider than its column: centred on the bar, it reaches
  /// (label − column) / 2 past the bar's leading edge. 0 for no column or no width.
  static func shift(
    width: CGFloat, count: Int, spacing: CGFloat, lastLabelWidth: CGFloat?
  ) -> CGFloat {
    guard count > 0, width > 0 else { return 0 }
    let column = max((width - CGFloat(count - 1) * spacing) / CGFloat(count), 0)
    let overhang = max(((lastLabelWidth ?? 0) - column) / 2, 0)
    return column + overhang + spacing
  }
}
