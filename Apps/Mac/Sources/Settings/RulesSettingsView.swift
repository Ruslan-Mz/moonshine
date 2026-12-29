import AppKit
import MoonShineCore
import SwiftUI

/// Settings → Rules (U-12; `design/screens/settings.md` § Tabs): Deadlines and Milestones, moved
/// from Data with their sentences unchanged.
struct RulesSettingsView: View {
  @Bindable var model: AppModel
  /// The deadline tag as typed, seeded with the stored one, so a commit before it is edited
  /// changes nothing; committed on Return, focus loss, any window resigning key, closing and
  /// leaving the tab, never per keystroke. Empty means the language's name, which the
  /// placeholder shows (U-5).
  @State private var tagDraft: String
  @FocusState private var tagFocused: Bool
  /// The milestone tag as typed (U-5), committed the same way.
  @State private var milestoneDraft: String
  @FocusState private var milestoneFocused: Bool

  init(model: AppModel) {
    self.model = model
    _tagDraft = State(initialValue: model.deadlineRule.typed)
    _milestoneDraft = State(initialValue: model.milestoneRule.typed)
  }

  var body: some View {
    Form {
      deadlines
      milestones
    }
    .formStyle(.grouped)
    .frame(width: 640)
    .frame(maxHeight: 720)
    .onChange(of: tagFocused) { _, focused in
      if !focused { commitTag() }
    }
    .onChange(of: milestoneFocused) { _, focused in
      if !focused { commitMilestone() }
    }
    // A click into the main window keeps the field's focus; ⌘W closes without a focus change.
    // Any window's notification commits: an unchanged draft writes nothing.
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) {
      _ in commitTags()
    }
    .onDisappear(perform: commitTags)
    // Whether an unselected tab keeps its view, so that neither trigger above runs on a switch,
    // is not known: leaving the tab commits too (U-12, decision 6).
    .onChange(of: model.settingsTab) { _, tab in
      if tab != .rules { commitTags() }
    }
  }

  /// `design/screens/settings.md` § Milestones (U-5).
  private var milestones: some View {
    Section("Milestones") {
      TextField("Tag", text: $milestoneDraft, prompt: Text(verbatim: model.milestoneRule.fallback))
        .focused($milestoneFocused)
        .onSubmit(commitMilestone)
      if let line = MilestoneTagLine(rule: model.milestoneRule, workspace: shownWorkspace) {
        Group {
          switch line {
          case .notFound(let tag):
            Text("No tag is named “\(tag)” — no milestones are shown")
          }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
      }
      Text("A task, action group or project with this tag and a due date is a milestone.")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
  }

  /// `design/screens/settings.md` § Deadlines.
  private var deadlines: some View {
    Section("Deadlines") {
      Picker(
        "Deadlines",
        selection: Binding(
          get: { model.deadlineRule.mode },
          set: { mode in
            // The draft is what was typed: an untouched field stores no name (U-5, finding 1).
            model.setDeadlineRule(
              DeadlineRule(mode: mode, tag: tagDraft, fallback: model.deadlineRule.fallback))
            tagDraft = model.deadlineRule.typed
          })
      ) {
        Text("All due dates").tag(DeadlineRule.Mode.allDueDates)
        Text("Due date + tag").tag(DeadlineRule.Mode.dueDateAndTag)
      }
      .pickerStyle(.radioGroup)
      .labelsHidden()
      if model.deadlineRule.mode == .dueDateAndTag {
        TextField("Tag", text: $tagDraft, prompt: Text(verbatim: model.deadlineRule.fallback))
          .focused($tagFocused)
          .onSubmit(commitTag)
        if let line = DeadlineTagLine(rule: model.deadlineRule, workspace: shownWorkspace) {
          Group {
            switch line {
            case .notFound(let tag):
              Text("No tag is named “\(tag)” — check the name; no due date is amber now")
            }
          }
          .font(.caption)
          .foregroundStyle(.secondary)
        }
      }
      Text("Only deadlines get the amber due badge. Other due dates are shown as plain text.")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
  }

  private var shownWorkspace: Workspace? {
    if case .loaded(let overview) = model.state { overview.workspace } else { nil }
  }

  /// The field shows the stored tag after it; an empty one shows the language's name as its
  /// placeholder.
  private func commitTag() {
    tagDraft = model.commitDeadlineTag(tagDraft)
  }

  private func commitMilestone() {
    milestoneDraft = model.commitMilestoneTag(milestoneDraft)
  }

  private func commitTags() {
    commitTag()
    commitMilestone()
  }
}
