import MoonShineCore
import SwiftUI

/// The inspector's Sources card (U-4; `design/screens/line-detail.md` § Inspector): what each
/// system binds to the line, and where it opens. It holds the parent card of S4-2b whole. All of
/// it is secondary text: no red, no warning glyph (CLAUDE.md rule 8). Mapping labels show here
/// only (rule 5).
struct LineSourcesCard: View {
  let screen: LineDetailScreen
  @Environment(\.openTarget) private var openTarget
  @Environment(\.locale) private var locale

  private var sources: LineDetailScreen.Sources { screen.sources }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Sources").font(.caption).foregroundStyle(.secondary)
      section(Text(verbatim: "Obsidian")) { obsidian }
      Divider()
      section(Text(verbatim: "OmniFocus")) { omniFocus }
      Divider()
      section(Text("Hours workbook")) { workbook }
      if let rules = sources.timeLog {
        Divider()
        section(Text(verbatim: "aTimeLogger")) { timeLog(rules) }
      }
      if let typed = sources.typedMonth {
        Divider()
        section(Text("Typed entries")) { thisMonth(typed).font(.callout) }
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Tokens.card, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.cardBorder))
  }

  private func section(_ title: Text, @ViewBuilder content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      title.font(.callout.weight(.semibold))
      content()
    }
  }

  // MARK: Obsidian

  @ViewBuilder private var obsidian: some View {
    if let note = sources.budgetNote {
      HStack(alignment: .firstTextBaseline, spacing: 10) {
        Text("Budget note").foregroundStyle(.secondary)
        Text(verbatim: note.title).lineLimit(2)
      }
      .font(.callout)
      Button("Open in Obsidian") { openTarget(.note(note.id)) }
    } else {
      Text("Budget note not known yet").font(.callout).foregroundStyle(.secondary)
    }
    parent.padding(.top, 4)
  }

  /// The parent card of S4-2b, as it was.
  @ViewBuilder private var parent: some View {
    if let parent = screen.parent {
      VStack(alignment: .leading, spacing: 8) {
        Text(parent.isArtifact ? "Parent artifact" : "Parent note")
          .font(.caption).foregroundStyle(.secondary)
        Text(verbatim: parent.title).font(.system(size: 17, weight: .bold))
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
          if let horizon = parent.horizon {
            GridRow {
              Text("Horizon").foregroundStyle(.secondary)
              switch horizon {
              // `2026 · year`, as the mockup writes it.
              case .year(let year): Text("\(String(year)) · year")
              case .quarter(let quarter, let year): Text("Q\(quarter) \(String(year)) · quarter")
              }
            }
          }
          if let path = parent.path {
            GridRow {
              Text("Note").foregroundStyle(.secondary)
              Text(verbatim: path).lineLimit(2).truncationMode(.middle)
            }
          }
        }
        .font(.callout)
        if let note = parent.note {
          Button("Open in Obsidian") { openTarget(.note(note)) }
        }
      }
    } else {
      Text("The line has no parent artifact or note.").font(.callout).foregroundStyle(.secondary)
    }
  }

  // MARK: OmniFocus

  @ViewBuilder private var omniFocus: some View {
    if sources.binding.isEmpty {
      Text("not bound · set in the budget note").font(.callout).foregroundStyle(.secondary)
    } else {
      Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
        ForEach(Array(sources.binding.enumerated()), id: \.offset) { _, rule in
          GridRow(alignment: .firstTextBaseline) {
            kind(rule.kind).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
              Text(verbatim: rule.name).lineLimit(2)
              if let line = rule.claimedBy {
                Text("also claimed by \(line) — not used here")
                  .font(.caption).foregroundStyle(.secondary)
              }
            }
            if let project = rule.project {
              Button("Open in OmniFocus") { openTarget(.project(project)) }
                .buttonStyle(.link)
            } else {
              Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
            }
          }
        }
      }
      .font(.callout)
    }
  }

  private func kind(_ kind: LineBindingRule.Kind) -> Text {
    switch kind {
    case .folder: Text("Folder")
    case .project: Text("Project")
    case .tag: Text("Tag")
    }
  }

  // MARK: Hours workbook

  @ViewBuilder private var workbook: some View {
    Group {
      switch sources.rules {
      case .notBound:
        Text("not bound · set in excel-mapping.yaml in the data folder")
          .foregroundStyle(.secondary)
      case .unavailable(let reason):
        WorkbookWords.withNextStep(reason).foregroundStyle(.secondary)
      case .rules(let rules):
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
          ForEach(Array(rules.enumerated()), id: \.offset) { _, rule in
            GridRow(alignment: .firstTextBaseline) {
              switch rule.kind {
              case .group: Text("Group").foregroundStyle(.secondary)
              case .item: Text("Item").foregroundStyle(.secondary)
              }
              HStack(spacing: 4) {
                Text(verbatim: rule.label).lineLimit(2)
                if let within = rule.within {
                  Text(verbatim: LineDetailFormat.within(within, locale: locale))
                    .foregroundStyle(.secondary).lineLimit(1)
                }
              }
            }
          }
        }
      }
      if let month = sources.month { thisMonth(month) }
      if let until = sources.workbookUntil {
        Text(verbatim: LineDetailFormat.lastDay(until, locale: locale)).foregroundStyle(.secondary)
      }
      if sources.workbookNotChosen {
        Text("Workbook not chosen").foregroundStyle(.secondary)
      }
    }
    .font(.callout)
  }

  private func thisMonth(_ month: LoggedTotal) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Text("This month").foregroundStyle(.secondary)
      Text(verbatim: LineDetailFormat.logged(month, locale: locale)).monospacedDigit()
    }
  }

  // MARK: aTimeLogger (U-9)

  @ViewBuilder private func timeLog(_ rules: LineDetailScreen.Sources.TimeLogRules) -> some View {
    Group {
      switch rules {
      case .notBound:
        Text("not bound · set in atimelogger-mapping.yaml in the data folder")
          .foregroundStyle(.secondary)
      case .unavailable(let reason):
        TimeLogWords.withNextStep(reason).foregroundStyle(.secondary)
      case .activities(let activities):
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
          ForEach(Array(activities.enumerated()), id: \.offset) { _, activity in
            GridRow(alignment: .firstTextBaseline) {
              Text("Activity").foregroundStyle(.secondary)
              Text(verbatim: activity).lineLimit(2)
            }
          }
        }
      }
      if let month = sources.timeLogMonth { thisMonth(month) }
      if let from = sources.timeLogFrom {
        Text(verbatim: LineDetailFormat.cutover(from, locale: locale)).foregroundStyle(.secondary)
      }
      if sources.timeLogNotChosen {
        Text("aTimeLogger folder not chosen").foregroundStyle(.secondary)
      }
    }
    .font(.callout)
  }
}
