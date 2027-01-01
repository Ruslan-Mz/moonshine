import SwiftUI

/// The View menu's screen commands; a plain path for auto-merge (scripts/guard/plain-rules.mjs),
/// so a slice that adds a screen and its shortcut need not touch MoonShineApp.swift.
struct ViewCommands: Commands {
  let model: AppModel
  @FocusedValue(\.weekStepper) private var weekStepper
  @FocusedValue(\.quarterStepper) private var quarterStepper
  @FocusedValue(\.yearStepper) private var yearStepper
  @FocusedValue(\.horizonsStepper) private var horizonsStepper
  @FocusedValue(\.horizonsHome) private var horizonsHome
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings

  var body: some Commands {
    CommandGroup(before: .sidebar) {
      // From any screen; on Horizons, Line detail included, back to the quarter it opens on with
      // everything lit (HZ-2, `design/screens/horizons.md` § Keys).
      Button("Horizons") {
        model.selection = .horizons
        horizonsHome?.run()
      }
      .keyboardShortcut("0", modifiers: .command)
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
      // As the sidebar's last row (U-13); ⌘7 on the review goes back to the default quarter (R1,
      // owner 2026-12-13), or in Year mode to the default year (R1-Y).
      Button("Review") {
        model.selection = .quarterReview
        quarterStepper?.goToDefault()
        yearStepper?.goToDefault()
      }
      .keyboardShortcut("7", modifiers: .command)
      // The review in its first or second mode, from any screen, Settings included, which
      // brings the main window forward (owner, 2026-12-22, U-8; replaces "on the review only",
      // owner, 2026-12-14, PR #102 round 1). ⌘7 keeps the mode last shown.
      // Where a view has modes (Time's Day | Week, TM5), the pair will switch that view's instead
      // (owner, 2026-12-22, PR #116 round 1); until then it opens the review from Time too.
      Button("Quarter") { showReview(.quarter) }
        .keyboardShortcut("1", modifiers: [.control, .command])
      Button("Year") { showReview(.year) }
        .keyboardShortcut("2", modifiers: [.control, .command])
      Divider()
      // Week's steps (owner, 2026-11-28, as Month and Time step), or the review's quarters or
      // years (only one review mode sets its stepper): disabled on other screens.
      Button {
        step(by: -1)
      } label: {
        if yearStepper != nil {
          Text("Previous Year")
        } else {
          steppingQuarters ? Text("Previous Quarter") : Text("Previous Week")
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
          steppingQuarters ? Text("Next Quarter") : Text("Next Week")
        }
      }
      .keyboardShortcut(.rightArrow, modifiers: .command)
      .disabled(!canStep(by: 1))
      // Not `Go to Today`: the palette's command of that name opens Today (PR #77 round 1).
      Button("Go to This Week") { weekStepper?.goToThisWeek() }
        .disabled(weekStepper?.isCurrent ?? true)
      Divider()
      // The evening's rows (LT2c), from any screen or window, as ⌃⌘1 / ⌃⌘2 reach the review: Time
      // opens it, and he stays there (U-19a). The later Log by text opens the same window.
      Button("Add Time…") { showAddTime() }
        .keyboardShortcut("l", modifiers: .command)
        .disabled(model.addTime?.overview == nil)
      Divider()
      // ⌥⌘,: Settings on the next row a status note names, in the notes' order; off with no
      // note (U-12; `design/screens/settings.md` § From the status bar to the row).
      Button("What Needs a Look") {
        if model.lookAtNext() != nil { openSettings() }
      }
      .keyboardShortcut(",", modifiers: [.option, .command])
      .disabled(model.rowsNeedingALook.isEmpty)
      Divider()
    }
  }

  /// The review in `mode`, in the main window `RootView.reviewTarget()` names, or in a new one
  /// when none is open, so a request never waits for a later window (PR #116 round 1).
  private func showReview(_ mode: ReviewMode) {
    model.reviewModeRequest = mode
    if RootView.reviewTarget() == nil { openWindow(id: RootView.windowID) }
  }

  /// Time and the add-time window in the same main window, or in a new one (U-19a).
  private func showAddTime() {
    model.addTimeRequest = true
    if RootView.reviewTarget() == nil { openWindow(id: RootView.windowID) }
  }

  private func step(by delta: Int) {
    if let yearStepper {
      yearStepper.step(by: delta)
    } else if let quarterStepper {
      quarterStepper.step(by: delta)
    } else if let horizonsStepper {
      horizonsStepper.step(by: delta)
    } else {
      weekStepper?.step(by: delta)
    }
  }

  private func canStep(by delta: Int) -> Bool {
    yearStepper?.canStep(by: delta) ?? quarterStepper?.canStep(by: delta)
      ?? horizonsStepper?.canStep(by: delta) ?? weekStepper?.canStep(by: delta) ?? false
  }

  /// The review's quarters, or Horizons' (HZ-2).
  private var steppingQuarters: Bool { quarterStepper != nil || horizonsStepper != nil }
}

extension FocusedValues {
  /// Set by Week and Time only, so their steps are disabled on every other screen.
  @Entry var weekStepper: WeekStepper?
}

/// ⌘L's request for one main window (U-19a): the window that takes `AppModel.addTimeRequest`
/// sets it, and Time's add-time host opens the window once it shows, with that window's undo.
@MainActor @Observable final class AddTimeAsk {
  var pending = false
}

extension EnvironmentValues {
  /// Set by `RootView` for its window; nil elsewhere.
  @Entry var addTimeAsk: AddTimeAsk? = nil
}
