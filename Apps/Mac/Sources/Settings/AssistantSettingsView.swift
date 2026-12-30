import AIAdapter
import AppKit
import MoonShineCore
import SwiftUI

/// Settings → Assistant (`design/screens/settings-assistant.md`; LT3d-1): does it work, to whom
/// does a text go, what goes with it. Applied at once. Demo says that it sends nothing.
struct AssistantSettingsView: View {
  @Bindable var model: AppModel
  /// The model id as typed; committed on Return, on leaving the field, the tab and the window.
  @State private var modelDraft: String
  /// The pasted key: view state only, emptied on Save, on Esc and when the tab goes.
  @State private var keyDraft = ""
  /// `Replace…` turned the row back into the field; the old key stays until Save.
  @State private var isReplacing = false
  @State private var isRemoving = false
  @State private var marked: SettingsRow?
  @FocusState private var focused: SettingsRow?
  @Environment(\.openTarget) private var openTarget
  @Environment(\.locale) private var locale
  @Environment(\.timeZone) private var zone

  init(model: AppModel) {
    self.model = model
    _modelDraft = State(initialValue: model.assistant.model ?? "")
  }

  private var assistant: AssistantModel { model.assistant }
  private var words: AssistantWords { AssistantWords(locale: locale, zone: zone) }

  var body: some View {
    ScrollViewReader { proxy in
      Form {
        if model.source == .demo {
          Text("Demo never sends anything.")
        } else {
          feature
          provider
        }
      }
      .formStyle(.grouped)
      .frame(width: 640)
      .frame(maxHeight: 720)
      .modifier(
        LandsOnRow(tab: .assistant, model: model, proxy: proxy, marked: $marked, focus: $focused)
      )
      // A landing on the key before the look has answered finds no row yet: it ends here.
      .onChange(of: assistant.key == nil) {
        guard marked == .assistantKey, assistant.key != nil else { return }
        proxy.scrollTo(SettingsRow.assistantKey, anchor: .center)
        focused = .assistantKey
      }
    }
    .onChange(of: focused) { old, new in
      if old == .assistantModel, new != .assistantModel { commitModel() }
    }
    // As the tag fields of Rules: ⌘W and a switch of tabs may come without a focus change.
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) {
      _ in commitModel()
    }
    .onChange(of: model.settingsTab) { _, tab in
      if tab != .assistant { leave() }
    }
    .onDisappear(perform: leave)
  }

  private func commitModel() { modelDraft = assistant.commitModel(modelDraft) }

  private func leave() {
    commitModel()
    assistant.clearModelRefusal()
    endReplacing()
  }

  private func endReplacing() {
    keyDraft = ""
    isReplacing = false
    assistant.clearKeyNotice()
  }

  // MARK: Log by text

  private var feature: some View {
    Section("Log by text") {
      if let answer = assistant.answer(model.assistantInput(locale)) {
        Text(words.answer(answer)).fontWeight(.medium)
      }
      row(.assistantModel) {
        LabeledContent("Model") {
          HStack(spacing: 6) {
            TextField("Model", text: $modelDraft)
              .labelsHidden()
              .focused($focused, equals: .assistantModel)
              .onSubmit(commitModel)
            Menu {
              ForEach(ClaudeFacts.models, id: \.self) { id in
                Button {
                  modelDraft = assistant.commitModel(id)
                } label: {
                  Text(verbatim: id)
                }
              }
            } label: {
              Image(systemName: "chevron.up.chevron.down")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(Text("Model"))
          }
        }
      }
      if assistant.modelNotOffered { note(words.modelNotOffered) }
      if assistant.modelRefused {
        note(
          TodayFormat.localized(
            "Not a model id: only a–z, 0–9, “.” and “-”, up to 64", locale))
      }
      Picker(
        "Effort", selection: Binding(get: { assistant.effort }, set: { assistant.setEffort($0) })
      ) {
        Text("Low").tag(AIEffort.low)
        Text("Medium").tag(AIEffort.medium)
        Text("High").tag(AIEffort.high)
      }
      .pickerStyle(.segmented)
      caption(
        Text(
          "Higher effort takes longer and costs more. Any model id of this provider can be typed."))
    }
  }

  // MARK: The provider

  private var provider: some View {
    Section {
      facts
      consent
      key
    } header: {
      Text(verbatim: "\(ClaudeFacts.name) · \(ClaudeFacts.host)")
    } footer: {
      caption(Text(verbatim: words.pagesRead))
    }
  }

  private var facts: some View {
    // An id nobody checked, and no id at all, have no known terms.
    let terms = assistant.model.map(ClaudeFacts.terms) ?? .unknown
    return Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 8) {
      fact(Text("When"), Text("Only when you press Read, one text at a time"))
      fact(Text("What goes"), Text(verbatim: words.goes(model.assistantInput(locale).goes)))
      fact(Text("What never goes"), Text("Logged hours, tasks, notes, calendars"))
      fact(
        Text("Kept there"), Text(verbatim: words.keptThere(terms)), page: .retention,
        changed: assistant.changedSince(.keptThere))
      fact(
        Text("Training"), Text(verbatim: words.training(terms)), page: .training,
        changed: assistant.changedSince(.training))
    }
  }

  private func fact(
    _ name: Text, _ says: Text, page: ClaudeFacts.Page? = nil, changed: Date? = nil
  ) -> some View {
    GridRow {
      name.foregroundStyle(.secondary).frame(width: 112, alignment: .leading)
      VStack(alignment: .leading, spacing: 2) {
        says.fixedSize(horizontal: false, vertical: true)
        if let changed { Text(verbatim: words.changed(since: changed)).fontWeight(.medium) }
        if let page { pageButton(Text("their page"), page) }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .contain)
  }

  private func pageButton(_ label: Text, _ page: ClaudeFacts.Page) -> some View {
    Button {
      openTarget(.providerPage(page))
    } label: {
      label
    }
    .buttonStyle(.link)
  }

  private var consent: some View {
    row(.assistantConsent) {
      VStack(alignment: .leading, spacing: 2) {
        Toggle(
          isOn: Binding(get: { assistant.isConsentOn }, set: { setConsent($0) })
        ) {
          Text("Send my texts to \(ClaudeFacts.host)")
        }
        .toggleStyle(.switch)
        .disabled(assistant.model == nil)
        // The landing's focus, without Full Keyboard Access too, as the rows' first buttons.
        .focusable()
        .focused($focused, equals: .assistantConsent)
        .onKeyPress(.space) {
          guard assistant.model != nil else { return .ignored }
          setConsent(!assistant.isConsentOn)
          return .handled
        }
        caption(
          Text(
            verbatim: words.consent(
              assistant.consent, isOn: assistant.isConsentOn, model: assistant.model)))
      }
    }
  }

  /// Turned on with no key yet, the keyboard goes on to the key's field.
  private func setConsent(_ isOn: Bool) {
    assistant.setConsent(isOn)
    if assistant.isConsentOn, assistant.key == AssistantModel.KeyState.none {
      focused = .assistantKey
    }
  }

  // MARK: The key

  @ViewBuilder private var key: some View {
    if let state = assistant.key {
      row(.assistantKey) {
        VStack(alignment: .leading, spacing: 6) {
          if let says = words.key(state, now: Date()) {
            Text(verbatim: says)
              .fontWeight(needsALook(.assistantKey) ? .medium : nil)
              .fixedSize(horizontal: false, vertical: true)
          }
          if let notice = assistant.keyNotice {
            Text(verbatim: words.notice(notice)).fixedSize(horizontal: false, vertical: true)
          }
          if state == AssistantModel.KeyState.none || isReplacing {
            keyField
          } else {
            keyButtons(state)
          }
        }
        .disabled(assistant.isKeyBusy)
      }
      .confirmationDialog("Remove the key from the Keychain?", isPresented: $isRemoving) {
        Button("Remove") { Task { await assistant.removeKey() } }
        Button("Cancel", role: .cancel) {}
      }
    }
  }

  private var keyField: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 8) {
        SecureField("Paste the key", text: $keyDraft)
          .labelsHidden()
          .focused($focused, equals: .assistantKey)
          .onSubmit(save)
          .onExitCommand(perform: endReplacing)
          // `Replace…`: the field takes the keyboard once it is there.
          .onAppear { if isReplacing { focused = .assistantKey } }
        Button("Save", action: save).disabled(keyDraft.isEmpty)
      }
      caption(Text("It goes into this Mac’s Keychain, and MoonShine never shows it again."))
      pageButton(Text("Make a key"), .makeKey)
    }
  }

  /// The field is emptied before the Keychain is asked; it stays open only for another paste.
  private func save() {
    guard !keyDraft.isEmpty else { return }
    let pasted = keyDraft
    keyDraft = ""
    Task {
      await assistant.saveKey(pasted)
      if assistant.keyNotice != .notAKey { isReplacing = false }
    }
  }

  private func keyButtons(_ state: AssistantModel.KeyState) -> some View {
    HStack(spacing: 8) {
      let tries = state == .unreadable || state == .noAnswer
      if tries { first("Try Again") { Task { await assistant.tryKeyAgain() } } }
      if tries {
        Button("Replace…", action: replace)
      } else {
        first("Replace…", replace)
      }
      Button("Remove") { isRemoving = true }
    }
  }

  private func replace() {
    assistant.clearKeyNotice()
    isReplacing = true
  }

  /// The row's first button takes the landing's focus, and ↵ or Space presses it (`SourceRow`).
  private func first(_ label: LocalizedStringKey, _ act: @escaping () -> Void) -> some View {
    Button(label, action: act)
      .focusable()
      .focused($focused, equals: .assistantKey)
      .onKeyPress(keys: [.return, .space]) { _ in
        act()
        return .handled
      }
  }

  // MARK: Parts

  private func needsALook(_ row: SettingsRow) -> Bool {
    model.assistantRowsNeedingALook.contains(row)
  }

  /// A row to land on: its `●`, and the mark until the next click or key.
  private func row(_ row: SettingsRow, @ViewBuilder content: () -> some View) -> some View {
    content()
      .overlay(alignment: .topLeading) {
        if needsALook(row) { NeedsALookMark() }
      }
      .background {
        if marked == row { RoundedRectangle(cornerRadius: 6).fill(Tokens.selection).padding(-4) }
      }
      .id(row)
  }

  private func note(_ says: String) -> some View {
    Text(verbatim: says).fontWeight(.medium).fixedSize(horizontal: false, vertical: true)
  }

  private func caption(_ text: Text) -> some View {
    text.font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
  }
}
