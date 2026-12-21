import Foundation

/// The name of one copy of the store (BK): `MoonShine-2031-02-03-091503.sqlite`, the wall clock
/// when it was made. The folder of copies is the only record of them, so a name is read back
/// strictly: anything else in the folder, a cloud service's conflict copy included, is not ours.
public struct StoreCopyName: Hashable, Comparable, Sendable {
  public let day: LocalDay
  private let secondOfDay: Int

  private static let prefix = "MoonShine-"
  private static let suffix = ".sqlite"

  public init?(at date: Date, timeZone: TimeZone) {
    guard let day = LocalDay(containing: date, timeZone: timeZone) else { return nil }
    let parts = Calendar.iso8601(in: timeZone).dateComponents(
      [.hour, .minute, .second], from: date)
    self.day = day
    secondOfDay = (parts.hour ?? 0) * 3_600 + (parts.minute ?? 0) * 60 + (parts.second ?? 0)
  }

  /// Nil unless `fileName` is, byte for byte, a name this type writes.
  public init?(fileName: String) {
    guard fileName.hasPrefix(Self.prefix), fileName.hasSuffix(Self.suffix) else { return nil }
    let parts = fileName.dropFirst(Self.prefix.count).dropLast(Self.suffix.count)
      .split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
    guard parts.count == 4, let year = parts[0], let month = parts[1], let day = parts[2],
      let time = parts[3], let local = LocalDay(year: year, month: month, day: day),
      (0..<240_000).contains(time), time / 100 % 100 < 60, time % 100 < 60
    else { return nil }
    self.day = local
    secondOfDay = time / 10_000 * 3_600 + time / 100 % 100 * 60 + time % 100
    // `Int` also reads `+90503`, and a missing zero.
    guard self.fileName.utf8.elementsEqual(fileName.utf8) else { return nil }
  }

  public var fileName: String {
    let time = String(
      format: "%02d%02d%02d", secondOfDay / 3_600, secondOfDay / 60 % 60, secondOfDay % 60)
    return "\(Self.prefix)\(day)-\(time)\(Self.suffix)"
  }

  /// The instant the name stands for; nil when `timeZone` has no such day.
  public func date(in timeZone: TimeZone) -> Date? {
    Calendar.iso8601(in: timeZone).date(
      from: DateComponents(
        year: day.year, month: day.month, day: day.day, hour: secondOfDay / 3_600,
        minute: secondOfDay / 60 % 60, second: secondOfDay % 60))
  }

  public static func < (lhs: Self, rhs: Self) -> Bool {
    (lhs.day, lhs.secondOfDay) < (rhs.day, rhs.secondOfDay)
  }
}

/// When a copy is due and which old ones may go (owner, 2026-12-21, BK questions 3 and 4).
public enum StoreCopies {
  /// A copy is due when the newest one is this old.
  public static let interval: TimeInterval = 6 * 3_600
  public static let daysKept = 30

  /// The newest copy not dated after `now`.
  public static func latest(_ names: [StoreCopyName], now: Date, timeZone: TimeZone)
    -> StoreCopyName?
  {
    past(names, now: now, timeZone: timeZone).max()
  }

  private static func past(_ names: [StoreCopyName], now: Date, timeZone: TimeZone)
    -> [StoreCopyName]
  {
    guard let now = StoreCopyName(at: now, timeZone: timeZone) else { return [] }
    return names.filter { $0 <= now }
  }

  public static func isDue(_ names: [StoreCopyName], now: Date, timeZone: TimeZone) -> Bool {
    guard let latest = latest(names, now: now, timeZone: timeZone)?.date(in: timeZone) else {
      return true
    }
    return now.timeIntervalSince(latest) >= interval
  }

  /// The copies past keeping: not of the 30 newest days that have one, and not the first of
  /// their month. A copy dated after `now` neither counts nor goes.
  public static func expired(_ names: [StoreCopyName], now: Date, timeZone: TimeZone)
    -> [StoreCopyName]
  {
    let past = past(names, now: now, timeZone: timeZone)
    let days = Set(Set(past.map(\.day)).sorted(by: >).prefix(daysKept))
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
