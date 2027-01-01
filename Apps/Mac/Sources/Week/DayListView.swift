import MoonShineCore
import SwiftUI

/// The day's list in the add-time window (⌘E, U-19a; `design/screens/add-time.md` § The day's
/// list, board `AddTime-EveryDay-List`): in the middle of the sheet, in place of the rows. ↑↓
/// choose, ↩ opens a typed entry and ↩ again stores it, Esc leaves it, ⌘⌫ deletes, ⌘Z brings it
/// back. The phone's and the workbook's are read only.
struct DayListView: View {
  let list: DayListModel
  let window: AddTimeModel
  @Environment(\.locale) private var locale
  @FocusState private var field: Field?
  @FocusState private var listHasKeyboard: Bool
  /// The Line field's completion: the chosen match, and whether Esc closed the list.
  @State private var lineChoice: Int?
  @State private var lineDismissed = false

  enum Field: Hashable { case time, activity, line }

  var body: some View {
    let items = list.items
    let lines = window.context?.lines ?? []
    VStack(spacing: 0) {
      ScrollViewReader { proxy in
        ScrollView {
          Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
            GridRow {
              Text("Time")
              Text("Activity")
              Text("Line")
              Text(verbatim: "")
              Text("From (where an entry comes from)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
              if item.span == nil, index == items.firstIndex(where: { $0.span == nil }) {
                GridRow {
                  Text("Without a time").font(.caption).foregroundStyle(.secondary)
                    .gridCellColumns(5)
                }
              }
              row(item, index: index, lines: lines).id(index)
            }
          }
          .padding(.horizontal, 16)
          .padding(.vertical, 10)
        }
        .onAppear { if let selected = list.selected { proxy.scrollTo(selected) } }
        .onChange(of: list.selected) { _, selected in
          if let selected { proxy.scrollTo(selected) }
        }
      }
      Divider()
      footer(items)
    }
    .background { undoKey }
    .focusable()
    .focusEffectDisabled()
    .focused($listHasKeyboard)
    .onAppear { listHasKeyboard = true }
    .onKeyPress(phases: .down) { press in handle(press) }
    // A stored or left entry gives the keyboard back to the list (PR #145 round 1).
    .onChange(of: list.edit == nil) { _, closed in
      guard closed else { return }
      field = nil
      listHasKeyboard = true
    }
    // An open entry a re-read took away is left (PR #145 round 1).
    .onChange(of: items.map { $0.rows.map(\.id) }) { list.settle() }
  }

  /// ⌘Z as a key equivalent of the sheet, so it comes before Edit ▸ Undo, which acts on the
  /// sheet's own manager, and under any keyboard layout (PR #145 round 1). Off while a field is
  /// open: there ⌘Z is the field's typing.
  private var undoKey: some View {
    Button {
      list.undoLast()
    } label: {
      Text(verbatim: "")
    }
    .keyboardShortcut("z", modifiers: .command)
    .disabled(list.edit != nil)
    .opacity(0)
    .frame(width: 0, height: 0)
    .accessibilityHidden(true)
  }

  // MARK: Rows

  @ViewBuilder
  private func row(_ item: DayListItem, index: Int, lines: [Line]) -> some View {
    let chosen = index == list.selected
    if chosen, let edit = list.edit, edit.item.rows.map(\.id) == item.rows.map(\.id) {
      openRow(edit, lines: lines)
    } else {
      GridRow {
        let subject = AddTimeWords.subject(item.first.subject, lines: lines, locale)
        Text(verbatim: time(item))
        Text(verbatim: DayListWords.name(item, subject: subject)).lineLimit(1)
        Text(verbatim: subject).lineLimit(1)
        Text(verbatim: AddTimeWords.length(item.minutes, locale))
        DayListWords.from(item.from)
      }
      .monospacedDigit()
      .padding(.vertical, 2)
      .background(chosen ? Tokens.selection : .clear)
      .contentShape(Rectangle())
      .onTapGesture { list.select(index) }
      if chosen, let sentence = DayListWords.notChangedHere(item) {
        GridRow {
          Text(sentence).font(.caption).foregroundStyle(.secondary).gridCellColumns(5)
        }
      }
    }
  }

  private func time(_ item: DayListItem) -> String {
    guard let span = item.span, let zone = item.first.clock?.timeZone else { return "" }
    return "\(AddTimeWords.clock(span.start, zone))–\(AddTimeWords.clock(span.end, zone))"
  }

  /// The opened entry: the rows' fields, with the keyboard in the time.
  @ViewBuilder
  private func openRow(_ edit: DayListEdit, lines: [Line]) -> some View {
    let check = list.check
    let matches = lineMatches(edit, lines: lines)
    GridRow {
      TextField(
        "Time",
        text: Binding(get: { edit.time }, set: { text in list.update { $0.time = text } })
      )
      .focused($field, equals: .time)
      .onSubmit { Task { await list.store() } }
      .onKeyPress(phases: .down) { press in fieldKey(press, .time, matches: []) }
      .frame(width: 110)
      TextField(
        "Activity",
        text: Binding(get: { edit.activity }, set: { text in list.update { $0.activity = text } })
      )
      .focused($field, equals: .activity)
      .onSubmit { Task { await list.store() } }
      .onKeyPress(phases: .down) { press in fieldKey(press, .activity, matches: []) }
      // A text field, as the rows' Line, so Tab reaches it with macOS's default settings (PR #145
      // round 1): a pop-up button is in the Tab loop only with Keyboard navigation on.
      TextField(
        "Line",
        text: Binding(
          get: { lineText(edit, lines: lines) },
          set: { text in
            list.update { $0.line = AddTimeLineText.choice(text, lines: lines, locale) }
            lineChoice = nil
            lineDismissed = false
          })
      )
      .focused($field, equals: .line)
      .onSubmit { Task { await list.store() } }
      .onKeyPress(phases: .down) { press in fieldKey(press, .line, matches: matches) }
      Text(verbatim: check?.minutes.map { AddTimeWords.length($0, locale) } ?? "")
        .monospacedDigit()
      DayListWords.from(edit.item.from)
    }
    .onAppear { field = .time }
    if field == .line, !lineDismissed, !matches.isEmpty {
      GridRow {
        Color.clear.frame(width: 0, height: 0).gridCellColumns(2)
        AddTimeCompletionList(
          sections: [
            .init(
              title: nil,
              items: matches.map {
                .init(name: AddTimeWords.subject($0, lines: lines, locale), detail: "")
              })
          ],
          choice: min(lineChoice ?? 0, matches.count - 1),
          hint: Text("↑↓ choose · ↩ or Tab accept · Esc keep “\(lineText(edit, lines: lines))”"),
          accept: { acceptLine(matches[$0]) }
        )
        .gridCellColumns(3)
      }
    }
    GridRow {
      VStack(alignment: .leading, spacing: 2) {
        if list.refusalShown, let refusal = check?.refusal {
          Text(
            verbatim: AddTimeWords.refusal(
              refusal, time: edit.time, line: edit.line, now: window.now, window.zone, locale)
          )
          .fontWeight(.medium)
        } else {
          // The facts name the days from where the entry now starts (PR #145 round 1).
          let day = DayListWords.factDay(check?.span, list: list.day, zone: window.zone)
          ForEach(Array((check?.facts ?? []).enumerated()), id: \.offset) { _, fact in
            Text(
              verbatim: AddTimeWords.fact(
                fact, activity: edit.activity, day: day, lines: lines, window.zone, locale))
          }
        }
        Text(verbatim: DayListWords.opened(stored(edit.item), locale))
          .foregroundStyle(.secondary)
      }
      .font(.caption)
      .gridCellColumns(5)
    }
  }

  /// What the open entry holds: its clock times, or its length when it has none.
  private func stored(_ item: DayListItem) -> String {
    item.span == nil ? AddTimeWords.length(item.minutes, locale) : time(item)
  }

  private func lineText(_ edit: DayListEdit, lines: [Line]) -> String {
    switch edit.line {
    case .fromActivity: ""
    case .chosen(let subject): AddTimeWords.subject(subject, lines: lines, locale)
    case .unknown(let text): text
    }
  }

  /// Lines and Life ops categories for a Line text that names none yet, as the rows'.
  private func lineMatches(_ edit: DayListEdit, lines: [Line]) -> [TimeSubject] {
    guard case .unknown(let text) = edit.line else { return [] }
    return AddTimeLineText.matches(text, lines: lines, locale)
  }

  private func acceptLine(_ subject: TimeSubject) {
    list.update { $0.line = .chosen(subject) }
    lineChoice = nil
  }

  private func leave() {
    list.leave()
    field = nil
    listHasKeyboard = true
  }

  /// An open field's keys: Esc leaves the entry as it was, ⌘⌫ clears the field, as everywhere on
  /// the Mac (`design/screens/add-time.md` § The day's list). In Line, with its completion open,
  /// ↑↓ choose, ↩ or Tab accept and Esc keeps what was typed, as in the rows.
  private func fieldKey(_ press: KeyPress, _ which: Field, matches: [TimeSubject])
    -> KeyPress.Result
  {
    let keys = AddTimeFocus.keys(press.modifiers)
    if !matches.isEmpty, !lineDismissed, keys.isEmpty {
      switch press.key {
      case .upArrow, .downArrow:
        let delta = press.key == .upArrow ? -1 : 1
        lineChoice = min(max((lineChoice ?? 0) + delta, 0), matches.count - 1)
        return .handled
      case .return, .tab:
        acceptLine(matches[min(lineChoice ?? 0, matches.count - 1)])
        return .handled
      case .escape:
        lineDismissed = true
        return .handled
      default: break
      }
    }
    if press.key == .escape, keys.isEmpty {
      leave()
      return .handled
    }
    guard AddTimeFocus.isBackspace(press.key), keys == .command else { return .ignored }
    list.update { edit in
      switch which {
      case .time: edit.time = ""
      case .activity: edit.activity = ""
      case .line: edit.line = .fromActivity
      }
    }
    return .handled
  }

  // MARK: Keys

  /// The list's keys (§ 1.7: ↑↓ entry · ↩ change · ⌘⌫ delete; Esc back). ⌘[ ⌘] are the header's,
  /// ⌘E the footer's and ⌘Z `undoKey`'s. With an entry open and the keyboard on the list itself
  /// (Tab past the last field), ↩ still stores and Esc still leaves (PR #145 round 1).
  private func handle(_ press: KeyPress) -> KeyPress.Result {
    let keys = AddTimeFocus.keys(press.modifiers)
    if list.edit != nil {
      switch press.key {
      case .return where keys.isEmpty: Task { await list.store() }
      case .escape where keys.isEmpty: leave()
      default: return .ignored
      }
      return .handled
    }
    switch press.key {
    case .upArrow where keys.isEmpty:
      list.move(by: -1)
    case .downArrow where keys.isEmpty:
      list.move(by: 1)
    case .return where keys.isEmpty:
      list.open()
    case .escape where keys.isEmpty:
      window.toggleList()
    case let key where AddTimeFocus.isBackspace(key) && keys == .command:
      Task { await list.delete() }
    default:
      return .ignored
    }
    return .handled
  }

  // MARK: Footer

  private func footer(_ items: [DayListItem]) -> some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: footerLine(items)).fontWeight(list.notice == nil ? .regular : .medium)
          .monospacedDigit()
        if let note = AddTimeWords.readNote(list.readState, locale) {
          Text(verbatim: note).font(.caption).fontWeight(.medium)
        }
        Text(DayListWords.keys(list.edit != nil, item: list.selectedItem))
          .font(.caption).foregroundStyle(.tertiary).lineLimit(1)
      }
      Spacer()
      Button("Done") { window.toggleList() }
        .keyboardShortcut("e", modifiers: .command)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 10)
  }

  private func footerLine(_ items: [DayListItem]) -> String {
    let lines = window.context?.lines ?? []
    switch list.notice {
    case .changed(let name, let span, let minutes):
      let time =
        span.map {
          "\(AddTimeWords.clock($0.start, window.zone))–\(AddTimeWords.clock($0.end, window.zone))"
        } ?? AddTimeWords.length(minutes, locale)
      return AddTimeWords.localized("Changed: \("\(name), \(time)") · Undo ⌘Z", locale)
    case .deleted(let name, let subject, let minutes):
      let named = name ?? AddTimeWords.subject(subject, lines: lines, locale)
      let length = AddTimeWords.length(minutes, locale)
      return AddTimeWords.localized("Deleted: \("\(named), \(length)") · Undo ⌘Z", locale)
    case .notStored:
      return AddTimeWords.localized("Couldn’t store the change — nothing changed.", locale)
    case .undoFailed:
      return AddTimeWords.localized("Couldn’t undo — nothing changed.", locale)
    case nil:
      let entries = AddTimeWords.localized("\(items.count) entries", locale)
      let tracked = AddTimeWords.localized(
        "\(AddTimeWords.length(list.tracked, locale)) tracked", locale)
      return "\(entries) · \(tracked)"
    }
  }
}

/// The day's list's words (`design/copy.md` § Every day, and the day's list). None says
/// "failed".
enum DayListWords {
  /// Where an entry comes from; an entry of another source says nothing.
  static func from(_ from: DayListItem.From) -> Text {
    switch from {
    case .phone: Text("phone")
    case .typed: Text("typed")
    case .workbook: Text("workbook")
    case .other: Text(verbatim: "")
    }
  }

  /// The Activity column: the typed name, or the phone's or the workbook's from its source key,
  /// so the owner can find it there; the line's name only when there is none (PR #145 round 1).
  static func name(_ item: DayListItem, subject: String) -> String {
    DayList.name(item.first) ?? subject
  }

  /// The day a checked entry's facts name: where its start now lies, else the list's (PR #145
  /// round 1: a pair opened on its second day splits on the day before).
  static func factDay(_ span: DateInterval?, list: LocalDay, zone: TimeZone) -> LocalDay {
    span.flatMap { LocalDay(containing: $0.start, timeZone: zone) } ?? list
  }

  /// Under a chosen entry the list does not change, why not.
  static func notChangedHere(_ item: DayListItem) -> LocalizedStringKey? {
    switch (item.use, item.from) {
    case (.madeByCode, _): "It follows the bedtime and the waking · ⌘⌫ deletes it"
    case (.readOnly, .phone): "Change it in aTimeLogger, then export again"
    case (.readOnly, .workbook): "Change it in the workbook, the next import brings it"
    default: nil
    }
  }

  /// `stored 21:05–21:35 · ↩ stores the new time · Esc leaves it as it was`; an entry without
  /// clock times gives its length.
  static func opened(_ stored: String, _ locale: Locale) -> String {
    AddTimeWords.localized(
      "stored \(stored) · ↩ stores the new time · Esc leaves it as it was", locale)
  }

  static func keys(_ open: Bool, item: DayListItem?) -> LocalizedStringKey {
    if open { return "↩ store · Tab next field · Esc leave it" }
    guard let item, item.use != .readOnly else { return "↑↓ entry · ⌘[ ⌘] day" }
    return "↑↓ entry · ↩ change · ⌘⌫ delete · ⌘[ ⌘] day"
  }
}
