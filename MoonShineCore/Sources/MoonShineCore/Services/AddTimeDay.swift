import Foundation

/// A day's stored time as the add-time window shows it (`design/screens/add-time.md` § Layout 2):
/// the entries with clock times as blocks on two lanes, the gaps between them, the tail, and the
/// entries without clock times (the workbook's), counted but not drawn.
public struct AddTimeDay: Hashable, Sendable, Redacted {
  /// Whether the day's stored entries all read: a day that did not read never looks empty (LT2c
  /// plan, critic finding 3).
  public enum ReadState: Hashable, Sendable {
    case read
    /// This many stored rows of the read did not pass `TimeEntry.validated`.
    case partly(unread: Int)
    /// The read did not succeed: what is shown is older or nothing.
    case unreadable
  }

  public struct Block: Hashable, Sendable, Redacted {
    public let span: DateInterval
    public let subject: TimeSubject
    /// aTimeLogger's ("phone"); every other source is "typed earlier".
    public let fromPhone: Bool
    /// 1, or 2 for an entry that starts inside an earlier one's span.
    public let lane: Int
  }

  public enum TailItem: Hashable, Sendable, Redacted {
    case block(Block)
    case gap(DateInterval)
  }

  public static let tailLength = 3

  public let day: LocalDay
  public let readState: ReadState
  /// By start, then the longer first.
  public let blocks: [Block]
  /// Between the first block's start and the last one's end, where no block runs.
  public let gaps: [DateInterval]
  /// Every entry of the day, with or without clock times.
  public let entryCount: Int
  public let untimedCount: Int
  public let untimedMinutes: Int

  /// `entries` may hold other days and estimates: only the day's given entries count.
  public init(day: LocalDay, entries: [TimeEntry], readState: ReadState) {
    self.day = day
    self.readState = readState
    let own = entries.filter { $0.day == day && $0.source.side != .derived }
    entryCount = own.count
    let untimed = own.filter { $0.clock == nil }
    untimedCount = untimed.count
    untimedMinutes = untimed.reduce(0) { $0 + $1.minutes }
    let timed = own.compactMap { entry in
      entry.clock.map { (span: DateInterval(start: $0.start, end: $0.end), entry: entry) }
    }.sorted { ($0.span.start, $1.span.end) < ($1.span.start, $0.span.end) }
    var blocks: [Block] = []
    var gaps: [DateInterval] = []
    var laneEnd: Date?
    for (span, entry) in timed {
      let inParallel = laneEnd.map { span.start < $0 } ?? false
      if let end = laneEnd, span.start > end {
        gaps.append(DateInterval(start: end, end: span.start))
      }
      laneEnd = max(laneEnd ?? span.end, span.end)
      blocks.append(
        Block(
          span: span, subject: entry.subject, fromPhone: entry.source == .atimelogger,
          lane: inParallel ? 2 : 1))
    }
    self.blocks = blocks
    self.gaps = gaps
  }

  /// Where tracking stopped: the latest end of a block.
  public var lastEnd: Date? { blocks.map(\.span.end).max() }

  /// The last block's end on the day's clock, the ghost start of the first row; nil when there
  /// is no block or it ends at the next day's 00:00.
  public func lastEndClock(in zone: TimeZone) -> ClockTime? {
    guard let end = lastEnd, LocalDay(containing: end, timeZone: zone) == day else { return nil }
    let parts = Calendar.iso8601(in: zone).dateComponents([.hour, .minute], from: end)
    return parts.hour.flatMap { hour in parts.minute.flatMap { ClockTime(hour: hour, minute: $0) } }
  }

  /// The last items of lane 1, with the gaps among them.
  public var tail: [TailItem] {
    let items =
      blocks.filter { $0.lane == 1 }.map { (start: $0.span.start, item: TailItem.block($0)) }
      + gaps.map { (start: $0.start, item: TailItem.gap($0)) }
    return items.sorted { $0.start < $1.start }.suffix(Self.tailLength).map(\.item)
  }
}
