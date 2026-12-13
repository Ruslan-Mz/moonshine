import SwiftUI

/// The View menu's screen commands; a plain path for auto-merge (scripts/guard/plain-rules.mjs),
/// so a slice that adds a screen and its shortcut need not touch MoonShineApp.swift.
struct ViewCommands: Commands {
  let model: AppModel
  @FocusedValue(\.weekStepper) private var weekStepper
  @FocusedValue(\.quarterStepper) private var quarterStepper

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
      // No sidebar row; ⌘7 on the review goes back to the default quarter (R1, owner 2026-12-13).
      Button("Quarterly Review") {
        model.selection = .quarterReview
        quarterStepper?.goToDefault()
      }
      .keyboardShortcut("7", modifiers: .command)
      Divider()
      // Week's steps (owner, 2026-11-28, as Month and Time step), or the review's quarters:
      // disabled on other screens.
      Button {
        if let quarterStepper { quarterStepper.step(by: -1) } else { weekStepper?.step(by: -1) }
      } label: {
        quarterStepper == nil ? Text("Previous Week") : Text("Previous Quarter")
      }
      .keyboardShortcut(.leftArrow, modifiers: .command)
      .disabled(!canStep(by: -1))
      Button {
        if let quarterStepper { quarterStepper.step(by: 1) } else { weekStepper?.step(by: 1) }
      } label: {
        quarterStepper == nil ? Text("Next Week") : Text("Next Quarter")
      }
      .keyboardShortcut(.rightArrow, modifiers: .command)
      .disabled(!canStep(by: 1))
      // Not `Go to Today`: the palette's command of that name opens Today (PR #77 round 1).
      Button("Go to This Week") { weekStepper?.goToThisWeek() }
        .disabled(weekStepper?.isCurrent ?? true)
      Divider()
    }
  }

  private func canStep(by delta: Int) -> Bool {
    quarterStepper?.canStep(by: delta) ?? weekStepper?.canStep(by: delta) ?? false
  }
}

extension FocusedValues {
  /// Set by Week and Time only, so their steps are disabled on every other screen.
  @Entry var weekStepper: WeekStepper?
}
