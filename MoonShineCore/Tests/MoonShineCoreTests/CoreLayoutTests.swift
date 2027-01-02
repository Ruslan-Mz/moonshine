import Foundation
import Testing

@testable import MoonShineCore

/// The core column's rows (TD; `design/screens/time.md` § Layout): each as near its layer as the
/// order and 18 apart let it.
struct CoreLayoutTests {
  static let row = CoreLayout.row

  /// The sum of the squared distances between the rows' middles and their targets.
  static func cost(_ tops: [Double], _ targets: [Double]) -> Double {
    zip(tops, targets).reduce(0) { $0 + pow($1.0 + row / 2 - $1.1, 2) }
  }

  static func isValid(_ tops: [Double], height: Double) -> Bool {
    guard let first = tops.first, let last = tops.last else { return true }
    let spaced = zip(tops, tops.dropFirst()).allSatisfy { $1 - $0 >= row - 1e-9 }
    return spaced && first >= -1e-9 && last + row <= height + 1e-9
  }

  /// Every placement of up to three rows on a grid of a sixth of a point, whose least cost no
  /// continuous placement beats: pools of three have means in sixths.
  static func bruteForce(_ targets: [Double], height: Double) -> Double {
    let free = height - row * Double(targets.count)
    let steps = Int((free * 6).rounded(.down))
    var best = Double.infinity
    func walk(_ index: Int, _ from: Int, _ tops: [Double]) {
      guard index < targets.count else {
        best = min(best, cost(tops, targets))
        return
      }
      for step in from...steps {
        walk(index + 1, step, tops + [Double(step) / 6 + row * Double(index)])
      }
    }
    walk(0, 0, [])
    return best
  }

  @Test func theLeastCostOnSmallDays() {
    var generator = SeededGenerator(seed: 7)
    for _ in 0..<60 {
      let count = Int.random(in: 1...3, using: &generator)
      let height = Double(Int.random(in: 54...66, using: &generator))
      let targets = (0..<count).map { _ in Double(Int.random(in: -10...80, using: &generator)) }
        .sorted()
      let tops = CoreLayout.place(targets, height: height)
      let valid = Self.isValid(tops, height: height)
      let miss = abs(Self.cost(tops, targets) - Self.bruteForce(targets, height: height))
      #expect(valid)
      #expect(miss < 1e-6)
    }
  }

  @Test func theOrderIsKeptAndRowsStand18Apart() {
    let targets: [Double] = [100, 101, 102, 300, 299, 301, 305]
    let tops = CoreLayout.place(targets, height: 600)
    #expect(Self.isValid(tops, height: 600))
    #expect(zip(tops, tops.dropFirst()).allSatisfy { $1 - $0 >= Self.row })
  }

  @Test func theRowsStayInsideTheColumn() {
    let low = CoreLayout.place([0, 0, 2], height: 200)
    #expect(low == [0, 18, 36])
    let high = CoreLayout.place([199, 200, 200], height: 200)
    #expect(high == [146, 164, 182])
  }

  @Test func aRowAloneStandsAtItsTarget() {
    #expect(CoreLayout.place([50], height: 200) == [41])
    #expect(CoreLayout.place([], height: 200) == [])
  }

  @Test func rowsAimingAtOneInstantSpreadAroundIt() {
    let tops = CoreLayout.place([90, 90, 90], height: 400)
    #expect(tops == [63, 81, 99])
    #expect((tops[0] + tops[2] + Self.row) / 2 == 90)
  }

  @Test func theHeightIsTheRoomUnlessTheRowsNeedMore() {
    #expect(CoreLayout.height(rows: 10, room: 500) == 500)
    #expect(CoreLayout.height(rows: 40, room: 500) == 720)
    #expect(CoreLayout.height(rows: 0, room: 500) == 500)
  }

  @Test func aLayerIsAtLeastOneAndAHalfHighAndOneApart() {
    let layers = [(10.0, 40.0), (10, 11), (10, 10)].map { CoreLayout.layer(from: $0, to: $1) }
    #expect(layers.map(\.top) == [10, 10, 10])
    #expect(layers.map(\.height) == [29, 1.5, 1.5])
  }

  /// `design/demo-data.md`'s Thursday, the phone alone (TD): its 37 records and two gaps stand
  /// without scrolling at 1440 × 900 with the heads taken off (`time.md:60`, `:151`).
  @Test func theThursdayStandsWithoutScrollingAt1440x900() {
    let day = TimeDayTests.thursday()
    let room = 900.0 - TimeDayTests.heads
    let height = CoreLayout.height(rows: day.slots.count, room: room)
    #expect(day.slots.count == 39)
    #expect(height == room)
    let span = day.span?.duration ?? 1
    let targets = day.slots.map { $0.target.timeIntervalSince(day.span?.start ?? .now) }
      .map { $0 / span * height }
    let tops = CoreLayout.place(targets, height: height)
    #expect(Self.isValid(tops, height: height))
  }

  @Test func aHundredRowsArePlacedOnce() {
    var generator = SeededGenerator(seed: 11)
    let targets = (0..<100).map { _ in Double.random(in: 0...1200, using: &generator) }.sorted()
    let clock = ContinuousClock()
    var tops: [Double] = []
    let took = clock.measure { tops = CoreLayout.place(targets, height: 1800) }
    print("CoreLayout.place, 100 rows: \(took)")
    #expect(Self.isValid(tops, height: 1800))
  }
}

/// A small deterministic generator, so a failing draw can be run again.
struct SeededGenerator: RandomNumberGenerator {
  private var state: UInt64

  init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var value = state
    value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
    value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
    return value ^ (value >> 31)
  }
}
