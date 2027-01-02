import Foundation

/// The Sleep a bed and a waking make: one rule for Log by text and `Every day`
/// (`design/screens/add-time.md` § What a cell stores).
enum SleepNight {
  /// A longer one is no night (owner, 2026-12-22).
  static let maxMinutes = 14 * 60

  enum Outcome: Hashable {
    case kept(DateInterval)
    case wakingNotAfterBed
    case tooLong(minutes: Int)
    /// The phone has Sleep over half of it or more: from its first start to its last end.
    case phoneHas(DateInterval)
  }

  /// `phone` is the phone's Sleep. Log by text gives none: it stores its Sleep and says the overlap
  /// (LT4a), which #147 kept.
  static func judge(from bed: Date, to waking: Date, phone: [DateInterval]) -> Outcome {
    guard waking > bed else { return .wakingNotAfterBed }
    let night = DateInterval(start: bed, end: waking)
    let length = Int(night.duration / 60)
    guard length <= maxMinutes else { return .tooLong(minutes: length) }
    let inside = phone.filter { $0.start < waking && $0.end > bed }
    if minutes(of: inside, in: night) * 2 >= length, let start = inside.map(\.start).min(),
      let end = inside.map(\.end).max()
    {
      return .phoneHas(DateInterval(start: start, end: end))
    }
    return .kept(night)
  }

  /// The minutes `spans` cover inside `night`, one that two of them share counted once.
  static func minutes(of spans: [DateInterval], in night: DateInterval) -> Int {
    var covered: TimeInterval = 0
    var until = night.start
    for span in spans.sorted(by: { $0.start < $1.start }) {
      let start = max(span.start, until)
      let end = min(span.end, night.end)
      guard end > start else { continue }
      covered += end.timeIntervalSince(start)
      until = end
    }
    return Int(covered / 60)
  }
}
