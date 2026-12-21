import Foundation
import MoonShineCore

/// One aTimeLogger export (`docs/discovery/atimelogger-contract.md` § The file): its records, up to
/// the first row whose fields are all empty. The summary after that row is not read, and neither are
/// the comment and the tags.
enum TimeLogExport {
  static let header = ["Activity type", "Duration", "From", "To", "Комментарий", "Tags"]
  static let maxRecords = 100_000

  static func records(_ data: Data, maxRecords: Int = Self.maxRecords) throws(TimeLogUnread)
    -> [TimeLogRecord]
  {
    guard var text = String(data: data, encoding: .utf8) else { throw .malformed }
    if text.unicodeScalars.first == "\u{FEFF}" { text.unicodeScalars.removeFirst() }
    var rows = CSVRows(text)
    // A first row that is no CSV is another file, not a broken export.
    guard let first = try? rows.next(), first == header else { throw .notAnExport }
    var records: [TimeLogRecord] = []
    while let fields = try next(&rows), !fields.allSatisfy(\.isEmpty) {
      guard records.count < maxRecords else { throw .tooManyRecords }
      records.append(try record(fields))
    }
    return records
  }

  private static func next(_ rows: inout CSVRows) throws(TimeLogUnread) -> [String]? {
    do { return try rows.next() } catch { throw .malformed }
  }

  private static func record(_ fields: [String]) throws(TimeLogUnread) -> TimeLogRecord {
    let activity = fields[0]
    guard fields.count == header.count, !activity.isEmpty, activity.utf8.count <= 1024,
      !activity.utf8.contains(where: { $0 < 0x20 || $0 == 0x7F })
    else { throw .malformed }
    guard let duration = duration(fields[1]) else { throw .invalidDuration }
    return TimeLogRecord(
      activity: activity, duration: duration, from: try wall(fields[2]),
      to: fields[3].isEmpty ? nil : try wall(fields[3]))
  }

  /// `H:MM` in minutes, up to 9999 hours.
  static func duration(_ text: String) -> Int? {
    let parts = text.split(separator: ":", omittingEmptySubsequences: false)
    guard parts.count == 2, let hours = number(parts[0], digits: 1...4),
      let minutes = number(parts[1], digits: 2...2), minutes < 60
    else { return nil }
    return hours * 60 + minutes
  }

  /// `дек. 3, 2026, 08:03 AM`: the phone's month name, a 12-hour clock, no zone. Any no-break space
  /// is a space.
  static func wall(_ text: String) throws(TimeLogUnread) -> WallMinute {
    let parts = text.split(omittingEmptySubsequences: false) { " \u{A0}\u{202F}".contains($0) }
    guard parts.count == 5, parts[1].last == ",", parts[2].last == "," else { throw .invalidTime }
    guard let month = months[String(parts[0])] else { throw .unknownMonth }
    let clock = parts[3].split(separator: ":", omittingEmptySubsequences: false)
    guard let day = number(parts[1].dropLast(), digits: 1...2),
      let year = number(parts[2].dropLast(), digits: 4...4), (2000...2099).contains(year),
      let date = LocalDay(year: year, month: month, day: day), clock.count == 2,
      let hour = number(clock[0], digits: 1...2), (1...12).contains(hour),
      let minute = number(clock[1], digits: 2...2), parts[4] == "AM" || parts[4] == "PM",
      let wall = WallMinute(
        day: date, hour: hour % 12 + (parts[4] == "PM" ? 12 : 0), minute: minute)
    else { throw .invalidTime }
    return wall
  }

  /// Apple's abbreviations, Russian and English. Its Russian March is `марта`; `мар.` is accepted
  /// too, since no export with a March record has been seen.
  private static let months: [String: Int] = {
    let names = [
      [
        "янв.", "февр.", "марта", "апр.", "мая", "июня", "июля", "авг.", "сент.", "окт.", "нояб.",
        "дек.",
      ],
      ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"],
    ]
    return Dictionary(
      names.flatMap { $0.enumerated().map { ($1, $0 + 1) } } + [("мар.", 3)],
      uniquingKeysWith: { first, _ in first })
  }()

  /// ASCII digits only: `Int` would take a sign.
  private static func number(_ text: Substring, digits: ClosedRange<Int>) -> Int? {
    guard digits.contains(text.utf8.count), text.utf8.allSatisfy({ (0x30...0x39).contains($0) })
    else { return nil }
    return Int(text)
  }
}
