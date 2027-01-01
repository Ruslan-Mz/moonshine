import AppKit
import MoonShineCore
import SwiftUI
import Testing

@testable import MoonShineMac

/// § Whole in the window (`design/screens/horizons.md`; HZ-2): the page, hosted offscreen,
/// takes the candidate its window has room for, and the time a resize or a change of the
/// choice takes is printed. No bound on time is asserted (CLAUDE.md, "no tight wall-clock
/// bound"): the numbers go into the slice file.
@MainActor @Suite(.serialized) struct HorizonsFitTests {
  @MainActor final class Box {
    var choice: HorizonsFitChoice?
  }

  /// A borderless offscreen window holding the page.
  @MainActor struct Hosted {
    let window: NSWindow
    let view: NSHostingView<AnyView>
    let box: Box

    init(_ screen: HorizonsScreen, look: HorizonsLook = .none, size: CGSize) {
      box = Box()
      view = NSHostingView(rootView: Self.root(screen, look: look, box: box))
      window = NSWindow(
        contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless],
        backing: .buffered, defer: false)
      window.contentView = view
      view.layoutSubtreeIfNeeded()
    }

    static func root(_ screen: HorizonsScreen, look: HorizonsLook, box: Box) -> AnyView {
      AnyView(
        HorizonsCanvas(screen: screen, look: look)
          .onPreferenceChange(HorizonsFitKey.self) { value in
            MainActor.assumeIsolated { box.choice = value }
          })
    }

    func resize(_ size: CGSize) {
      window.setContentSize(size)
      view.layoutSubtreeIfNeeded()
    }

    /// The candidate that stands, once SwiftUI has passed it up; a broken run waits 2 s.
    func choice() async -> HorizonsFitChoice? {
      for _ in 0..<40 where box.choice == nil {
        try? await Task.sleep(for: .milliseconds(50))
      }
      return box.choice
    }
  }

  static func stress() -> HorizonsScreen {
    let overview = HorizonsStress.overview
    return HorizonsScreen(
      overview, page: overview.horizons(of: HorizonsStress.quarter), locale: HorizonsWorld.en)
  }

  @Test func demoStandsWholeInATallWindow() async throws {
    let overview = try await demoOverview()
    let screen = HorizonsScreen(
      overview, page: overview.horizons(of: overview.defaultHorizonsQuarter),
      locale: HorizonsWorld.en)
    let hosted = Hosted(screen, size: CGSize(width: 1204, height: 1200))
    #expect(hosted.view.frame.size == CGSize(width: 1204, height: 1200))
    #expect(await hosted.choice() == .pair(0))
    // At the design's 1440 × 900 too (the pictures of PR #140).
    let window = Hosted(screen, size: CGSize(width: 1204, height: 816))
    #expect(await window.choice() == .pair(0))
  }

  /// The stress page has no pair with room at 1440 × 900: the ladder is pinned over the rows.
  @Test func theStressPagePinsItsLadder() async {
    let hosted = Hosted(Self.stress(), size: CGSize(width: 1204, height: 816))
    #expect(hosted.view.frame.size == CGSize(width: 1204, height: 816))
    let choice = await hosted.choice()
    guard case .pinned(_, let share) = choice else {
      Issue.record("the stress page at 1204 × 816 took \(String(describing: choice))")
      return
    }
    // Within two fifths: half is for a ladder that even at 14 takes more.
    #expect(share == 0.4)
  }

  /// The heights are measured again when the page, the width or Bold Text changes, never kept
  /// from before: the cache chooses as a new one would (PR #140 round 1).
  @Test func theCacheMeasuresAgainWhenThePageOrTheWidthChanges() async throws {
    let demo = try await demoOverview()
    let demoScreen = HorizonsScreen(
      demo, page: demo.horizons(of: demo.defaultHorizonsQuarter), locale: HorizonsWorld.en)
    let steps: [(HorizonsScreen, CGSize, Bool)] = [
      (demoScreen, CGSize(width: 1204, height: 816), false),
      (Self.stress(), CGSize(width: 1204, height: 816), false),
      (Self.stress(), CGSize(width: 864, height: 816), false),
      (Self.stress(), CGSize(width: 864, height: 300), false),
      (Self.stress(), CGSize(width: 864, height: 300), true),
      (demoScreen, CGSize(width: 864, height: 616), true),
    ]
    let cache = HorizonsHeightsCache()
    var choices: [String] = []
    for (screen, size, plain) in steps {
      let kept = cache.choice(screen, size: size, plain: plain)
      let fresh = HorizonsHeightsCache().choice(screen, size: size, plain: plain)
      #expect(kept == fresh, "\(size) \(plain)")
      choices.append("\(kept)")
    }
    // The steps change the choice, so a height kept too long would show.
    #expect(Set(choices).count >= 3, "\(choices)")
  }

  /// In a very low window even a ladder at 14 takes more than half: the whole page scrolls.
  @Test func aVeryLowWindowScrollsTheWholePage() async {
    let hosted = Hosted(Self.stress(), size: CGSize(width: 864, height: 300))
    #expect(await hosted.choice() == .scrolled)
  }

  /// The size choice reads measured heights: they are the page SwiftUI lays out, to within a
  /// tenth, for Demo and the stress page, wide and narrow, at three pairs.
  @Test func theMeasuredHeightsAreThePages() async throws {
    let demo = try await demoOverview()
    let demoScreen = HorizonsScreen(
      demo, page: demo.horizons(of: demo.defaultHorizonsQuarter), locale: HorizonsWorld.en)
    let cases: [(HorizonsScreen, CGFloat)] = [
      (demoScreen, 1204), (Self.stress(), 1204), (Self.stress(), 864),
    ]
    for (screen, width) in cases {
      let heights = HorizonsHeights(screen: screen, available: width, plain: false)
      for index in [0, 4, 7] {
        let pair = HorizonsSize.pairs[index]
        let ladder: CGFloat = heights.ladder(pair.highest, pair.rows)
        let below: CGFloat = heights.heads(pair.rows) + heights.rows(pair.rows)
        let estimate: CGFloat = ladder + HorizonsSize.ladderToRows.lowerBound + below
        let sheet = HorizonsSheet(
          screen: screen, highest: pair.highest,
          widths: HorizonsWidths(available: width, rows: pair.rows), rows: pair.rows, look: .none)
        let laidOut = NSHostingView(rootView: sheet.frame(width: width)).fittingSize.height
        #expect(
          abs(estimate - laidOut) <= laidOut / 10,
          "\(width) pair \(index): measured \(estimate) (ladder \(ladder)), laid out \(laidOut)")
      }
    }
  }

  /// One left edge: offered more room than it needs, the rows' grid is exactly its columns
  /// wide, so no column drifts off the phrases' edge or from under its head (found in the
  /// pictures of 2026-12-30: a spacer row spanning every column widened them all).
  @Test func theGridIsItsColumnsWide() {
    let screen = Self.stress()
    let cases: [(CGFloat, HorizonsRows)] = [(1204, .large), (1204, .small), (864, .small)]
    for (available, rows) in cases {
      let widths = HorizonsWidths(available: available, rows: rows)
      let grid = HorizonsGrid(screen: screen, widths: widths, rows: rows, look: .none)
      let size = NSHostingController(rootView: grid).sizeThatFits(
        in: CGSize(width: available, height: 10_000))
      let reason: CGFloat = widths.why.map { $0 + widths.gap } ?? 0
      let columns: CGFloat = widths.line + widths.gap + reason + widths.goals
      #expect(abs(size.width - columns) <= 1, "\(available) \(rows): \(size.width), \(columns)")
    }
  }

  /// The ladder ends at the right edge's margin: its phrases run no further (PR #140's pictures:
  /// the ink ended 4.5 pt from the window at 1100).
  @Test func theLadderEndsAtTheRightMargin() {
    let screen = Self.stress()
    let cases: [(CGFloat, HorizonsRows)] = [(864, .small), (1204, .large), (1684, .small)]
    for (available, rows) in cases {
      let widths = HorizonsWidths(available: available, rows: rows)
      let ladder = HorizonsLadder(screen: screen, highest: 22, widths: widths, look: .none)
      let size = NSHostingController(rootView: ladder).sizeThatFits(
        in: CGSize(width: available, height: 10_000))
      let column: CGFloat = available - 2 * widths.edge
      #expect(abs(size.width - column) <= 1, "\(available): \(size.width), \(column)")
    }
  }

  /// A phrase of two lines or more takes the narrowest width that keeps its number of lines, so
  /// its lines are even; a phrase of one line is left as it is (PR #140's pictures).
  @Test func aLongPhraseStandsInEvenLines() {
    let font = Font.system(size: 22, weight: .light)
    func fitted(_ view: some View, _ width: CGFloat) -> CGSize {
      NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: 10_000))
    }
    // Two and three lines at 760, the last one short; a phrase that fills its lines has nothing to
    // even (one of 240 came out at 742 for 741).
    for length in [110, 170] {
      let phrase = HorizonsStress.phrase(length, length: length)
      let text = Text(verbatim: phrase).font(font).fixedSize(horizontal: false, vertical: true)
      let ragged = fitted(text, 760)
      let even = fitted(HorizonsEvenLines { text }, 760)
      #expect(even.height == ragged.height, "\(length): \(even) for \(ragged)")
      #expect(even.width < ragged.width - 20, "\(length): \(even) for \(ragged)")
      // Within 4 pt of the narrowest: 5 less takes another line.
      #expect(fitted(text, even.width - 5).height > even.height, "\(length): \(even)")
    }
    let short = Text(verbatim: "A short one.").font(font)
    #expect(fitted(HorizonsEvenLines { short }, 760).height == fitted(short, 760).height)
  }

  /// Printed for the slice file: the median and the longest layout pass of a vertical drag, a
  /// horizontal drag and a run of changes of the choice, on the stress page.
  @Test func resizingAndChoosingAreTimed() async {
    let screen = Self.stress()
    let hosted = Hosted(screen, size: CGSize(width: 1204, height: 816))
    let clock = ContinuousClock()
    func timed(_ step: () -> Void) -> Double {
      let elapsed = clock.measure(step).components
      return Double(elapsed.seconds) * 1e3 + Double(elapsed.attoseconds) / 1e15
    }
    var vertical: [Double] = []
    for height in stride(from: CGFloat(600), through: 900, by: 10) {
      vertical.append(timed { hosted.resize(CGSize(width: 1204, height: height)) })
    }
    var horizontal: [Double] = []
    for width in stride(from: CGFloat(864), through: 1684, by: 40) {
      horizontal.append(timed { hosted.resize(CGSize(width: width, height: 816)) })
    }
    hosted.resize(CGSize(width: 1204, height: 816))
    let goal = screen.lines.compactMap(\.year).first?.item
    var choosing: [Double] = []
    for index in 0..<20 {
      let chosen = index.isMultiple(of: 2) ? goal : nil
      let look = HorizonsLook(
        chosen: chosen, lit: screen.lit(chosen), faint: 0.3, plain: false, choose: { _ in },
        open: { _ in })
      choosing.append(
        timed {
          hosted.view.rootView = Hosted.root(screen, look: look, box: hosted.box)
          hosted.view.layoutSubtreeIfNeeded()
        })
    }
    func summary(_ name: String, _ times: [Double]) -> String {
      let sorted = times.sorted()
      return String(
        format: "%@: %d passes, median %.2f ms, max %.2f ms", name, times.count,
        sorted[sorted.count / 2], sorted.last ?? 0)
    }
    print("HorizonsFit timing (Debug):", summary("vertical", vertical))
    print("HorizonsFit timing (Debug):", summary("horizontal", horizontal))
    print("HorizonsFit timing (Debug):", summary("choice", choosing))
    #expect(vertical.count == 31 && horizontal.count == 21 && choosing.count == 20)
  }
}
