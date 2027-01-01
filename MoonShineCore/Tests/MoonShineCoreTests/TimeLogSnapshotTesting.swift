import Foundation
import MoonShineCore

extension TimeLogSnapshot {
  /// The exports' records, newest first, each saved an hour before the one ahead of it: for the
  /// tests whose exports' times do not matter (TD).
  init(records: [[TimeLogRecord]], unread: [TimeLogUnread: Int] = [:], olderNotRead: Int = 0) {
    let newest = Date(timeIntervalSince1970: 1_900_000_000)
    self.init(
      exports: records.enumerated().map { index, records in
        TimeLogFile(modified: newest.addingTimeInterval(Double(-3600 * index)), records: records)
      }, unread: unread, olderNotRead: olderNotRead)
  }
}
