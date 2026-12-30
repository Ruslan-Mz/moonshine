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
      return grid[(row + 1)...].lazy.compactMap { $0[column] }.first { $0 != chosen } ?? chosen
    case .up:
      // Above a column's first item, the ladder, from this quarter up.
      return grid[..<row].reversed().lazy.compactMap { $0[column] }.first { $0 != chosen }
        ?? rungs.first ?? chosen
    case .right: return grid[row][(column + 1)...].lazy.compactMap { $0 }.first ?? chosen
    case .left: return grid[row][..<column].reversed().lazy.compactMap { $0 }.first ?? chosen
    }
  }

  /// ⇥ (⇧⇥ `backward`): from the ladder, or with nothing chosen, to the first line; from the rows
  /// back to the lowest rung. Nil: the key goes on to the system.
  func tabbed(from chosen: HorizonsItem?, backward: Bool) -> HorizonsItem? {
    let inRows = chosen.flatMap(position) != nil
    if backward { return inRows ? rungs.first : nil }
    return inRows ? nil : first
  }
}
