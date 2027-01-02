import Foundation

/// The owner's time tracker exports (aTimeLogger; spec slice AT) and their mapping file.
/// Read-only: MoonShine never writes either.
public protocol TimeLogSource: Sendable {
  /// The exports' and the mapping file's stamps now, from one stat each; nil when one of them has
  /// none (missing, only in the cloud, refused), so the import reads and says why.
  func stamps() async -> TimeLogStamps?
  /// One read of the mapping file, then of every export in the folder. It never throws: what
  /// cannot be read is said by kind, and everything stored from it is kept.
  func read() async -> TimeLogInput
}

/// Equal stamps mean the import has nothing new to read.
public struct TimeLogStamps: Hashable, Sendable {
  public let exports: [FileStamp]
  public let mapping: FileStamp

  public init(exports: [FileStamp], mapping: FileStamp) {
    self.exports = exports
    self.mapping = mapping
  }
}

/// Why no export was read: a kind only.
public enum TimeLogUnavailable: String, Error, Hashable, Sendable, CaseIterable {
  case notChosen, mappingMissing, mappingInvalid
  case folderMissing, folderUnreadable, permissionDenied
}

public enum TimeLogInput: Equatable, Sendable {
  case unavailable(TimeLogUnavailable)
  case read(mapping: TimeLogMapping, snapshot: TimeLogSnapshot)
}

/// One export as read: when it was saved, from the same open as its records (TD), and its records
/// in file order.
public struct TimeLogFile: Equatable, Sendable {
  public let modified: Date
  public let records: [TimeLogRecord]

  /// No default for the time: a reader that leaves it out does not build (TD, critic 5).
  public init(modified: Date, records: [TimeLogRecord]) {
    self.modified = modified
    self.records = records
  }
}

public struct TimeLogSnapshot: Equatable, Sendable {
  /// The exports read, newest first.
  public let exports: [TimeLogFile]
  /// Exports not read, by kind. Any of them may be newer than those read.
  public let unread: [TimeLogUnread: Int]
  /// Exports past the reader's count, all older than those read.
  public let olderNotRead: Int

  public init(
    exports: [TimeLogFile], unread: [TimeLogUnread: Int] = [:], olderNotRead: Int = 0
  ) {
    self.exports = exports
    self.unread = unread
    self.olderNotRead = olderNotRead
  }
}

/// Why one export was not read: a kind only.
public enum TimeLogUnread: String, Error, Equatable, Sendable, CaseIterable {
  case fileMissing, fileUnreadable, permissionDenied, notDownloaded, fileTooLarge
  /// Another header.
  case notAnExport
  /// Not UTF-8, a broken quote, another count of columns, or a name that is empty or no text.
  case malformed
  case unknownMonth, invalidTime, invalidDuration, tooManyRecords
}

/// One record as the export writes it: wall times without a zone. Its comment and tags are never
/// read into it.
public struct TimeLogRecord: Equatable, Sendable {
  public let activity: String
  /// The elapsed time in whole minutes.
  public let duration: Int
  public let from: WallMinute
  /// Nil while the activity still runs.
  public let to: WallMinute?

  public init(activity: String, duration: Int, from: WallMinute, to: WallMinute?) {
    self.activity = activity
    self.duration = duration
    self.from = from
    self.to = to
  }
}

/// A minute on the wall clock of some zone.
public struct WallMinute: Hashable, Sendable {
  public let day: LocalDay
  public let hour: Int
  public let minute: Int

  public init?(day: LocalDay, hour: Int, minute: Int) {
    guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
    self.day = day
    self.hour = hour
    self.minute = minute
  }
}
