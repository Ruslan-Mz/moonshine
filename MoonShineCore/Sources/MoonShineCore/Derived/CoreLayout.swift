import Foundation

/// Time's Day as a drill core (`design/screens/time.md` § Layout, TD): the layers to scale in a
/// column, and beside it rows of 18, each as near its layer as the order lets it. Pure; points.
public enum CoreLayout {
  public static let row: Double = 18
  /// A layer is at least this high, and 1 apart from the next (`design/components.md`).
  public static let thinnest: Double = 1.5

  /// The column's height: the room the page gives it, never less than a row each.
  public static func height(rows: Int, room: Double) -> Double {
    max(room, Double(max(0, rows)) * row)
  }

  /// The rows' tops, in their order, from the middles they aim at: the order kept, 18 apart,
  /// inside `0…height`, and the sum of the squared distances the least. With a row's top less
  /// 18 for each row before it, the tops may not decrease: isotonic regression by pooling
  /// adjacent violators, then the bounds, which is exact for it. O(n).
  public static func place(_ targets: [Double], height: Double) -> [Double] {
    var pools: [(sum: Double, count: Int)] = []
    for (index, target) in targets.enumerated() {
      var pool = (sum: target - row / 2 - row * Double(index), count: 1)
      while let last = pools.last,
        last.sum * Double(pool.count) >= pool.sum * Double(last.count)
      {
        pool = (last.sum + pool.sum, last.count + pool.count)
        pools.removeLast()
      }
      pools.append(pool)
    }
    let highest = max(0, height - row * Double(targets.count))
    var tops: [Double] = []
    for pool in pools {
      let value = min(max(pool.sum / Double(pool.count), 0), highest)
      for _ in 0..<pool.count { tops.append(value + row * Double(tops.count)) }
    }
    return tops
  }

  /// A layer's top and height from its two ends on the scale: 1 apart from the next, and at
  /// least `thinnest` high.
  public static func layer(from top: Double, to bottom: Double) -> (top: Double, height: Double) {
    (top, max(thinnest, bottom - top - 1))
  }
}
