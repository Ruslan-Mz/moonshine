import Foundation
import Testing

@testable import MoonShineCore

/// The CSV of stored time entries (BK). Invented entries and names.
@Suite struct TimeEntryCSVTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  let day = LocalDay(year: 2031, month: 2, day: 3)!

  func line(_ name: String, key: LineKey = "violin") -> Line {
    Line(
      id: .generate(), refs: [], key: key, name: name, emoji: nil, block: "Creative",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil,
      taskRules: LineTaskRules(tags: [], folders: [], projects: []))
  }

  /// The rows after the header, which every test checks on the way.
  func rows(_ entries: [TimeEntry], _ names: TimeEntryNames = .none) throws -> [String] {
    let text = TimeEntryCSV.text(entries, names: names)
    try #require(text.hasPrefix("\u{FEFF}day,start,end,time_zone,utc_offset,minutes,kind,"))
    try #require(text.hasSuffix("\r\n"))
    return Array(text.components(separatedBy: "\r\n").dropFirst().dropLast())
  }

  func clocked(_ day: LocalDay, _ start: Date, minutes: Int) throws -> TimeEntry {
    try TimeEntry.validated(
      day: day,
      clock: ClockSpan(
        start: start, end: start.addingTimeInterval(Double(minutes) * 60), timeZone: Self.riga),
      minutes: minutes, subject: .lifeOps(.food), source: .dictation)
  }

  @Test func theHeaderNamesTheColumns() {
    #expect(
      TimeEntryCSV.text([], names: .none)
        == "\u{FEFF}day,start,end,time_zone,utc_offset,minutes,kind,subject,name,project,task,"
        + "source,section,group,item\r\n")
  }

  /// A removed line keeps its name; quotes, a comma, a line break and Cyrillic survive.
  @Test func aLineIsWrittenByKeyAndNameAlsoAfterItsRemoval() throws {
    let kept = line("Скрипка, \"дома\"\nи в школе")
    let stored = StoredWorkspace(
      timeZone: Self.riga, lines: [Stored(kept, removedAt: Date(timeIntervalSince1970: 0))])
    let entry = try TimeEntry.validated(
      day: day, clock: nil, minutes: 45, subject: .line(kept.id), source: .dictation)
    #expect(
      try rows([entry], TimeEntryNames(stored)) == [
        "2031-02-03,,,,,45,line,violin,\"Скрипка, \"\"дома\"\"\nи в школе\",,,dictation,,,"
      ])
  }

  @Test func aProjectAndATaskAreWrittenByTheirTitles() throws {
    let project = Project(
      id: .generate(), refs: [], title: "Recital", status: .active, tagIDs: [], line: .lifeOps)
    let task = TaskItem(
      id: .generate(), refs: [], title: "Book, then \"tune\"", projectID: project.id,
      parentTaskID: nil, tagIDs: [], status: .completed, flagged: false, plannedAt: nil,
      deferUntil: nil, dueAt: nil, effectivePlannedAt: nil, effectiveDeferUntil: nil,
      effectiveDueAt: nil, estimateMinutes: nil, completedAt: nil, modifiedAt: nil,
      occurrenceOf: nil, line: .lifeOps)
    let stored = StoredWorkspace(
      timeZone: Self.riga, projects: [Stored(project)], tasks: [Stored(task)])
    let entry = try TimeEntry.validated(
      day: day, clock: nil, minutes: 5, subject: .lifeOps(.errands), project: project.id,
      task: task.id, source: .dictation)
    #expect(
      try rows([entry], TimeEntryNames(stored)) == [
        "2031-02-03,,,,,5,lifeOps,errands,,Recital,\"Book, then \"\"tune\"\"\",dictation,,,"
      ])
  }

  /// No row for the id: the id stands in its place, never an empty cell.
  @Test func withoutNamesTheIdsAreWritten() throws {
    let (line, project, task) = (LineID.generate(), ProjectID.generate(), TaskItemID.generate())
    let entry = try TimeEntry.validated(
      day: day, clock: nil, minutes: 5, subject: .line(line), project: project, task: task,
      source: .dictation)
    #expect(
      try rows([entry]) == ["2031-02-03,,,,,5,line,\(line),,\(project),\(task),dictation,,,"])
  }

  @Test func theWorkbooksLabelsHaveAColumnEach() throws {
    let key = SourceKey.workbook(day: day, section: nil, group: "Group / B", item: "=Item")
    let unmapped = try TimeEntry.validated(
      day: day, clock: nil, minutes: 30, subject: .unmapped, source: .excel, sourceKey: key)
    let other = SourceKey.workbook(day: day, section: "S", group: nil, item: "Item")
    let uncategorised = try TimeEntry.validated(
      day: day, clock: nil, minutes: 10, subject: .lifeOps(nil), source: .excel, sourceKey: other)
    #expect(
      try rows([unmapped, uncategorised]) == [
        "2031-02-03,,,,,30,unmapped,,,,,excel,,Group / B,=Item",
        "2031-02-03,,,,,10,lifeOps,,,,,excel,S,,Item",
      ])
  }

  /// The name an entry carries is in `item`, whatever its source: typed or dictated, or
  /// aTimeLogger's activity, a trailing space included.
  @Test func anActivitysNameIsTheItem() throws {
    let typed = try TimeEntry.validated(
      day: day, clock: nil, minutes: 20, subject: .unmapped, source: .manual,
      activity: "Tune, restring")
    let dictated = try TimeEntry.validated(
      day: day, clock: nil, minutes: 5, subject: .lifeOps(.food), source: .dictation,
      activity: "Soup")
    let start = try #require(day.interval(in: Self.riga)).start.addingTimeInterval(8 * 3_600)
    let key = SourceKey.atimelogger(
      day: day, start: SourceKey.Start(hour: 8, minute: 0), activity: "Scales ")
    let tracked = try TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: start + 600, timeZone: Self.riga), minutes: 10,
      subject: .unmapped, source: .atimelogger, sourceKey: key)
    #expect(
      try rows([typed, dictated, tracked]) == [
        "2031-02-03,,,,,20,unmapped,,,,,manual,,,\"Tune, restring\"",
        "2031-02-03,,,,,5,lifeOps,food,,,,dictation,,,Soup",
        "2031-02-03,08:00,08:10,Europe/Riga,+02:00,10,unmapped,,,,,atimelogger,,,Scales ",
      ])
  }

  @Test func anEndAtMidnightIsTwentyFour() throws {
    let end = try #require(day.interval(in: Self.riga)).end
    let entry = try clocked(day, end.addingTimeInterval(-1_800), minutes: 30)
    #expect(
      try rows([entry]) == [
        "2031-02-03,23:30,24:00,Europe/Riga,+02:00,30,lifeOps,food,,,,dictation,,,"
      ])
  }

  /// 26 October 2031, 04:00 → 03:00: 03:30 comes twice, told apart by the offset.
  @Test func anHourRepeatedInAutumnIsExact() throws {
    let day = try #require(LocalDay(year: 2031, month: 10, day: 26))
    let first = try #require(day.interval(in: Self.riga)).start.addingTimeInterval(3.5 * 3_600)
    let entries = [
      try clocked(day, first, minutes: 15),
      try clocked(day, first.addingTimeInterval(3_600), minutes: 15),
    ]
    #expect(
      try rows(entries).map { $0.components(separatedBy: ",")[1...4].joined(separator: " ") } == [
        "03:30 03:45 Europe/Riga +03:00", "03:30 03:45 Europe/Riga +02:00",
      ])
  }

  /// 30 March 2031, 03:00 → 04:00, and a zone west of UTC with a half hour.
  @Test func springAndANegativeOffsetAreExact() throws {
    let day = try #require(LocalDay(year: 2031, month: 3, day: 30))
    let before = try #require(day.interval(in: Self.riga)).start.addingTimeInterval(2.5 * 3_600)
    let across = try clocked(day, before, minutes: 60)
    #expect(try rows([across])[0].hasPrefix("2031-03-30,02:30,04:30,Europe/Riga,+02:00,60,"))
    let zone = try #require(TimeZone(identifier: "America/St_Johns"))
    let start = try #require(self.day.interval(in: zone)).start
    let west = try TimeEntry.validated(
      day: self.day, clock: ClockSpan(start: start, end: start + 60, timeZone: zone), minutes: 1,
      subject: .lifeOps(.food), source: .dictation)
    #expect(try rows([west])[0].hasPrefix("2031-02-03,00:00,00:01,America/St_Johns,-03:30,1,"))
  }
}
