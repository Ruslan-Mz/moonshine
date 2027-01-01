import MoonShineCore
import SwiftUI

/// Horizons' state in one window, kept by `RootView` while the window is open and never stored
/// (`design/screens/horizons.md` § Following a thread): the shown quarter (nil: the default),
/// the chosen item and an open Line detail. A switch between Demo and Live resets it.
struct HorizonsWindowState: Equatable {
  var shown: ReviewPeriod?
  var chosen: HorizonsItem?
  var path: [LineID] = []
}

/// `‹ ›` and ⌘← ⌘→ (`horizons.md` § Which quarter): through the page's steps, the quarters with
/// a note and the running one. The review's `QuarterStepper` keeps its own bounds.
struct HorizonsStepper {
  let steps: [ReviewPeriod]
  let defaultQuarter: ReviewPeriod
  let shown: Binding<ReviewPeriod?>

  var current: ReviewPeriod { shown.wrappedValue ?? defaultQuarter }

  func canStep(by delta: Int) -> Bool { target(by: delta) != nil }

  func step(by delta: Int) {
    if let target = target(by: delta) { shown.wrappedValue = target }
  }

  func goToDefault() { shown.wrappedValue = nil }

  /// The step before or after the current quarter, which need not be a step itself.
  private func target(by delta: Int) -> ReviewPeriod? {
    if delta < 0 { return steps.last { $0 < current } }
    if delta > 0 { return steps.first { $0 > current } }
    return nil
  }
}

/// ⌘0 on Horizons, Line detail included: back to the page it opens on, with everything lit.
/// Equal for one window, so the menu is not rebuilt on every update, and only for one, so ⌘0
/// resets the window it is pressed in (PR #140 round 1), as `OpenAddTime` compares its model.
struct HorizonsHome: Equatable {
  let window: UUID
  let run: @MainActor () -> Void

  static func == (lhs: HorizonsHome, rhs: HorizonsHome) -> Bool { lhs.window == rhs.window }
}

extension FocusedValues {
  /// Set by the page only while it shows (no Line detail on top), so ⌘← ⌘→ step it there.
  @Entry var horizonsStepper: HorizonsStepper?
  /// Set by Horizons whatever it shows.
  @Entry var horizonsHome: HorizonsHome?
}

/// Horizons in the detail column: the page, and Line detail pushed from it (⌘[ comes back).
struct HorizonsDetail: View {
  let overview: Overview
  let workbook: LineDetailScreen.WorkbookSource
  @Binding var state: HorizonsWindowState
  @State private var window = UUID()

  var body: some View {
    NavigationStack(path: $state.path) {
      HorizonsView(overview: overview, state: $state)
        .navigationDestination(for: LineID.self) { id in
          LineDetailDestination(
            overview: overview, workbook: workbook, id: id, path: $state.path, back: .horizons)
        }
    }
    .focusedSceneValue(
      \.horizonsHome, HorizonsHome(window: window) { state = HorizonsWindowState() })
  }
}

/// What every part of the page needs to draw the choice: what is chosen, what stays lit and how
/// faint the rest is; and what a click and a double click do. The choice changes no size.
struct HorizonsLook {
  let chosen: HorizonsItem?
  let lit: Set<HorizonsItem>?
  /// 30 %, or 50 % with Increase Contrast (`design/tokens.md` § Stepping back).
  let faint: Double
  /// Bold Text or Increase Contrast: every phrase regular.
  let plain: Bool
  let choose: @MainActor (HorizonsItem) -> Void
  let open: @MainActor (HorizonsItem) -> Void

  static var none: HorizonsLook {
    HorizonsLook(chosen: nil, lit: nil, faint: 0.3, plain: false, choose: { _ in }, open: { _ in })
  }

  /// The rest's opacity while a thread is lit.
  static func faint(increased: Bool) -> Double { increased ? 0.5 : 0.3 }

  func opacity(_ item: HorizonsItem) -> Double { lit.map { $0.contains(item) ? 1 : faint } ?? 1 }
}

/// `design/screens/horizons.md`: a ladder of phrases over a row for each line. The page fits
/// itself to the window (§ Whole in the window); focus and keys sit outside the choice of size,
/// so a change of size keeps them.
struct HorizonsView: View {
  let overview: Overview
  @Binding var state: HorizonsWindowState
  @Environment(\.locale) private var locale
  @Environment(\.openTarget) private var openTarget
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.legibilityWeight) private var legibility
  @FocusState private var focused: Bool

  var body: some View {
    let defaultQuarter = overview.defaultHorizonsQuarter
    let page = overview.horizons(of: state.shown ?? defaultQuarter)
    let screen = HorizonsScreen(overview, page: page, locale: locale)
    let stepper = HorizonsStepper(
      steps: page.steps, defaultQuarter: defaultQuarter, shown: $state.shown)
    let chosen = screen.onPage(state.chosen)
    let moves = HorizonsMoves(screen)
    let increased = contrast == .increased
    let look = HorizonsLook(
      chosen: chosen, lit: screen.lit(chosen), faint: HorizonsLook.faint(increased: increased),
      plain: increased || legibility == .bold, choose: choose, open: { openItem($0, screen) })
    HorizonsCanvas(screen: screen, look: look)
      .frame(minWidth: HorizonsWidths.minimumAvailable)
      .contentShape(Rectangle())
      // A click on empty space lights everything again.
      .onTapGesture {
        state.chosen = nil
        focused = true
      }
      .focusable()
      .focused($focused)
      .focusEffectDisabled()
      .onAppear { focused = true }
      // The keys are the page's only while it shows, not under Line detail (PR #140 round 1).
      .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow]) { press in
        // ⌘← ⌘→ are the stepper's.
        guard state.path.isEmpty, !press.modifiers.contains(.command) else { return .ignored }
        let key: HorizonsMoves.Key =
          switch press.key {
          case .upArrow: .up
          case .downArrow: .down
          case .leftArrow: .left
          default: .right
          }
        if let next = moves.moved(from: chosen, key) { state.chosen = next }
        return .handled
      }
      // ⇥ and ⇧⇥ (the backtab character) between the ladder and the rows; past them, the system.
      .onKeyPress(keys: [.tab, KeyEquivalent("\u{19}")]) { press in
        let backward = press.key != .tab || press.modifiers.contains(.shift)
        guard state.path.isEmpty, let next = moves.tabbed(from: chosen, backward: backward)
        else { return .ignored }
        state.chosen = next
        return .handled
      }
      .onKeyPress(.escape) {
        guard state.path.isEmpty, chosen != nil else { return .ignored }
        state.chosen = nil
        return .handled
      }
      // Down only: a held ↵ opens once.
      .onKeyPress(keys: [.return], phases: .down) { press in
        // ⌘↵ is the menu's.
        guard state.path.isEmpty, !press.modifiers.contains(.command), let chosen else {
          return .ignored
        }
        openItem(chosen, screen)
        return .handled
      }
      .navigationTitle(Text("Horizons"))
      .navigationSubtitle(Text(verbatim: screen.subtitle))
      .toolbar {
        // Nothing between the arrows; the quarter's name is the title's, after them (U-13).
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
      }
      // Only while the page shows: with Line detail on top, its own values win.
      .focusedSceneValue(\.horizonsStepper, state.path.isEmpty ? stepper : nil)
      .focusedSceneValue(
        \.obsidianTarget,
        state.path.isEmpty ? ObsidianTarget(note: screen.note(of: chosen)) : nil)
  }

  /// A click chooses; a second click on the chosen one lights everything again.
  private func choose(_ item: HorizonsItem) {
    state.chosen = state.chosen == item ? nil : item
    focused = true
  }

  /// ↵ or a double click: a line's Line detail, a goal's or a phrase's note. The item stays
  /// chosen.
  private func openItem(_ item: HorizonsItem, _ screen: HorizonsScreen) {
    state.chosen = item
    if let line = screen.line(of: item) {
      // Once: Line detail does not stand on itself.
      if state.path.isEmpty { state.path.append(line) }
    } else if let note = screen.note(of: item) {
      openTarget(.note(note))
    }
  }
}

/// The page at its size: the candidate § Whole in the window takes, from the heights measured
/// once for the width and the page; only that one is built.
struct HorizonsCanvas: View {
  let screen: HorizonsScreen
  let look: HorizonsLook
  @State private var heights = HorizonsHeightsCache()

  var body: some View {
    GeometryReader { proxy in
      let choice = heights.choice(screen, size: proxy.size, plain: look.plain)
      HorizonsFit(screen: screen, choice: choice, size: proxy.size, look: look)
        .preference(key: HorizonsFitKey.self, value: choice)
    }
    .animation(.easeInOut(duration: 0.15), value: look.lit)
  }
}

/// The heights of one page at one width, kept until either changes: a taller or lower window,
/// and a change of the choice, measure nothing again.
@MainActor final class HorizonsHeightsCache {
  private struct Key: Hashable {
    let page: HorizonsPage
    let locale: String
    let width: CGFloat
    let plain: Bool
  }

  private var key: Key?
  private var ladders: [HorizonsSizePair: CGFloat] = [:]
  private var rows: [HorizonsRows: CGFloat] = [:]

  func choice(_ screen: HorizonsScreen, size: CGSize, plain: Bool) -> HorizonsFitChoice {
    let key = Key(
      page: screen.page, locale: screen.locale.identifier, width: size.width, plain: plain)
    let measure = HorizonsHeights(screen: screen, available: size.width, plain: plain)
    if key != self.key {
      self.key = key
      ladders = [:]
      rows = [:]
    }
    return HorizonsSize.choose(
      height: size.height, heads: measure.heads,
      ladder: { highest, type in
        let pair = HorizonsSizePair(highest: highest, rows: type)
        if let known = ladders[pair] { return known }
        let height = measure.ladder(highest, type)
        ladders[pair] = height
        return height
      },
      rows: { type in
        if let known = rows[type] { return known }
        let height = measure.rows(type)
        rows[type] = height
        return height
      })
  }
}

/// The candidate that stands. Each sits in a scroll view at least as high as the window, so its
/// air can grow and a measured height a little short scrolls rather than cuts; the chosen item
/// is kept in sight, and again when another candidate takes over (decision 7).
struct HorizonsFit: View {
  let screen: HorizonsScreen
  let choice: HorizonsFitChoice
  let size: CGSize
  let look: HorizonsLook

  var body: some View {
    let small = HorizonsWidths(available: size.width, rows: .small)
    switch choice {
    case .pair(let index):
      let pair = HorizonsSize.pairs[index]
      scrolling {
        HorizonsSheet(
          screen: screen, highest: pair.highest,
          widths: HorizonsWidths(available: size.width, rows: pair.rows), rows: pair.rows,
          look: look
        )
        .frame(minHeight: size.height, alignment: .top)
      }
    case .pinned(let highest, _):
      VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: 0) {
          HorizonsLadder(screen: screen, highest: highest, widths: small, look: look)
          Spacer(minLength: HorizonsSize.ladderToRows.lowerBound)
            .frame(maxHeight: HorizonsSize.ladderToRows.lowerBound)
          HorizonsHeads(screen: screen, widths: small, rows: .small)
        }
        .padding(.top, HorizonsSheet.top)
        .padding(.leading, small.edge)
        .frame(maxWidth: .infinity, alignment: .leading)
        scrolling {
          HorizonsGrid(screen: screen, widths: small, rows: .small, look: look)
            .padding(.leading, small.edge)
            .padding(.bottom, HorizonsSheet.bottom)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    case .scrolled:
      scrolling {
        HorizonsSheet(screen: screen, highest: 14, widths: small, rows: .small, look: look)
      }
    }
  }

  private func scrolling(@ViewBuilder _ content: () -> some View) -> some View {
    let built = content()
    return ScrollViewReader { proxy in
      ScrollView { built }
        .onAppear { reveal(proxy) }
        .onChange(of: look.chosen) { reveal(proxy) }
    }
  }

  private func reveal(_ proxy: ScrollViewProxy) {
    if let chosen = look.chosen { proxy.scrollTo(chosen) }
  }
}

/// The whole page: the ladder, its air, the heads and the rows; what is left stays at the foot.
struct HorizonsSheet: View {
  let screen: HorizonsScreen
  let highest: CGFloat
  let widths: HorizonsWidths
  let rows: HorizonsRows
  let look: HorizonsLook

  static let top: CGFloat = 24
  static let bottom: CGFloat = 12

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HorizonsLadder(screen: screen, highest: highest, widths: widths, look: look)
      Spacer(minLength: HorizonsSize.ladderToRows.lowerBound)
        .frame(maxHeight: HorizonsSize.ladderToRows.upperBound)
      HorizonsHeads(screen: screen, widths: widths, rows: rows)
      HorizonsGrid(screen: screen, widths: widths, rows: rows, look: look)
      Spacer(minLength: 0)
    }
    .padding(.top, Self.top)
    .padding(.bottom, Self.bottom)
    .padding(.leading, widths.edge)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// The rungs, farthest first; with none, the line that says where a phrase goes.
struct HorizonsLadder: View {
  let screen: HorizonsScreen
  let highest: CGFloat
  let widths: HorizonsWidths
  let look: HorizonsLook

  var body: some View {
    let sizes = HorizonsSize.phrases(count: screen.rungs.count, highest: highest)
    VStack(alignment: .leading, spacing: 0) {
      switch screen.empty {
      case .noHorizon:
        Text(HorizonsScreen.emptyText(locale: screen.locale))
          .font(.system(size: HorizonsSize.titleSize)).foregroundStyle(Tokens.secondary)
          .frame(width: widths.phrase, alignment: .leading)
          .padding(.leading, widths.line + widths.gap)
      case .vaultNotRead:
        Text(
          verbatim: TodayFormat.localized(
            "The vault was not read — the status bar says why", screen.locale)
        )
        .font(.system(size: HorizonsSize.titleSize)).foregroundStyle(Tokens.secondary)
        .frame(width: widths.phrase, alignment: .leading)
        .padding(.leading, widths.line + widths.gap)
      case nil:
        ForEach(Array(screen.rungs.enumerated()), id: \.element.id) { index, rung in
          if index > 0 {
            let air = HorizonsSize.air(under: sizes[index - 1])
            Spacer(minLength: air.lowerBound).frame(maxHeight: air.upperBound)
          }
          HorizonsRungView(
            rung: rung, size: sizes[index], highest: highest, widths: widths, look: look)
        }
      }
    }
    .accessibilityElement(children: .contain)
  }
}

struct HorizonsRungView: View {
  let rung: HorizonsScreen.Rung
  let size: CGFloat
  let highest: CGFloat
  let widths: HorizonsWidths
  let look: HorizonsLook

  var body: some View {
    let phraseSize = rung.hasPhrase ? size : HorizonsSize.titleSize
    let light =
      rung.hasPhrase && HorizonsSize.isLight(highest: highest, far: rung.isFar, plain: look.plain)
    HStack(alignment: .firstTextBaseline, spacing: widths.gap) {
      HorizonsDate(name: rung.name, words: rung.words)
        .frame(width: widths.line, alignment: .leading)
      HorizonsEvenLines {
        Text(verbatim: rung.phrase)
          .font(.system(size: phraseSize, weight: light ? .light : .regular))
          .foregroundStyle(
            rung.hasPhrase ? AnyShapeStyle(.primary) : AnyShapeStyle(Tokens.secondary)
          )
          .lineSpacing(HorizonsSize.phraseSpacing(phraseSize))
          .fixedSize(horizontal: false, vertical: true)
          .background { HorizonsTint(shown: look.chosen == rung.item) }
      }
      .frame(width: widths.phrase, alignment: .leading)
    }
    .id(rung.item)
    .contentShape(Rectangle())
    .onTapGesture { look.choose(rung.item) }
    .simultaneousGesture(TapGesture(count: 2).onEnded { look.open(rung.item) })
    .contextMenu {
      Button("Open Note") { look.open(rung.item) }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: rung.voiceOver))
    .accessibilityAddTraits(look.chosen == rung.item ? .isSelected : [])
    .accessibilityAction { look.choose(rung.item) }
  }
}

/// A rung's name, or a head: the date in `secondary` medium, then its words in `tertiary`.
struct HorizonsDate: View {
  let name: String
  let words: String?

  var body: some View {
    var text = Text(verbatim: name).fontWeight(.medium).foregroundStyle(Tokens.secondary)
    if let words {
      text = text + Text(verbatim: "\u{2002}\(words)").foregroundStyle(Tokens.tertiary)
    }
    return text.font(.system(size: HorizonsSize.dateSize)).lineLimit(2)
  }
}

/// The two dates over the goal columns, in the rows' columns.
struct HorizonsHeads: View {
  let screen: HorizonsScreen
  let widths: HorizonsWidths
  let rows: HorizonsRows

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: widths.gap) {
      Color.clear.frame(width: widths.line, height: 1)
      if let why = widths.why { Color.clear.frame(width: why, height: 1) }
      if let year = screen.yearHead {
        HorizonsDate(name: year, words: nil).frame(width: widths.year, alignment: .leading)
      }
      if let quarter = screen.quarterHead {
        HorizonsDate(name: quarter, words: nil).frame(width: widths.quarter, alignment: .leading)
      }
    }
    .padding(.bottom, HorizonsHeights.underHeads(rows))
    .accessibilityHidden(true)
  }
}

/// The rows: the line, why it exists, the year's goals, the quarter's; one `Grid`, so every
/// column has one left edge, the reasons' on the phrases' (`phraseEdge`).
struct HorizonsGrid: View {
  let screen: HorizonsScreen
  let widths: HorizonsWidths
  let rows: HorizonsRows
  let look: HorizonsLook

  private var goalColumns: Int { (screen.page.hasYear ? 1 : 0) + (screen.page.hasQuarter ? 1 : 0) }

  var body: some View {
    Grid(
      alignment: .leadingFirstTextBaseline, horizontalSpacing: widths.gap,
      verticalSpacing: rows.rowGap
    ) {
      ForEach(screen.lines) { line in
        // A tier's first row stands 5 lower, every cell of it, so none is shifted on the line.
        let air: CGFloat = line.tierAbove ? HorizonsSize.tierAir : 0
        GridRow {
          lineCell(line).padding(.top, air)
          if let why = widths.why {
            reason(line).frame(width: why, alignment: .leading).padding(.top, air)
          }
          if widths.why == nil, !line.rowHasCells, line.line?.reason != nil, goalColumns > 0 {
            // No reason column: a line with no goal shows its reason across the goal columns.
            reason(line)
              .frame(width: goalColumns == 2 ? widths.goals : widths.year, alignment: .leading)
              .padding(.top, air)
              .gridCellColumns(goalColumns)
          } else {
            if screen.page.hasYear { goal(line.year, width: widths.year).padding(.top, air) }
            if screen.page.hasQuarter {
              goal(line.quarter, width: widths.quarter).padding(.top, air)
            }
          }
        }
      }
    }
    .font(.system(size: rows.size))
    .lineSpacing(rows.lineSpacing)
  }

  @ViewBuilder private func lineCell(_ grid: HorizonsScreen.GridLine) -> some View {
    if let line = grid.line {
      HStack(alignment: .firstTextBaseline, spacing: 0) {
        Text(verbatim: line.emoji ?? "").frame(width: 23, alignment: .leading)
        Text(verbatim: line.name).lineLimit(2).fixedSize(horizontal: false, vertical: true)
          .background { HorizonsTint(shown: look.chosen == line.item) }
      }
      .frame(width: widths.line, alignment: .leading)
      .foregroundStyle(line.tone.style)
      .help(Text(verbatim: screen.nameHelp(line, reasonsHaveColumn: widths.why != nil)))
      .opacity(look.opacity(line.item))
      .id(line.item)
      .contentShape(Rectangle())
      .onTapGesture { look.choose(line.item) }
      .simultaneousGesture(TapGesture(count: 2).onEnded { look.open(line.item) })
      .contextMenu {
        Button("Open Line") { look.open(line.item) }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: line.voiceOver))
      .accessibilityAddTraits(look.chosen == line.item ? .isSelected : [])
      .accessibilityAction { look.choose(line.item) }
    } else {
      Text(verbatim: "").frame(width: widths.line, alignment: .leading)
    }
  }

  /// Why the line exists, `tertiary`, or `paused` with the line; read by VoiceOver with the name.
  private func reason(_ grid: HorizonsScreen.GridLine) -> some View {
    let line = grid.line
    return Text(verbatim: line?.reason ?? "")
      .lineLimit(3)
      .fixedSize(horizontal: false, vertical: true)
      .foregroundStyle(
        line?.tone == .paused ? HorizonsScreen.Tone.paused.style : AnyShapeStyle(Tokens.tertiary)
      )
      .help(Text(verbatim: line?.reason ?? ""))
      .opacity(line.map { look.opacity($0.item) } ?? 1)
      .accessibilityHidden(true)
  }

  @ViewBuilder private func goal(_ cell: HorizonsScreen.Cell?, width: CGFloat) -> some View {
    if let cell {
      Text(verbatim: cell.text)
        .lineLimit(3)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(cell.tone.style)
        .background { HorizonsTint(shown: look.chosen == cell.item) }
        .frame(width: width, alignment: .leading)
        .help(Text(verbatim: cell.help ?? cell.text))
        .opacity(look.opacity(cell.item))
        .id(cell.item)
        .contentShape(Rectangle())
        .onTapGesture { look.choose(cell.item) }
        .simultaneousGesture(TapGesture(count: 2).onEnded { look.open(cell.item) })
        .contextMenu {
          if cell.note != nil { Button("Open Note") { look.open(cell.item) } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: cell.voiceOver))
        .modifier(HorizonsCustomContent(custom: cell.custom))
        .accessibilityAddTraits(look.chosen == cell.item ? .isSelected : [])
        .accessibilityAction { look.choose(cell.item) }
    } else {
      Text(verbatim: "").frame(width: width, alignment: .leading)
    }
  }
}

/// A goal's `Steps`, a step's `For`, for VoiceOver; nothing when there are none.
struct HorizonsCustomContent: ViewModifier {
  let custom: HorizonsScreen.Custom?

  func body(content: Content) -> some View {
    if let custom {
      content.accessibilityCustomContent(
        Text(verbatim: custom.label), Text(verbatim: custom.value))
    } else {
      content
    }
  }
}

/// The chosen one: the `selection` tint 4 pt around its text, corner radius 3.
struct HorizonsTint: View {
  let shown: Bool

  var body: some View {
    if shown { RoundedRectangle(cornerRadius: 3).fill(Tokens.selection).padding(-4) }
  }
}

extension HorizonsScreen.Tone {
  var style: AnyShapeStyle {
    switch self {
    case .text: AnyShapeStyle(.primary)
    case .secondary: AnyShapeStyle(Tokens.secondary)
    case .tertiary: AnyShapeStyle(Tokens.tertiary)
    case .paused: AnyShapeStyle(Tokens.paused)
    }
  }
}
