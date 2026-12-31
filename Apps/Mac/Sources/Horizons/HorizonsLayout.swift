import AppKit
import SwiftUI

/// The rows' type: its size and the pitch from line to line (`design/screens/horizons.md` § Whole
/// in the window).
struct HorizonsRows: Hashable {
  let size: CGFloat
  let pitch: CGFloat

  static let large = HorizonsRows(size: 13, pitch: 26)
  static let medium = HorizonsRows(size: 13, pitch: 22.5)
  static let small = HorizonsRows(size: 12, pitch: 19.25)

  /// 13 pt: the line and the reason columns are wider (§ Widths).
  var isLarge: Bool { size > 12 }
  /// Inside a cell that breaks: a line of about 1.29 times the size, as the artboards' 15.5.
  var lineSpacing: CGFloat { size * 0.09 }
  /// Between two rows: what the pitch leaves after one line.
  var rowGap: CGFloat { max(0, pitch - size * 1.29) }

  /// Over a row: the gap under the row above, and over a tier's first row 5 pt more in all
  /// (`components.md` § HorizonRow).
  func top(first: Bool, tierAbove: Bool) -> CGFloat {
    (first ? 0 : rowGap) + (tierAbove ? HorizonsSize.tierAir : 0)
  }
}

/// One of § Whole in the window's eight pairs: the highest phrase over the rows.
struct HorizonsSizePair: Hashable {
  let highest: CGFloat
  let rows: HorizonsRows
}

/// The sizes of the ladder (`horizons.md` § The ladder, § Whole in the window; `components.md` §
/// HorizonRung). Pure, so its tables are its tests.
enum HorizonsSize {
  /// Tried in this order; the ladder stays at 28 before the rows get their 13 pt.
  static let pairs: [HorizonsSizePair] = [
    HorizonsSizePair(highest: 36, rows: .large), HorizonsSizePair(highest: 32, rows: .large),
    HorizonsSizePair(highest: 32, rows: .medium), HorizonsSizePair(highest: 28, rows: .medium),
    HorizonsSizePair(highest: 28, rows: .small), HorizonsSizePair(highest: 25, rows: .small),
    HorizonsSizePair(highest: 22, rows: .small), HorizonsSizePair(highest: 19, rows: .small),
  ]

  /// When no pair has room: the ladder pinned at the first of these that takes at most two
  /// fifths of the height, the rows scrolling under it in 12 pt.
  static let pinnedLadders: [CGFloat] = [25, 22, 19, 16, 14]

  /// The lowest phrase: 15, or 14 under a highest of 22 and less.
  static func lowest(under highest: CGFloat) -> CGFloat { highest <= 22 ? 14 : 15 }

  /// The phrases' sizes from the highest down, each larger than the one under it by one ratio,
  /// to half a point; the lowest exactly.
  static func phrases(count: Int, highest: CGFloat) -> [CGFloat] {
    guard count > 1 else { return count == 1 ? [highest] : [] }
    let lowest: CGFloat = min(Self.lowest(under: highest), highest)
    let ratio: CGFloat = pow(lowest / highest, 1 / CGFloat(count - 1))
    var sizes: [CGFloat] = []
    for index in 0..<(count - 1) {
      // To half a point; written in steps, which the oldest supported compiler checks in time.
      let size: CGFloat = highest * pow(ratio, CGFloat(index))
      let halves: CGFloat = (size * 2).rounded()
      sizes.append(halves / 2)
    }
    sizes.append(lowest)
    return sizes
  }

  /// Light for a far rung under a highest of 22 or more; regular for the year and the quarter,
  /// for every rung at 19 and less, and for all with Bold Text or Increase Contrast (`plain`).
  static func isLight(highest: CGFloat, far: Bool, plain: Bool) -> Bool {
    far && !plain && highest >= 22
  }

  /// The line height of a phrase: 1.26 from 24 up, 1.32 below.
  static func lineHeight(_ size: CGFloat) -> CGFloat { size * (size >= 24 ? 1.26 : 1.32) }

  /// The air under a phrase of `upper`: half of it at least, eight tenths when there is room.
  static func air(under upper: CGFloat) -> ClosedRange<CGFloat> { upper / 2...upper * 4 / 5 }

  /// Between the ladder and the rows.
  static let ladderToRows: ClosedRange<CGFloat> = 21...65
  /// A rung's name, and the rows' two heads.
  static let dateSize: CGFloat = 11.5
  /// A note's title where it has no phrase.
  static let titleSize: CGFloat = 14
  /// More air between two tiers of lines (`components.md` § HorizonRow: up to 5 pt).
  static let tierAir: CGFloat = 5
}

/// The columns right of the sidebar (`horizons.md` § Widths). The stops are the table's window
/// widths less the design's sidebar of 236; between them the edge, the gap and the line column
/// move linearly, and the two goal columns take the rest in the ratio of their caps, 410 : 350,
/// never wider. The phrases and the reasons share one left edge, `phraseEdge`.
struct HorizonsWidths: Equatable {
  let edge: CGFloat
  let gap: CGFloat
  let line: CGFloat
  /// Nil below 1180 pt: then a line with no goal shows its reason across the goal columns.
  let why: CGFloat?
  let year: CGFloat
  let quarter: CGFloat
  /// From `phraseEdge` to the right edge's margin.
  let phrase: CGFloat

  /// The narrowest page; the window keeps at least this right of the sidebar.
  static let minimumAvailable: CGFloat = 600
  /// From this width every line has room for its reason.
  static let reasonsFrom: CGFloat = 1180

  /// The table's stops, right of the sidebar, in 12 pt.
  private static let stops: [(at: CGFloat, edge: CGFloat, gap: CGFloat, line: CGFloat)] = [
    (864, 24, 18, 148), (1204, 40, 22, 197), (1276, 42, 23, 197), (1492, 50, 27, 197),
    (1684, 56, 30, 197),
  ]
  private static let reason: CGFloat = 305
  /// The goal columns grow no wider, so a step stays near its goal.
  private static let yearCap: CGFloat = 410
  private static let quarterCap: CGFloat = 350

  init(available: CGFloat, rows: HorizonsRows) {
    let stops = Self.stops
    let at = min(max(available, stops[0].at), stops[stops.count - 1].at)
    let upper = stops.firstIndex { $0.at >= at } ?? stops.count - 1
    let lower = stops[max(upper - 1, 0)]
    let higher = stops[upper]
    let share = higher.at > lower.at ? (at - lower.at) / (higher.at - lower.at) : 0
    func mix(_ from: CGFloat, _ to: CGFloat) -> CGFloat { from + (to - from) * share }
    edge = mix(lower.edge, higher.edge)
    gap = mix(lower.gap, higher.gap)
    // In 13 pt the first two columns are 213 and 330 at the 197 and 305 of 12 pt.
    line = mix(lower.line, higher.line) + (rows.isLarge ? 16 : 0)
    why = available >= Self.reasonsFrom ? Self.reason + (rows.isLarge ? 25 : 0) : nil
    let gaps: CGFloat = gap * (why == nil ? 2 : 3)
    let used: CGFloat = 2 * edge + line + gaps + (why ?? 0)
    let rest: CGFloat = max(0, available - used)
    let caps: CGFloat = Self.yearCap + Self.quarterCap
    year = min(Self.yearCap, rest * Self.yearCap / caps)
    quarter = min(Self.quarterCap, rest * Self.quarterCap / caps)
    phrase = max(0, available - (edge + line + gap) - edge)
  }

  /// Where the phrases, the reasons and a reason across the goal columns begin.
  var phraseEdge: CGFloat { edge + line + gap }

  /// The goal columns side by side, with the gap between them: a reason across them.
  var goals: CGFloat { year + gap + quarter }
}

/// Which of the size choice's children stands (§ Whole in the window), for the tests.
enum HorizonsFitChoice: Equatable {
  case pair(Int)
  case pinned(CGFloat, share: CGFloat)
  case scrolled
}

struct HorizonsFitKey: PreferenceKey {
  static let defaultValue: HorizonsFitChoice? = nil

  static func reduce(value: inout HorizonsFitChoice?, nextValue: () -> HorizonsFitChoice?) {
    value = nextValue() ?? value
  }
}

extension HorizonsSize {
  /// § Whole in the window from measured heights: the first pair whose page has room; else the
  /// ladder pinned over the rows at the largest size whose top (ladder, air, heads) takes at
  /// most two fifths of the height; at 14 at most half; else the whole page scrolls. `ladder`
  /// is the ladder's height at a highest phrase over rows of a type, its top margin included;
  /// `rows` the rows' height under their heads, their bottom margin included.
  static func choose(
    height: CGFloat, heads: (HorizonsRows) -> CGFloat, ladder: (CGFloat, HorizonsRows) -> CGFloat,
    rows: (HorizonsRows) -> CGFloat
  ) -> HorizonsFitChoice {
    let air = ladderToRows.lowerBound
    for (index, pair) in pairs.enumerated() {
      let below: CGFloat = air + heads(pair.rows) + rows(pair.rows)
      if ladder(pair.highest, pair.rows) + below <= height { return .pair(index) }
    }
    let top: CGFloat = air + heads(.small)
    for size in pinnedLadders where ladder(size, .small) + top <= height * 2 / 5 {
      return .pinned(size, share: 0.4)
    }
    return ladder(14, .small) + top <= height / 2 ? .pinned(14, share: 0.5) : .scrolled
  }

  /// What a phrase's line height adds to the font's own line.
  static func phraseSpacing(_ size: CGFloat) -> CGFloat { max(0, lineHeight(size) - size * 1.2) }
}

/// A phrase of two lines or more in even lines (PR #140's pictures): the narrowest width, to 4 pt,
/// that keeps its number of lines, by SwiftUI's own measuring. Only the candidate that stands
/// builds it.
struct HorizonsEvenLines: Layout {
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let text = subviews.first, let width = proposal.width, width.isFinite else {
      return subviews.first?.sizeThatFits(proposal) ?? .zero
    }
    func height(_ width: CGFloat) -> CGFloat {
      text.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
    }
    let lines = height(width)
    let isLong = lines > height(.infinity)
    var (narrow, wide) = (width / 2, width)
    while isLong, wide - narrow > 4 {
      let middle = (narrow + wide) / 2
      if height(middle) > lines { narrow = middle } else { wide = middle }
    }
    return CGSize(width: wide, height: lines)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
  }
}

/// The page's heights as it sets its text, measured with the system font once for a width: what
/// the size choice needs. `ViewThatFits` over the candidates was measured too slow (HZ-2's
/// slice file), so the page builds only the candidate that stands.
struct HorizonsHeights {
  let screen: HorizonsScreen
  let available: CGFloat
  /// Bold Text or Increase Contrast: every phrase regular.
  let plain: Bool

  /// The two dates over the goal columns, and their air.
  func heads(_ rows: HorizonsRows) -> CGFloat {
    Self.height("", size: HorizonsSize.dateSize, weight: .medium) + Self.underHeads(rows)
  }

  /// Under the heads: from their line to the first row's, the rows' own pitch and 8 more, as the
  /// artboards' 27 over 19 (PR #140's pictures).
  static func underHeads(_ rows: HorizonsRows) -> CGFloat {
    let head = NSFont.systemFont(ofSize: HorizonsSize.dateSize, weight: .medium)
    let row = NSFont.systemFont(ofSize: rows.size)
    let pitch: CGFloat = row.ascender - row.descender + row.leading + rows.rowGap
    return pitch + 8 + head.descender - row.ascender
  }

  /// The ladder at `highest` over rows of `rows`, with its top margin; the air at its least.
  func ladder(_ highest: CGFloat, _ rows: HorizonsRows) -> CGFloat {
    let widths = HorizonsWidths(available: available, rows: rows)
    let phraseWidth = widths.phrase
    guard !screen.rungs.isEmpty else {
      let line = String(HorizonsScreen.emptyText(locale: screen.locale).characters)
      return HorizonsSheet.top
        + Self.height(line, size: HorizonsSize.titleSize, weight: .regular, width: phraseWidth)
    }
    let sizes = HorizonsSize.phrases(count: screen.rungs.count, highest: highest)
    var total = HorizonsSheet.top
    for (index, rung) in screen.rungs.enumerated() {
      let size = rung.hasPhrase ? sizes[index] : HorizonsSize.titleSize
      let light =
        rung.hasPhrase && HorizonsSize.isLight(highest: highest, far: rung.isFar, plain: plain)
      let phrase = Self.height(
        rung.phrase, size: size, weight: light ? .light : .regular, width: phraseWidth,
        spacing: HorizonsSize.phraseSpacing(size))
      let name = Self.height(
        rung.name + (rung.words.map { "\u{2002}\($0)" } ?? ""), size: HorizonsSize.dateSize,
        weight: .medium, width: widths.line, limit: 2)
      if index > 0 { total += HorizonsSize.air(under: sizes[index - 1]).lowerBound }
      total += max(phrase, name)
    }
    return total
  }

  /// The rows under their heads, with the bottom margin.
  func rows(_ rows: HorizonsRows) -> CGFloat {
    let widths = HorizonsWidths(available: available, rows: rows)
    let goalColumns = (screen.page.hasYear ? 1 : 0) + (screen.page.hasQuarter ? 1 : 0)
    func text(_ value: String?, _ width: CGFloat, _ limit: Int) -> CGFloat {
      Self.height(
        value ?? "", size: rows.size, weight: .regular, width: width, spacing: rows.lineSpacing,
        limit: limit)
    }
    var total = HorizonsSheet.bottom
    for (index, line) in screen.lines.enumerated() {
      total += rows.top(first: index == 0, tierAbove: line.tierAbove)
      // The name beside its emoji's 23 pt.
      var tallest = text(line.line?.name, widths.line - 23, 2)
      if let why = widths.why { tallest = max(tallest, text(line.line?.reason, why, 3)) }
      if widths.why == nil, !line.rowHasCells, line.line?.reason != nil, goalColumns > 0 {
        let across = goalColumns == 2 ? widths.goals : widths.year
        tallest = max(tallest, text(line.line?.reason, across, 3))
      } else {
        if screen.page.hasYear { tallest = max(tallest, text(line.year?.text, widths.year, 3)) }
        if screen.page.hasQuarter {
          tallest = max(tallest, text(line.quarter?.text, widths.quarter, 3))
        }
      }
      total += tallest
    }
    return total
  }

  /// A text's height in the system font at `width`, at most `limit` lines; one line when empty.
  static func height(
    _ text: String, size: CGFloat, weight: NSFont.Weight, width: CGFloat = .greatestFiniteMagnitude,
    spacing: CGFloat = 0, limit: Int? = nil
  ) -> CGFloat {
    let font = NSFont.systemFont(ofSize: size, weight: weight)
    let line = (font.ascender - font.descender + font.leading).rounded(.up)
    guard !text.isEmpty, width > 1 else { return line }
    let style = NSMutableParagraphStyle()
    style.lineSpacing = spacing
    let bounds = (text as NSString).boundingRect(
      with: CGSize(width: width, height: .greatestFiniteMagnitude),
      options: [.usesLineFragmentOrigin, .usesFontLeading],
      attributes: [.font: font, .paragraphStyle: style])
    let most = limit.map { CGFloat($0) * line + CGFloat($0 - 1) * spacing }
    return min(max(bounds.height.rounded(.up), line), most ?? .greatestFiniteMagnitude)
  }
}
