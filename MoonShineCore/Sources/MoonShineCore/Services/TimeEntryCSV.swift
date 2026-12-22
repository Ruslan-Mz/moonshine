import Foundation

/// The names an exported entry's ids stand for (BK), entities removed since included.
public struct TimeEntryNames: Sendable {
  /// No names: the export writes ids in their place.
  public static let none = TimeEntryNames(StoredWorkspace(timeZone: .gmt))

  let lines: [LineID: Line]
  let projects: [ProjectID: String]
  let tasks: [TaskItemID: String]

  public init(_ stored: StoredWorkspace) {
    func byID<Entity: Identifiable, Value>(_ stored: [Stored<Entity>], _ value: (Entity) -> Value)
      -> [Entity.ID: Value]
    {
      Dictionary(
        stored.map { ($0.entity.id, value($0.entity)) }, uniquingKeysWith: { first, _ in first })
    }
    lines = byID(stored.lines) { $0 }
    projects = byID(stored.projects, \.title)
    tasks = byID(stored.tasks, \.title)
  }
}

/// Stored time entries as CSV (BK, owner 2026-12-21): RFC 4180 with a byte-order mark, so Excel
/// reads it as UTF-8. Values are written as they are, never changed to suit a spreadsheet.
public enum TimeEntryCSV {
  public static let columns = [
    "day", "start", "end", "time_zone", "utc_offset", "minutes", "kind", "subject", "name",
    "project", "task", "source", "section", "group", "item",
  ]

  public static func text(_ entries: [TimeEntry], names: TimeEntryNames) -> String {
    let rows = [columns] + entries.map { row($0, names) }
    return "\u{FEFF}"
      + rows.map { $0.map(field).joined(separator: ",") + "\r\n" }.joined()
  }

  private static func row(_ entry: TimeEntry, _ names: TimeEntryNames) -> [String] {
    let subject: [String]
    switch entry.subject {
    case .line(let id):
      let line = names.lines[id]
      subject = ["line", line?.key.rawValue ?? id.description, line?.name ?? ""]
    case .lifeOps(let category): subject = ["lifeOps", category?.rawValue ?? "", ""]
    case .unmapped: subject = ["unmapped", "", ""]
    }
    let key = entry.sourceKey
    return [entry.day.description] + clock(entry) + [String(entry.minutes)] + subject + [
      entry.project.map { names.projects[$0] ?? $0.description } ?? "",
      entry.task.map { names.tasks[$0] ?? $0.description } ?? "",
      entry.source.rawValue, key?.section ?? "", key?.group ?? "",
      // The entry's own name: an imported one's is in its key, a typed or dictated one's beside it.
      key?.item ?? entry.activity ?? "",
    ]
  }

  /// Start and end by the entry's own clock, its zone and the offset at the start: in autumn's
  /// repeated hour the offset tells which one, and the end is the start plus the minutes.
  private static func clock(_ entry: TimeEntry) -> [String] {
    guard let span = entry.clock else { return ["", "", "", ""] }
    let zone = span.timeZone
    let endsTheDay = span.end == entry.day.interval(in: zone)?.end
    let offset = zone.secondsFromGMT(for: span.start) / 60
    let sign = offset < 0 ? "-" : "+"
    return [
      time(span.start, zone), endsTheDay ? "24:00" : time(span.end, zone), zone.identifier,
      sign + String(format: "%02d:%02d", abs(offset) / 60, abs(offset) % 60),
    ]
  }

  private static func time(_ date: Date, _ zone: TimeZone) -> String {
    let parts = Calendar.iso8601(in: zone).dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
  }

  /// Scalars, since Swift reads CR LF as one character that is neither.
  private static func field(_ value: String) -> String {
    guard value.unicodeScalars.contains(where: { "\",\r\n".unicodeScalars.contains($0) }) else {
      return value
    }
    return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
  }
}
