import SwiftUI

/// The View menu's screen commands; a plain path for auto-merge (scripts/guard/plain-rules.mjs),
/// so a slice that adds a screen and its shortcut need not touch MoonShineApp.swift.
struct ViewCommands: Commands {
  let model: AppModel
  @FocusedValue(\.weekStepper) private var weekStepper
  @FocusedValue(\.quarterStepper) private var quarterStepper
  @FocusedValue(\.yearStepper) private var yearStepper
  @FocusedValue(\.reviewMode) private var reviewMode

  var body: some Commands {
    CommandGroup(before: .sidebar) {
      // ⌘3 comes with Month in the usage period.
      Button("Today") { model.selection = .today }
        .keyboardShortcut("1", modifiers: .command)
      Button("Week") {
        model.selection = .week
        // ⌘2 on Week goes back to this week, as it opens Week on it.
        weekStepper?.goToThisWeek()
      }
      .keyboardShortcut("2", modifiers: .command)
      Button("Lines") { model.selection = .lines }
        .keyboardShortcut("4", modifiers: .command)
      // ⌘5 stays reserved for Plan (`design/screens/time.md`).
      Button("Time") {
        model.selection = .time
        // ⌘6 on Time goes back to this week, as ⌘2 does on Week.
        weekStepper?.goToThisWeek()
      }
      .keyboardShortcut("6", modifiers: .command)
      // No sidebar row; ⌘7 on the review goes back to the default quarter (R1, owner 2026-12-13),
      // or in Year mode to the default year (R1-Y).
      Button("Quarterly Review") {
        model.selection = .quarterReview
        quarterStepper?.goToDefault()
        yearStepper?.goToDefault()
      }
      .keyboardShortcut("7", modifiers: .command)
      // The view's first and second mode, on the review only; Time's modes take the same pair
      // when Day or Routine arrives (owner, PR #102 round 1). ⌘7 keeps the mode last shown.
      Button("Quarter") { reviewMode?.wrappedValue = .quarter }
        .keyboardShortcut("1", modifiers: [.control, .command])
        .disabled(reviewMode == nil)
      Button("Year") { reviewMode?.wrappedValue = .year }
        .keyboardShortcut("2", modifiers: [.control, .command])
        .disabled(reviewMode == nil)
      Divider()
      // Week's steps (owner, 2026-11-28, as Month and Time step), or the review's quarters or
      // years (only one review mode sets its stepper): disabled on other screens.
      Button {
        step(by: -1)
      } label: {
        if yearStepper != nil {
          Text("Previous Year")
        } else {
          quarterStepper == nil ? Text("Previous Week") : Text("Previous Quarter")
        }
      }
      .keyboardShortcut(.leftArrow, modifiers: .command)
      .disabled(!canStep(by: -1))
      Button {
        step(by: 1)
      } label: {
        if yearStepper != nil {
          Text("Next Year")
        } else {
          quarterStepper == nil ? Text("Next Week") : Text("Next Quarter")
        }
      }
      .keyboardShortcut(.rightArrow, modifiers: .command)
      .disabled(!canStep(by: 1))
      // Not `Go to Today`: the palette's command of that name opens Today (PR #77 round 1).
      Button("Go to This Week") { weekStepper?.goToThisWeek() }
        .disabled(weekStepper?.isCurrent ?? true)
      Divider()
    }
  }

  private func step(by delta: Int) {
    if let yearStepper {
      yearStepper.step(by: delta)
    } else if let quarterStepper {
      quarterStepper.step(by: delta)
    } else {
      weekStepper?.step(by: delta)
    }
  }

  private func canStep(by delta: Int) -> Bool {
    yearStepper?.canStep(by: delta) ?? quarterStepper?.canStep(by: delta)
      ?? weekStepper?.canStep(by: delta) ?? false
  }
}

extension FocusedValues {
  /// Set by Week and Time only, so their steps are disabled on every other screen.
  @Entry var weekStepper: WeekStepper?
}
