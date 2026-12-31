import MoonShineCore

/// The arrows and ⇥ on Horizons (`design/screens/horizons.md` § Keys), over the page's grid of
/// items: three columns, the line, the year cell and the quarter cell, one grid row per pair; a
/// row's line in column 0 of each of its grid rows. An empty cell is passed over. Pure: it knows
/// the screen's items, not their places on the screen.
struct HorizonsMoves {
  enum Key {
    case up, down, left, right
  }

  /// The rungs from this quarter up to a lifetime.
  let rungs: [HorizonsItem]
  let grid: [[HorizonsItem?]]

  init(_ screen: HorizonsScreen) {
    rungs = screen.rungs.reversed().map(\.item)
    grid = screen.lines.map { [$0.rowLine.map { .line($0) }, $0.year?.item, $0.quarter?.item] }
  }

  /// The first line; on a page without one, its first item.
  private var first: HorizonsItem? {
    grid.lazy.compactMap { $0[0] }.first ?? grid.lazy.flatMap { $0 }.compactMap { $0 }.first
  }

  /// Where an item first stands in the grid.
  private func position(_ item: HorizonsItem) -> (row: Int, column: Int)? {
    for (row, items) in grid.enumerated() {
      if let column = items.firstIndex(of: item) { return (row, column) }
    }
    return nil
  }

  /// The item an arrow chooses; nil when there is none to choose. A chosen item that is not on
  /// the page counts as nothing chosen.
  func moved(from chosen: HorizonsItem?, _ key: Key) -> HorizonsItem? {
    if let chosen, let index = rungs.firstIndex(of: chosen) {
      switch key {
      case .up: return rungs[min(index + 1, rungs.count - 1)]
      case .down: return index == 0 ? (first ?? chosen) : rungs[index - 1]
      case .left, .right: return chosen
      }
    }
    guard let chosen, let place = position(chosen) else {
      switch key {
      case .down, .right: return first
      case .up: return rungs.first
      case .left: return nil
      }
    }
    let (row, column) = place
    switch key {
    case .down:
      let below: HorizonsItem? = grid[(row + 1)...].lazy.compactMap { $0[column] }
        .first { $0 != chosen }
      // Nothing further in the column: the nearest item of the next row that has one, so every
      // goal can be reached (PR #140 round 1).
      let next: HorizonsItem? = grid[(row + 1)...].lazy
        .compactMap { nearest(in: $0, to: column, besides: chosen) }.first
      return below ?? next ?? chosen
    case .up:
      // Above a column's first item, the ladder, from this quarter up.
      let above: HorizonsItem? = grid[..<row].reversed().lazy.compactMap { $0[column] }
        .first { $0 != chosen }
      return above ?? rungs.first ?? chosen
    case .right:
      let beside: HorizonsItem? = grid[row][(column + 1)...].lazy.compactMap { $0 }.first
      // At a pair's end, on through the line's next pairs.
      let later: HorizonsItem? = pairs(of: row, after: true).lazy
        .compactMap { $0[1...].lazy.compactMap { $0 }.first }.first
      return beside ?? later ?? chosen
    case .left:
      let beside: HorizonsItem? = grid[row][..<column].reversed().lazy.compactMap { $0 }.first
      // The goals without a line have no line to come back to: back through their pairs.
      let earlier: HorizonsItem? = pairs(of: row, after: false).lazy
        .compactMap { $0.reversed().lazy.compactMap { $0 }.first }.first
      return beside ?? earlier ?? chosen
    }
  }

  /// The grid rows of the same row of the page as `row` (the same line, or none), after it or
  /// before it, nearest first.
  private func pairs(of row: Int, after: Bool) -> [[HorizonsItem?]] {
    let rest: [[HorizonsItem?]] = after ? Array(grid[(row + 1)...]) : Array(grid[..<row].reversed())
    return Array(rest.prefix { $0[0] == grid[row][0] })
  }

  /// A grid row's item nearest a column, the right one of two as near, other than `chosen`.
  private func nearest(
    in items: [HorizonsItem?], to column: Int, besides chosen: HorizonsItem
  ) -> HorizonsItem? {
    let order = items.indices.sorted { (abs($0 - column), -$0) < (abs($1 - column), -$1) }
    return order.lazy.compactMap { items[$0] }.first { $0 != chosen }
  }

  /// ⇥ (⇧⇥ `backward`), sidebar, ladder, rows (§ Keys): with nothing chosen to the lowest rung,
  /// from the ladder to the first line; from the rows back to the lowest rung. Nil: the key goes
  /// on to the system.
  func tabbed(from chosen: HorizonsItem?, backward: Bool) -> HorizonsItem? {
    let inRows = chosen.flatMap(position) != nil
    if backward { return inRows ? rungs.first : nil }
    if inRows { return nil }
    let onLadder = chosen.map(rungs.contains) ?? false
    return onLadder ? first : rungs.first ?? first
  }
}
