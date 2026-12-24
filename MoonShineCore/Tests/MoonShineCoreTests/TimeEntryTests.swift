import Foundation
import Testing

@testable import MoonShineCore

@Suite struct TimeEntryTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  let violin = TimeSubject.line(
    LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!))
  let day = LocalDay(year: 2026, month: 11, day: 20)!

  private func at(_ day: LocalDay, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
    Calendar.iso8601(in: Self.riga).date(
      from: DateComponents(
        year: day.year, month: day.month, day: day.day, hour: hour, minute: minute, second: second))!
  }

  private func key(_ day: LocalDay, _ item: String = "Scales") -> SourceKey {
    SourceKey.workbook(day: day, section: nil, group: "Violin", item: item)!
  }

  /// The problem `validated` refuses with, or nil when it accepts.
  private func problem(
    day: LocalDay? = nil, from start: Date? = nil, to end: Date? = nil, minutes: Int,
    subject: TimeSubject? = nil, source: TimeEntrySource = .timer, sourceKey: SourceKey? = nil
  ) -> TimeEntryProblem? {
    let clock = start.flatMap { start in
      end.map { ClockSpan(start: start, end: $0, timeZone: Self.riga) }
    }
    do {
      _ = try TimeEntry.validated(
        day: day ?? self.day, clock: clock, minutes: minutes, subject: subject ?? violin,
        source: source, sourceKey: sourceKey)
      return nil
    } catch {
      return error
    }
  }

  @Test func aTimedEntryKeepsItsFields() throws {
    let clock = ClockSpan(start: at(day, 9, 0), end: at(day, 10, 30), timeZone: Self.riga)
    let entry = try TimeEntry.validated(
      day: day, clock: clock, minutes: 90, subject: violin, source: .timer, edited: true)
    #expect(entry.minutes == 90)
    #expect(entry.clock == clock)
    #expect(entry.subject == violin)
    #expect(entry.edited)
  }

  @Test func minutesWithoutClockTimesStayWithinADay() {
    #expect(problem(minutes: 0, source: .dictation) == .minutesOutOfRange)
    #expect(problem(minutes: -5, source: .dictation) == .minutesOutOfRange)
    #expect(problem(minutes: 1_441, source: .dictation) == .minutesOutOfRange)
    #expect(problem(minutes: 1_440, source: .dictation) == nil)
    #expect(problem(minutes: 1, source: .dictation) == nil)
  }

  @Test func clockTimesAreWholeMinutes() {
    #expect(
      problem(from: at(day, 9, 0, 30), to: at(day, 10, 0), minutes: 59) == .clockNotWholeMinutes)
    #expect(
      problem(from: at(day, 9, 0), to: at(day, 10, 0, 1), minutes: 60) == .clockNotWholeMinutes)
  }

  @Test func theEndComesAfterTheStart() {
    #expect(problem(from: at(day, 10, 0), to: at(day, 10, 0), minutes: 1) == .endNotAfterStart)
    #expect(problem(from: at(day, 10, 0), to: at(day, 9, 0), minutes: 60) == .endNotAfterStart)
  }

  @Test func minutesMatchTheClock() {
    #expect(
      problem(from: at(day, 9, 0), to: at(day, 10, 0), minutes: 61) == .minutesDisagreeWithClock)
  }

  @Test func theStartIsOnTheEntrysDay() {
    let before = LocalDay(year: 2026, month: 11, day: 19)!
    #expect(
      problem(from: at(before, 23, 0), to: at(day, 0, 0), minutes: 60) == .startNotOnDay)
  }

  @Test func anIntervalEndsByLocalMidnight() {
    let next = LocalDay(year: 2026, month: 11, day: 21)!
    #expect(problem(from: at(day, 23, 0), to: at(next, 0, 0), minutes: 60) == nil)
    #expect(problem(from: at(day, 23, 0), to: at(next, 0, 1), minutes: 61) == .crossesMidnight)
  }

  @Test func aWholeDaylightSavingDayKeepsItsRealLength() {
    let autumn = LocalDay(year: 2026, month: 10, day: 25)!
    let afterAutumn = LocalDay(year: 2026, month: 10, day: 26)!
    let spring = LocalDay(year: 2026, month: 3, day: 29)!
    let afterSpring = LocalDay(year: 2026, month: 3, day: 30)!
    #expect(
      problem(day: autumn, from: at(autumn, 0, 0), to: at(afterAutumn, 0, 0), minutes: 1_500) == nil
    )
    #expect(
      problem(day: spring, from: at(spring, 0, 0), to: at(afterSpring, 0, 0), minutes: 1_380) == nil
    )
    // 02:00 to 05:00 on the autumn day is four real hours.
    #expect(problem(day: autumn, from: at(autumn, 2, 0), to: at(autumn, 5, 0), minutes: 240) == nil)
    #expect(
      problem(day: autumn, from: at(autumn, 2, 0), to: at(autumn, 5, 0), minutes: 180)
        == .minutesDisagreeWithClock)
  }

  @Test func aWorkbookEntryHasMinutesAndItsCellsKey() {
    #expect(problem(minutes: 30, source: .excel, sourceKey: key(day)) == nil)
    #expect(problem(minutes: 30, source: .excel) == .workbookKeyMissing)
    #expect(
      problem(
        from: at(day, 9, 0), to: at(day, 9, 30), minutes: 30, source: .excel, sourceKey: key(day))
        == .clockOnWorkbookEntry)
    let other = LocalDay(year: 2026, month: 11, day: 21)!
    #expect(problem(minutes: 30, source: .excel, sourceKey: key(other)) == .sourceKeyDayDiffers)
    #expect(
      problem(minutes: 30, source: .dictation, sourceKey: key(day)) == .workbookKeyOnOtherSource)
  }

  @Test func anATimeLoggerEntryHasClockTimesAndItsOwnKey() {
    let start = SourceKey.Start(hour: 9, minute: 0)
    let mine = SourceKey.atimelogger(day: day, start: start, activity: "Scales")!
    let (from, to) = (at(day, 9, 0), at(day, 9, 30))
    #expect(problem(from: from, to: to, minutes: 30, source: .atimelogger, sourceKey: mine) == nil)
    #expect(problem(minutes: 30, source: .atimelogger, sourceKey: mine) == .timeLogWithoutClock)
    #expect(problem(from: from, to: to, minutes: 30, source: .atimelogger) == .timeLogKeyMissing)
    #expect(
      problem(from: from, to: to, minutes: 30, source: .atimelogger, sourceKey: key(day))
        == .workbookKeyOnOtherSource)
    for source in [TimeEntrySource.excel, .timer] {
      #expect(problem(minutes: 30, source: source, sourceKey: mine) == .timeLogKeyOnOtherSource)
    }
    for wrong in [
      SourceKey.Start(hour: 9, minute: 1), SourceKey.Start(hour: 9, minute: 0, repeated: true),
      SourceKey.Start(hour: 25, minute: -3),
    ] {
      let key = SourceKey.atimelogger(day: day, start: wrong, activity: "Scales")
      #expect(
        problem(from: from, to: to, minutes: 30, source: .atimelogger, sourceKey: key)
          == .timeLogKeyStartDiffers)
    }
    let other = LocalDay(year: 2026, month: 11, day: 21)!
    #expect(
      problem(
        from: from, to: to, minutes: 30, source: .atimelogger,
        sourceKey: SourceKey.atimelogger(day: other, start: start, activity: "Scales"))
        == .sourceKeyDayDiffers)
    #expect(
      problem(
        from: from, to: to, minutes: 30, subject: .unmapped, source: .atimelogger, sourceKey: mine)
        == nil)
    #expect(
      problem(
        from: from, to: to, minutes: 30, subject: .lifeOps(nil), source: .atimelogger,
        sourceKey: mine) == .uncategorisedLifeOpsForSource)
  }

  @Test func anATimeLoggerKeyKeepsTheNameAsWritten() throws {
    let start = SourceKey.Start(hour: 2, minute: 30)
    let plain = SourceKey.atimelogger(day: day, start: start, activity: "Scales")
    #expect(plain != SourceKey.atimelogger(day: day, start: start, activity: "Scales "))
    let again = SourceKey.Start(hour: 2, minute: 30, repeated: true)
    #expect(plain != SourceKey.atimelogger(day: day, start: again, activity: "Scales"))
    #expect(SourceKey.atimelogger(day: day, start: start, activity: "") == nil)
    let decomposed = try #require(
      SourceKey.atimelogger(day: day, start: start, activity: "e\u{301}tude"))
    #expect(Array(decomposed.item.unicodeScalars) == Array("\u{E9}tude".unicodeScalars))
    #expect(decomposed.description == "atimelogger")
  }

  /// A typed or dictated one needs its activity's name (`LogEntriesTests`).
  @Test func onlyImportedSourcesAreUnmappedWithoutAName() {
    #expect(problem(minutes: 30, subject: .unmapped, source: .excel, sourceKey: key(day)) == nil)
    #expect(problem(minutes: 30, subject: .unmapped, source: .health) == nil)
    for source in [TimeEntrySource.timer, .calendar, .omnifocusEstimate] {
      #expect(problem(minutes: 30, subject: .unmapped, source: source) == .unmappedSubjectForSource)
    }
  }

  @Test func onlyTheWorkbookIsUncategorisedLifeOps() {
    #expect(
      problem(minutes: 30, subject: .lifeOps(nil), source: .excel, sourceKey: key(day)) == nil)
    for source in [TimeEntrySource.timer, .manual, .calendar, .dictation, .health] {
      #expect(
        problem(minutes: 30, subject: .lifeOps(nil), source: source)
          == .uncategorisedLifeOpsForSource)
      #expect(problem(minutes: 30, subject: .lifeOps(.house), source: source) == nil)
    }
  }

  /// A Life ops task gives no derived time (ADR-0016, amendment 2026-11-29).
  @Test func anEstimateIsNeverLifeOps() {
    #expect(
      problem(minutes: 30, subject: .lifeOps(nil), source: .omnifocusEstimate)
        == .lifeOpsFromEstimate)
    #expect(
      problem(minutes: 30, subject: .lifeOps(.house), source: .omnifocusEstimate)
        == .lifeOpsFromEstimate)
    #expect(problem(minutes: 30, source: .omnifocusEstimate) == nil)
  }

  /// The store keeps a zone by its identifier, so the entry holds the zone it will read back.
  @Test func theCaptureZoneIsKeptByItsIdentifier() throws {
    let zone = TimeZone.autoupdatingCurrent
    let named = try #require(TimeZone(identifier: zone.identifier))
    let calendar = Calendar.iso8601(in: named)
    let start = try #require(
      calendar.date(from: DateComponents(year: 2031, month: 3, day: 4, hour: 12)))
    let entry = try TimeEntry.validated(
      day: try #require(LocalDay(containing: start, timeZone: named)),
      clock: ClockSpan(start: start, end: start.addingTimeInterval(1_800), timeZone: zone),
      minutes: 30, subject: violin, source: .timer)
    #expect(entry.clock?.timeZone == named)
  }

  @Test func aDayTheZoneSkippedHasNoClockTimes() throws {
    // Samoa skipped 2011-12-30 when it crossed the date line.
    let apia = try #require(TimeZone(identifier: "Pacific/Apia"))
    let skipped = try #require(LocalDay(year: 2011, month: 12, day: 30))
    let next = try #require(LocalDay(year: 2011, month: 12, day: 31)?.interval(in: apia))
    let clock = ClockSpan(
      start: next.start.addingTimeInterval(3_600), end: next.start.addingTimeInterval(5_400),
      timeZone: apia)
    #expect(throws: TimeEntryProblem.dayNotInZone) {
      try TimeEntry.validated(
        day: skipped, clock: clock, minutes: 30, subject: violin, source: .timer)
    }
  }

  @Test func aDayWhoseMidnightIsSkippedEndsAtTheNextDaysStart() throws {
    // Santiago moves to summer time at 00:00 on 2026-09-06: that day starts at 01:00.
    let santiago = try #require(TimeZone(identifier: "America/Santiago"))
    let calendar = Calendar.iso8601(in: santiago)
    let day = try #require(LocalDay(year: 2026, month: 9, day: 6))
    let next = try #require(LocalDay(year: 2026, month: 9, day: 7))
    let span = try #require(day.interval(in: santiago))
    let nextSpan = try #require(next.interval(in: santiago))
    #expect(span.end == nextSpan.start)
    #expect(span.duration == 23 * 3_600)
    let lateStart = try #require(
      calendar.date(from: DateComponents(year: 2026, month: 9, day: 7, hour: 0, minute: 10)))
    let lateEnd = try #require(
      calendar.date(from: DateComponents(year: 2026, month: 9, day: 7, hour: 0, minute: 40)))
    let clock = ClockSpan(start: lateStart, end: lateEnd, timeZone: santiago)
    #expect(throws: TimeEntryProblem.startNotOnDay) {
      try TimeEntry.validated(day: day, clock: clock, minutes: 30, subject: violin, source: .timer)
    }
  }

  @Test func aWorkbookKeyIsTrimmedAndComposed() throws {
    // "é" composed (U+00E9) and decomposed (e + U+0301), the item indented as in the sheet.
    let composed = try #require(
      SourceKey.workbook(day: day, section: " Music ", group: "Violin", item: "  \u{E9}tude"))
    let decomposed = try #require(
      SourceKey.workbook(day: day, section: "Music", group: "Violin ", item: "e\u{301}tude "))
    #expect(composed == decomposed)
    #expect(Array(composed.item.unicodeScalars) == Array(decomposed.item.unicodeScalars))
    #expect(composed.item == "\u{E9}tude")
    #expect(composed.section == "Music")
  }

  @Test func aWorkbookKeyWithoutAnItemIsNone() {
    #expect(SourceKey.workbook(day: day, section: nil, group: nil, item: "  ") == nil)
    #expect(SourceKey.workbook(day: day, section: " ", group: "", item: "Scales")?.section == nil)
    #expect(SourceKey.workbook(day: day, section: " ", group: "", item: "Scales")?.group == nil)
  }

  @Test func aKeysDescriptionNamesTheKindOnly() {
    let description = key(day, "Scales").description
    #expect(description == "workbook")
    #expect(!description.contains("Scales"))
    #expect(!description.contains("Violin"))
  }

  @Test func eachSourceHasItsEvidenceAndSide() {
    let table: [TimeEntrySource: (TimeEvidence, TimeSide)] = [
      .timer: (.measured, .native), .health: (.measured, .native),
      .atimelogger: (.measured, .native),
      .manual: (.stated, .native), .calendar: (.stated, .native), .dictation: (.stated, .native),
      .excel: (.stated, .workbook), .omnifocusEstimate: (.derived, .derived),
    ]
    for source in TimeEntrySource.allCases {
      #expect(source.evidence == table[source]?.0)
      #expect(source.side == table[source]?.1)
    }
  }

  /// Leaks is the ninth, last (owner, 2026-12-24; LT2c-5).
  @Test func theNineLifeOpsDefaultsInOrder() {
    #expect(
      LifeCategoryKey.defaults.map(\.rawValue) == [
        "sleep", "food", "cooking", "hygiene", "house", "transport", "errands", "inbox", "leaks",
      ])
  }
}
