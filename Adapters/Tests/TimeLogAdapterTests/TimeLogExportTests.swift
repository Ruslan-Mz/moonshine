import Foundation
import MoonShineCore
import Testing

@testable import TimeLogAdapter

/// One export's text into records (AT). Every activity, time and note is invented.
@Suite struct TimeLogExportTests {
  static let header = "Activity type,Duration,From,To,Комментарий,Tags\n"

  func read(_ rows: String, header: String = Self.header) throws(TimeLogUnread) -> [TimeLogRecord] {
    try TimeLogExport.records(Data((header + rows).utf8))
  }

  func refusal(_ rows: String, header: String = Self.header) -> TimeLogUnread? {
    do {
      _ = try read(rows, header: header)
      return nil
    } catch {
      return error
    }
  }

  func wall(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> WallMinute {
    WallMinute(day: LocalDay(year: year, month: month, day: day)!, hour: hour, minute: minute)!
  }

  func row(
    _ activity: String = "Scales", _ duration: String = "0:30",
    _ from: String = "мар. 4, 2031, 09:00 AM", _ to: String = "мар. 4, 2031, 09:30 AM"
  ) -> String { "\(activity),\(duration),\"\(from)\",\"\(to)\",,\n" }

  @Test func theFixtureReadsUpToItsSummary() throws {
    let url = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../../fixtures/timelog/export.csv").standardized
    let records = try TimeLogExport.records(try Data(contentsOf: url))
    #expect(records.map(\.activity) == ["Scales", "Nap", "Tram + walk", "Sketches", "Scales"])
    #expect(
      records[1]
        == TimeLogRecord(
          activity: "Nap", duration: 435, from: wall(2031, 3, 4, 23, 30),
          to: wall(2031, 3, 5, 6, 45)))
    #expect(records[2].from == wall(2031, 3, 4, 12, 10))
    #expect(records[4].from == wall(2031, 1, 10, 0, 0))
  }

  @Test func anExportWithoutASummaryIsRead() throws {
    #expect(try read(row()).count == 1)
    #expect(try read(String(row().dropLast())).count == 1)
    #expect(try read("").isEmpty)
  }

  @Test func whateverFollowsTheEmptyRowIsNotRead() throws {
    for empty in [",\n", ",,,,,\n", "\n"] {
      #expect(try read(row() + empty + "a \"broken\" row,\r\"").count == 1)
    }
  }

  @Test func anotherHeaderIsNoExport() {
    #expect(refusal(row(), header: "Activity type,Duration,From,To,Comment,Tags\n") == .notAnExport)
    #expect(refusal(row(), header: "name;value\n") == .notAnExport)
    #expect(refusal("", header: "") == .notAnExport)
    #expect(refusal(row(), header: "a\"b\n") == .notAnExport)
  }

  @Test func aBrokenRowMakesTheFileUnread() {
    #expect(refusal("Scales,0:30\n") == .malformed)
    #expect(refusal(row() + "Scales,0:30,\"мар. 4, 2031") == .malformed)
    #expect(refusal("\"Scales\"x,0:30,,,,\n") == .malformed)
    #expect(refusal("Sca\"les,0:30,,,,\n") == .malformed)
    #expect(refusal(",0:30,\"мар. 4, 2031, 09:00 AM\",,,\n") == .malformed)
    #expect(refusal(row("Sca\u{7}les")) == .malformed)
    #expect(refusal(row(String(repeating: "a", count: 1025))) == .malformed)
    #expect(refusal(row() + "Scales\r") == .malformed)
    let notText = Data(Self.header.utf8) + Data([0xFF, 0xFE])
    #expect(throws: TimeLogUnread.malformed) { try TimeLogExport.records(notText) }
  }

  @Test func quotedFieldsHoldCommasQuotesAndLineBreaks() throws {
    let records = try read(
      "\"Scales, slow \"\"legato\"\"\",0:30,\"мар. 4, 2031, 09:00 AM\",,\"two\nlines\",\r\n")
    #expect(records.map(\.activity) == ["Scales, slow \"legato\""])
    #expect(records[0].to == nil)
  }

  @Test func tooManyRecordsOrFieldsAreRefused() throws {
    // A small limit: a file at the real one slowed every test beside it on CI (PR #112).
    let three = Data((Self.header + row() + row() + row()).utf8)
    #expect(try TimeLogExport.records(three, maxRecords: 3).count == 3)
    #expect(throws: TimeLogUnread.tooManyRecords) {
      try TimeLogExport.records(three, maxRecords: 2)
    }
    #expect(TimeLogExport.maxRecords == 100_000)
    var fields = CSVRows(String(repeating: ",", count: CSVRows.maxFields - 1))
    #expect(try fields.next()?.count == CSVRows.maxFields)
    var over = CSVRows(String(repeating: ",", count: CSVRows.maxFields))
    #expect(throws: CSVRows.Malformed.self) { try over.next() }
  }

  @Test func aNameIsKeptAsWritten() throws {
    #expect(try read(row("Scales ")).map(\.activity) == ["Scales "])
  }

  @Test func theTwelveHourClock() throws {
    let times = [
      ("12:00 AM", 0, 0), ("12:59 AM", 0, 59), ("1:05 AM", 1, 5), ("12:00 PM", 12, 0),
      ("11:59 PM", 23, 59),
    ]
    for (text, hour, minute) in times {
      #expect(try TimeLogExport.wall("мар. 4, 2031, " + text) == wall(2031, 3, 4, hour, minute))
    }
    #expect(
      try TimeLogExport.wall("мар. 4, 2031, 09:00\u{202F}AM") == wall(2031, 3, 4, 9, 0))
  }

  @Test func everyMonthInRussianAndEnglish() throws {
    let russian = [
      "янв.", "февр.", "марта", "апр.", "мая", "июня", "июля", "авг.", "сент.", "окт.", "нояб.",
      "дек.",
    ]
    let english = [
      "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ]
    for names in [russian, english] {
      for (index, name) in names.enumerated() {
        #expect(
          try TimeLogExport.wall("\(name) 7, 2031, 09:00 AM") == wall(2031, index + 1, 7, 9, 0))
      }
    }
    #expect(try TimeLogExport.wall("мар. 7, 2031, 09:00 AM") == wall(2031, 3, 7, 9, 0))
    #expect(refusal(row("Scales", "0:30", "Mär 4, 2031, 09:00 AM")) == .unknownMonth)
  }

  @Test func aTimeOrADurationThatIsNoneMakesTheFileUnread() {
    for text in [
      "мар. 32, 2031, 09:00 AM", "февр. 30, 2031, 09:00 AM", "мар. 4, 31, 09:00 AM",
      "мар. 4, 2031, 13:00 PM", "мар. 4, 2031, 0:10 AM", "мар. 4, 2031, 09:60 AM",
      "мар. 4, 2031, 09:00", "мар. 4, 2031, 09:00 am", "мар. +4, 2031, 09:00 AM", "2031-03-04", "",
    ] {
      #expect(refusal(row("Scales", "0:30", text)) == .invalidTime, "\(text)")
    }
    for text in ["", "30", "0:60", "0:3", "-1:00", "+1:00", "99999:00", "1:00:00"] {
      #expect(refusal(row("Scales", text)) == .invalidDuration, "\(text)")
    }
    #expect(TimeLogExport.duration("9999:59") == 599_999)
  }

  /// Rule 5: a refusal is a kind, and no comment or tag reaches a record.
  @Test func noCommentReachesARecord() throws {
    let records = try read(
      "Scales,0:30,\"мар. 4, 2031, 09:00 AM\",\"мар. 4, 2031, 09:30 AM\",secret note,secret tag\n")
    #expect(records.count == 1)
    #expect(!String(describing: records).contains("secret"))
  }
}
