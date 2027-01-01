import Foundation
import MoonShineCore
import SwiftUI
import Testing

@testable import MoonShineMac

/// `‹ ›` and ⌘← ⌘→ on Horizons (`design/screens/horizons.md` § Which quarter; HZ-2): through
/// the quarters with a note and the running one, from wherever the page stands.
@Suite(.serialized) struct HorizonsStepperTests {
  static let q3 = ReviewPeriod.quarter(year: 2026, quarter: 3)
  static let q4 = ReviewPeriod.quarter(year: 2026, quarter: 4)
  static let q1 = ReviewPeriod.quarter(year: 2027, quarter: 1)

  @MainActor @Test func demoStepsThroughItsThreeQuarters() async throws {
    let overview = try await demoOverview()
    var shown: ReviewPeriod?
    let page = overview.horizons(of: overview.defaultHorizonsQuarter)
    let stepper = HorizonsStepper(
      steps: page.steps, defaultQuarter: overview.defaultHorizonsQuarter,
      shown: Binding(get: { shown }, set: { shown = $0 }))
    #expect(stepper.steps == [Self.q3, Self.q4, Self.q1])
    #expect(stepper.current == Self.q4)
    #expect(stepper.canStep(by: -1))
    stepper.step(by: -1)
    #expect(shown == Self.q3)
    #expect(!stepper.canStep(by: -1))
    stepper.step(by: -1)
    #expect(shown == Self.q3)
    stepper.step(by: 1)
    stepper.step(by: 1)
    #expect(shown == Self.q1)
    #expect(!stepper.canStep(by: 1))
    stepper.goToDefault()
    #expect(shown == nil)
    #expect(stepper.current == Self.q4)
  }

  /// A shown quarter outside the steps (after a switch of source) steps to its neighbours.
  @Test func aQuarterOutsideTheStepsStepsToItsNeighbours() {
    var shown: ReviewPeriod? = .quarter(year: 2027, quarter: 3)
    let stepper = HorizonsStepper(
      steps: [Self.q3, Self.q4, Self.q1], defaultQuarter: Self.q4,
      shown: Binding(get: { shown }, set: { shown = $0 }))
    #expect(!stepper.canStep(by: 1))
    stepper.step(by: -1)
    #expect(shown == Self.q1)
    shown = .quarter(year: 2025, quarter: 2)
    #expect(!stepper.canStep(by: -1))
    stepper.step(by: 1)
    #expect(shown == Self.q3)
  }
}
