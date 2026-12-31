import MoonShineCore
import SwiftUI

/// The parts of Settings → Assistant that LT3d-2 adds (`design/screens/settings-assistant.md`
/// § 1, § 3 and § When the list of lines needs a look).
extension AssistantSettingsView {
  /// `What it needs`: each presses to its row.
  @ViewBuilder func parts(_ input: AssistantInput) -> some View {
    if let parts = assistant.parts(lines: input.lines) {
      HStack(spacing: 8) {
        ForEach(parts, id: \.row) { part in
          let says = words.part(part)
          Button {
            model.settingsTarget = part.row
          } label: {
            HStack(spacing: 5) {
              PartMark(mark: part.mark)
              Text(verbatim: says.name)
              if let word = says.word { Text(verbatim: word).foregroundStyle(.secondary) }
            }
          }
          .controlSize(.small)
          .accessibilityLabel(
            Text(
              verbatim: [says.name, words.mark(part.mark), says.word].compactMap(\.self)
                .joined(separator: ", ")))
        }
      }
    }
  }

  func whatGoes(_ input: AssistantInput) -> some View {
    Section {
      names(input)
      row(.assistantLines) { linesLeftOut(input) }
    } header: {
      Text("What goes with a text")
    } footer: {
      caption(Text("Your text always goes whole, even where it names a line left out."))
    }
  }

  // MARK: The names

  private func names(_ input: AssistantInput) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Toggle(
        "Names of your activities",
        isOn: Binding(get: { assistant.sendsNames }, set: { assistant.setSendsNames($0) })
      )
      .toggleStyle(.switch)
      caption(
        Text(
          "So your own word for something finds the name you already use. At most the 200 most used; never one without a line or a Life ops category, or on a line left out."
        ))
      if let says = words.names(input) {
        HStack(spacing: 8) {
          Text(verbatim: says).fixedSize(horizontal: false, vertical: true)
          if let sent = input.goes?.names, !sent.isEmpty {
            Button("Show…") { showsNames = true }
              .controlSize(.small)
              .popover(isPresented: $showsNames) { list(sent) }
          }
        }
      }
    }
  }

  /// Exactly the names the request holds, in its order.
  private func list(_ names: [String]) -> some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 4) {
        ForEach(names, id: \.self) { Text(verbatim: $0) }
      }
      .padding(12)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(width: 280)
    .frame(maxHeight: 360)
  }

  // MARK: The lines left out

  @ViewBuilder private func linesLeftOut(_ input: AssistantInput) -> some View {
    if case .read(let lines) = input.lines {
      let out = lines.filter { input.leftOut.keys.contains($0.key) }
      let gone = input.leftOut.gone(from: input.lines)
      VStack(alignment: .leading, spacing: 8) {
        LabeledContent("Lines left out") {
          if gone.isEmpty { chooseLines } else { chooseLinesButton }
        }
        if input.leftOut == .unreadable {
          note(TodayFormat.localized("The list of lines left out can’t be read", locale))
          Text("Nothing is sent until you make it again.")
        } else {
          ForEach(gone, id: \.self) { settle($0, lines: lines, first: $0 == gone.first) }
          if !out.isEmpty { chips(out) }
          if gone.isEmpty {
            caption(
              Text(
                verbatim: out.isEmpty
                  ? words.noneLeftOut(of: lines.count)
                  : words.linesThatGo(lines.count - out.count, of: lines.count)))
          }
        }
      }
      .sheet(isPresented: $isChoosing) {
        LeftOutSheet(lines: lines, leftOut: input.leftOut, words: words) {
          assistant.leaveOut($0, shown: $1)
        }
      }
    } else {
      LabeledContent("Lines left out") { Text(verbatim: words.linesNotRead) }
    }
  }

  /// The row's first button, but for a line that has gone.
  private var chooseLines: some View {
    first("Choose Lines…", .assistantLines) { isChoosing = true }
  }

  private var chooseLinesButton: some View { Button("Choose Lines…") { isChoosing = true } }

  private func chips(_ lines: [Line]) -> some View {
    FlowLayout {
      ForEach(lines) { line in
        HStack(spacing: 4) {
          Text(verbatim: line.shownName)
          Button {
            assistant.putBack(line.key)
          } label: {
            Image(systemName: "xmark").font(.system(size: 9, weight: .semibold))
          }
          .buttonStyle(.plain)
          .accessibilityLabel(Text("Put \(line.name) back"))
        }
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(.quaternary, in: Capsule())
      }
    }
  }

  /// A line left out that the budget note no longer has: two ways out, each an answer.
  private func settle(_ key: LineKey, lines: [Line], first isFirst: Bool) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      note(words.gone(key))
      Text("Nothing is sent until you settle this: under a new name it would go.")
        .fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 8) {
        let menu = Menu("It Has a New Name…") {
          ForEach(LineBlock.groups(lines)) { group in
            Section {
              ForEach(group.lines.filter { !assistant.leftOut.keys.contains($0.key) }) { line in
                Button {
                  assistant.putBack(key, leavingOut: line.key)
                } label: {
                  Text(verbatim: line.shownName)
                }
              }
            } header: {
              Text(verbatim: group.block)
            }
          }
        }
        .fixedSize()
        // As `first(_:_:_:)`: without `focusable` it takes no focus while macOS's keyboard
        // navigation is off.
        if isFirst {
          menu.focusable().focused($focused, equals: .assistantLines)
        } else {
          menu
        }
        Button("Take It Off the List") { assistant.putBack(key) }
      }
    }
  }
}

/// 8 pt: a check, `○` or `●`; the button says it in words to VoiceOver.
private struct PartMark: View {
  let mark: AssistantModel.Part.Mark

  var body: some View {
    Group {
      switch mark {
      case .set: Image(systemName: "checkmark").resizable().scaledToFit()
      case .notSetUp: Circle().strokeBorder(lineWidth: 1.5)
      case .needsYou: Circle()
      }
    }
    .frame(width: 8, height: 8)
    .accessibilityHidden(true)
  }
}
