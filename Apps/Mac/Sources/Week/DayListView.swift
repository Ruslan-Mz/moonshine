import MoonShineCore
import SwiftUI

/// The day's list in the add-time window (⌘E, U-19a; `design/screens/add-time.md` § The day's
/// list, board `AddTime-EveryDay-List`): in the middle of the sheet, in place of the rows. ↑↓ choose, ↩ opens a
/// typed entry and ↩ again stores it, Esc leaves it, ⌘⌫ deletes, ⌘Z brings it back. The phone's
/// and the workbook's are read only.
struct DayListView: View {
  let list: DayListModel
  let window: AddTimeModel
  @Environment(\.locale) private var locale
  @FocusState private var field: Field?
  @FocusState private var listHasKeyboard: Bool

  enum Field: Hashable { case activity, time }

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
    .focusable()
    .focusEffectDisabled()
    .focused($listHasKeyboard)
    .onAppear { listHasKeyboard = true }
    .onKeyPress(phases: .down) { press in handle(press) }
  }

  // MARK: Rows

  @ViewBuilder
  private func row(_ item: DayListItem, index: Int, lines: [Line]) -> some View {
    let chosen = index == list.selected
    if chosen, let edit = list.edit, edit.item == item {
      openRow(edit, lines: lines)
    } else {
      GridRow {
        Text(verbatim: time(item))
        let subject = AddTimeWords.subject(item.first.subject, lines: lines, locale)
        Text(verbatim: item.first.activity ?? subject).lineLimit(1)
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
    GridRow {
      TextField(
        "Time",
        text: Binding(get: { edit.time }, set: { text in list.update { $0.time = text } })
      )
      .focused($field, equals: .time)
      .onSubmit { Task { await list.store() } }
      .onKeyPress(phases: .down) { press in fieldKey(press, .time) }
      .frame(width: 110)
      TextField(
        "Activity",
        text: Binding(get: { edit.activity }, set: { text in list.update { $0.activity = text } })
      )
      .focused($field, equals: .activity)
      .onSubmit { Task { await list.store() } }
      .onKeyPress(phases: .down) { press in fieldKey(press, .activity) }
      Picker("Line", selection: lineBinding(edit)) {
        ForEach(DayListWords.subjects(lines), id: \.self) { subject in
          Text(verbatim: AddTimeWords.subject(subject, lines: lines, locale)).tag(subject)
        }
      }
      .labelsHidden()
      Text(verbatim: check?.minutes.map { AddTimeWords.length($0, locale) } ?? "")
        .monospacedDigit()
      DayListWords.from(edit.item.from)
    }
    .onAppear { field = .time }
    GridRow {
      VStack(alignment: .leading, spacing: 2) {
        if list.refusalShown, let refusal = check?.refusal {
          Text(
            verbatim: AddTimeWords.refusal(
              refusal, time: edit.time, line: edit.line, now: window.now, window.zone, locale)
          )
          .fontWeight(.medium)
        } else {
          ForEach(Array((check?.facts ?? []).enumerated()), id: \.offset) { _, fact in
            Text(
              verbatim: AddTimeWords.fact(
                fact, activity: edit.activity, day: list.day, lines: lines, window.zone, locale))
          }
        }
        Text(verbatim: DayListWords.opened(time(edit.item), locale))
          .foregroundStyle(.secondary)
      }
      .font(.caption)
      .gridCellColumns(5)
    }
  }

  private func lineBinding(_ edit: DayListEdit) -> Binding<TimeSubject> {
    Binding(
      get: {
        if case .chosen(let subject) = edit.line { subject } else { edit.item.first.subject }
      },
      set: { subject in list.update { $0.line = .chosen(subject) } })
  }

  private func leave() {
    list.leave()
    field = nil
    listHasKeyboard = true
  }

  /// An open field's keys: Esc leaves the entry as it was, ⌘⌫ clears the field, as everywhere on
  /// the Mac (`design/screens/add-time.md` § The day's list).
  private func fieldKey(_ press: KeyPress, _ which: Field) -> KeyPress.Result {
    let keys = AddTimeFocus.keys(press.modifiers)
    if press.key == .escape, keys.isEmpty {
      leave()
      return .handled
    }
    guard AddTimeFocus.isBackspace(press.key), keys == .command else { return .ignored }
    list.update { edit in
      switch which {
      case .time: edit.time = ""
      case .activity: edit.activity = ""
      }
    }
    return .handled
  }

  // MARK: Keys

  /// The list's keys while no field is open (§ 1.7: ↑↓ entry · ↩ change · ⌘⌫ delete · ⌘Z undo;
  /// Esc back). ⌘[ ⌘] are the header's; ⌘E is the footer's.
  private func handle(_ press: KeyPress) -> KeyPress.Result {
    guard list.edit == nil else { return .ignored }
    let keys = AddTimeFocus.keys(press.modifiers)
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
    case "z" where keys == .command:
      list.undoLast()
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

/// The day's list's words (`design/copy.md`, the day's list). None says "failed".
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

  /// Under a chosen entry the list does not change, why not.
  static func notChangedHere(_ item: DayListItem) -> LocalizedStringKey? {
    switch (item.use, item.from) {
    case (.madeByCode, _): "It follows the bedtime and the waking · ⌘⌫ deletes it"
    case (.readOnly, .phone): "Change it in aTimeLogger, then export again"
    case (.readOnly, .workbook): "Change it in the workbook, the next import brings it"
    default: nil
    }
  }

  /// `stored 21:05–21:35 · ↩ stores the new time · Esc leaves it as it was`.
  static func opened(_ stored: String, _ locale: Locale) -> String {
    AddTimeWords.localized(
      "stored \(stored) · ↩ stores the new time · Esc leaves it as it was", locale)
  }

  static func keys(_ open: Bool, item: DayListItem?) -> LocalizedStringKey {
    if open { return "↩ store · Tab next field · Esc leave it" }
    guard let item, item.use != .readOnly else { return "↑↓ entry · ⌘[ ⌘] day" }
    return "↑↓ entry · ↩ change · ⌘⌫ delete · ⌘[ ⌘] day"
  }

  /// What the Line menu offers: the workspace's lines, Life ops' categories, Not mapped.
  static func subjects(_ lines: [Line]) -> [TimeSubject] {
    lines.map { .line($0.id) } + LifeCategoryKey.defaults.map { .lifeOps($0) } + [.unmapped]
  }
}
