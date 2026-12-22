import Foundation
import Testing

@testable import MoonShineCore

/// The names, the due rule and the retention of the store's copies (BK). Invented dates.
@Suite struct StoreCopiesTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!

  func date(_ text: String) throws -> Date {
    try name(text).instant
  }

  /// `2031-02-03-091503`, at +0200 unless the stamp has its own offset.
  func name(_ stamp: String) throws -> StoreCopyName {
    let stamp = stamp.count == 17 ? stamp + "+0200" : stamp
    return try #require(StoreCopyName(fileName: "MoonShine-\(stamp).sqlite"))
  }

  @Test func aNameReadsBackAsItWasWritten() throws {
    let made = try #require(
      Calendar.iso8601(in: Self.riga).date(
        from: DateComponents(year: 2031, month: 2, day: 3, hour: 9, minute: 5, second: 3)))
    let name = try #require(StoreCopyName(at: made, timeZone: Self.riga))
    #expect(name.fileName == "MoonShine-2031-02-03-090503+0200.sqlite")
    #expect(StoreCopyName(fileName: name.fileName) == name)
    #expect(name.instant == made)
    for (zone, stamp) in [
      ("America/St_Johns", "2031-02-03-033503-0330"), ("Asia/Kathmandu", "2031-02-03-125003+0545"),
      ("GMT", "2031-02-03-070503+0000"),
    ] {
      let elsewhere = try #require(TimeZone(identifier: zone))
      let same = try #require(StoreCopyName(at: made, timeZone: elsewhere))
      #expect(same.fileName == "MoonShine-\(stamp).sqlite")
      #expect(try self.name(stamp).instant == made)
    }
  }

  @Test(arguments: [
    "MoonShine.sqlite", "MoonShine-2031-02-30-090503+0200.sqlite",
    "MoonShine-2031-02-03-240000+0200.sqlite", "MoonShine-2031-02-03-096003+0200.sqlite",
    "MoonShine-2031-02-03-090560+0200.sqlite", "MoonShine-2031-02-03-090503+0200 2.sqlite",
    "MoonShine-2031-02-03-090503+0200.sqlite-wal", "MoonShine-2031-02-03-90503+0200.sqlite",
    "MoonShine-2031-02-03-+90503+0200.sqlite", "MoonShine-2031-02-03-090503.sqlite",
    "MoonShine-2031-02-03-090503-0000.sqlite", "MoonShine-2031-02-03-090503+0260.sqlite",
    "MoonShine-2031-02-03-090503+1900.sqlite", "MoonShine-2031-02-03-090503 0200.sqlite",
    "MoonShine-2031-02-03-090503++200.sqlite", "MoonShine-2031-02-03-090503+02:00.sqlite",
    ".MoonShine-2031-02-03-090503+0200.sqlite.partial",
    "moonshine-2031-02-03-090503+0200.sqlite", "MoonShine-2031-02-03-٠٩٠٥٠٣+0200.sqlite",
    "MoonShine-2031-02-03.sqlite",
  ])
  func anyOtherNameIsNotOurs(_ fileName: String) {
    // The well-formed neighbour does read, so a parser that refuses everything fails here.
    #expect(StoreCopyName(fileName: "MoonShine-2031-02-03-090503+0200.sqlite") != nil)
    #expect(StoreCopyName(fileName: fileName) == nil)
  }

  @Test func aCopyIsDueAfterSixHoursAndWithNone() throws {
    let nine = try name("2031-02-03-090000")
    let due = { (names: [StoreCopyName], now: String) in
      StoreCopies.isDue(names, now: try date(now))
    }
    #expect(try due([], "2031-02-03-090000"))
    #expect(try !due([nine], "2031-02-03-145959"))
    #expect(try due([nine], "2031-02-03-150000"))
    #expect(try !due([name("2031-02-02-230000")], "2031-02-03-010000"))
  }

  @Test func aCopyDatedAheadIsNeverTheNewest() throws {
    let names = [try name("2031-02-03-090000"), try name("2032-01-01-000000")]
    let now = try date("2031-02-03-160000")
    #expect(StoreCopies.latest(names, now: now) == names[0])
    #expect(StoreCopies.isDue(names, now: now))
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
      names + [ahead], now: try date("2031-04-09-210000"))
    let expected = names.filter { $0.day.month == 3 && $0.day.day <= 10 }
      .filter { $0.fileName != "MoonShine-2031-03-01-080000+0200.sqlite" }
    #expect(gone.sorted() == expected.sorted())
    #expect(gone.count == 19)
  }

  /// Days without a copy do not count, so a long absence deletes nothing.
  @Test func thirtyDaysThatHaveACopyStayHoweverOld() throws {
    let names = try (1...28).map { try name(String(format: "2030-05-%02d-080000", $0)) }
    let now = try date("2031-02-03-090000")
    let new = try name("2031-02-03-090000")
    #expect(StoreCopies.expired(names + [new], now: now).isEmpty)
    let more = try (1...3).map { try name("2030-06-0\($0)-080000") }
    #expect(
      StoreCopies.expired(names + more + [new], now: now).sorted()
        == [try name("2030-05-02-080000")])
  }

  /// A flight from Moscow to New York, eight hours west, looked at every hour for three days: no
  /// gap is longer than six hours (PR #110 round 1; by the wall clock it was fourteen).
  @Test func aFlightWestLeavesNoLongerGap() throws {
    let moscow = try #require(TimeZone(identifier: "Europe/Moscow"))
    let newYork = try #require(TimeZone(identifier: "America/New_York"))
    let start = try date("2031-02-03-090000+0300")
    var names: [StoreCopyName] = []
    for hour in 0..<72 {
      let now = start.addingTimeInterval(Double(hour) * 3_600)
      guard StoreCopies.isDue(names, now: now) else { continue }
      names.append(try #require(StoreCopyName(at: now, timeZone: hour < 25 ? moscow : newYork)))
      #expect(StoreCopies.latest(names, now: now) == names.last)
    }
    let gaps = zip(names, names.dropFirst()).map { $1.instant.timeIntervalSince($0.instant) }
    #expect(names.count == 12)
    #expect(gaps.allSatisfy { $0 == StoreCopies.interval })
  }

  /// Names with two offsets do not sort in time: the month's first copy and the newest days are
  /// the instants', not the texts'.
  @Test func retentionGoesByTheInstantNotByTheName() throws {
    // 06:00 and 07:00 UTC; the later one's name sorts first.
    let first = try name("2031-02-01-090000+0300")
    let second = try name("2031-02-01-020000-0500")
    #expect(first < second && second.fileName < first.fileName)
    let later = try (1...30).map { try name(String(format: "2031-03-%02d-080000-0500", $0)) }
    let now = try date("2031-03-30-120000-0500")
    #expect(StoreCopies.expired([second, first] + later, now: now) == [second])
    #expect(StoreCopies.latest([first, second], now: now) == second)
  }

  @Test func underHalfTheEntriesHoldsDeletion() {
    #expect(StoreCopies.holdsDeletion(liveEntries: 49, earlier: 100))
    #expect(StoreCopies.holdsDeletion(liveEntries: 0, earlier: 1))
    #expect(!StoreCopies.holdsDeletion(liveEntries: 50, earlier: 100))
    #expect(!StoreCopies.holdsDeletion(liveEntries: 0, earlier: 0))
  }
}
