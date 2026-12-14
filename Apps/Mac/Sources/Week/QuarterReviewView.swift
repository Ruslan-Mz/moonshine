import MoonShineCore
import SwiftUI

/// `design/screens/quarterly-review.md` (R1a): the reviewed quarter with ‹ › and ⌘← ⌘→, and
/// section 1, what happened to each artifact of its note. Read-only; neutral colours, no amber:
/// `to decide` stands out in primary text only. `Quarter | Year` switches to the year review
/// (R1-Y, `design/screens/year-review.md`).
struct QuarterReviewView: View {
  let overview: Overview
  /// The last read of the stored hours did not succeed (U-3).
  var unreadable = false
  @State private var shown: ReviewPeriod?
  @State private var shownYear: Int?
  @SceneStorage("review.mode") private var mode = ReviewMode.quarter
  @Environment(\.locale) private var locale
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    Group {
      switch mode {
      case .year:
        YearReviewView(overview: overview, unreadable: unreadable, shown: $shownYear, mode: $mode)
      case .quarter: quarter
      }
    }
    .focusedSceneValue(\.reviewMode, $mode)
  }

  @ViewBuilder private var quarter: some View {
    let stepper = QuarterStepper(overview, shown: $shown)
    let screen = QuarterReviewScreen(overview, period: stepper.current, locale: locale)
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        OutcomesCard(screen: screen)
      }
      .padding(20)
      .frame(maxWidth: 1040, alignment: .leading)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .navigationTitle(Text(verbatim: screen.title))
    .navigationSubtitle(Text(verbatim: screen.subtitle))
    .toolbar {
      ToolbarItem(placement: .navigation) { ReviewModePicker(mode: $mode) }
      ToolbarItem(placement: .navigation) {
        ControlGroup {
          Button {
            stepper.step(by: -1)
          } label: {
            Label("Previous Quarter", systemImage: "chevron.left")
          }
          .help(Text("Previous quarter (⌘←)"))
          .disabled(!stepper.canStep(by: -1))
          Button {
            stepper.step(by: 1)
          } label: {
            Label("Next Quarter", systemImage: "chevron.right")
          }
          .help(Text("Next quarter (⌘→)"))
          .disabled(!stepper.canStep(by: 1))
        }
      }
      if let next = screen.review.nextNote, let title = screen.nextNoteButton {
        ToolbarItem {
          Button(title) { openTarget(.note(next.id)) }
        }
      }
    }
    .focusedSceneValue(\.quarterStepper, stepper)
  }
}

/// Section 1: one row per artifact of the reviewed note, glyph · emoji · title (the year
/// artifact it serves under it) · outcome · one fact · `Open in Obsidian`.
private struct OutcomesCard: View {
  let screen: QuarterReviewScreen
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(verbatim: screen.sectionTitle).font(.system(size: 13, weight: .semibold))
      if let empty = screen.emptyText {
        Text(verbatim: empty).foregroundStyle(.secondary)
      } else {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 10) {
          ForEach(screen.rows) { row in
            GridRow {
              Image(systemName: Self.glyph(row.outcome)).foregroundStyle(.secondary)
                .accessibilityHidden(true)
              Text(verbatim: row.emoji ?? "")
              VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: row.title).font(.system(size: 12.5)).lineLimit(2)
                if let serves = row.serves {
                  Text(verbatim: "↳ \(serves)").font(.system(size: 11)).foregroundStyle(.tertiary)
                }
              }
              .gridColumnAlignment(.leading)
              Text(verbatim: row.outcomeText)
                .fontWeight(row.outcome == .toDecide ? .semibold : .regular)
                .foregroundStyle(row.outcome == .toDecide ? .primary : .secondary)
              Text(verbatim: row.evidence ?? "").foregroundStyle(.secondary).lineLimit(2)
              if let note = screen.review.note {
                Button("Open in Obsidian") { openTarget(.note(note.id)) }
                  .buttonStyle(.link)
              }
            }
          }
        }
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Tokens.card, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.cardBorder))
  }

  /// Neutral shapes, never a colour: done, carried, dropped on purpose, to decide.
  static func glyph(_ outcome: ArtifactOutcome.Outcome) -> String {
    switch outcome {
    case .done: "checkmark.circle"
    case .carried: "arrow.right.circle"
    case .dropped: "minus.circle"
    case .toDecide: "circle.dashed"
    }
  }
}
