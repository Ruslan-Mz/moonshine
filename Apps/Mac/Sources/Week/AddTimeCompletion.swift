import MoonShineCore
import SwiftUI

/// A field's completion list (`add-time.md` § Fields): the Activity field's names with their
/// lines, or the Line field's lines and Life ops categories. ↑↓ choose · ↩ accept · Esc keeps
/// what was typed. `choice` counts across the sections, in order; nil when none is chosen yet.
struct AddTimeCompletionList: View {
  struct Item {
    let name: String
    let detail: String
  }

  struct Section {
    let title: LocalizedStringKey?
    let items: [Item]
  }

  let sections: [Section]
  let choice: Int?
  let hint: Text
  let accept: @MainActor (Int) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
        let first = sections.prefix(index).reduce(0) { $0 + $1.items.count }
        if !section.items.isEmpty {
          if let title = section.title {
            Text(title).font(.caption2).foregroundStyle(.secondary)
              .padding(.horizontal, 6).padding(.top, 4)
          }
          ForEach(Array(section.items.enumerated()), id: \.offset) { offset, item in
            row(item, at: first + offset)
          }
        }
      }
      hint.font(.caption2).foregroundStyle(.tertiary).padding(6)
    }
    .frame(width: 320, alignment: .leading)
    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Tokens.cardBorder))
  }

  private func row(_ item: Item, at index: Int) -> some View {
    Button {
      accept(index)
    } label: {
      HStack {
        Text(verbatim: item.name)
        Spacer()
        Text(verbatim: item.detail).foregroundStyle(.secondary)
      }
      .padding(.horizontal, 6).padding(.vertical, 3)
      .background(index == choice ? Tokens.selection : .clear)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}
