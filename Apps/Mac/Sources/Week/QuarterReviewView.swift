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
  /// Remembered per window by `RootView`, which ⌃⌘1 / ⌃⌘2 reach from any screen (U-8).
  @Binding var mode: ReviewMode
  /// Shown by default; ⌃⌘I hides it (`InspectorCommands`), as Time's (R1b).
  @SceneStorage("quarterReview.inspectorShown") private var inspectorShown = true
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
  }

  @ViewBuilder private var quarter: some View {
    let stepper = QuarterStepper(overview, shown: $shown)
    let screen = QuarterReviewScreen(
      overview, period: stepper.current, unreadable: unreadable, locale: locale)
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        OutcomesCard(screen: screen)
        QuarterLinesCard(screen: screen)
        // Under way, section 3 and the questions wait for the quarter's last 21 days (U-16).
        if let comesOn = screen.comesOnText {
          Text(verbatim: comesOn).foregroundStyle(.secondary).padding(.horizontal, 14)
        } else {
          SetupCard(screen: screen)
        }
      }
      .padding(20)
      .frame(maxWidth: 1040, alignment: .leading)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .inspector(isPresented: $inspectorShown) {
      QuarterNoteInspector(screen: screen).inspectorColumnWidth(340)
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

  /// Neutral shapes, never a colour: done, carried, dropped on purpose, to decide, and in focus
  /// with the Year review's glyph (U-16).
  static func glyph(_ outcome: ArtifactOutcome.Outcome) -> String {
    switch outcome {
    case .done: "checkmark.circle"
    case .carried: "arrow.right.circle"
    case .dropped: "minus.circle"
    case .toDecide: "circle.dashed"
    case .inFocus: "smallcircle.filled.circle"
    }
  }
}

/// Section 3 (R1b): the next quarter's chips by tier on the left; its artifacts, then
/// "Questions for this review", each linked to where it is answered, on the right.
private struct SetupCard: View {
  let screen: QuarterReviewScreen
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(verbatim: screen.setupTitle).font(.system(size: 13, weight: .semibold))
      if screen.empty == .vaultNotRead, let empty = screen.emptyText {
        Text(verbatim: empty).foregroundStyle(.secondary)
      } else {
        HStack(alignment: .top, spacing: 24) {
          tiers.frame(maxWidth: .infinity, alignment: .leading)
          artifactsAndQuestions.frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Tokens.card, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.cardBorder))
  }

  private var tiers: some View {
    VStack(alignment: .leading, spacing: 10) {
      SetupTierChips(tiers: screen.tiers)
      if let active = screen.activeText { Text(verbatim: active).font(.system(size: 12)) }
      if let now = screen.budgetNoteNowText {
        Text(verbatim: now).font(.system(size: 11)).foregroundStyle(.tertiary)
      }
    }
  }

  private var artifactsAndQuestions: some View {
    VStack(alignment: .leading, spacing: 6) {
      if let none = screen.noNextNoteText {
        Text(verbatim: none).foregroundStyle(.secondary)
      }
      ForEach(screen.nextRows) { row in
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: row.title).font(.system(size: 12.5)).lineLimit(2)
          if let detail = row.detail {
            Text(verbatim: detail).font(.system(size: 11)).foregroundStyle(.tertiary)
          }
        }
      }
      Text("Questions for this review").font(.system(size: 12, weight: .semibold))
        .padding(.top, 8)
      if screen.questions.isEmpty {
        Text(verbatim: screen.noQuestionsText).foregroundStyle(.secondary)
      }
      ForEach(screen.questions) { question in
        VStack(alignment: .leading, spacing: 2) {
          if let note = question.note {
            Button(question.text) { openTarget(.note(note)) }.buttonStyle(.link)
              .multilineTextAlignment(.leading)
          } else {
            Text(verbatim: question.text)
          }
          if let task = question.nextAction {
            Button(task.title) { openTarget(.task(task.id)) }.buttonStyle(.link)
              .font(.system(size: 11))
          }
        }
        .font(.system(size: 12))
      }
    }
  }
}

/// Each tier's name over its line chips; the quarter's and the year's setup (R1-Yc). The year's
/// dims Not in focus (`year-review.md` § 3); the quarterly design does not ask it.
struct SetupTierChips: View {
  let tiers: [QuarterReviewScreen.Tier]
  var dimsPaused = false

  var body: some View {
    ForEach(tiers) { tier in
      VStack(alignment: .leading, spacing: 4) {
        Text(verbatim: tier.name).font(.system(size: 11, weight: .semibold))
          .foregroundStyle(.secondary)
        FlowLayout(spacing: 6) {
          ForEach(tier.chips) { chip in
            Text(verbatim: chip.text).font(.system(size: 12))
              .padding(.horizontal, 8).padding(.vertical, 3)
              .background(.quaternary, in: Capsule())
          }
        }
      }
      .opacity(dimsPaused && tier.id == .paused ? 0.5 : 1)
    }
  }
}

/// What MoonShine read from the reviewed quarter note, read-only (owner, 2026-12-13, Q2): the
/// keys as written, no frontmatter text and no body.
private struct QuarterNoteInspector: View {
  let screen: QuarterReviewScreen

  var body: some View {
    ScrollView {
      NoteReadView(
        note: screen.empty == .vaultNotRead ? nil : screen.review.note,
        fields: screen.inspectorFields, artifacts: screen.inspectorArtifacts,
        empty: screen.emptyText
      )
      .padding(14)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

/// A review note as MoonShine read it: its keys and its artifacts' keys as written, no body;
/// the quarterly review's inspector and the year review's with nothing selected (R1b Q2;
/// R1-Yb, owner 2026-12-16).
struct NoteReadView: View {
  let note: NoteRef?
  let fields: [String]
  let artifacts: [QuarterReviewScreen.InspectorArtifact]
  let empty: String?
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("read-only").font(.system(size: 11)).foregroundStyle(.tertiary)
      if let note {
        Text(verbatim: note.title).font(.system(size: 13, weight: .semibold))
        ForEach(fields, id: \.self) { field in
          Text(verbatim: field).font(.system(size: 11).monospaced())
        }
        ForEach(artifacts) { artifact in
          VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: artifact.title).font(.system(size: 12))
            ForEach(artifact.fields, id: \.self) { field in
              Text(verbatim: field).font(.system(size: 11).monospaced())
                .foregroundStyle(.secondary)
            }
          }
        }
        Button("Open in Obsidian") { openTarget(.note(note.id)) }.buttonStyle(.link)
      } else if let empty {
        Text(verbatim: empty).foregroundStyle(.secondary)
      }
    }
  }
}
