import Foundation
import Testing

@testable import MoonShineCore

/// The boundary-day function and `DayBoundaries.resolve` (spec LT2b). Invented data only.
@Suite struct DayBoundariesTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  static let tokyo = TimeZone(identifier: "Asia/Tokyo")!
  let day = LocalDay(year: 2031, month: 3, day: 4)!
  let next = LocalDay(year: 2031, month: 3, day: 5)!
  let before = LocalDay(year: 2031, month: 3, day: 3)!

  private func at(
    _ day: LocalDay, _ hour: Int, _ minute: Int = 0, in zone: TimeZone = riga
  ) -> Date {
    Calendar.iso8601(in: zone).date(
      from: DateComponents(
        year: day.year, month: day.month, day: day.day, hour: hour, minute: minute))!
  }

  private func row(
    _ kind: DayBoundary.Kind, _ instant: Date, _ source: DayBoundary.Source, on day: LocalDay,
    recorded: TimeInterval = 0
  ) throws -> StoredRow<DayBoundary> {
    StoredRow(
      id: .generate(),
      value: try DayBoundary.validated(
        kind: kind, at: instant, timeZone: Self.riga, day: day, source: source),
      recordedAt: Date(timeIntervalSince1970: recorded))
  }

  private func sleep(
    _ day: LocalDay, _ start: Date, _ end: Date, subject: TimeSubject = .lifeOps(.sleep),
    in zone: TimeZone = riga
  ) throws -> StoredRow<TimeEntry> {
    StoredRow(
      id: .generate(),
      value: try TimeEntry.validated(
        day: day, clock: ClockSpan(start: start, end: end, timeZone: zone),
        minutes: Int(end.timeIntervalSince(start) / 60), subject: subject, source: .timer),
      recordedAt: Date(timeIntervalSince1970: 0))
  }

  private func resolve(
    _ boundaries: [StoredRow<DayBoundary>] = [], entries: [StoredRow<TimeEntry>] = [],
    boundaryProblems: [UnreadableRow<DayBoundary>] = [],
    entryProblems: [UnreadableRow<TimeEntry>] = [], day: LocalDay? = nil,
    timeZone: TimeZone = riga
  ) -> DayBoundaries {
    DayBoundaries.resolve(
      day: day ?? self.day, boundaries: TimeRows(rows: boundaries, problems: boundaryProblems),
      entries: TimeRows(rows: entries, problems: entryProblems), window: .standard,
      timeZone: timeZone)
  }

  // MARK: - The boundary's day

  @Test func aBedBeforeSixBelongsToTheDayBefore() {
    func bed(_ hour: Int, _ minute: Int) -> LocalDay? {
      DayBoundary.day(for: .bed, at: at(day, hour, minute), in: Self.riga)
    }
    #expect(bed(0, 0) == before)
    #expect(bed(5, 59) == before)
    #expect(bed(6, 0) == day)
    #expect(bed(23, 10) == day)
    #expect(DayBoundary.day(for: .wake, at: at(day, 4), in: Self.riga) == day)
    // The same instant is 11:59 in Tokyo.
    #expect(DayBoundary.day(for: .bed, at: at(day, 4, 59), in: Self.tokyo) == day)
  }

  /// Riga skips 03:00–04:00 on 2031-03-30 and repeats it on 2031-10-26: six is the clock's six,
  /// five and seven hours after midnight.
  @Test func sixIsTheClocksSixOnDaylightSavingNights() throws {
    for (month, date, hours) in [(3, 30, 5.0), (10, 26, 7.0)] {
      let changed = try #require(LocalDay(year: 2031, month: month, day: date))
      let six = at(changed, 0).addingTimeInterval(hours * 3_600)
      #expect(DayBoundary.day(for: .bed, at: six, in: Self.riga) == changed)
      #expect(
        DayBoundary.day(for: .bed, at: six.addingTimeInterval(-60), in: Self.riga)
          == changed.previous)
    }
  }

  /// Samoa skipped 2011-12-30. The day given is always one `validated` takes.
  @Test func aBedPastASkippedDayGoesToTheDayBeforeIt() throws {
    let apia = try #require(TimeZone(identifier: "Pacific/Apia"))
    let last = try #require(LocalDay(year: 2011, month: 12, day: 31))
    let instant = at(last, 0, 30, in: apia)
    let given = try #require(DayBoundary.day(for: .bed, at: instant, in: apia))
    #expect(given == LocalDay(year: 2011, month: 12, day: 29))
    _ = try DayBoundary.validated(
      kind: .bed, at: instant, timeZone: apia, day: given, source: .dictation)
  }

  // MARK: - resolve

  @Test func healthComesBeforeALaterDictatedBoundary() throws {
    let found = resolve([
      try row(.wake, at(day, 6, 41), .health, on: day, recorded: 1),
      try row(.wake, at(day, 6, 50), .dictation, on: day, recorded: 2),
      try row(.bed, at(next, 0, 20), .dictation, on: day, recorded: 2),
      try row(.bed, at(day, 23, 50), .health, on: day, recorded: 1),
    ])
    #expect(found.wake == .init(at: at(day, 6, 41), source: .health))
    #expect(found.bed == .init(at: at(day, 23, 50), source: .health))
    #expect(!found.incomplete)
  }

  @Test func theDictatedBoundaryConfirmedLastWins() throws {
    let late = try row(.wake, at(day, 6, 50), .dictation, on: day, recorded: 9)
    let early = try row(.wake, at(day, 7, 10), .dictation, on: day, recorded: 3)
    #expect(resolve([late, early]).wake?.at == at(day, 6, 50))
    // At one recorded time, the later in the store's order.
    let tie = try row(.wake, at(day, 7, 30), .dictation, on: day, recorded: 9)
    #expect(resolve([late, tie]).wake?.at == at(day, 7, 30))
    // Undone: the earlier one is back.
    #expect(resolve([early]).wake?.at == at(day, 7, 10))
  }

  /// U-19b: of what he said himself, typed or dictated, the one confirmed last; Health's before.
  @Test func typedAndDictatedAreOneOrderAfterHealth() throws {
    let typed = try row(.wake, at(day, 6, 30), .manual, on: day, recorded: 5)
    let told = try row(.wake, at(day, 6, 55), .dictation, on: day, recorded: 8)
    #expect(resolve([typed, told]).wake == .init(at: at(day, 6, 55), source: .dictation))
    let later = try row(.wake, at(day, 7, 5), .manual, on: day, recorded: 9)
    #expect(resolve([later, told, typed]).wake == .init(at: at(day, 7, 5), source: .manual))
    let health = try row(.wake, at(day, 6, 41), .health, on: day, recorded: 1)
    #expect(resolve([later, health]).wake?.source == .health)
  }

  /// A cell of `Every day` holds a stored time only, never a Sleep's end or the day window's start.
  @Test func onlyAStoredBoundaryIsAStoredTime() throws {
    #expect(resolve().storedWake == nil)
    #expect(resolve(entries: [try sleep(day, at(day, 0), at(day, 6))]).storedWake == nil)
    for source in [DayBoundary.Source.health, .dictation, .manual] {
      let found = resolve([
        try row(.wake, at(day, 7), source, on: day), try row(.bed, at(day, 23), source, on: day),
      ])
      #expect(found.storedWake == at(day, 7))
      #expect(found.storedBed == at(day, 23))
    }
  }

  @Test func otherDaysAreLeftOut() throws {
    let found = resolve(
      [try row(.wake, at(next, 7), .health, on: next)],
      entries: [try sleep(next, at(next, 0), at(next, 6))],
      boundaryProblems: [
        UnreadableRow(id: .generate(), day: next, problem: .unreadable(column: "c"))
      ],
      entryProblems: [
        UnreadableRow(id: .generate(), day: next, problem: .unreadable(column: "c"))
      ])
    #expect(found.wake == .init(at: at(day, 8), source: .dayWindow))
    #expect(found.bed == nil)
    #expect(!found.incomplete)
  }

  @Test func aWakeFallsBackToASleepBeforeTheDayBeganAndANapNeverMovesIt() throws {
    let night = try sleep(day, at(day, 0), at(day, 6, 40))
    let tea = try sleep(day, at(day, 7), at(day, 7, 20), subject: .lifeOps(.food))
    let nap = try sleep(day, at(day, 14), at(day, 14, 30))
    let evening = try sleep(day, at(day, 23), at(next, 0))
    let food = try sleep(day, at(day, 5), at(day, 5, 30), subject: .lifeOps(.food))
    let found = resolve(entries: [nap, food, evening, tea, night])
    #expect(found.wake == .init(at: at(day, 6, 40), source: .sleepEntry))
    // No bed from a Sleep entry until P2-R2 (owner, 2026-12-21).
    #expect(found.bed == nil)
    let dictated = try row(.wake, at(day, 7), .dictation, on: day)
    #expect(resolve([dictated], entries: [night]).wake?.source == .dictation)
  }

  // MARK: - Which Sleep wakes the day (PR #149 round 1)

  /// A Sleep entry wakes the day when no other record of the day starts from 06:00 to it.
  @Test func aNapAfterARecordFromSixIsNoWake() throws {
    let work = try sleep(day, at(day, 8), at(day, 12), subject: .lifeOps(.house))
    let nap = try sleep(day, at(day, 14), at(day, 14, 30))
    #expect(resolve(entries: [nap, work]).wake?.source == .dayWindow)
    // A record from 06:00 sharp has begun the day.
    let six = try sleep(day, at(day, 6), at(day, 6, 10), subject: .lifeOps(.hygiene))
    let doze = try sleep(day, at(day, 6, 30), at(day, 7))
    #expect(resolve(entries: [doze, six]).wake?.source == .dayWindow)
  }

  @Test func aNightSplitInTwoWakesAtTheSecondPiecesEnd() throws {
    let first = try sleep(day, at(day, 0), at(day, 3))
    let second = try sleep(day, at(day, 3, 20), at(day, 6, 30))
    #expect(resolve(entries: [second, first]).wake?.at == at(day, 6, 30))
  }

  /// He slept on after the alarm.
  @Test func aSleepAfterTheAlarmWithNothingBetweenWakesAtItsEnd() throws {
    let night = try sleep(day, at(day, 0), at(day, 6, 20))
    let after = try sleep(day, at(day, 6, 40), at(day, 7, 35))
    #expect(resolve(entries: [night, after]).wake?.at == at(day, 7, 35))
    // A Sleep entry between is no other record.
    let doze = try sleep(day, at(day, 6, 10), at(day, 6, 20))
    let more = try sleep(day, at(day, 6, 25), at(day, 6, 40))
    #expect(resolve(entries: [more, doze, after]).wake?.at == at(day, 7, 35))
  }

  /// A late night, as LT1b has it: the records before 06:00 are the evening's.
  @Test func aSleepAfterRecordsThatBeganBeforeSixWakesAtItsEnd() throws {
    let late = try sleep(day, at(day, 1), at(day, 4), subject: .lifeOps(.house))
    let later = try sleep(day, at(day, 4), at(day, 5, 50), subject: .lifeOps(.food))
    let rest = try sleep(day, at(day, 6, 25), at(day, 12, 50))
    #expect(resolve(entries: [rest, later, late]).wake?.at == at(day, 12, 50))
  }

  /// The night's Sleep is split at midnight: the part that ends there is no wake.
  @Test func aSleepThatRunsIntoMidnightIsNoWake() throws {
    #expect(resolve(entries: [try sleep(day, at(day, 23), at(next, 0))]).wake?.source == .dayWindow)
    // Midnight is the capture zone's, wherever the day is read.
    let tokyo = try sleep(
      day, at(day, 23, in: Self.tokyo), at(next, 0, in: Self.tokyo), in: Self.tokyo)
    #expect(resolve(entries: [tokyo]).wake?.source == .dayWindow)
  }

  @Test func aSleepWithNoClockTimesGivesNoWake() throws {
    let minutesOnly = StoredRow(
      id: TimeEntryID.generate(),
      value: try TimeEntry.validated(
        day: day, clock: nil, minutes: 400, subject: .lifeOps(.sleep), source: .manual),
      recordedAt: Date(timeIntervalSince1970: 0))
    #expect(resolve(entries: [minutesOnly]).wake?.source == .dayWindow)
  }

  @Test func aRowThatDoesNotReadMarksTheAnswerIncomplete() throws {
    let dictated = try row(.wake, at(day, 7), .dictation, on: day)
    let problem = TimeRowProblem.unreadable(column: "c")
    for damaged in [day, nil] {
      let found = resolve(
        [dictated],
        boundaryProblems: [UnreadableRow(id: .generate(), day: damaged, problem: problem)])
      #expect(found.wake?.source == .dictation)
      #expect(found.incomplete)
      #expect(
        resolve(entryProblems: [UnreadableRow(id: .generate(), day: damaged, problem: problem)])
          .incomplete)
    }
  }

  @Test func aDayTheZoneSkippedStartsNowhere() throws {
    let apia = try #require(TimeZone(identifier: "Pacific/Apia"))
    let skipped = try #require(LocalDay(year: 2011, month: 12, day: 30))
    #expect(resolve(day: skipped, timeZone: apia).wake == nil)
  }
}
