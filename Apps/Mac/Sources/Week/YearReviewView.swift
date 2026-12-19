import MoonShineCore
import SwiftUI

/// `design/screens/year-review.md` (R1-Y): the review's Year mode, the reviewed year with ‹ ›
/// and ⌘← ⌘→, section 1 (the year's artifacts and their quarter steps), section 2 (lines over
/// the year by month) and section 3 (the next year's setup, R1-Yc). Read-only; neutral colours: `to decide` stands out in primary text only,
/// and nothing joins hours to Budget.
struct YearReviewView: View {
  let overview: Overview
  let unreadable: Bool
  @Binding var shown: Int?
  @Binding var mode: ReviewMode
  @State private var cache = YearHoursCache()
  @State private var chosen: YearCell?
  /// One shown state with Quarter mode's, so ⌃⌘I means one thing on the review (owner,
  /// 2026-12-16).
  @SceneStorage("quarterReview.inspectorShown") private var inspectorShown = true
  @Environment(\.locale) private var locale
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    let stepper = YearStepper(overview, shown: $shown)
    let year = stepper.current
    let screen = cache.hours(overview, year: year).map { hours in
      YearReviewScreen(overview, year: year, hours: hours, unreadable: unreadable, locale: locale)
    }
    ScrollViewReader { vertical in
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if let screen {
            YearArtifactsCard(screen: screen)
            YearLinesCard(screen: screen, chosen: $chosen)
            YearSetupCard(screen: screen)
          }
        }
        .padding(20)
        .frame(maxWidth: 1040, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .onChange(of: chosen) { _, cell in
        if let cell { vertical.scrollTo(cell.row) }
      }
    }
    .inspector(isPresented: $inspectorShown) {
      Group {
        if let screen { YearInspector(screen: screen, chosen: chosen) }
      }
      .inspectorColumnWidth(340)
    }
    .onChange(of: year) { chosen = nil }
    .navigationTitle(Text(verbatim: YearReviewScreen.title(year, locale)))
    .navigationSubtitle(
      Text(verbatim: YearReviewScreen.subtitle(year, calendar: overview.calendar, locale))
    )
    .toolbar {
      ToolbarItem(placement: .navigation) { ReviewModePicker(mode: $mode) }
      ToolbarItem(placement: .navigation) {
        ControlGroup {
          Button {
            stepper.step(by: -1)
          } label: {
            Label("Previous Year", systemImage: "chevron.left")
          }
          .help(Text("Previous year (⌘←)"))
          .disabled(!stepper.canStep(by: -1))
          Button {
            stepper.step(by: 1)
          } label: {
            Label("Next Year", systemImage: "chevron.right")
          }
          .help(Text("Next year (⌘→)"))
          .disabled(!stepper.canStep(by: 1))
        }
      }
      // The next year note; absent → no button (`year-review.md` § Mode and period).
      if let next = overview.note(for: .year(year + 1)) {
        ToolbarItem {
          Button(YearReviewScreen.openNote(next, locale)) { openTarget(.note(next.id)) }
        }
      }
    }
    .focusedSceneValue(\.yearStepper, stepper)
  }
}

/// The year's hours, built once per year and read: arrow keys and redraws reuse them (A9).
@MainActor final class YearHoursCache {
  private struct Key: Equatable {
    let year: Int
    let now: Date
    let entries: [TimeEntry]
    let lines: [Line]
    let readDays: ClosedRange<LocalDay>?
  }

  private var key: Key?
  private var hours: PeriodHours?
  /// How many times the hours were built: the cache test reads it (PR #102 round 2).
  private(set) var builds = 0

  func hours(_ overview: Overview, year: Int) -> PeriodHours? {
    let key = Key(
      year: year, now: overview.now, entries: overview.logged.entries,
      lines: overview.workspace.lines,
      readDays: LoggedTime.readDays(workspace: overview.workspace, now: overview.now))
    if key == self.key, let hours { return hours }
    let built = YearReviewScreen.hours(overview, year: year)
    builds += 1
    self.key = key
    hours = built
    return built
  }
}

/// `Quarter | Year` (`design/screens/year-review.md` § Mode and period).
struct ReviewModePicker: View {
  @Binding var mode: ReviewMode

  var body: some View {
    Picker(selection: $mode) {
      Text("Quarter").tag(ReviewMode.quarter)
      Text("Year").tag(ReviewMode.year)
    } label: {
      Text("Review")
    }
    .pickerStyle(.segmented)
    .labelsHidden()
  }
}

/// Section 1: one row per year artifact, glyph · emoji · title · id · status as written ·
/// `Open in Obsidian`; under it, inset, its quarter steps, or `no quarter step`.
private struct YearArtifactsCard: View {
  let screen: YearReviewScreen
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(verbatim: screen.artifactsTitle).font(.system(size: 13, weight: .semibold))
      if let caption = screen.artifactsCaption {
        Text(verbatim: caption).font(.caption).foregroundStyle(.secondary).lineLimit(2)
      }
      if let empty = screen.emptyText {
        Text(verbatim: empty).foregroundStyle(.secondary)
      } else {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
          ForEach(screen.rows) { row in
            artifact(row)
            if row.steps.isEmpty {
              GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Text(verbatim: screen.noQuarterStep).font(.system(size: 11))
                  .foregroundStyle(.tertiary).padding(.leading, 16)
                  .gridCellColumns(4)
              }
            }
            ForEach(row.steps) { step in
              GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                HStack(spacing: 6) {
                  Text(verbatim: step.quarters).monospacedDigit().foregroundStyle(.secondary)
                  Image(systemName: Self.glyph(step.outcome)).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                  Text(verbatim: step.title).lineLimit(1).truncationMode(.tail)
                }
                .font(.system(size: 11.5))
                .padding(.leading, 16)
                .gridCellColumns(2)
                Text(verbatim: step.outcomeText)
                  .font(.system(size: 11.5))
                  .fontWeight(step.outcome == .toDecide ? .semibold : .regular)
                  .foregroundStyle(step.outcome == .toDecide ? .primary : .secondary)
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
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

  private func artifact(_ row: YearReviewScreen.Row) -> some View {
    GridRow {
      Image(systemName: Self.glyph(row.status)).foregroundStyle(.secondary)
        .accessibilityHidden(true)
      Text(verbatim: row.emoji ?? "")
      Text(verbatim: row.title).font(.system(size: 12.5)).lineLimit(1).truncationMode(.tail)
        .gridColumnAlignment(.leading)
      Text(verbatim: row.key).font(.system(size: 11).monospaced()).foregroundStyle(.tertiary)
        .lineLimit(1)
      Text(verbatim: row.statusText).foregroundStyle(.secondary)
      if let note = screen.review.note {
        Button("Open in Obsidian") { openTarget(.note(note.id)) }
          .buttonStyle(.link)
      }
    }
  }

  /// Neutral shapes, never a colour.
  static func glyph(_ status: ArtifactStatus) -> String {
    switch status {
    case .planned: "circle"
    case .inProgress: "circle.lefthalf.filled"
    case .done: "checkmark.circle"
    case .dropped: "minus.circle"
    }
  }

  static func glyph(_ outcome: YearStep.Outcome) -> String {
    switch outcome {
    case .done: "checkmark.circle"
    case .carried: "arrow.right.circle"
    case .dropped: "minus.circle"
    case .toDecide: "circle.dashed"
    case .inFocus: "smallcircle.filled.circle"
    }
  }
}

/// Section 3 (R1-Yc): today's lines by tier on the left; the next year note's artifacts on the
/// right; under both, "Questions for this review", each with a link to the note it is answered in.
private struct YearSetupCard: View {
  let screen: YearReviewScreen
  @Environment(\.openTarget) private var openTarget

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(verbatim: screen.setupTitle).font(.system(size: 13, weight: .semibold))
      Text(verbatim: screen.setupCaption).font(.caption).foregroundStyle(.secondary)
        .lineLimit(1).truncationMode(.tail)
      if screen.empty == .vaultNotRead, let empty = screen.emptyText {
        Text(verbatim: empty).foregroundStyle(.secondary)
      } else {
        HStack(alignment: .top, spacing: 24) {
          VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: screen.tiersCaption).font(.system(size: 11)).foregroundStyle(.tertiary)
            SetupTierChips(tiers: screen.tiers, dimsPaused: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          nextArtifacts.frame(maxWidth: .infinity, alignment: .leading)
        }
        questions.padding(.top, 8)
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Tokens.card, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.cardBorder))
  }

  private var nextArtifacts: some View {
    VStack(alignment: .leading, spacing: 6) {
      if let caption = screen.nextCaption {
        Text(verbatim: caption).font(.system(size: 11)).foregroundStyle(.tertiary)
      }
      ForEach(screen.noNextNoteTexts, id: \.self) { text in
        Text(verbatim: text).foregroundStyle(.secondary)
      }
      ForEach(screen.nextRows) { row in
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(verbatim: row.emoji ?? "")
          Text(verbatim: row.title).font(.system(size: 12.5)).lineLimit(2)
        }
      }
    }
  }

  private var questions: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Questions for this review").font(.system(size: 12, weight: .semibold))
      if screen.questions.isEmpty {
        Text(verbatim: screen.noQuestionsText).foregroundStyle(.secondary)
      }
      ForEach(screen.questions) { question in
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text(verbatim: question.text)
          if let note = question.note, let link = question.link {
            Button(link) { openTarget(.note(note)) }.buttonStyle(.link)
          }
        }
        .font(.system(size: 12))
      }
    }
  }
}

/// Section 2: lines by month, the Line column pinned while the rest scrolls sideways (as Time's
/// narrow split); months before the read or the first day with hours as one band each.
private struct YearLinesCard: View {
  let screen: YearReviewScreen
  @Binding var chosen: YearCell?
  @FocusState private var focused: Bool
  @Environment(\.locale) private var locale

  // `design/screens/year-review.md` § 2's widths; Year and Avg / week wider than its 56 and 58,
  // since they are in words (r1-design Q5), so the table fits 972 pt without scrolling.
  static let line: CGFloat = 104
  static let month: CGFloat = 46
  static let band: CGFloat = 44
  static let year: CGFloat = 80
  static let average: CGFloat = 72
  static let budget: CGFloat = 92
  static let header: CGFloat = 30
  static let row = TimeColumns.rowHeight
  /// A row whose budget has a floor sets it on two lines.
  static let doubleRow: CGFloat = 34

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(verbatim: screen.linesTitle).font(.system(size: 13, weight: .semibold))
      Text(verbatim: screen.linesCaption).font(.caption).foregroundStyle(.secondary)
        .lineLimit(1).truncationMode(.tail)
      HStack(alignment: .top, spacing: 0) {
        names
        ScrollViewReader { horizontal in
          ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 0) {
              ForEach(segments, id: \.self) { segment in
                switch segment {
                case .band(let band): bandColumn(band)
                case .month(let index): monthColumn(index).id(Column(index))
                }
              }
              column(YearCell.year, Text("Year"), nil, width: Self.year, weight: .semibold) {
                TimeWeekScreen.length($1, locale)
              }
              .id(Column(YearCell.year))
              budgetColumn.id(Column(YearCell.budget))
              // Beside Budget, never compared with it (`year-review.md` § 2).
              column(
                YearCell.average, Text("Avg / week"), screen.averageSince, width: Self.average,
                weight: .regular
              ) { screen.perWeek($1) }
              .id(Column(YearCell.average))
              if let quarter = screen.quarterHeader {
                column(
                  YearCell.quarter, Text("Avg / week"), quarter, width: Self.average,
                  weight: .regular
                ) { columns, _ in screen.quarterPerWeek(columns) }
                .id(Column(YearCell.quarter))
              }
            }
            .monospacedDigit()
          }
          // The chosen cell stays in view while the table scrolls sideways (A5).
          .onChange(of: chosen) { _, cell in
            if let cell { horizontal.scrollTo(Column(cell.column)) }
          }
        }
      }
      notes
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Tokens.card, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.cardBorder))
    .focusable()
    .focused($focused)
    .focusEffectDisabled()
    // The arrows work as soon as Year shows, with no click, as on Time (PR #104 round 1).
    .onAppear { focused = true }
    // ↑↓←→ move the chosen cell, as Time § Week; ⌘← ⌘→ stay the year stepper's.
    .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow]) { press in
      guard !press.modifiers.contains(.command) else { return .ignored }
      switch press.key {
      case .upArrow: chosen = screen.moved(chosen, rows: -1)
      case .downArrow: chosen = screen.moved(chosen, rows: 1)
      case .leftArrow: chosen = screen.moved(chosen, columns: -1)
      default: chosen = screen.moved(chosen, columns: 1)
      }
      return .handled
    }
    // Esc gives the inspector back to the year note and its artifacts (U-7); with nothing
    // chosen it goes on to the window.
    .onKeyPress(.escape) {
      guard chosen != nil else { return .ignored }
      chosen = nil
      return .handled
    }
  }

  /// A click; on the chosen cell it chooses nothing again (U-7).
  private func choose(_ cell: YearCell) {
    chosen = YearReviewScreen.toggled(chosen, by: cell)
    focused = true
  }

  /// The chosen cell: the accent outline on the selection fill (`year-review.md` § 2, Keyboard).
  private func mark(_ kind: TimeWeek.Row.Kind, _ column: Int) -> some View {
    let isChosen = chosen == YearCell(row: kind, column: column)
    return RoundedRectangle(cornerRadius: 3)
      .fill(isChosen ? Tokens.selection : .clear)
      .overlay(
        RoundedRectangle(cornerRadius: 3)
          .strokeBorder(isChosen ? Color.accentColor : .clear, lineWidth: 1.5))
  }

  /// A column's scroll id, its own type so `scrollTo` never meets a row's `Int` id in the same
  /// scroll view (PR #104 round 1).
  private struct Column: Hashable {
    let index: Int
    init(_ index: Int) { self.index = index }
  }

  private enum Segment: Hashable {
    case band(YearReviewScreen.Band)
    case month(Int)
  }

  /// Bands, then the months after them, by column index (0 is January).
  private var segments: [Segment] {
    var segments: [Segment] = []
    var index = 0
    while index < screen.hours.columns.count {
      if let band = screen.bands.first(where: { $0.months.lowerBound == index + 1 }) {
        segments.append(.band(band))
        index = band.months.upperBound
      } else {
        segments.append(.month(index))
        index += 1
      }
    }
    return segments
  }

  private var names: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("Line").font(.caption).foregroundStyle(.secondary)
        .frame(width: Self.line, height: Self.header, alignment: .bottomLeading)
      ForEach(screen.table) { row in
        Group {
          switch row.kind {
          case .header(let name): Text(verbatim: name).font(.caption.weight(.semibold))
          case .data(let data): name(data.kind)
          case .total(let name, _): Text(verbatim: name).fontWeight(.medium)
          }
        }
        .lineLimit(1)
        .truncationMode(.tail)
        .frame(width: Self.line, height: height(row), alignment: .leading)
        .id(rowID(row))
      }
    }
  }

  /// A data row by what it counts, so a chosen cell scrolls its row into view.
  private func rowID(_ row: YearReviewScreen.TableRow) -> AnyHashable {
    if case .data(let data) = row.kind { AnyHashable(data.kind) } else { AnyHashable(row.id) }
  }

  /// A paused line in `paused` text with its emoji at 50 % (`year-review.md` § 2).
  @ViewBuilder private func name(_ kind: TimeWeek.Row.Kind) -> some View {
    if case .line(let line) = kind, YearReviewScreen.isPaused(kind) {
      HStack(spacing: 4) {
        if let emoji = line.emoji { Text(verbatim: emoji).opacity(0.5) }
        Text(verbatim: line.name)
      }
      .foregroundStyle(Tokens.paused)
    } else {
      Text(verbatim: TimeWeekScreen.name(kind, locale))
    }
  }

  /// One column, one label, over the band's months and rows: never `0`, never empty cells.
  private func bandColumn(_ band: YearReviewScreen.Band) -> some View {
    VStack(spacing: 0) {
      Text(verbatim: screen.bandHeader(band)).font(.caption).foregroundStyle(.secondary)
        .lineLimit(1).minimumScaleFactor(0.75)
        .frame(width: Self.band, height: Self.header, alignment: .bottom)
      Text(verbatim: screen.bandText(band)).font(.caption).foregroundStyle(.tertiary)
        .lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.75)
        .frame(width: Self.band, height: screen.table.map(height).reduce(0, +))
        .background(Tokens.track)
    }
  }

  private func height(_ row: YearReviewScreen.TableRow) -> CGFloat {
    budget(row).count > 1 ? Self.doubleRow : Self.row
  }

  private func monthColumn(_ index: Int) -> some View {
    let running = screen.hours.states[index] == .running
    return VStack(spacing: 0) {
      VStack(spacing: 0) {
        Text(verbatim: YearReviewScreen.monthName(index + 1, short: true, locale))
        if running { Text("so far").font(.caption2) }
      }
      .font(.caption).foregroundStyle(.secondary)
      .frame(width: Self.month, height: Self.header, alignment: .bottomTrailing)
      ForEach(screen.table) { row in
        if case .data(let data) = row.kind, screen.selectableColumns.contains(index) {
          cell(row, at: index)
            .padding(.trailing, 3)
            .frame(width: Self.month, height: height(row), alignment: .trailing)
            .background(mark(data.kind, index))
            .contentShape(Rectangle())
            .onTapGesture { choose(YearCell(row: data.kind, column: index)) }
        } else {
          cell(row, at: index)
            .padding(.trailing, 3)
            .frame(width: Self.month, height: height(row), alignment: .trailing)
        }
      }
    }
    .background(running ? Tokens.track : .clear)
  }

  /// A column of row totals in words: Year, Avg / week (r1-design Q5), with an optional second
  /// header line (`from 4 May`).
  private func column(
    _ index: Int, _ header: Text, _ second: String?, width: CGFloat, weight: Font.Weight,
    _ text: @escaping ([Int?], Int?) -> String
  ) -> some View {
    VStack(spacing: 0) {
      VStack(alignment: .trailing, spacing: 0) {
        header
        if let second { Text(verbatim: second).font(.caption2) }
      }
      .font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
      .frame(width: width, height: Self.header, alignment: .bottomTrailing)
      ForEach(screen.table) { row in
        switch row.kind {
        case .header: Text(verbatim: "").frame(width: width, height: height(row))
        case .data(let data):
          Text(verbatim: text(data.columns, data.total))
            .lineLimit(1).minimumScaleFactor(0.75)
            .foregroundStyle(YearReviewScreen.isPaused(data.kind) ? Tokens.paused : .primary)
            .padding(.trailing, 3)
            .frame(width: width, height: height(row), alignment: .trailing)
            .background(mark(data.kind, index))
            .contentShape(Rectangle())
            .onTapGesture { choose(YearCell(row: data.kind, column: index)) }
        case .total(_, let total):
          Text(verbatim: text(total.columns, total.total))
            .lineLimit(1).minimumScaleFactor(0.75)
            .padding(.trailing, 3)
            .frame(width: width, height: height(row), alignment: .trailing)
        }
      }
    }
    .fontWeight(weight)
  }

  /// Only the owner's numbers from the budget note, a floor on its own line; nothing joins them
  /// to the hours.
  private var budgetColumn: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("Budget").font(.caption).foregroundStyle(.secondary)
        .frame(width: Self.budget, height: Self.header, alignment: .bottomLeading)
      ForEach(screen.table) { row in
        let parts = budget(row)
        VStack(alignment: .leading, spacing: 0) {
          ForEach(parts, id: \.self) { Text(verbatim: $0) }
        }
        .foregroundStyle(.secondary)
        .lineLimit(1).minimumScaleFactor(0.75)
        .help(Text(verbatim: parts.joined(separator: " · ")))
        .padding(.leading, 3)
        .frame(width: Self.budget, height: height(row), alignment: .leading)
        .background { if case .data(let data) = row.kind { mark(data.kind, YearCell.budget) } }
        .contentShape(Rectangle())
        .onTapGesture {
          if case .data(let data) = row.kind {
            choose(YearCell(row: data.kind, column: YearCell.budget))
          }
        }
      }
    }
    .padding(.leading, 12)
  }

  private func budget(_ row: YearReviewScreen.TableRow) -> [String] {
    guard case .data(let data) = row.kind, case .line(let line) = data.kind else { return [] }
    return TimeWeekScreen.budgetParts(line, locale)
  }

  /// `h:mm`, empty when zero (`design/screens/year-review.md` § 2).
  @ViewBuilder
  private func cell(_ row: YearReviewScreen.TableRow, at index: Int) -> some View {
    switch row.kind {
    case .header: Text(verbatim: "")
    case .data(let data):
      Text(verbatim: TimeWeekScreen.cell(data.columns[index]))
        .foregroundStyle(YearReviewScreen.isPaused(data.kind) ? Tokens.paused : .primary)
    case .total(_, let total):
      Text(verbatim: TimeWeekScreen.cell(total.columns[index])).fontWeight(.medium)
    }
  }

  private var notes: some View {
    VStack(alignment: .leading, spacing: 4) {
      if screen.unreadable { Text("Stored hours can't be read — totals may be short") }
      if let footnote = screen.footnote { Text(verbatim: footnote) }
    }
    .font(.caption)
    .foregroundStyle(.secondary)
  }
}

/// The inspector (340; `year-review.md` § Inspector): a month cell's sides and its workbook
/// items, Time's list; a Year, Budget or average cell its row's twelve months; nothing chosen,
/// the year note as MoonShine read it, no body (owner, 2026-12-16, Q2).
private struct YearInspector: View {
  let screen: YearReviewScreen
  let chosen: YearCell?
  @Environment(\.locale) private var locale

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        if let chosen, let row = screen.row(chosen) {
          Text(verbatim: screen.detailTitle(chosen)).font(.headline)
          if chosen.isMonth {
            month(row, chosen.column)
          } else {
            months(row)
          }
        } else {
          NoteReadView(
            note: screen.inspectorNote, fields: screen.inspectorFields,
            artifacts: screen.inspectorArtifacts, empty: screen.emptyText)
        }
        Text("↑↓←→ cell · esc year note · ⌘← ⌘→ year")
          .font(.caption)
          .foregroundStyle(.tertiary)
      }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  @ViewBuilder private func month(_ row: PeriodHours.Row, _ column: Int) -> some View {
    if let detail = screen.hours.detail(row.kind, column: column) {
      Text(verbatim: TimeWeekScreen.length(row.columns[column], locale))
        .font(.title3.weight(.semibold))
      ForEach(screen.sources(detail, column: column), id: \.self) { Text(verbatim: $0) }
        .foregroundStyle(.secondary)
      TimeItemsList(detail: detail)
    } else {
      Text("No hours in this cell.").foregroundStyle(.secondary)
    }
  }

  private func months(_ row: PeriodHours.Row) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(verbatim: TimeWeekScreen.length(row.total, locale)).font(.title3.weight(.semibold))
      ForEach(Array(screen.months(row).enumerated()), id: \.offset) { _, month in
        HStack {
          Text(verbatim: month.name)
          Spacer()
          Text(verbatim: month.value).monospacedDigit().foregroundStyle(.secondary)
        }
      }
    }
  }
}
