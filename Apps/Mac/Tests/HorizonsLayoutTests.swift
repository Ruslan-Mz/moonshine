import AppKit
import Testing

@testable import MoonShineMac

/// `design/screens/horizons.md` § The ladder, § Whole in the window and § Widths: the tables are
/// the tests (HZ-2).
@Suite struct HorizonsLayoutTests {
  @Test func theEightPairsAreTriedInTheDesignsOrder() {
    #expect(
      HorizonsSize.pairs.map { "\($0.highest)·\($0.rows.size)/\($0.rows.pitch)" } == [
        "36.0·13.0/26.0", "32.0·13.0/26.0", "32.0·13.0/22.5", "28.0·13.0/22.5", "28.0·12.0/19.25",
        "25.0·12.0/19.25", "22.0·12.0/19.25", "19.0·12.0/19.25",
      ])
    #expect(HorizonsSize.pinnedLadders == [25, 22, 19, 16, 14])
  }

  /// `horizons.md:84`: seven under 28 and three under 32; the lowest 15, or 14 under 22 and less.
  @Test func thePhrasesShrinkByOneRatioToTheLowest() {
    #expect(HorizonsSize.phrases(count: 7, highest: 28) == [28, 25, 22.5, 20.5, 18.5, 16.5, 15])
    #expect(HorizonsSize.phrases(count: 3, highest: 32) == [32, 22, 15])
    #expect(HorizonsSize.phrases(count: 1, highest: 36) == [36])
    #expect(HorizonsSize.phrases(count: 0, highest: 28).isEmpty)
    #expect(HorizonsSize.phrases(count: 4, highest: 22).last == 14)
    #expect(HorizonsSize.phrases(count: 3, highest: 14) == [14, 14, 14])
    #expect(HorizonsSize.lowest(under: 28) == 15)
    #expect(HorizonsSize.lowest(under: 22) == 14)
    for count in 1...9 {
      for pair in HorizonsSize.pairs {
        let sizes = HorizonsSize.phrases(count: count, highest: pair.highest)
        #expect(sizes.count == count)
        // No phrase is larger than one that is farther away (§ Acceptance).
        #expect(zip(sizes, sizes.dropFirst()).allSatisfy { $0 >= $1 }, "\(count) \(pair)")
      }
    }
  }

  @Test func theFarRungsAreLightOnlyInLargeType() {
    #expect(HorizonsSize.isLight(highest: 28, far: true, plain: false))
    #expect(HorizonsSize.isLight(highest: 22, far: true, plain: false))
    #expect(!HorizonsSize.isLight(highest: 19, far: true, plain: false))
    #expect(!HorizonsSize.isLight(highest: 36, far: false, plain: false))
    // Bold Text or Increase Contrast: all regular.
    #expect(!HorizonsSize.isLight(highest: 36, far: true, plain: true))
  }

  @Test func theLineHeightsAndTheAirAreTheComponents() {
    #expect(HorizonsSize.lineHeight(24) == 24 * 1.26)
    #expect(HorizonsSize.lineHeight(20) == 20 * 1.32)
    #expect(HorizonsSize.air(under: 20) == 10...16)
    #expect(HorizonsSize.ladderToRows == 21...65)
    #expect(HorizonsSize.tierAir == 5)
    #expect(HorizonsSize.dateSize == 11.5)
    #expect(HorizonsSize.titleSize == 14)
  }

  /// § Widths at its five stops: the window less the design's sidebar of 236.
  @Test func theWidthsAreTheTableAtItsStops() {
    let stops: [(CGFloat, [CGFloat], CGFloat?)] = [
      (864, [24, 18, 148, 341, 291], nil), (1204, [40, 22, 197, 300, 256], 305),
      (1276, [42, 23, 197, 335, 286], 305), (1492, [50, 27, 197, 410, 350], 305),
      (1684, [56, 30, 197, 410, 350], 305), (2400, [56, 30, 197, 410, 350], 305),
    ]
    for (available, values, why) in stops {
      let widths = HorizonsWidths(available: available, rows: .small)
      let found = [widths.edge, widths.gap, widths.line, widths.year, widths.quarter]
      #expect(zip(found, values).allSatisfy { abs($0 - $1) <= 0.5 }, "\(available): \(found)")
      #expect(widths.why == why, "\(available)")
    }
  }

  /// In 13 pt the first two columns are 213 and 330; the goal columns give them the room.
  @Test func inThirteenPointTheLineAndTheReasonAreWider() {
    let large = HorizonsWidths(available: 1204, rows: .large)
    #expect(large.line == 213)
    #expect(large.why == 330)
    #expect(abs(large.year + large.quarter - 515) <= 1)
    let narrow = HorizonsWidths(available: 864, rows: .medium)
    #expect(narrow.line == 164)
    #expect(narrow.why == nil)
  }

  @Test func theReasonsHaveAColumnFrom1180() {
    #expect(HorizonsWidths(available: 1179, rows: .small).why == nil)
    #expect(HorizonsWidths(available: 1180, rows: .small).why == 305)
    #expect(HorizonsWidths.reasonsFrom == 1180)
  }

  /// One left edge: the phrases begin where the reasons do, and below 1180 where the year column
  /// does, on which a reason across the goal columns stands.
  @Test func thePhrasesAndTheReasonsShareOneEdge() {
    for available in stride(from: CGFloat(600), through: 2000, by: 8) {
      for rows in [HorizonsRows.small, .medium, .large] {
        let widths = HorizonsWidths(available: available, rows: rows)
        #expect(widths.phraseEdge == widths.edge + widths.line + widths.gap)
        #expect(widths.goals == widths.year + widths.gap + widths.quarter)
        let reason: CGFloat = widths.why.map { $0 + widths.gap } ?? 0
        let used: CGFloat = 2 * widths.edge + widths.line + widths.gap + reason + widths.goals
        #expect(used <= available + 0.01, "\(available) \(rows)")
      }
    }
  }

  /// Between the stops the columns grow evenly: never narrower at a wider window, apart from the
  /// goal columns where the reason column appears.
  @Test func theColumnsGrowWithTheWindow() {
    var last = HorizonsWidths(available: 864, rows: .small)
    for available in stride(from: CGFloat(868), through: 1700, by: 4) {
      let widths = HorizonsWidths(available: available, rows: .small)
      #expect(widths.edge >= last.edge && widths.gap >= last.gap && widths.line >= last.line)
      if (widths.why == nil) == (last.why == nil) {
        #expect(widths.year >= last.year && widths.quarter >= last.quarter, "\(available)")
      }
      last = widths
    }
  }

  /// § Whole in the window's rule on invented heights: a ladder of ten times its highest phrase,
  /// rows of twenty times their pitch, heads of 20 and the air of 21 between them.
  @Test func theSizeIsChosenFromTheHeights() {
    func choose(_ height: CGFloat) -> HorizonsFitChoice {
      HorizonsSize.choose(
        height: height, heads: { _ in 20 }, ladder: { highest, _ in highest * 10 },
        rows: { $0.pitch * 20 })
    }
    // The pairs' pages: 921, 881, 811, 771, 706, 676, 646, 616.
    #expect(choose(1000) == .pair(0))
    #expect(choose(921) == .pair(0))
    #expect(choose(920) == .pair(1))
    #expect(choose(880) == .pair(2))
    #expect(choose(771) == .pair(3))
    #expect(choose(706) == .pair(4))
    #expect(choose(616) == .pair(7))
    // The pinned ladder alone, without the air and the heads (PR #140 round 1): 250, 220, 190,
    // 160 and 140 against two fifths of the height, and 140 against half.
    #expect(choose(615) == .pinned(22, share: 0.4))
    #expect(choose(503) == .pinned(19, share: 0.4))
    #expect(choose(450) == .pinned(16, share: 0.4))
    #expect(choose(350) == .pinned(14, share: 0.4))
    #expect(choose(349) == .pinned(14, share: 0.5))
    #expect(choose(280) == .pinned(14, share: 0.5))
    #expect(choose(279) == .scrolled)
  }

  /// A phrase runs to the right edge's margin and no further (PR #140's pictures: at 1100 its ink
  /// ended 4.5 pt from the window).
  @Test func thePhrasesStopAtTheRightMargin() {
    for available in stride(from: CGFloat(600), through: 2000, by: 8) {
      for rows in [HorizonsRows.small, .medium, .large] {
        let widths = HorizonsWidths(available: available, rows: rows)
        let ends: CGFloat = widths.phraseEdge + widths.phrase + widths.edge
        #expect(abs(ends - available) <= 0.01, "\(available) \(rows): \(ends)")
      }
    }
  }

  /// From the heads' line to the first row's line, the rows' own pitch and 8 more, as the
  /// artboards' 27 over 19; between two tiers 5 more than between two rows, in all (PR #140's
  /// pictures: 20 over 25, and 14 more).
  @Test func theHeadsAndTheTiersHaveTheirAir() {
    let head = NSFont.systemFont(ofSize: HorizonsSize.dateSize, weight: .medium)
    for rows in [HorizonsRows.small, .medium, .large] {
      let row = NSFont.systemFont(ofSize: rows.size)
      let pitch: CGFloat = row.ascender - row.descender + row.leading + rows.rowGap
      let under: CGFloat = -head.descender + HorizonsHeights.underHeads(rows) + row.ascender
      #expect(abs(under - (pitch + 8)) <= 0.01, "\(rows): \(under) under \(pitch)")
      #expect(rows.top(first: true, tierAbove: false) == 0)
      #expect(rows.top(first: false, tierAbove: false) == rows.rowGap)
      #expect(rows.top(first: false, tierAbove: true) == rows.rowGap + 5)
    }
  }

  /// `design/tokens.json`'s greys, light and dark, stand at least 4.5 : 1 on its window ground;
  /// with Increase Contrast `tertiary` takes `secondary`'s value (PR #140's pictures: the
  /// system's came out at 1.9 : 1 and 2.3 : 1).
  @MainActor @Test func theGreysAreTheTokensAndReadOnTheWindow() throws {
    func resolved(_ color: NSColor, _ name: NSAppearance.Name) throws -> NSColor {
      let appearance = try #require(NSAppearance(named: name))
      var value: NSColor?
      appearance.performAsCurrentDrawingAppearance { value = color.usingColorSpace(.sRGB) }
      return try #require(value)
    }
    func hex(_ color: NSColor) -> Int {
      let parts = [color.redComponent, color.greenComponent, color.blueComponent]
      return parts.reduce(0) { $0 << 8 | Int(($1 * 255).rounded()) }
    }
    func luminance(_ color: NSColor) -> CGFloat {
      func linear(_ value: CGFloat) -> CGFloat {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
      }
      let red: CGFloat = 0.2126 * linear(color.redComponent)
      let green: CGFloat = 0.7152 * linear(color.greenComponent)
      return red + green + 0.0722 * linear(color.blueComponent)
    }
    // The window: #FFFFFF and #1E1E21.
    let cases: [(NSAppearance.Name, NSColor, [Int])] = [
      (.aqua, NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1), [0x5F5F67, 0x74747C]),
      (
        .darkAqua, NSColor(srgbRed: 30 / 255, green: 30 / 255, blue: 33 / 255, alpha: 1),
        [0xA6A6AD, 0x8D8D95]
      ),
    ]
    for (name, ground, values) in cases {
      let greys = try [Tokens.secondaryColor, Tokens.tertiaryColor].map { try resolved($0, name) }
      #expect(greys.map(hex) == values, "\(name.rawValue)")
      for grey in greys {
        let (ink, paper) = (luminance(grey), luminance(ground))
        let ratio: CGFloat = (max(ink, paper) + 0.05) / (min(ink, paper) + 0.05)
        #expect(grey.alphaComponent == 1 && ratio >= 4.5, "\(name.rawValue): \(ratio)")
      }
    }
    // Increase Contrast: an appearance made by its name did not resolve as Increase Contrast in a
    // test (2026-12-31), so the values for the appearance the system matches are checked.
    let increased: [(NSAppearance.Name, Int)] = [
      (.accessibilityHighContrastAqua, 0x5F5F67), (.accessibilityHighContrastDarkAqua, 0xA6A6AD),
    ]
    for (name, secondary) in increased {
      #expect(Tokens.secondaryValue(in: name) == secondary, "\(name.rawValue)")
      #expect(Tokens.tertiaryValue(in: name) == secondary, "\(name.rawValue)")
    }
    #expect(Tokens.tertiaryValue(in: .aqua) == 0x74747C)
    #expect(Tokens.tertiaryValue(in: nil) == 0x74747C)
  }

  @Test func theNarrowestPageKeepsItsGoalColumns() {
    #expect(HorizonsWidths.minimumAvailable == 600)
    let narrowest = HorizonsWidths(available: 600, rows: .small)
    #expect(narrowest.edge == 24 && narrowest.line == 148)
    #expect(narrowest.year >= 190 && narrowest.quarter >= 160)
    let below = HorizonsWidths(available: 300, rows: .small)
    #expect(below.year >= 0 && below.quarter >= 0)
  }
}
