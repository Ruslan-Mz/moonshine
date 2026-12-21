import Foundation
import Testing

@testable import MoonShineCore

/// The names, the due rule and the retention of the store's copies (BK). Invented dates.
@Suite struct StoreCopiesTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!

  func date(_ text: String) throws -> Date {
    try #require(try name(text).date(in: Self.riga))
  }

  func name(_ stamp: String) throws -> StoreCopyName {
    try #require(StoreCopyName(fileName: "MoonShine-\(stamp).sqlite"))
  }

  @Test func aNameReadsBackAsItWasWritten() throws {
    let made = try #require(
      Calendar.iso8601(in: Self.riga).date(
        from: DateComponents(year: 2031, month: 2, day: 3, hour: 9, minute: 5, second: 3)))
    let name = try #require(StoreCopyName(at: made, timeZone: Self.riga))
    #expect(name.fileName == "MoonShine-2031-02-03-090503.sqlite")
    #expect(StoreCopyName(fileName: name.fileName) == name)
    #expect(name.date(in: Self.riga) == made)
  }

  @Test(arguments: [
    "MoonShine.sqlite", "MoonShine-2031-02-30-090503.sqlite", "MoonShine-2031-02-03-240000.sqlite",
    "MoonShine-2031-02-03-096003.sqlite", "MoonShine-2031-02-03-090560.sqlite",
    "MoonShine-2031-02-03-090503 2.sqlite", "MoonShine-2031-02-03-090503.sqlite-wal",
    "MoonShine-2031-02-03-90503.sqlite", "MoonShine-2031-02-03-+90503.sqlite",
    ".MoonShine-2031-02-03-090503.sqlite.partial", "moonshine-2031-02-03-090503.sqlite",
    "MoonShine-2031-02-03-٠٩٠٥٠٣.sqlite", "MoonShine-2031-02-03.sqlite",
  ])
  func anyOtherNameIsNotOurs(_ fileName: String) {
    // The well-formed neighbour does read, so a parser that refuses everything fails here.
    #expect(StoreCopyName(fileName: "MoonShine-2031-02-03-090503.sqlite") != nil)
    #expect(StoreCopyName(fileName: fileName) == nil)
  }

  @Test func aCopyIsDueAfterSixHoursAndWithNone() throws {
    let nine = try name("2031-02-03-090000")
    let due = { (names: [StoreCopyName], now: String) in
      StoreCopies.isDue(names, now: try date(now), timeZone: Self.riga)
    }
    #expect(try due([], "2031-02-03-090000"))
    #expect(try !due([nine], "2031-02-03-145959"))
    #expect(try due([nine], "2031-02-03-150000"))
    #expect(try !due([name("2031-02-02-230000")], "2031-02-03-010000"))
  }

  @Test func aCopyDatedAheadIsNeverTheNewest() throws {
    let names = [try name("2031-02-03-090000"), try name("2032-01-01-000000")]
    let now = try date("2031-02-03-160000")
    #expect(StoreCopies.latest(names, now: now, timeZone: Self.riga) == names[0])
    #expect(StoreCopies.isDue(names, now: now, timeZone: Self.riga))
  }

  /// 40 days with two copies each, 1 March to 9 April: the 30 newest days begin on 11 March.
  @Test func theThirtyNewestDaysAndEachMonthsFirstCopyStay() throws {
    let first = try #require(LocalDay(year: 2031, month: 3, day: 1))
    let names = try (0..<40).flatMap { offset in
      let day = try #require(first.adding(days: offset))
      return [try name("\(day)-080000"), try name("\(day)-200000")]
    }
    let ahead = try name("2031-12-01-080000")
    let gone = StoreCopies.expired(
      names + [ahead], now: try date("2031-04-09-210000"), timeZone: Self.riga)
    let expected = names.filter { $0.day.month == 3 && $0.day.day <= 10 }
      .filter { $0.fileName != "MoonShine-2031-03-01-080000.sqlite" }
    #expect(gone.sorted() == expected.sorted())
    #expect(gone.count == 19)
  }

  /// Days without a copy do not count, so a long absence deletes nothing.
  @Test func thirtyDaysThatHaveACopyStayHoweverOld() throws {
    let names = try (1...28).map { try name(String(format: "2030-05-%02d-080000", $0)) }
    let now = try date("2031-02-03-090000")
    let new = try name("2031-02-03-090000")
    #expect(StoreCopies.expired(names + [new], now: now, timeZone: Self.riga).isEmpty)
    let more = try (1...3).map { try name("2030-06-0\($0)-080000") }
    #expect(
      StoreCopies.expired(names + more + [new], now: now, timeZone: Self.riga).sorted()
        == [try name("2030-05-02-080000")])
  }

  @Test func underHalfTheEntriesHoldsDeletion() {
    #expect(StoreCopies.holdsDeletion(liveEntries: 49, earlier: 100))
    #expect(StoreCopies.holdsDeletion(liveEntries: 0, earlier: 1))
    #expect(!StoreCopies.holdsDeletion(liveEntries: 50, earlier: 100))
    #expect(!StoreCopies.holdsDeletion(liveEntries: 0, earlier: 0))
  }
}
