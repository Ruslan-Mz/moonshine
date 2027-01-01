import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// The retention rule for aTimeLogger's entries (spec AT): which export gives a day, what a
/// re-export removes, what an unread export freezes and what `from` moved later clears. Every
/// activity and time is invented; the zone is Riga's, as in `TimeLogRowsTests`.
@Suite struct TimeLogStoreChangeTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  static let berlin = TimeZone(identifier: "Europe/Berlin")!
  static let violin = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)
  static let recorded = Date(timeIntervalSince1970: 1_950_000_000)
  static let rules = [
    TimeLogRule(activity: "Scales", target: .line("violin"), also: [], background: false),
    TimeLogRule(activity: "Nap", target: .lifeOps(.sleep), also: [], background: false),
    TimeLogRule(activity: "Etudes", target: .line("gone"), also: [], background: false),
  ]

  static func mapping(from: LocalDay = day(2, 1), zone: TimeZone = riga) -> TimeLogMapping {
    try! TimeLogMapping.validated(from: from, timeZone: zone, rules: rules)
  }

  static func day(_ month: Int, _ day: Int) -> LocalDay {
    LocalDay(year: 2031, month: month, day: day)!
  }

  func record(
    _ activity: String, _ start: LocalDay, _ from: String, _ to: String, _ duration: Int,
    end: LocalDay? = nil
  ) -> TimeLogRecord {
    func wall(_ day: LocalDay, _ time: String) -> WallMinute {
      let parts = time.split(separator: ":").map { Int($0)! }
      return WallMinute(day: day, hour: parts[0], minute: parts[1])!
    }
    return TimeLogRecord(
      activity: activity, duration: duration, from: wall(start, from), to: wall(end ?? start, to))
  }

  func read(
    _ exports: [[TimeLogRecord]], unread: [TimeLogUnread: Int] = [:],
    mapping: TimeLogMapping = mapping()
  ) -> TimeLogImport {
    TimeLogRows.read(
      TimeLogSnapshot(records: exports, unread: unread), mapping: mapping,
      lines: ["violin": Self.violin])
  }

  func rows(_ entries: [TimeEntry], unreadable: [UnreadableRow<TimeEntry>] = []) -> TimeRows<
    TimeEntry
  > {
    TimeRows(
      rows: entries.map {
        StoredRow(id: TimeEntryID.generate(), value: $0, recordedAt: Self.recorded)
      }, problems: unreadable)
  }

  /// What the store holds after `change`: `stored` less its removals, plus its inserts.
  func after(_ stored: TimeRows<TimeEntry>, _ change: TimeChange) -> [TimeEntry] {
    let removed = Set(change.removedEntries)
    return stored.rows.filter { !removed.contains($0.id) }.map(\.value)
      + change.insertedEntries.map(\.value)
  }

  /// `Scales 09:00 30`, sorted.
  func words(_ entries: [TimeEntry]) -> [String] {
    entries.map { entry in
      guard let key = entry.sourceKey, let start = key.start else {
        return "\(entry.source.rawValue) \(entry.minutes)"
      }
      return "\(key.item) " + String(format: "%02d:%02d", start.hour, start.minute)
        + " \(entry.minutes)"
    }.sorted()
  }

  func change(
    _ imported: TimeLogImport, stored: TimeRows<TimeEntry>, before: TimeRows<TimeEntry>? = nil,
    from: LocalDay = day(2, 1)
  ) -> (change: TimeChange, counts: TimeLogStoreCounts) {
    TimeLogStoreChange.change(imported, stored: stored, before: before, from: from)
  }

  func entries(_ imported: TimeLogImport, _ day: LocalDay) -> [TimeEntry] {
    imported.days[day]?.entries ?? []
  }

  // MARK: One export over another

  /// Plan test 1: one entry deleted and one moved in aTimeLogger.
  @Test func theNewExportGivesTheWholeDay() throws {
    let d = Self.day(3, 4)
    let first = read([
      [record("Scales", d, "09:00", "09:30", 30), record("Nap", d, "13:00", "13:20", 20)]
    ])
    let stored = rows(entries(first, d))
    let second = read([[record("Scales", d, "10:00", "10:30", 30)]])
    let (change, counts) = change(second, stored: stored)
    #expect(words(after(stored, change)) == ["Scales 10:00 30"])
    #expect(counts.inserted == 1 && counts.removed == 2 && counts.replaced == 0)
  }

  @Test func theSameExportAgainChangesNothing() throws {
    let d = Self.day(3, 4)
    let imported = read([[record("Scales", d, "09:00", "09:30", 30)]])
    let (change, counts) = change(imported, stored: rows(entries(imported, d)))
    #expect(change.isEmpty)
    #expect(counts.unchanged == 1)
  }

  @Test func aChangedEndIsReplacedUnderANewID() throws {
    let d = Self.day(3, 4)
    let stored = rows(entries(read([[record("Scales", d, "09:00", "09:30", 30)]]), d))
    let (change, counts) = change(
      read([[record("Scales", d, "09:00", "09:45", 45)]]), stored: stored)
    #expect(change.removedEntries == stored.rows.map(\.id))
    #expect(words(change.insertedEntries.map(\.value)) == ["Scales 09:00 45"])
    #expect(counts.replaced == 1)
  }

  /// Plan test 3: two exports of different days, both new to the store.
  @Test func twoExportsBetweenTwoImportsAreBothStored() {
    let (a, b) = (Self.day(3, 4), Self.day(3, 5))
    let imported = read([
      [record("Scales", b, "09:00", "09:30", 30)], [record("Scales", a, "09:00", "09:20", 20)],
    ])
    let (change, _) = change(imported, stored: rows([]))
    #expect(words(change.insertedEntries.map(\.value)) == ["Scales 09:00 20", "Scales 09:00 30"])
  }

  /// Plan test 10: the step never looks at another source's rows.
  @Test func anotherSourcesRowsAreNeverTouched() throws {
    let d = Self.day(3, 4)
    let workbook = try TimeEntry.validated(
      day: d, clock: nil, minutes: 40, subject: .line(Self.violin), source: .excel,
      sourceKey: SourceKey.workbook(day: d, section: nil, group: "Music", item: "Scales"))
    let stored = rows([workbook])
    let (change, _) = change(read([[record("Scales", d, "09:00", "09:30", 30)]]), stored: stored)
    #expect(change.removedEntries.isEmpty)
    #expect(change.insertedEntries.count == 1)
  }

  // MARK: Night pieces

  /// Plan test 2: a week exported on Sunday at 21:00, then the next week's export, which starts
  /// with that night's sleep. Sunday keeps its entries and gains 23:00–24:00.
  @Test func aNightAtTheNextExportsStartJoinsTheStoredDay() {
    let (sunday, monday) = (Self.day(3, 9), Self.day(3, 10))
    let old = [record("Scales", sunday, "09:00", "09:30", 30)]
    let stored = rows(entries(read([old]), sunday))
    let next = [
      record("Nap", sunday, "23:00", "06:45", 465, end: monday),
      record("Scales", monday, "09:00", "09:20", 20),
    ]
    let (change, counts) = change(read([next, old]), stored: stored)
    #expect(
      words(after(stored, change).filter { $0.day == sunday }) == [
        "Nap 23:00 60", "Scales 09:00 30",
      ])
    #expect(counts.removed == 0)
  }

  /// The mirror case: an export without the record that began the evening before keeps the
  /// stored 00:00–06:45.
  @Test func aStoredMorningPieceStaysWhenTheExportStartsAfterIt() {
    let (sunday, monday) = (Self.day(3, 9), Self.day(3, 10))
    let night = read([
      [
        record("Nap", sunday, "23:00", "06:45", 465, end: monday),
        record("Scales", monday, "09:00", "09:20", 20),
      ]
    ])
    let stored = rows(entries(night, sunday) + entries(night, monday))
    let later = read([[record("Scales", monday, "09:00", "09:30", 30)]])
    let (change, counts) = change(later, stored: stored)
    #expect(
      words(after(stored, change).filter { $0.day == monday }) == [
        "Nap 00:00 405", "Scales 09:00 30",
      ])
    #expect(counts.replaced == 1 && counts.removed == 0)
  }

  @Test func aStoredMorningPieceThatOverlapsGoesAndIsCounted() {
    let (sunday, monday) = (Self.day(3, 9), Self.day(3, 10))
    let night = read([[record("Nap", sunday, "23:00", "06:45", 465, end: monday)]])
    let stored = rows(entries(night, monday))
    let later = read([[record("Scales", monday, "06:00", "06:30", 30)]])
    let (change, counts) = change(later, stored: stored)
    #expect(words(after(stored, change)) == ["Scales 06:00 30"])
    #expect(counts.removed == 1 && counts.nightPiecesNotUsed == 1)
  }

  @Test func aStoredPieceInsideTheExportsRangeGoesWhenTheRecordIsGone() {
    let (monday, tuesday) = (Self.day(3, 10), Self.day(3, 11))
    let night = read([[record("Nap", monday, "23:00", "06:45", 465, end: tuesday)]])
    let stored = rows(entries(night, monday) + entries(night, tuesday))
    // The export holds Monday and Tuesday whole, and the night is no longer in it.
    let later = read([
      [
        record("Scales", monday, "09:00", "09:30", 30),
        record("Scales", tuesday, "09:00", "09:30", 30),
      ]
    ])
    let (change, _) = change(later, stored: stored)
    #expect(words(after(stored, change)) == ["Scales 09:00 30", "Scales 09:00 30"])
  }

  // MARK: Days that keep what is stored

  /// Plan test 4: an export not read (only in the cloud, broken, another header).
  @Test func whileAnExportIsNotReadAStoredDayIsKeptAndAnEmptyOneFilled() {
    let (a, b) = (Self.day(3, 4), Self.day(3, 5))
    let stored = rows(entries(read([[record("Scales", a, "09:00", "09:30", 30)]]), a))
    let imported = read(
      [[record("Scales", a, "10:00", "10:30", 30), record("Scales", b, "09:00", "09:20", 20)]],
      unread: [.notDownloaded: 1])
    let (change, counts) = change(imported, stored: stored)
    #expect(change.removedEntries.isEmpty)
    #expect(words(change.insertedEntries.map(\.value)) == ["Scales 09:00 20"])
    #expect(counts.keptWhileNotRead == 1)
  }

  /// Plan test 12: a record over midnight whose line left the budget note.
  @Test func aDayWithAProblemRemovesNothing() {
    let (a, b) = (Self.day(3, 4), Self.day(3, 5))
    let base = read([
      [record("Scales", a, "09:00", "09:30", 30), record("Scales", b, "09:00", "09:30", 30)]
    ])
    let stored = rows(entries(base, a) + entries(base, b))
    let imported = read([
      [
        record("Etudes", a, "22:00", "01:00", 180, end: b),
        record("Scales", b, "10:00", "10:30", 30),
      ]
    ])
    let (change, counts) = change(imported, stored: stored)
    #expect(change.removedEntries.isEmpty)
    #expect(counts.unknownLineDays == 2)
    #expect(words(after(stored, change)).count == 3)
  }

  @Test func aDayWithAStoredRowThatDoesNotReadIsLeftAlone() {
    let d = Self.day(3, 4)
    let broken = UnreadableRow<TimeEntry>(
      id: .generate(), day: d, problem: .unreadable(column: "time_entry.source"))
    let imported = read([[record("Scales", d, "09:00", "09:30", 30)]])
    let (change, counts) = change(imported, stored: rows([], unreadable: [broken]))
    #expect(change.isEmpty)
    #expect(counts.leftAlone == 1)
  }

  // MARK: The cutover and the zone

  /// Plan test 13: `from` moved later clears what was stored before it.
  @Test func fromMovedLaterRemovesTheDaysBeforeIt() {
    let (january, march) = (Self.day(1, 20), Self.day(3, 4))
    let trial = read(
      [[record("Scales", january, "09:00", "09:30", 30)]],
      mapping: Self.mapping(from: Self.day(1, 1)))
    let before = rows(entries(trial, january))
    let imported = read([[record("Scales", march, "09:00", "09:30", 30)]])
    let (change, counts) = change(imported, stored: rows([]), before: before)
    #expect(change.removedEntries == before.rows.map(\.id))
    #expect(counts.removed == 1)
  }

  /// PR #113 round 1: the clear-out leaves other sources' history alone, and a day before `from`
  /// with a stored row that does not read is left as stored and counted.
  @Test func fromMovedLaterKeepsOtherSourcesAndDaysThatDoNotRead() throws {
    let (january, earlier, march) = (Self.day(1, 20), Self.day(1, 10), Self.day(3, 4))
    let trial = read(
      [
        [
          record("Scales", january, "09:00", "09:30", 30),
          record("Scales", earlier, "09:00", "09:30", 30),
        ]
      ],
      mapping: Self.mapping(from: Self.day(1, 1)))
    let workbook = try TimeEntry.validated(
      day: january, clock: nil, minutes: 40, subject: .line(Self.violin), source: .excel,
      sourceKey: SourceKey.workbook(day: january, section: nil, group: "Music", item: "Scales"))
    let broken = UnreadableRow<TimeEntry>(
      id: .generate(), day: earlier, problem: .unreadable(column: "time_entry.source"))
    let before = rows(
      entries(trial, january) + entries(trial, earlier) + [workbook], unreadable: [broken])
    let imported = read([[record("Scales", march, "09:00", "09:30", 30)]])
    let (change, counts) = change(imported, stored: rows([]), before: before)
    #expect(change.removedEntries == [before.rows[0].id])
    #expect(counts.removed == 1 && counts.leftAlone == 1)
  }

  // MARK: The evening piece

  /// PR #113 round 1: the export that gives Sunday ends before its night, so the stored
  /// 23:00–24:00 piece stays; one that an entry overlaps goes, and is counted.
  @Test func aStoredEveningPieceStaysWhenTheExportEndsBeforeIt() {
    let (sunday, monday) = (Self.day(3, 9), Self.day(3, 10))
    let night = read([[record("Nap", sunday, "23:00", "06:45", 465, end: monday)]])
    let stored = rows(entries(night, sunday))
    let earlier = read([[record("Scales", sunday, "09:00", "09:30", 30)]])
    let (kept, keptCounts) = change(earlier, stored: stored)
    #expect(
      words(after(stored, kept)) == ["Nap 23:00 60", "Scales 09:00 30"])
    #expect(keptCounts.removed == 0)
    let overlapping = read([[record("Scales", sunday, "23:30", "23:50", 20)]])
    let (gone, goneCounts) = change(overlapping, stored: stored)
    #expect(words(after(stored, gone)) == ["Scales 23:30 20"])
    #expect(goneCounts.removed == 1 && goneCounts.nightPiecesNotUsed == 1)
  }

  @Test func fromMovedLaterRemovesNothingWhileAnExportIsNotRead() {
    let january = Self.day(1, 20)
    let trial = read(
      [[record("Scales", january, "09:00", "09:30", 30)]],
      mapping: Self.mapping(from: Self.day(1, 1)))
    let imported = read([[]], unread: [.malformed: 1])
    let (change, _) = change(imported, stored: rows([]), before: rows(entries(trial, january)))
    #expect(change.removedEntries.isEmpty)
  }

  /// A corrected zone keeps every key, so the entries are replaced, never doubled; a day with a
  /// problem too.
  @Test func aChangedZoneReplacesAndDoublesNothing() {
    let d = Self.day(3, 4)
    let stored = rows(
      entries(read([[record("Scales", d, "09:00", "09:30", 30)]], mapping: Self.mapping()), d))
    let imported = read(
      [
        [
          record("Scales", d, "09:00", "09:30", 30),
          record("Etudes", d, "11:00", "11:30", 30),
        ]
      ], mapping: Self.mapping(zone: Self.berlin))
    let (change, counts) = change(imported, stored: stored)
    #expect(counts.replaced == 1 && counts.inserted == 0)
    #expect(after(stored, change).count == 1)
  }
}
