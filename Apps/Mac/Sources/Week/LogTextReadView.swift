import MoonShineCore
import SwiftUI

/// The text that was read, in the Add time window (`design/screens/log-by-text.md` § Layout 3–5):
/// its strip, its rows and the footer. The window's other half, and the way into it, come with
/// LT4b-3.
struct LogTextReadView: View {
  let model: LogTextModel
  /// The Time window's: a sheet has its own, and ⌘Z on Time undoes the confirmation.
  let undoManager: UndoManager?
  let close: @MainActor () -> Void
  let stored: @MainActor () -> Void
  @Environment(\.locale) private var locale
  @FocusState private var focus: LogTextFocus?
  /// The row the keyboard came to last; it stays chosen while a button has it.
  @State private var chosen: TextRowID?
  /// The list has the keyboard while no row does: nothing is marked, or nothing is left to answer.
  @FocusState private var isListFocused: Bool

  var body: some View {
    let isField = focus?.part == .line || focus?.part == .time
    let page = model.page(typing: isField ? focus?.row : nil)
    VStack(spacing: 0) {
      strip
      Divider()
      if let page { rows(page) }
      Divider()
      footer(page)
    }
    .background {
      keys
      Color.clear.focusable().focusEffectDisabled().focused($isListFocused)
        .accessibilityHidden(true)
    }
    // Not a shortcut: as `.delete` the Mac's Backspace never matches it, and as U+007F plain ⌘⌫,
    // which deletes one row, matches it too.
    .onKeyPress(phases: [.down, .repeat], action: listKey)
    // Each time the rows come, and not as they appear: a field that is not in the window yet takes
    // no keyboard.
    .task(id: page == nil) {
      let page = model.page()
      if page?[chosen] == nil { chosen = nil }
      await Task.yield()
      if focus == nil { go(to: page?.first) }
    }
    .onChange(of: page?.rows.map(\.id) ?? []) { old, new in
      // `Undo the earlier list` gives every row a new id.
      guard old.count == new.count, let chosen, let index = old.firstIndex(of: chosen),
        new[index] != chosen
      else { return }
      let part = focus?.part
      Task {
        await Task.yield()
        go(to: model.page()?[new[index]], part: part)
      }
    }
    .onChange(of: focus) { old, new in
      if let old, old.part == .line, old != new { model.leaveLine(old.row) }
      if let new { chosen = new.row }
    }
  }

  private func go(to row: LogTextPage.Row?, part: LogTextFocus.Part? = nil) {
    guard let row else {
      // The answers are gone with the last question, as `Keep your words` is once it is pressed,
      // and the keyboard with them.
      if focus == nil || focus?.part == .answers || focus?.part == .words { isListFocused = true }
      return
    }
    chosen = row.id
    focus = LogTextFocus(row: row.id, part: part.map(row.part(from:)) ?? row.part)
  }

  /// ⇧⌘⌫ wherever the keyboard is, and the rows' keys while the list has it. A held ⌘⌫ deletes
  /// one row: its repeats would clear the field the keyboard came to.
  private func listKey(_ press: KeyPress) -> KeyPress.Result {
    let keys = AddTimeFocus.keys(press.modifiers)
    if AddTimeFocus.isBackspace(press.key), keys.contains(.command) {
      if press.phase == .repeat { return .handled }
      if keys.contains(.shift) {
        guard !model.isStoring else { return .ignored }
        model.discard()
        return .handled
      }
      guard isListFocused, let chosen else { return .ignored }
      delete(chosen)
      return .handled
    }
    guard isListFocused, press.isPlain, let page = model.page() else { return .ignored }
    switch press.key {
    case .downArrow: go(to: page.row(1, from: chosen))
    case .upArrow: go(to: page.row(-1, from: chosen))
    case .tab: go(to: page[chosen] ?? page.rows.first)
    default: return .ignored
    }
    return .handled
  }

  // MARK: The strip

  /// Three lines whatever the text's length, so the rows never move with it.
  private var strip: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 12) {
        Text(
          verbatim: LogTextWords.source(
            sentencesWithoutRow: model.current.reading?.sentencesWithoutRow ?? 0, locale)
        )
        .foregroundStyle(Tokens.tertiary).lineLimit(1)
        Spacer(minLength: 0)
        action("Edit Text", key: "⌥⌘E") { model.editText() }
          .keyboardShortcut("e", modifiers: [.command, .option])
        action("Discard", key: "⇧⌘⌫") { model.discard() }
      }
      .font(.system(size: 11.5))
      .frame(height: 20)
      ScrollView {
        Text(verbatim: model.current.reading?.text ?? "")
          .font(.system(size: 13)).lineSpacing(3).foregroundStyle(Tokens.secondary)
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .frame(height: 57)
      if model.waitingEdit {
        Text("Your edit waits until you quit · ⌥⌘E")
          .font(.system(size: 11.5)).foregroundStyle(Tokens.secondary)
      }
    }
    .padding(EdgeInsets(top: 8, leading: 16, bottom: 10, trailing: 16))
  }

  private func action(
    _ title: LocalizedStringKey, key: String, run: @escaping @MainActor () -> Void
  ) -> some View {
    Button(action: run) {
      HStack(spacing: 5) {
        Text(title).foregroundStyle(.tint)
        Text(verbatim: key).foregroundStyle(Tokens.tertiary)
      }
    }
    .buttonStyle(.plain)
    .disabled(model.isStoring)
  }

  // MARK: The rows

  private func rows(_ page: LogTextPage) -> some View {
    VStack(spacing: 0) {
      LogTextColumns(
        mark: Text(verbatim: ""), activity: Text("Activity"), line: Text("Line"),
        time: Text("Time"), length: Text(verbatim: "")
      )
      .font(.system(size: 11)).foregroundStyle(Tokens.tertiary)
      .frame(height: 20)
      .padding(.horizontal, 16)
      Divider().padding(.horizontal, 10)
      ScrollViewReader { proxy in
        ScrollView {
          VStack(spacing: 0) {
            ForEach(page.items) { item(_: $0, in: page) }
          }
          .padding(.horizontal, 10)
          .overlayPreferenceValue(AddTimeListKey.self) { open in
            if let open { AddTimeOpenListView(open: open) }
          }
        }
        .onChange(of: chosen) { _, row in if let row { proxy.scrollTo(AnyHashable(row)) } }
      }
    }
    .padding(.top, 4)
  }

  @ViewBuilder private func item(_ item: LogTextPage.Item, in page: LogTextPage) -> some View {
    switch item {
    case .day(let day, _):
      HStack(spacing: 8) {
        Text(verbatim: LogTextWords.day(day, model.zone, locale))
          .font(.system(size: 11, weight: .semibold)).foregroundStyle(Tokens.tertiary)
          .accessibilityAddTraits(.isHeader)
        Rectangle().fill(Tokens.cardBorder).frame(height: 1)
      }
      .frame(height: 18).padding(.horizontal, 6)
    case .gap(_, let minutes):
      HStack(spacing: 6) {
        Hatch().stroke(Tokens.hatch, lineWidth: 1).frame(width: 12, height: 8).clipped()
          .overlay(Rectangle().stroke(Tokens.hatch, lineWidth: 1))
        Text("no entry · \(AddTimeWords.length(minutes, locale))")
          .font(.system(size: 11)).foregroundStyle(Tokens.tertiary)
      }
      .frame(maxWidth: .infinity, minHeight: 14, alignment: .leading)
      .padding(.leading, 6 + LogTextColumns<Text, Text, Text, Text, Text>.timeStart)
    case .row(let row):
      LogTextRowView(
        model: model, row: row, isLow: (page.rows.firstIndex { $0.id == row.id } ?? 0) > 3,
        isChosen: chosen == row.id, focus: $focus,
        go: { go(to: $0, part: $1) }, delete: delete)
    }
  }

  // MARK: The footer and the keys

  private func footer(_ page: LogTextPage?) -> some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 3) {
        said(page).font(.system(size: 12.5)).monospacedDigit()
        let keys: LocalizedStringKey =
          focus?.part == .answers
          ? "←→ choose · ↩ pick, then the next row to look at · ⌥⌘↓ ⌥⌘↑ next, previous"
          : "⌥⌘↓ ⌥⌘↑ rows to look at · ↑↓ row · ⌘⌫ delete row · ⌘↩ confirm"
        Text(keys).font(.system(size: 11)).foregroundStyle(Tokens.tertiary).lineLimit(1)
          .help(Text(keys))
      }
      Spacer(minLength: 0)
      if model.footer == .earlierListStored || model.footer == .earlierNotUndone {
        Button("Undo the earlier list") { Task { await model.undoEarlier() } }
      }
      Button("Close", action: close).keyboardShortcut(.cancelAction)
      Button("Confirm", action: confirm)
        .keyboardShortcut(.return, modifiers: .command)
        .buttonStyle(.borderedProminent)
        .disabled(model.isStoring || model.check?.problems.isEmpty != true)
    }
    .padding(.horizontal, 16)
    .frame(height: 58)
  }

  /// What ⌘↩ did, else why nothing can be stored, else the totals.
  private func said(_ page: LogTextPage?) -> Text {
    if let footer = model.footer {
      return Text(verbatim: LogTextWords.footer(footer, locale)).fontWeight(.medium)
    }
    if let problem = model.check?.problems.first, let reading = model.current.reading {
      return Text(verbatim: LogTextWords.problem(problem, of: reading, locale)).fontWeight(.medium)
    }
    guard let page else { return Text(verbatim: "") }
    let totals = LogTextWords.totals(page, locale)
    var text = Text(verbatim: totals.rows)
    if let ask = totals.toAnswer {
      text = Text("\(text) · \(Text(verbatim: ask).fontWeight(.semibold))")
    }
    if let look = totals.toLookAt { text = Text("\(text) · \(Text(verbatim: look))") }
    return text
  }

  private func confirm() {
    Task {
      if await model.confirm(undoManager: undoManager) {
        stored()
      } else if case .toAnswer = model.footer {
        go(to: model.page()?.first)
      }
    }
  }

  /// The keys no visible button has. On buttons, so they are the same in the Russian layout.
  private var keys: some View {
    Group {
      Button("") { go(to: model.page()?.marked(1, from: chosen)) }
        .keyboardShortcut(.downArrow, modifiers: [.command, .option])
      Button("") { go(to: model.page()?.marked(-1, from: chosen)) }
        .keyboardShortcut(.upArrow, modifiers: [.command, .option])
    }
    .opacity(0)
    .accessibilityHidden(true)
  }

  private func delete(_ id: TextRowID) {
    let page = model.page()
    let next = page?.row(1, from: id) ?? page?.row(-1, from: id)
    model.correct { $0.delete(id) }
    // A wake deleted takes its Sleep row along.
    let left = model.page()
    go(to: left?[next?.id] ?? left?.rows.last)
  }
}

extension KeyPress {
  /// With no ⌘ ⌥ ⌃ ⇧. An arrow key has modifiers of its own.
  var isPlain: Bool { modifiers.isDisjoint(with: [.command, .option, .control, .shift]) }
}

/// The columns of a row, its head's too: the mark's margin, then the widths of the artboards.
struct LogTextColumns<Mark: View, Activity: View, Line: View, Time: View, Length: View>: View {
  let mark: Mark
  let activity: Activity
  let line: Line
  let time: Time
  let length: Length

  static var timeStart: CGFloat { 16 + 214 + 196 }

  var body: some View {
    HStack(spacing: 0) {
      mark.frame(width: 16, alignment: .leading)
      activity.frame(width: 214, alignment: .leading)
      line.frame(width: 196, alignment: .leading)
      time.frame(width: 150, alignment: .leading)
      length.frame(maxWidth: .infinity, alignment: .trailing)
    }
    .lineLimit(1)
  }
}
