import MoonShineCore
import SwiftUI

/// One read row (`design/screens/log-by-text.md` § Rows): words at rest, Add time's fields while
/// the keyboard is in them, in the same widths, so nothing moves. Under it what it asks with the
/// answers, then its facts.
struct LogTextRowView: View {
  let model: LogTextModel
  let row: LogTextPage.Row
  /// Its completion list opens upwards.
  let isLow: Bool
  let isChosen: Bool
  var focus: FocusState<LogTextFocus?>.Binding
  let go: @MainActor (LogTextPage.Row?, LogTextFocus.Part?) -> Void
  let delete: @MainActor (TextRowID) -> Void
  @Environment(\.locale) private var locale
  /// The answer ↩ picks.
  @State private var answer = 0
  /// ↑↓'s choice in the Line field's list.
  @State private var choice = 0
  /// Esc closed the list, until the text changes.
  @State private var isListClosed = false
  /// A key was typed on Sleep, whose time is not typed: the line that says so stands out.
  @State private var wasTypedOn = false

  private var lines: [Line] { model.lines ?? [] }
  private var isEditing: Bool { has(.line) || has(.time) }
  private func has(_ part: LogTextFocus.Part) -> Bool {
    focus.wrappedValue == LogTextFocus(row: row.id, part: part)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      LogTextColumns(
        mark: mark, activity: activity, line: line, time: time,
        length: Text(verbatim: row.length).font(.system(size: 12))
          .foregroundStyle(Tokens.secondary)
      )
      .font(.system(size: 13)).monospacedDigit()
      .frame(height: 25)
      if row.question != nil || !said.isEmpty {
        VStack(alignment: .leading, spacing: 4) {
          if let question = row.question { ask(question) }
          if !said.isEmpty { facts }
        }
        .font(.system(size: 11.5))
        .padding(EdgeInsets(top: 0, leading: 16, bottom: 4, trailing: 0))
      }
    }
    .padding(.horizontal, 6)
    .background(isChosen ? Tokens.selection : .clear, in: RoundedRectangle(cornerRadius: 6))
    .contentShape(Rectangle())
    .onTapGesture { go(row, nil) }
    .focusable(row.row.kind == .sleep)
    .focusEffectDisabled()
    .focused(focus, equals: LogTextFocus(row: row.id, part: .row))
    .onKeyPress(phases: .down) { press in has(.row) ? sleepKey(press) : .ignored }
    .onChange(of: focus.wrappedValue) { _, _ in
      (answer, choice, isListClosed, wasTypedOn) = (0, 0, false, false)
    }
    .help(Text(verbatim: row.told.joined(separator: "\n")))
  }

  // MARK: At rest

  @ViewBuilder private var mark: some View {
    switch row.mark {
    case .toAnswer: Circle().frame(width: 8, height: 8).accessibilityHidden(true)
    case .toLookAt:
      Circle().strokeBorder(lineWidth: 1.5).frame(width: 8, height: 8).accessibilityHidden(true)
    case nil: Color.clear.frame(width: 8, height: 8)
    }
  }

  /// The whole row in one VoiceOver label, its mark first and every fact last.
  private var label: String {
    ([row.mark.map { LogTextWords.mark($0, locale) }, row.name, row.line, row.time, row.length]
      .compactMap { $0 } + [row.question].compactMap { $0 } + row.told)
      .filter { !$0.isEmpty }.joined(separator: ", ")
  }

  private var activity: some View {
    HStack(spacing: 6) {
      switch row.row.kind {
      case .activity: EmptyView()
      case .bed: glyph("bed.double")
      case .wake: glyph("sunrise")
      case .sleep: glyph("moon")
      }
      words(row.name, .activity)
    }
    .accessibilityElement()
    .accessibilityLabel(Text(verbatim: label))
    .accessibilityAction { go(row, nil) }
  }

  private func glyph(_ name: String) -> some View {
    Image(systemName: name).resizable().scaledToFit().frame(width: 14, height: 12)
      .foregroundStyle(Tokens.secondary)
  }

  @ViewBuilder private var line: some View {
    let rest = words(row.line, .line)
    if row.row.kind == .activity {
      cell(.line, rest: rest) {
        field(
          .line, text: model.current.lineTexts[row.id] ?? "", prompt: row.line, width: 186
        ) { text in
          isListClosed = false
          choice = 0
          model.typeLine(row.id, text)
        }
        .anchorPreference(key: AddTimeListKey.self, value: .bounds, transform: openList)
      }
    } else {
      rest.accessibilityHidden(true)
    }
  }

  @ViewBuilder private var time: some View {
    let rest = HStack(spacing: 4) {
      if row.isChained {
        Image(systemName: "arrow.turn.down.right").font(.system(size: 9))
          .foregroundStyle(Tokens.tertiary)
      }
      words(row.time, .time)
    }
    if row.row.kind == .sleep {
      rest.accessibilityHidden(true)
    } else {
      cell(.time, rest: rest) {
        field(.time, text: row.typed, prompt: "", width: 140) { text in
          model.correct { $0.edit(row.id, time: text) }
        }
      }
    }
  }

  /// Words, with the dotted underline under a value read with an assumption, and the ring round
  /// the one the row asks about.
  @ViewBuilder private func words(_ text: String, _ place: LogTextPlace) -> some View {
    if row.asked == place {
      Text(verbatim: text.isEmpty ? " " : text)
        .font(.system(size: 12.5, weight: .medium))
        .frame(minWidth: 48, minHeight: 21, alignment: .leading)
        .padding(.horizontal, 8)
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.primary, lineWidth: 1.5))
    } else if place == .time, row.underlined.contains(.start), let dash = text.firstIndex(of: "–") {
      Text(dotted(String(text[..<dash])) + AttributedString(text[dash...]))
    } else if row.underlined.contains(place) {
      // Under the name alone: the line's emoji stands apart.
      let apart = place == .line ? emoji : ""
      Text(AttributedString(apart) + dotted(String(text.dropFirst(apart.count))))
    } else if place == .line, case .lifeOps(_?) = row.row.subject,
      let suffix = text.range(of: " · ", options: .backwards)
    {
      Text(AttributedString(text[..<suffix.lowerBound]) + quiet(text[suffix.lowerBound...]))
    } else {
      Text(verbatim: text).foregroundStyle(ink(place))
    }
  }

  /// The line's emoji and the space after it, as the Line column begins.
  private var emoji: String {
    guard case .line(let id)? = row.row.subject,
      let emoji = lines.first(where: { $0.id == id })?.emoji, row.line.hasPrefix(emoji + " ")
    else { return "" }
    return emoji + " "
  }

  private func dotted(_ text: String) -> AttributedString {
    var dotted = AttributedString(text)
    dotted.underlineStyle = Text.LineStyle(pattern: .dot, color: .primary)
    return dotted
  }

  private func quiet(_ text: Substring) -> AttributedString {
    var quiet = AttributedString(text)
    quiet.foregroundColor = Tokens.tertiary
    return quiet
  }

  /// What is not typed, or not stored as a line, is quieter.
  private func ink(_ place: LogTextPlace) -> Color {
    switch (row.row.kind, place) {
    case (.sleep, .line): Tokens.tertiary
    case (.activity, .line) where row.row.subject == .unmapped: Tokens.tertiary
    case (.sleep, .time), (.sleep, .start), (.bed, .line), (.wake, .line): Tokens.secondary
    default: .primary
    }
  }

  // MARK: Under the row

  private var said: String {
    (row.notes + (isChosen ? row.quiet : [])).joined(separator: " · ")
  }

  private var facts: some View {
    HStack(spacing: 8) {
      Text(verbatim: said).foregroundStyle(wasTypedOn ? .primary : Tokens.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHidden(true)
      if row.canKeepWords {
        Button("Keep your words") { model.correct { $0.keepWords(row.id) } }
          .buttonStyle(.plain).foregroundStyle(.tint)
      }
    }
  }

  private func ask(_ question: String) -> some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 8) { asked(question) }
      VStack(alignment: .leading, spacing: 4) { asked(question) }
    }
  }

  @ViewBuilder private func asked(_ question: String) -> some View {
    Text(verbatim: question).fontWeight(.medium)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityHidden(true)
    if !row.answers.isEmpty { answers }
  }

  /// One control for the keyboard: ←→ choose, ↩ picks.
  private var answers: some View {
    HStack(spacing: 8) {
      ForEach(Array(row.answers.enumerated()), id: \.element) { index, one in
        let isNext = isChosen && index == answer
        Button {
          pick(one)
        } label: {
          Text(verbatim: LogTextWords.answer(one, lines: lines, locale))
            .font(.system(size: 12)).lineLimit(1)
            .foregroundStyle(isNext ? Color.white : .primary)
            .padding(.horizontal, 10).frame(height: 24)
            .background(
              isNext ? AnyShapeStyle(.tint) : AnyShapeStyle(.background),
              in: RoundedRectangle(cornerRadius: 6)
            )
            .overlay(
              RoundedRectangle(cornerRadius: 6).strokeBorder(isNext ? .clear : Tokens.cardBorder))
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityAddTraits(isNext ? .isSelected : [])
      }
    }
    .focusable()
    .focusEffectDisabled()
    .focused(focus, equals: LogTextFocus(row: row.id, part: .answers))
    .onKeyPress(phases: .down) { press in
      guard isPlain(press) else { return move(press) }
      switch press.key {
      case .leftArrow: answer = max(answer - 1, 0)
      case .rightArrow: answer = min(answer + 1, row.answers.count - 1)
      case .return: pick(row.answers[min(answer, row.answers.count - 1)])
      default: return move(press)
      }
      return .handled
    }
  }

  private func pick(_ one: LogTextAnswer) {
    model.answer(row.id, one)
    answer = 0
    go(model.page()?.afterAnswer(row.id), nil)
  }

  // MARK: The fields

  private func cell(
    _ part: LogTextFocus.Part, rest: some View, @ViewBuilder field: () -> some View
  ) -> some View {
    ZStack(alignment: .leading) {
      rest.opacity(isEditing ? 0 : 1).accessibilityHidden(true)
        .contentShape(Rectangle())
        .onTapGesture { go(row, row.answers.isEmpty ? part : nil) }
      // There at rest too, so Tab goes from field to field.
      field().opacity(isEditing ? 1 : 0).allowsHitTesting(isEditing)
        .accessibilityHidden(!isEditing)
    }
  }

  private func field(
    _ part: LogTextFocus.Part, text: String, prompt: String, width: CGFloat,
    set: @escaping @MainActor (String) -> Void
  ) -> some View {
    let isAsked = row.asked == (part == .line ? .line : .time)
    // A field sets its own text once when the keyboard comes: that is no edit.
    let binding = Binding(
      get: { text },
      set: { value in MainActor.assumeIsolated { if value != text { set(value) } } })
    return TextField(
      "", text: binding, prompt: Text(verbatim: prompt).foregroundStyle(Tokens.secondary)
    )
    // The system's bordered field is as high as the row; this one leaves air around it.
    .textFieldStyle(.plain)
    .padding(.horizontal, 6)
    .frame(width: width, height: 22)
    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 5))
    .overlay {
      let edge = RoundedRectangle(cornerRadius: 5)
      if isAsked {
        edge.strokeBorder(.primary, lineWidth: 1.5)
      } else if has(part) {
        edge.strokeBorder(.tint, lineWidth: 2)
      } else {
        edge.strokeBorder(Tokens.cardBorder)
      }
    }
    .accessibilityLabel(part == .line ? Text("Line") : Text("Time"))
    .focused(focus, equals: LogTextFocus(row: row.id, part: part))
    .onKeyPress(phases: .down) { press in fieldKey(press, part) }
    .onSubmit { submit() }
  }

  private var matches: [TimeSubject] {
    guard has(.line), !isListClosed, let text = model.current.lineTexts[row.id],
      case .unknown = AddTimeLineText.choice(text, lines: lines, locale)
    else { return [] }
    return AddTimeLineText.matches(text, lines: lines, locale)
  }

  private func openList(_ anchor: Anchor<CGRect>) -> AddTimeOpenList? {
    let found = matches
    guard !found.isEmpty else { return nil }
    return AddTimeOpenList(
      anchor: anchor, upward: isLow,
      sections: [
        .init(
          title: nil,
          items: found.map {
            .init(name: AddTimeWords.subject($0, lines: lines, locale), detail: "")
          })
      ], selected: min(choice, found.count - 1),
      hint: Text(
        "↑↓ choose · ↩ or Tab accept · Esc keep “\(model.current.lineTexts[row.id] ?? "")”"),
      accept: { accept(found[$0]) })
  }

  private func accept(_ subject: TimeSubject) {
    let asked = row.mark == .toAnswer && row.row.problems.first == .subjectAmbiguous
    model.answer(row.id, .line(subject))
    let page = model.page()
    if asked { go(page?.afterAnswer(row.id), nil) } else { go(page?[row.id], .time) }
  }

  /// ↩: the list's choice, else the next row, as in Add time.
  private func submit() {
    let found = matches
    if found.isEmpty {
      go(model.page()?.row(1, from: row.id), nil)
    } else {
      accept(found[min(choice, found.count - 1)])
    }
  }

  private func fieldKey(_ press: KeyPress, _ part: LogTextFocus.Part) -> KeyPress.Result {
    let found = matches
    guard !found.isEmpty, isPlain(press) else { return move(press) }
    switch press.key {
    case .upArrow: choice = max(choice - 1, 0)
    case .downArrow: choice = min(choice + 1, found.count - 1)
    case .tab: accept(found[min(choice, found.count - 1)])
    case .escape: isListClosed = true
    default: return .ignored
    }
    return .handled
  }

  /// With no ⌘ ⌥ ⌃ ⇧. An arrow key has modifiers of its own.
  private func isPlain(_ press: KeyPress) -> Bool {
    press.modifiers.isDisjoint(with: [.command, .option, .control, .shift])
  }

  /// ⌘⌫ deletes the row; Tab goes on; ↑ ↓ go to the same field of the next row, if it has one.
  private func move(_ press: KeyPress) -> KeyPress.Result {
    if AddTimeFocus.isBackspace(press.key), press.modifiers.contains(.command),
      !press.modifiers.contains(.shift)
    {
      delete(row.id)
      return .handled
    }
    // ⇧Tab comes as U+0019.
    let isBack = press.key.character == "\u{19}" || press.modifiers.contains(.shift)
    if press.key == .tab || press.key.character == "\u{19}", let from = focus.wrappedValue,
      let to = model.page()?.tab(isBack ? -1 : 1, from: from)
    {
      focus.wrappedValue = to
      return .handled
    }
    guard isPlain(press),
      press.key == .upArrow || press.key == .downArrow,
      let next = model.page()?.row(press.key == .downArrow ? 1 : -1, from: row.id)
    else { return .ignored }
    go(next, focus.wrappedValue?.part)
    return .handled
  }

  private func sleepKey(_ press: KeyPress) -> KeyPress.Result {
    if press.key == .return, isPlain(press) {
      go(model.page()?.row(1, from: row.id), nil)
      return .handled
    }
    guard !press.modifiers.contains(.command),
      press.characters.contains(where: { $0.isLetter || $0.isNumber })
    else { return move(press) }
    wasTypedOn = true
    return .handled
  }
}
