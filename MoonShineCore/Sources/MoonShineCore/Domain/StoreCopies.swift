import Foundation

/// The name of one copy of the store (BK): `MoonShine-2031-02-03-091503+0200.sqlite`, the wall
/// clock when it was made and its offset from UTC, so the name is one instant in any zone. Copies
/// are ordered by that instant, never by their names: after a flight west a later copy has an
/// earlier clock (owner, PR #110 round 1). The folder of copies is the only record of them, so a
/// name is read back strictly: anything else in the folder, a cloud service's conflict copy
/// included, is not ours.
public struct StoreCopyName: Hashable, Comparable, Sendable {
  /// The day on the wall clock.
  public let day: LocalDay
  private let secondOfDay: Int
  private let offsetMinutes: Int
  /// When the copy was made, to the second.
  public let instant: Date

  private static let prefix = "MoonShine-"
  private static let suffix = ".sqlite"

  public init?(at date: Date, timeZone: TimeZone) {
    guard let day = LocalDay(containing: date, timeZone: timeZone) else { return nil }
    let parts = Calendar.iso8601(in: timeZone).dateComponents(
      [.hour, .minute, .second], from: date)
    self.init(
      day: day,
      secondOfDay: (parts.hour ?? 0) * 3_600 + (parts.minute ?? 0) * 60 + (parts.second ?? 0),
      offsetMinutes: timeZone.secondsFromGMT(for: date) / 60)
  }

  private init?(day: LocalDay, secondOfDay: Int, offsetMinutes: Int) {
    guard let midnight = day.interval(in: .gmt)?.start else { return nil }
    self.day = day
    self.secondOfDay = secondOfDay
    self.offsetMinutes = offsetMinutes
    instant = midnight.addingTimeInterval(Double(secondOfDay - offsetMinutes * 60))
  }

  /// Nil unless `fileName` is, byte for byte, a name this type writes.
  public init?(fileName: String) {
    guard fileName.hasPrefix(Self.prefix), fileName.hasSuffix(Self.suffix) else { return nil }
    // `2031-02-03-091503+0200`
    let stamp = Array(fileName.utf8.dropFirst(Self.prefix.count).dropLast(Self.suffix.count))
    guard stamp.count == 22 else { return nil }
    func number(_ range: Range<Int>) -> Int? { Int(String(decoding: stamp[range], as: UTF8.self)) }
    guard let year = number(0..<4), let month = number(5..<7), let day = number(8..<10),
      let time = number(11..<17), let offset = number(18..<22),
      let local = LocalDay(year: year, month: month, day: day),
      (0..<240_000).contains(time), time / 100 % 100 < 60, time % 100 < 60,
      (0...1_800).contains(offset), offset % 100 < 60
    else { return nil }
    let minutes = offset / 100 * 60 + offset % 100
    self.init(
      day: local, secondOfDay: time / 10_000 * 3_600 + time / 100 % 100 * 60 + time % 100,
      offsetMinutes: stamp[17] == UInt8(ascii: "-") ? -minutes : minutes)
    // The separators, the sign, and what `Int` also reads, such as `+90503`.
    guard self.fileName.utf8.elementsEqual(fileName.utf8) else { return nil }
  }

  public var fileName: String {
    let time = String(
      format: "%02d%02d%02d", secondOfDay / 3_600, secondOfDay / 60 % 60, secondOfDay % 60)
    let offset = abs(offsetMinutes)
    let zone = String(format: "%02d%02d", offset / 60, offset % 60)
    return "\(Self.prefix)\(day)-\(time)\(offsetMinutes < 0 ? "-" : "+")\(zone)\(Self.suffix)"
  }

  /// By the instant; two names of one instant, from two zones, by their text.
  public static func < (lhs: Self, rhs: Self) -> Bool {
    (lhs.instant, lhs.fileName) < (rhs.instant, rhs.fileName)
  }
}

/// When a copy is due and which old ones may go (owner, 2026-12-21, BK questions 3 and 4).
public enum StoreCopies {
  /// A copy is due when the newest one is this old.
  public static let interval: TimeInterval = 6 * 3_600
  public static let daysKept = 30

  /// The newest copy not dated after `now`.
  public static func latest(_ names: [StoreCopyName], now: Date) -> StoreCopyName? {
    names.filter { $0.instant <= now }.max()
  }

  public static func isDue(_ names: [StoreCopyName], now: Date) -> Bool {
    guard let latest = latest(names, now: now) else { return true }
    return now.timeIntervalSince(latest.instant) >= interval
  }

  /// The copies past keeping: not of the 30 newest days that have one, and not the first of
  /// their month. Days and months are the wall clock's; which is newer or first is the instants'.
  /// A copy dated after `now` neither counts nor goes.
  public static func expired(_ names: [StoreCopyName], now: Date) -> [StoreCopyName] {
    let past = names.filter { $0.instant <= now }
    let newest = Dictionary(grouping: past, by: \.day).compactMapValues { $0.max() }
    let days = Set(newest.values.sorted(by: >).prefix(daysKept).map(\.day))
    let months = Dictionary(grouping: past, by: \.day.calendarMonth)
    let firsts = Set(months.values.compactMap { $0.min() })
    return past.filter { !days.contains($0.day) && !firsts.contains($0) }
  }

  /// A copy with under half the live entries of `earlier` deletes nothing: entries may have been
  /// lost, and the older copies are the way back.
  public static func holdsDeletion(liveEntries: Int, earlier: Int) -> Bool {
    liveEntries < earlier - liveEntries
  }
}

/// Why no copy was made, or why a file may not go where it was asked to: a kind, never a path
/// or a system text (CLAUDE.md rule 5).
public enum StoreCopyProblem: Error, Hashable, Sendable {
  /// The folder is gone, in the Trash, or its bookmark does not resolve.
  case folderMissing
  case notAllowed
  case insideVault
  case insideCheckout
  case dataFolder
  /// Whether the folder is inside a vault or a checkout could not be looked up.
  case cannotCheck
  case noSpace
  /// The copy, or the store it was made from, does not pass SQLite's check.
  case damaged
  case unfinished
}

/// What one look at the folder found and did.
public struct StoreCopyReport: Hashable, Sendable {
  public enum Note: Hashable, Sendable {
    /// Far fewer entries than an earlier copy: no old copy was deleted.
    case fewerEntries
    /// An old copy could not be read or deleted.
    case oldCopyKept
  }

  public let latest: StoreCopyName?
  /// False when no copy was due.
  public let copied: Bool
  public let note: Note?

  public init(latest: StoreCopyName?, copied: Bool, note: Note? = nil) {
    self.latest = latest
    self.copied = copied
    self.note = note
  }
}
