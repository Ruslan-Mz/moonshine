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

/// The reviewed year and its bounds (R1-Y): ‹ stops at `Overview.reviewableYears`' first year,
/// › at the current one. Nil shown is the default year (`ReviewPeriod.defaultYear`).
struct YearStepper {
  let bounds: ClosedRange<Int>
  let defaultYear: Int
  let shown: Binding<Int?>

  init(_ overview: Overview, shown: Binding<Int?>) {
    bounds = overview.reviewableYears
    defaultYear = ReviewPeriod.defaultYear(now: overview.now, calendar: overview.calendar)
    self.shown = shown
  }

  var current: Int { clamped(shown.wrappedValue ?? defaultYear) }

  func canStep(by delta: Int) -> Bool { clamped(current + delta.signum()) != current }

  func step(by delta: Int) { shown.wrappedValue = clamped(current + delta.signum()) }

  func goToDefault() { shown.wrappedValue = nil }

  private func clamped(_ year: Int) -> Int { min(max(year, bounds.lowerBound), bounds.upperBound) }
}

/// The review's mode, remembered per window (`design/screens/year-review.md` § Mode and period).
enum ReviewMode: String {
  case quarter, year
}

extension FocusedValues {
  /// Set by the quarterly review in Quarter mode only, so the menu's steps step quarters there.
  @Entry var quarterStepper: QuarterStepper?
  /// Set by the review in Year mode only (R1-Y).
  @Entry var yearStepper: YearStepper?
  /// Set by the review in either mode, so ⌃⌘1 / ⌃⌘2 switch it there only (PR #102 round 1).
  @Entry var reviewMode: Binding<ReviewMode>?
}
