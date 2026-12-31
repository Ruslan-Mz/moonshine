import MoonShineCore
import SwiftUI

/// The workspace's lines in their groups (`Line.block`), both in the workspace's order.
struct LineBlock: Identifiable, Hashable {
  let block: String
  let lines: [Line]
  var id: String { block }

  static func groups(_ lines: [Line]) -> [LineBlock] {
    var order: [String] = []
    let byBlock = Dictionary(grouping: lines, by: \.block)
    for line in lines where !order.contains(line.block) { order.append(line.block) }
    return order.map { LineBlock(block: $0, lines: byBlock[$0] ?? []) }
  }

  /// Two columns read down and then across, a group never cut, as even in rows as that allows, the
  /// left one longer on a tie; a group is a row more than its lines.
  static func columns(_ groups: [LineBlock]) -> [[LineBlock]] {
    func rows(_ groups: some Sequence<LineBlock>) -> Int {
      groups.reduce(0) { $0 + $1.lines.count + 1 }
    }
    let cut = (0...groups.count).reversed().min {
      max(rows(groups.prefix($0)), rows(groups.dropFirst($0)))
        < max(rows(groups.prefix($1)), rows(groups.dropFirst($1)))
    }
    return [Array(groups.prefix(cut ?? 0)), Array(groups.dropFirst(cut ?? 0))]
  }
}

/// `Choose Lines…` (`design/screens/settings-assistant.md` § 3): every line in its group, a tick
/// means left out. Nothing changes before `Done`, and an import meanwhile does not change the
/// sheet: its lines are those it opened with.
struct LeftOutSheet: View {
  @State private var groups: [LineBlock]
  /// The stored list did not read: the sheet opens with no ticks and says so.
  @State private var isNewList: Bool
  let words: AssistantWords
  /// The lines ticked, and all the lines shown.
  let done: (_ ticked: Set<LineKey>, _ shown: Set<LineKey>) -> Void
  @State private var ticked: Set<LineKey>
  @Environment(\.dismiss) private var dismiss

  init(
    lines: [Line], leftOut: LeftOutRead, words: AssistantWords,
    done: @escaping (_ ticked: Set<LineKey>, _ shown: Set<LineKey>) -> Void
  ) {
    _groups = State(initialValue: LineBlock.groups(lines))
    _isNewList = State(initialValue: leftOut == .unreadable)
    self.words = words
    self.done = done
    _ticked = State(initialValue: leftOut.keys.intersection(lines.map(\.key)))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Lines left out").font(.headline)
      if isNewList {
        Text("The old list is gone; tick the lines to leave out again").fontWeight(.medium)
      }
      Text(
        "A ticked line keeps its name on this Mac. A line you add to the budget note later goes unless you tick it here."
      )
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
      ScrollView {
        HStack(alignment: .top, spacing: 24) {
          ForEach(Array(LineBlock.columns(groups).enumerated()), id: \.offset) { _, column in
            VStack(alignment: .leading, spacing: 10) { ForEach(column, content: group) }
              .frame(maxWidth: .infinity, alignment: .leading)
          }
        }
      }
      .scrollBounceBehavior(.basedOnSize)
      HStack {
        Text(verbatim: words.leftOut(ticked.count, of: groups.reduce(0) { $0 + $1.lines.count }))
          .monospacedDigit()
          .foregroundStyle(.secondary)
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
        Button("Done") {
          done(ticked, Set(groups.flatMap(\.lines).map(\.key)))
          dismiss()
        }
        .keyboardShortcut(.defaultAction)
      }
    }
    .padding(20)
    .frame(width: 560)
    .frame(maxHeight: 640)
  }

  private func group(_ group: LineBlock) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      // Mixed while only some of its lines are ticked.
      Toggle(sources: group.lines.map { isTicked($0.key) }, isOn: \.self) {
        Text(verbatim: group.block).fontWeight(.medium)
      }
      ForEach(group.lines) { line in
        Toggle(isOn: isTicked(line.key)) { Text(verbatim: line.shownName) }
          .padding(.leading, 18)
      }
    }
    .toggleStyle(.checkbox)
  }

  private func isTicked(_ key: LineKey) -> Binding<Bool> {
    Binding(
      get: { ticked.contains(key) },
      set: { if $0 { ticked.insert(key) } else { ticked.remove(key) } })
  }
}

extension Line {
  /// `🎻 Violin`; the name alone without an emoji.
  var shownName: String { [emoji, name].compactMap(\.self).joined(separator: " ") }
}
