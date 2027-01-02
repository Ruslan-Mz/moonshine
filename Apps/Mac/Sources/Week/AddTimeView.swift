import MoonShineCore
import SwiftUI

/// `design/screens/add-time.md` (LT2c-2): the evening's rows, typed by keyboard alone, stored as
/// one command with ⌘↩. A sheet on Time; Esc closes it and keeps the draft in memory.
struct AddTimeView: View {
  @Bindable var model: AddTimeModel
  @Environment(\.locale) private var locale
  @FocusState private var focus: AddTimeFocus?
  /// The last row field that had the keyboard, for the way back from the day's list.
  @State private var rowFocus: AddTimeFocus?
  /// The completion list closed with Esc for this row, until its text changes.
  @State private var dismissed: AddTimeRowID?
  /// ↑↓'s choice in the open list; nil until then, so the list's default holds.
  @State private var choice: Int?

  static let width: CGFloat = 720
  static let height: CGFloat = 600
  /// The footer's keys (`design/copy.md` § Add time; LT2c-5).
  private static let keysHint: LocalizedStringKey =
    "↩ next row · ⇧↩ insert row · Tab next field · ⌘⌫ delete row · +40 = 40 min from the start"

  var body: some View {
    let check = model.check
    VStack(spacing: 0) {
      header
      Divider()
      if let context = model.context, let draft = model.draft {
        if let list = model.list {
          // The day's list (⌘E, U-19a): the band tells its day, and the rows wait.
          summary(listDay(list, context: context))
          Divider()
          DayListView(list: list, window: model)
        } else {
          summary(context.stored)
          Divider()
          ScrollView {
            rowsGrid(draft, check: check, context: context)
              .padding(.horizontal, 16)
              .padding(.vertical, 10)
          }
        }
      }
      if model.list == nil {
        Divider()
        footer(check)
      }
    }
    .frame(width: Self.width, height: Self.height)
    .onAppear { focus = model.draft?.rows.first.map { AddTimeFocus(row: $0.id, field: .activity) } }
    .onChange(of: model.footer) { _, footer in focusRefused(footer) }
    // ↑↓'s choice belongs to one field's list: another field, or another row, starts with the
    // list's default again (PR #126 round 1).
    .onChange(of: focus) { _, new in
      choice = nil
      if let new { rowFocus = new }
    }
    // Back from the day's list, the keyboard goes back to the row field that had it, or to the
    // first row's Activity (PR #145 round 1).
    .onChange(of: model.list == nil) { _, back in
      guard back, let rows = model.draft?.rows, let first = rows.first else { return }
      let kept = rowFocus.flatMap { kept in rows.contains { $0.id == kept.row } ? kept : nil }
      focus = kept ?? AddTimeFocus(row: first.id, field: .activity)
    }
  }

  // MARK: Header

  private var header: some View {
    HStack(spacing: 10) {
      Image(systemName: "plus.circle").foregroundStyle(.secondary)
      Text("Add time").font(.headline)
      Spacer()
      // With the day's list shown, ⌘[ ⌘] step the list and the rows keep their day (U-19a).
      Button {
        if let list = model.list { list.step(by: -1) } else { model.step(by: -1) }
      } label: {
        Label("Previous Day", systemImage: "chevron.left")
      }
      .labelStyle(.iconOnly)
      .keyboardShortcut("[", modifiers: .command)
      .disabled(!(model.list?.canStep(by: -1) ?? model.canStep(by: -1)))
      AddTimeDaySlot(
        title: (model.list?.day ?? model.draft?.day).map {
          AddTimeWords.dayTitle($0, today: model.today, model.zone, locale)
        }, zone: model.zone, locale: locale
      )
      .equatable()
      Button {
        if let list = model.list { list.step(by: 1) } else { model.step(by: 1) }
      } label: {
        Label("Next Day", systemImage: "chevron.right")
      }
      .labelStyle(.iconOnly)
      .keyboardShortcut("]", modifiers: .command)
      .disabled(!(model.list?.canStep(by: 1) ?? model.canStep(by: 1)))
      Text(verbatim: "⌘[ ⌘]").font(.caption).foregroundStyle(.tertiary)
    }
    .buttonStyle(.borderless)
    .padding(.horizontal, 16)
    .frame(height: 48)
  }

  /// The day's stored time in one line (`add-time.md` § Layout 2), and ⌘E to the day's list
  /// (U-19a). The strip comes with LT2c-4 (owner, 2026-12-22).
  private func summary(_ stored: AddTimeDay) -> some View {
    HStack(alignment: .firstTextBaseline) {
      VStack(alignment: .leading, spacing: 4) {
        Text(verbatim: AddTimeWords.summary(stored, today: model.today, locale)).font(.callout)
          .monospacedDigit()
        if let note = AddTimeWords.readNote(stored.readState, locale) {
          Text(verbatim: note).font(.caption).fontWeight(.medium)
        }
      }
      Spacer()
      if model.list == nil {
        Button("Whole day ⌘E") { model.toggleList() }
          .buttonStyle(.borderless)
          .font(.caption)
          .keyboardShortcut("e", modifiers: .command)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 16)
    .padding(.vertical, 10)
    .background(Tokens.track)
  }

  /// The band for the list's day, which ⌘[ ⌘] step apart from the rows' day.
  private func listDay(_ list: DayListModel, context: AddTimeContext) -> AddTimeDay {
    AddTimeDay(
      day: list.day, zone: context.zone, entries: model.overview?.logged.entries ?? [],
      readState: list.readState)
  }

  // MARK: Rows

  private func rowsGrid(_ draft: AddTimeDraft, check: AddTimeCheck?, context: AddTimeContext)
    -> some View
  {
    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
      GridRow {
        Text("Activity")
        Text("Line")
        Text("Time")
        Text(verbatim: "")
      }
      .font(.caption)
      .foregroundStyle(.secondary)
      ForEach(Array(draft.rows.enumerated()), id: \.element.id) { index, row in
        let checked = check?.rows.first { $0.id == row.id }
        AddTimeRowView(
          model: model, row: row, index: index, checked: checked, context: context,
          focus: $focus, dismissed: $dismissed, choice: $choice)
      }
    }
    .overlayPreferenceValue(AddTimeListKey.self) { open in
      if let open { AddTimeOpenListView(open: open) }
    }
  }

  /// After a refused ⌘↩ the keyboard goes to the first refused row's field (`add-time.md`
  /// § States 2).
  private func focusRefused(_ footer: AddTimeModel.Footer?) {
    guard case .refused = footer,
      let row = model.check?.rows.first(where: { $0.refusal != nil }), let refusal = row.refusal
    else { return }
    focus = AddTimeFocus(row: row.id, field: AddTimeFocus.field(for: refusal))
  }

  // MARK: Footer

  private func footer(_ check: AddTimeCheck?) -> some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        if let footer = model.footer {
          Text(verbatim: AddTimeWords.footer(footer, locale)).fontWeight(.medium)
        } else if let check {
          Text(verbatim: AddTimeWords.rows(check, locale)).monospacedDigit()
        }
        if model.context.map({ $0.activities.mappingUnreadable }) == true {
          Text("The phone app’s mapping can’t be read — lines come from what you typed before")
            .font(.caption).foregroundStyle(.secondary)
        }
        Text(Self.keysHint)
          .font(.caption).foregroundStyle(.tertiary).lineLimit(1).truncationMode(.tail)
          .help(Text(Self.keysHint))
      }
      Spacer()
      if model.footer == .earlierListStored || model.footer == .earlierNotUndone {
        Button("Undo the earlier list") { Task { await model.undoEarlier() } }
      }
      Button("Cancel") { model.close() }
        .keyboardShortcut(.cancelAction)
      Button("Confirm") { Task { await model.confirm() } }
        .keyboardShortcut(.return, modifiers: .command)
        .buttonStyle(.borderedProminent)
        .disabled(model.isStoring)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 10)
  }
}

/// The header's day, centred in a slot as wide as the widest day this language shows, so the
/// arrows and the keys beside it never move while it steps (`components.md` § Stepper; U-13).
/// The samples are laid out hidden, so the width comes from the strings, never a number; equal
/// inputs skip their layout on every keystroke.
struct AddTimeDaySlot: View, Equatable {
  let title: String?
  let zone: TimeZone
  let locale: Locale

  var body: some View {
    ZStack {
      ForEach(AddTimeWords.widestDayTitles(zone, locale), id: \.self) {
        Text(verbatim: $0).hidden().accessibilityHidden(true)
      }
      if let title { Text(verbatim: title) }
    }
    .monospacedDigit()
  }
}

/// Which field of which row has the keyboard.
struct AddTimeFocus: Hashable {
  enum Field: Hashable { case activity, line, time }
  let row: AddTimeRowID
  let field: Field

  /// The field a refusal is about: the one that gets the ring, and the keyboard after ⌘↩.
  static func field(for refusal: AddTimeRefusal) -> Field {
    switch refusal {
    case .noActivity, .nameNotStorable: .activity
    case .unknownLine: .line
    default: .time
    }
  }

  /// ⌘⌫: the Mac's Backspace reaches `onKeyPress` as U+007F, not as `KeyEquivalent.delete`
  /// (U+0008; PR #119 round 1).
  static func isBackspace(_ key: KeyEquivalent) -> Bool {
    key == .delete || key.character == "\u{7F}"
  }

  /// Where plain ↩ sends the keyboard when no completion is chosen (LT2c-5 brief § 2).
  enum Return: Equatable {
    /// The row at this index, its Activity.
    case row(Int)
    /// A new row after the last.
    case newRow
    /// Nothing: the last row is empty.
    case stay
  }

  /// The next row's Activity, from any field; from the last row a new row, unless it is empty.
  static func afterReturn(index: Int, count: Int, lastIsEmpty: Bool) -> Return {
    if index + 1 < count { return .row(index + 1) }
    return lastIsEmpty ? .stay : .newRow
  }

  /// After an activity is accepted: Time when it brings its line (a Life ops category, or a line
  /// the workspace lists), else Line (plan revision 2, author 7).
  static func afterAccept(_ subject: TimeSubject, lines: [Line]) -> Field {
    switch subject {
    case .lifeOps: .time
    case .line(let id): lines.contains { $0.id == id } ? .time : .line
    case .unmapped: .line
    }
  }

  /// The completion chosen before ↑↓: the first found by its own name, else the first found by
  /// the owner's own `also` word; none when every one is a guess, so ↩ never writes a guessed
  /// name over a new one (plan revision 2; PR #126 round 1, owner).
  static func preselected(_ found: [ActivityLines.Found]) -> Int? {
    found.firstIndex(of: .byName) ?? found.firstIndex(of: .byAlsoWord)
  }

  /// The modifiers a key press means: Caps Lock and the numeric pad are states, not keys, so ⇧↩
  /// and Tab work with them on (PR #126 round 1).
  static func keys(_ modifiers: EventModifiers) -> EventModifiers {
    modifiers.subtracting([.capsLock, .numericPad])
  }

  /// The name's facts, which wait while the row's completion list is open (owner, 2026-12-24).
  static func isNameFact(_ fact: AddTimeFact) -> Bool {
    switch fact {
    case .notMapped, .ignoredByMapping, .mappingLineMissing: true
    default: false
    }
  }
}

/// A field's open completion list, handed up to the rows' grid, which draws it above them all.
struct AddTimeOpenList {
  let anchor: Anchor<CGRect>
  let upward: Bool
  let sections: [AddTimeCompletionList.Section]
  let selected: Int?
  let hint: Text
  let accept: @MainActor (Int) -> Void
}

/// The open completion list, drawn once over every row at its field: below it, or above it
/// from the fourth row on (PR #119 round 1: a row's overlay drew under the rows after it).
struct AddTimeOpenListView: View {
  let open: AddTimeOpenList

  var body: some View {
    GeometryReader { proxy in
      let field = proxy[open.anchor]
      ZStack(alignment: .topLeading) {
        Color.clear
        AddTimeCompletionList(
          sections: open.sections, choice: open.selected, hint: open.hint, accept: open.accept
        )
        .alignmentGuide(.leading) { _ in -field.minX }
        .alignmentGuide(.top) { list in
          open.upward ? list.height - field.minY + 2 : -(field.maxY + 2)
        }
      }
    }
  }
}

struct AddTimeListKey: PreferenceKey {
  static var defaultValue: AddTimeOpenList? { nil }
  static func reduce(value: inout AddTimeOpenList?, nextValue: () -> AddTimeOpenList?) {
    value = value ?? nextValue()
  }
}

/// One row: its three fields, its length, and its reason or facts underneath.
private struct AddTimeRowView: View {
  let model: AddTimeModel
  let row: AddTimeRow
  let index: Int
  let checked: AddTimeCheck.Row?
  let context: AddTimeContext
  var focus: FocusState<AddTimeFocus?>.Binding
  @Binding var dismissed: AddTimeRowID?
  @Binding var choice: Int?
  @Environment(\.locale) private var locale

  private func isFocused(_ field: AddTimeFocus.Field) -> Bool {
    focus.wrappedValue == AddTimeFocus(row: row.id, field: field) && dismissed != row.id
  }

  /// The phone app's names first, then names typed before, in Core's order (LT2c-5).
  private var completions: [ActivityLines.Completion] {
    guard isFocused(.activity) else { return [] }
    return context.activities.completions(for: row.activity, categoryNames: categoryNames)
  }

  /// Life ops categories by the names this window shows, so typing one lists its activities.
  private var categoryNames: [LifeCategoryKey: String] { TimeWeekScreen.categoryNames(locale) }

  /// The list's chosen item: ↑↓'s, else the field's default (the first name match; the Line
  /// field's first item); nil when nothing is chosen.
  private func selected(_ field: AddTimeFocus.Field) -> Int? {
    let count = listCount(field)
    guard count > 0 else { return nil }
    if let choice { return min(choice, count - 1) }
    return field == .activity ? AddTimeFocus.preselected(completions.map(\.found)) : 0
  }

  private var isActivityListOpen: Bool { isFocused(.activity) && !completions.isEmpty }

  /// Lines and Life ops categories for a Line text that names none yet.
  private var lineMatches: [TimeSubject] {
    guard isFocused(.line), case .unknown(let text) = row.line else { return [] }
    return AddTimeLineText.matches(text, lines: context.lines, locale)
  }

  private var activityList: [AddTimeCompletionList.Section] {
    let items = completions.map {
      AddTimeCompletionList.Item(
        name: $0.name, detail: AddTimeWords.subject($0.subject, lines: context.lines, locale))
    }
    let phone = completions.filter(\.fromPhone).count
    return [
      .init(title: "Phone app", items: Array(items.prefix(phone))),
      .init(title: "Typed before", items: Array(items.dropFirst(phone))),
    ]
  }

  private var lineList: [AddTimeCompletionList.Section] {
    let items = lineMatches.map {
      AddTimeCompletionList.Item(
        name: AddTimeWords.subject($0, lines: context.lines, locale), detail: "")
    }
    return [.init(title: nil, items: items)]
  }

  /// The field's list, if open, handed to the grid; ↩ and Tab accept in both fields.
  private func openList(_ field: AddTimeFocus.Field) -> (Anchor<CGRect>) -> AddTimeOpenList? {
    let sections: [AddTimeCompletionList.Section]
    let typed: String
    let accept: @MainActor (Int) -> Void
    switch field {
    case .activity where !completions.isEmpty:
      let shown = completions
      (sections, typed) = (activityList, row.activity)
      accept = { [self] in self.accept(shown[$0]) }
    case .line where !lineMatches.isEmpty:
      let shown = lineMatches
      (sections, typed) = (lineList, lineText)
      accept = { [self] in acceptLine(shown[$0]) }
    default:
      return { _ in nil }
    }
    let hint = Text("↑↓ choose · ↩ or Tab accept · Esc keep “\(typed)”")
    let upward = index >= 3
    let selected = selected(field)
    return {
      AddTimeOpenList(
        anchor: $0, upward: upward, sections: sections, selected: selected, hint: hint,
        accept: accept)
    }
  }

  var body: some View {
    GridRow {
      field(.activity, text: row.activity, width: 220) { text in
        model.edit(row.id) { $0.activity = text }
        dismissed = nil
        choice = nil
      }
      .anchorPreference(key: AddTimeListKey.self, value: .bounds, transform: openList(.activity))
      field(.line, text: lineText, width: 200, prompt: linePrompt) { text in
        model.edit(row.id) { $0.line = AddTimeLineText.choice(text, lines: context.lines, locale) }
        dismissed = nil
        choice = nil
      }
      .anchorPreference(key: AddTimeListKey.self, value: .bounds, transform: openList(.line))
      field(.time, text: row.time, width: 150, prompt: ghostPrompt) { text in
        model.edit(row.id) { $0.time = text }
      }
      Text(verbatim: checked?.minutes.map { AddTimeWords.length($0, locale) } ?? "")
        .foregroundStyle(.secondary).monospacedDigit()
    }
    if let line = underline {
      GridRow {
        Text(verbatim: line.text)
          .font(.caption)
          .fontWeight(line.isRefusal ? .medium : .regular)
          .foregroundStyle(line.isRefusal ? .primary : .secondary)
          .gridCellColumns(4)
      }
    }
  }

  private var lineText: String {
    switch row.line {
    case .fromActivity: ""
    case .chosen(let subject): AddTimeWords.subject(subject, lines: context.lines, locale)
    case .unknown(let text): text
    }
  }

  /// The activity's own line, shown until the owner chooses one.
  private var linePrompt: String {
    guard case .fromActivity = row.line, let subject = checked?.subject else { return "" }
    return AddTimeWords.subject(subject, lines: context.lines, locale)
  }

  private var ghostPrompt: String {
    checked?.ghost.map { "\(AddTimeWords.clock($0))–" } ?? ""
  }

  /// The reason this row shows now: none while it has the keyboard, until a refused ⌘↩.
  private var refusal: AddTimeRefusal? {
    checked.flatMap { model.shownRefusal($0, focused: focus.wrappedValue?.row) }
  }

  /// The row's reason when refused, else its facts, one line.
  private var underline: (text: String, isRefusal: Bool)? {
    guard let checked, !checked.isEmpty else { return nil }
    if let refusal {
      let text = AddTimeWords.refusal(
        refusal, time: row.time, line: row.line, now: model.now, context.zone, locale)
      return ("ⓘ " + text, true)
    }
    // The name's facts wait while its list is open, so they do not change with every letter.
    let shown =
      isActivityListOpen ? checked.facts.filter { !AddTimeFocus.isNameFact($0) } : checked.facts
    let facts = shown.map {
      AddTimeWords.fact(
        $0, activity: row.activity, day: model.draft?.day ?? context.stored.day,
        lines: context.lines, context.zone, locale)
    }
    return facts.isEmpty ? nil : (facts.joined(separator: " · "), false)
  }

  private func accept(_ completion: ActivityLines.Completion) {
    model.edit(row.id) {
      $0.activity = completion.name
      $0.line = .fromActivity
    }
    dismissed = row.id
    focus.wrappedValue = AddTimeFocus(
      row: row.id, field: AddTimeFocus.afterAccept(completion.subject, lines: context.lines))
  }

  private func acceptLine(_ subject: TimeSubject) {
    model.edit(row.id) { $0.line = .chosen(subject) }
    dismissed = row.id
    focus.wrappedValue = AddTimeFocus(row: row.id, field: .time)
  }

  /// The open list's length, for ↑↓: the focused field's.
  private func listCount(_ field: AddTimeFocus.Field) -> Int {
    switch field {
    case .activity: completions.count
    case .line: lineMatches.count
    case .time: 0
    }
  }

  private func field(
    _ field: AddTimeFocus.Field, text: String, width: CGFloat, prompt: String = "",
    set: @escaping @MainActor (String) -> Void
  ) -> some View {
    let key = AddTimeFocus(row: row.id, field: field)
    let refused = refusal.map { AddTimeFocus.field(for: $0) == field } ?? false
    let binding = Binding(
      get: { text }, set: { value in MainActor.assumeIsolated { set(value) } })
    return TextField("", text: binding, prompt: Text(verbatim: prompt))
      .textFieldStyle(.roundedBorder)
      .frame(width: width)
      .overlay {
        if refused {
          RoundedRectangle(cornerRadius: 5).stroke(.primary, lineWidth: 1.5)
        }
      }
      .focused(focus, equals: key)
      .onKeyPress(phases: .down) { press in keyPress(press, field: field, text: text) }
      .onSubmit { submit(field) }
  }

  /// ↩ (LT2c-5 brief § 2): accepts the list's chosen item; with no list, or nothing chosen in
  /// it, the next row's Activity, a new row after the last, nothing after an empty last row.
  private func submit(_ field: AddTimeFocus.Field) {
    if let at = selected(field) {
      if field == .activity { accept(completions[at]) } else { acceptLine(lineMatches[at]) }
      return
    }
    let rows = model.draft?.rows ?? []
    switch AddTimeFocus.afterReturn(index: index, count: rows.count, lastIsEmpty: row.isEmpty) {
    case .row(let next):
      focus.wrappedValue = AddTimeFocus(row: rows[next].id, field: .activity)
    case .newRow:
      if let next = model.insertRow(after: row.id) {
        focus.wrappedValue = AddTimeFocus(row: next, field: .activity)
      }
    case .stay:
      break
    }
  }

  private func keyPress(_ press: KeyPress, field: AddTimeFocus.Field, text: String)
    -> KeyPress.Result
  {
    let rows = model.draft?.rows ?? []
    switch press.key {
    case let key where AddTimeFocus.isBackspace(key) && press.modifiers.contains(.command):
      let next = rows.indices.contains(index + 1) ? rows[index + 1].id : rows.dropLast().last?.id
      model.removeRow(row.id)
      focus.wrappedValue = (next ?? model.draft?.rows.first?.id).map {
        AddTimeFocus(row: $0, field: field)
      }
      return .handled
    case .escape where listCount(field) > 0:
      dismissed = row.id
      choice = nil
      return .handled
    // ⇧↩ inserts a row below and keeps the text as typed, the list open or not; handled here so
    // `onSubmit` does not run as well (plan revision 2, author 9).
    case .return where AddTimeFocus.keys(press.modifiers) == [.shift]:
      if let next = model.insertRow(after: row.id) {
        focus.wrappedValue = AddTimeFocus(row: next, field: .activity)
      }
      return .handled
    case .tab where AddTimeFocus.keys(press.modifiers).isEmpty && selected(field) != nil:
      guard let at = selected(field) else { return .ignored }
      if field == .activity { accept(completions[at]) } else { acceptLine(lineMatches[at]) }
      return .handled
    case .rightArrow where field == .time && text.isEmpty && checked?.ghost != nil:
      model.edit(row.id) { $0.time = "-" }
      return .handled
    case .tab where field == .time && index == rows.count - 1 && press.modifiers.isEmpty:
      if let next = model.insertRow(after: row.id) {
        focus.wrappedValue = AddTimeFocus(row: next, field: .activity)
      }
      return .handled
    case .upArrow, .downArrow:
      let delta = press.key == .upArrow ? -1 : 1
      let count = listCount(field)
      if count > 0 {
        // From nothing chosen, ↓ and ↑ both start at the first item.
        choice = min(max((selected(field) ?? -1) + delta, 0), count - 1)
        return .handled
      }
      guard rows.indices.contains(index + delta) else { return .ignored }
      focus.wrappedValue = AddTimeFocus(row: rows[index + delta].id, field: field)
      return .handled
    default:
      return .ignored
    }
  }
}

/// The Line field's text as a choice: empty is the activity's own line; a line's name (with or
/// without its emoji), a Life ops category or `Not mapped` is chosen; anything else is unknown
/// and refused (`add-time.md` § Fields).
enum AddTimeLineText {
  static func choice(_ text: String, lines: [Line], _ locale: Locale) -> LineChoice {
    let typed = text.trimmingCharacters(in: .whitespaces)
    guard !typed.isEmpty else { return .fromActivity }
    let match = candidates(lines: lines, locale).first {
      $0.names.contains { $0.compare(typed, options: [.caseInsensitive]) == .orderedSame }
    }
    return match.map { .chosen($0.subject) } ?? .unknown(text)
  }

  /// The Line field's completions for `text`: lines and Life ops categories whose name starts
  /// with it, then those with a word that does, case and diacritics folded, at most eight.
  static func matches(_ text: String, lines: [Line], _ locale: Locale) -> [TimeSubject] {
    func fold(_ value: String) -> String {
      value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
    }
    let typed = fold(text.trimmingCharacters(in: .whitespaces))
    guard !typed.isEmpty else { return [] }
    let choices = candidates(lines: lines, locale).filter { $0.subject != .unmapped }
    let prefix = choices.filter { $0.names.contains { fold($0).hasPrefix(typed) } }
    let word = choices.filter { choice in
      !prefix.contains { $0.subject == choice.subject }
        && choice.names.contains { name in
          fold(name).split(separator: " ").contains { $0.hasPrefix(typed) }
        }
    }
    return Array((prefix + word).map(\.subject).prefix(8))
  }

  /// Every choice with the names it answers to: lines, Life ops categories, Not mapped.
  static func candidates(lines: [Line], _ locale: Locale) -> [(
    subject: TimeSubject, names: [String]
  )] {
    let shown = lines.map { line in
      (
        subject: TimeSubject.line(line.id),
        names: [line.name, TimeWeekScreen.name(.line(line), locale)]
      )
    }
    let categories = LifeCategoryKey.defaults.map { key in
      let name = TimeWeekScreen.category(key, locale)
      return (
        subject: TimeSubject.lifeOps(key),
        names: [name, AddTimeWords.subject(.lifeOps(key), lines: [], locale), key.rawValue]
      )
    }
    let notMapped = (
      subject: TimeSubject.unmapped, names: [AddTimeWords.localized("Not mapped", locale)]
    )
    return shown + categories + [notMapped]
  }
}
