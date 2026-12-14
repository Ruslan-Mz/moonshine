import MoonShineCore
import SwiftUI

/// The reviewed quarter and its bounds, for the toolbar and the View menu (R1): ‹ stops at the
/// first quarter the store can speak of (`Overview.reviewableQuarters`), › at the current one.
/// Nil shown is the default quarter (`ReviewPeriod.defaultQuarter`).
struct QuarterStepper {
  let bounds: ClosedRange<ReviewPeriod>
  let defaultQuarter: ReviewPeriod
  let shown: Binding<ReviewPeriod?>

  init(_ overview: Overview, shown: Binding<ReviewPeriod?>) {
    bounds = overview.reviewableQuarters
    defaultQuarter = .defaultQuarter(now: overview.now, calendar: overview.calendar)
    self.shown = shown
  }

  /// The quarter shown, inside the bounds.
  var current: ReviewPeriod { clamped(shown.wrappedValue ?? defaultQuarter) }

  var isDefault: Bool { current == clamped(defaultQuarter) }

  func canStep(by delta: Int) -> Bool { moved(by: delta) != current }

  func step(by delta: Int) { shown.wrappedValue = moved(by: delta) }

  func goToDefault() { shown.wrappedValue = nil }

  private func moved(by delta: Int) -> ReviewPeriod {
    clamped(delta < 0 ? current.previous : delta > 0 ? current.next : current)
  }

  private func clamped(_ period: ReviewPeriod) -> ReviewPeriod {
    min(max(period, bounds.lowerBound), bounds.upperBound)
  }
}

extension FocusedValues {
  /// Set by the quarterly review only, so the menu's steps step quarters there.
  @Entry var quarterStepper: QuarterStepper?
}
