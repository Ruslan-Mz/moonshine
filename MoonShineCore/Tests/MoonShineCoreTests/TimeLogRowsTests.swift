import Foundation
import Testing

@testable import MoonShineCore

/// aTimeLogger's records into entries (spec AT). Every activity and time is invented. The zone is
/// Riga's: the spring gap of 2031 is 30 March 03:00–04:00, the autumn's repeated hour 26 October
/// 03:00–04:00.
@Suite struct TimeLogRowsTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  static let violin = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)
  let mapping = try! TimeLogMapping.validated(
    from: LocalDay(year: 2031, month: 2, day: 1)!, timeZone: riga,
    rules: [
      TimeLogRule(activity: "Scales", target: .line("violin"), also: [], background: false),
      TimeLogRule(activity: "Nap", target: .lifeOps(.sleep), also: [], background: false),
      TimeLogRule(activity: "Tram", target: .lifeOps(.transport), also: [], background: false),
      TimeLogRule(activity: "Pause", target: .ignore, also: [], background: false),
      TimeLogRule(activity: "Etudes", target: .line("gone"), also: [], background: false),
    ])

  func day(_ month: Int, _ day: Int) -> LocalDay { LocalDay(year: 2031, month: month, day: day)! }

  func wall(_ day: LocalDay, _ time: String) -> WallMinute {
    let parts = time.split(separator: ":").map { Int($0)! }
    return WallMinute(day: day, hour: parts[0], minute: parts[1])!
  }

  /// `duration` in minutes; the end's day is the start's unless given.
  func record(
    _ activity: String, _ start: LocalDay, _ from: String, _ to: String, _ duration: Int,
    end: LocalDay? = nil
  ) -> TimeLogRecord {
    TimeLogRecord(
      activity: activity, duration: duration, from: wall(start, from), to: wall(end ?? start, to))
  }

  func read(_ exports: [[TimeLogRecord]], unread: [TimeLogUnread: Int] = [:]) -> TimeLogImport {
    TimeLogRows.read(
      TimeLogSnapshot(records: exports, unread: unread), mapping: mapping,
      lines: ["violin": Self.violin])
  }

  /// `Scales 09:00 30`: the key's activity and wall start, and the minutes.
  func words(_ day: TimeLogDay?) -> [String] {
    (day?.entries ?? []).map { entry in
      let start = entry.sourceKey!.start!
      return "\(entry.sourceKey!.item) "
        + String(format: "%02d:%02d", start.hour, start.minute) + (start.repeated ? "b" : "")
        + " \(entry.minutes)"
    }.sorted()
  }

  // MARK: The exports' times (TD)

  @Test func eachDayKeepsTheTimeOfTheExportThatGivesIt() {
    let (older, newer) = (
      Date(timeIntervalSince1970: 1_930_000_000), Date(timeIntervalSince1970: 1_930_090_000)
    )
    let read = TimeLogRows.read(
      TimeLogSnapshot(exports: [
        TimeLogFile(
          modified: newer,
          records: [
            record("Scales", day(3, 4), "09:00", "09:30", 30),
            record("Etudes", day(3, 5), "10:00", "10:20", 20),
            record("Tram", day(3, 5), "11:00", "11:20", 20),
          ]),
        TimeLogFile(
          modified: older,
          records: [
            record("Nap", day(3, 1), "23:00", "01:00", 120, end: day(3, 2)),
            record("Scales", day(3, 3), "09:00", "09:30", 30),
            record("Scales", day(3, 4), "08:00", "08:30", 30),
          ]),
      ]), mapping: mapping, lines: ["violin": Self.violin])
    #expect(
      read.exports
        == TimeLogExportDays(
          from: day(2, 1),
          days: [
            day(3, 1): older, day(3, 2): older, day(3, 3): older, day(3, 4): newer,
            day(3, 5): newer,
          ], newest: newer, lastDay: day(3, 5), problemDays: [day(3, 5)],
          recordDays: [day(3, 1), day(3, 2), day(3, 3), day(3, 4), day(3, 5)], running: nil))
  }

  @Test func noExportReadHasNoNewest() {
    let read = read([])
    #expect(
      read.exports
        == TimeLogExportDays(
          from: day(2, 1), days: [:], newest: nil, lastDay: nil, problemDays: [], recordDays: [],
          running: nil))
  }

  /// A record with an empty To is stored nowhere: the newest export keeps the earliest start, and
  /// the earliest of one that is no background (PR #149 round 1).
  @Test func theNewestExportKeepsItsRunningRecordsStarts() throws {
    let mapping = try TimeLogMapping.validated(
      from: day(2, 1), timeZone: Self.riga,
      rules: [
        TimeLogRule(activity: "Scales", target: .line("violin"), also: [], background: false),
        TimeLogRule(activity: "Tram", target: .lifeOps(.transport), also: [], background: true),
      ])
    func running(_ activity: String, _ day: LocalDay, _ from: String) -> TimeLogRecord {
      TimeLogRecord(activity: activity, duration: 0, from: wall(day, from), to: nil)
    }
    func read(_ newest: [TimeLogRecord], older: [TimeLogRecord] = []) -> TimeLogRunning? {
      TimeLogRows.read(
        TimeLogSnapshot(records: [newest, older]), mapping: mapping,
        lines: ["violin": Self.violin]
      ).exports.running
    }
    func at(_ day: LocalDay, _ time: String) -> Date {
      TimeLogClock.instants(wall(day, time), in: Self.riga)[0]
    }
    let d = day(3, 4)
    let scales = record("Scales", d, "08:00", "09:00", 60)
    #expect(
      read([scales, running("Scales", d, "15:00"), running("Tram", d, "07:54")])
        == TimeLogRunning(since: at(d, "07:54"), day: d, notBackground: at(d, "15:00")))
    #expect(
      read([running("Tram", d, "07:54")])
        == TimeLogRunning(since: at(d, "07:54"), day: d, notBackground: nil))
    // Since the day before, in the mapping's zone.
    #expect(
      read([scales, running("Scales", day(3, 3), "22:10")])
        == TimeLogRunning(
          since: at(day(3, 3), "22:10"), day: day(3, 3), notBackground: at(day(3, 3), "22:10")))
    // An older export's running record is the newest's to say.
    #expect(read([scales], older: [running("Scales", d, "10:00")]) == nil)
    // A start in the hour the zone skips counts from its day's start.
    let skipped = day(3, 30)
    let midnight = try #require(skipped.interval(in: Self.riga)).start
    #expect(
      read([running("Scales", skipped, "03:30")])
        == TimeLogRunning(since: midnight, day: skipped, notBackground: midnight))
  }

  // MARK: Records

  @Test func aRecordIsAnEntryOnItsMappedSubject() throws {
    let d = day(3, 4)
    let read = read([
      [
        record("Scales", d, "09:00", "09:30", 30), record("Nap", d, "13:00", "13:20", 20),
        record("Sketches", d, "14:00", "15:00", 60), record("Pause", d, "15:00", "15:10", 10),
      ]
    ])
    let result = try #require(read.days[d])
    #expect(
      result.entries.map(\.subject) == [.line(Self.violin), .lifeOps(.sleep), .unmapped])
    #expect(result.entries.allSatisfy { $0.source == .atimelogger })
    #expect(result.entries[0].clock?.timeZone == Self.riga)
    #expect(result.isCovered)
    #expect(result.notes == [.ignored: 1])
    #expect(result.problems.isEmpty)
    #expect(read.isComplete)
  }

  @Test func aNameEndingWithASpaceMatchesOnlyItsOwnRule() {
    let d = day(3, 4)
    let read = read([[record("Scales ", d, "09:00", "09:30", 30)]])
    #expect(read.days[d]?.entries.map(\.subject) == [.unmapped])
  }

  @Test func aNightIsTwoEntriesOnTwoDays() {
    let (d, next) = (day(3, 4), day(3, 5))
    let read = read([[record("Nap", d, "23:30", "06:45", 435, end: next)]])
    #expect(words(read.days[d]) == ["Nap 23:30 30"])
    #expect(words(read.days[next]) == ["Nap 00:00 405"])
  }

  @Test func overTheCutoverOnlyThePartFromItOnIsKept() {
    let (before, first) = (day(1, 31), day(2, 1))
    let read = read([
      [
        record("Nap", before, "23:30", "06:45", 435, end: first),
        record("Scales", day(1, 10), "09:00", "09:30", 30),
        record("Scales", day(1, 28), "09:00", "09:30", 30),
      ]
    ])
    #expect(Array(read.days.keys) == [first])
    #expect(words(read.days[first]) == ["Nap 00:00 405"])
    #expect(read.beforeCutover == 2)
  }

  @Test func parallelRecordsAreBothKept() {
    let d = day(3, 4)
    let read = read([
      [record("Tram", d, "08:00", "08:40", 40), record("Scales", d, "08:10", "08:30", 20)]
    ])
    let week = TimeWeek(days: [d], entries: read.days[d]?.entries ?? [], lines: [])
    #expect(week.tracked == [60])
    #expect(week.clock.first == TimeWeek.ClockTotals(byTheClock: 40, inParallel: 20, intervals: 2))
  }

  @Test func aLineTheBudgetNoteLacksIsAProblemOnBothOfItsDays() {
    let (d, next) = (day(3, 4), day(3, 5))
    let read = read([[record("Etudes", d, "23:30", "00:20", 50, end: next)]])
    #expect(read.days[d]?.problems == [.unknownLine: 1])
    #expect(read.days[next]?.problems == [.unknownLine: 1])
    #expect(read.days[next]?.entries.isEmpty == true)
  }

  @Test func twoRecordsWithOneKeyAreBothRefused() {
    let d = day(3, 4)
    let read = read([
      [
        record("Scales", d, "09:00", "09:30", 30), record("Scales", d, "09:00", "09:40", 40),
        record("Nap", d, "13:00", "13:20", 20),
      ]
    ])
    #expect(words(read.days[d]) == ["Nap 13:00 20"])
    #expect(read.days[d]?.problems == [.duplicateKey: 2])
  }

  @Test func aRunningRecordAndOneUnderAMinuteAreNotes() {
    let d = day(3, 4)
    let running = TimeLogRecord(
      activity: "Scales", duration: 0, from: wall(d, "10:00"), to: nil)
    let read = read([[running, record("Nap", d, "13:00", "13:00", 0)]])
    #expect(read.days[d]?.notes == [.running: 1, .underAMinute: 1])
    #expect(read.days[d]?.problems.isEmpty == true)
    #expect(read.days[d]?.entries.isEmpty == true)
  }

  @Test func moreThanSevenDaysIsAProblemOnEveryDayItTouches() {
    let read = read([
      [
        record("Tram", day(3, 4), "09:00", "10:00", 11_580, end: day(3, 12)),
        record("Scales", day(3, 6), "09:00", "09:30", 30),
      ]
    ])
    #expect(read.days.count == 9)
    #expect(read.days.values.filter { $0.problems == [.tooLong: 1] }.count == 9)
    #expect(words(read.days[day(3, 6)]) == ["Scales 09:00 30"])
  }

  /// The end's wall time decides nothing, so the duration says how far the record may reach.
  @Test func aStartThatIsNoTimeIsAProblemOnEveryDayItMayTouch() {
    let read = read([[record("Nap", day(3, 30), "03:30", "09:00", 3_210, end: day(4, 1))]])
    for touched in [day(3, 30), day(3, 31), day(4, 1)] {
      #expect(read.days[touched]?.problems == [.timeNotInZone: 1])
    }
    #expect(read.days[day(4, 5)] == nil)
  }

  @Test func aNegativeDurationIsRefused() {
    let read = read([[record("Nap", day(3, 4), "09:00", "09:30", -5)]])
    #expect(read.days[day(3, 4)]?.problems == [.entryRefused: 1])
  }

  @Test func aTimerRunningSinceBeforeTheCutoverIsRunning() {
    let running = TimeLogRecord(
      activity: "Scales", duration: 0, from: wall(day(1, 1), "10:00"), to: nil)
    let read = read([[running]])
    #expect(read.beforeCutover == 0)
    #expect(read.days[day(2, 1)]?.notes == [.running: 1])
  }

  // MARK: Wall times

  @Test func theWholeMinutesOfADurationMayBeOneLess() {
    let d = day(3, 4)
    let read = read([[record("Scales", d, "08:03", "08:35", 31)]])
    #expect(words(read.days[d]) == ["Scales 08:03 32"])
    #expect(read.days[d]?.notes.isEmpty == true)
    let two = self.read([[record("Scales", d, "08:03", "08:36", 31)]])
    #expect(words(two.days[d]) == ["Scales 08:03 31"])
    #expect(two.days[d]?.notes == [.clockShifted: 1])
  }

  /// The wall clock shows 5:29, the duration 6:29: the clocks went back.
  @Test func theAutumnNightIsOneEntryOfItsRealLength() {
    let d = day(10, 26)
    let read = read([[record("Nap", d, "00:31", "06:00", 389)]])
    #expect(words(read.days[d]) == ["Nap 00:31 389"])
    #expect(read.days[d]?.notes.isEmpty == true)
    #expect(read.days[d]?.problems.isEmpty == true)
  }

  @Test func aStartInTheRepeatedHourIsDecidedByTheEndAndTheDuration() {
    let d = day(10, 26)
    #expect(
      words(self.read([[record("Nap", d, "03:30", "05:00", 150)]]).days[d]) == ["Nap 03:30 150"])
    #expect(
      words(self.read([[record("Nap", d, "03:30", "05:00", 90)]]).days[d]) == ["Nap 03:30b 90"])
    for undecided in [
      record("Nap", d, "03:10", "03:40", 30), record("Nap", d, "03:30", "05:00", 200),
    ] {
      let result = self.read([[undecided]]).days[d]
      #expect(result?.problems == [.ambiguousTime: 1])
      #expect(result?.entries.isEmpty == true)
    }
  }

  @Test func aStartInTheSkippedHourIsAProblem() {
    let d = day(3, 30)
    let read = read([[record("Nap", d, "03:30", "05:00", 90)]])
    #expect(read.days[d]?.problems == [.timeNotInZone: 1])
  }

  /// A flight: the end's wall time is another zone's, before the start even.
  @Test func anEndThatDisagreesGivesWayToTheDuration() {
    let d = day(3, 4)
    for end in ["09:30", "08:10"] {
      let read = read([[record("Tram", d, "09:00", end, 180)]])
      #expect(words(read.days[d]) == ["Tram 09:00 180"])
      #expect(read.days[d]?.notes == [.clockShifted: 1])
      #expect(read.days[d]?.problems.isEmpty == true)
    }
    let gap = day(3, 30)
    #expect(
      words(self.read([[record("Tram", gap, "02:00", "03:30", 90)]]).days[gap]) == ["Tram 02:00 90"]
    )
  }

  // MARK: Which export gives a day

  @Test func theNewestExportThatCoversADayGivesTheWholeDay() {
    let d = day(3, 4)
    let old = [
      record("Scales", d, "09:00", "09:30", 30), record("Nap", d, "13:00", "13:20", 20),
      record("Tram", d, "18:00", "18:20", 20),
    ]
    let new = [record("Scales", d, "09:05", "09:30", 25), record("Tram", d, "18:00", "18:20", 20)]
    #expect(words(read([new, old]).days[d]) == ["Scales 09:05 25", "Tram 18:00 20"])
  }

  @Test func twoExportsOfDifferentDaysAreBothUsed() {
    let (first, second) = (day(3, 4), day(3, 5))
    let read = read([
      [record("Scales", second, "09:00", "09:30", 30)],
      [record("Nap", first, "13:00", "13:20", 20)],
    ])
    #expect(words(read.days[first]) == ["Nap 13:00 20"])
    #expect(words(read.days[second]) == ["Scales 09:00 30"])
  }

  /// Last week was exported on Sunday at 21:00; this week's export begins with that night.
  @Test func aNightAtTheNewExportsStartJoinsTheOldExportsLastDay() throws {
    let (sunday, monday) = (day(3, 9), day(3, 10))
    let read = read([
      [
        record("Scales", monday, "09:00", "09:30", 30),
        record("Nap", sunday, "23:00", "06:45", 465, end: monday),
      ],
      [record("Tram", sunday, "18:00", "18:20", 20)],
    ])
    let result = try #require(read.days[sunday])
    #expect(words(result) == ["Nap 23:00 60", "Tram 18:00 20"])
    #expect(result.isCovered && result.keepsEveningPiece)
    #expect(words(read.days[monday]) == ["Nap 00:00 405", "Scales 09:00 30"])
    #expect(read.days[monday]?.keepsMorningPiece == false)
  }

  /// The new export leaves out the record that began the evening before.
  @Test func theMorningPieceComesFromTheOldExport() throws {
    let (sunday, monday) = (day(3, 9), day(3, 10))
    let read = read([
      [record("Scales", monday, "09:00", "09:30", 30)],
      [
        record("Nap", sunday, "23:00", "06:45", 465, end: monday),
        record("Tram", sunday, "18:00", "18:20", 20),
      ],
    ])
    let result = try #require(read.days[monday])
    #expect(words(result) == ["Nap 00:00 405", "Scales 09:00 30"])
    #expect(result.keepsMorningPiece)
  }

  @Test func aNightPieceThatOverlapsIsCountedAndNotUsed() {
    let (sunday, monday) = (day(3, 9), day(3, 10))
    let read = read([
      [record("Scales", monday, "06:00", "09:30", 210)],
      [record("Nap", sunday, "23:00", "06:45", 465, end: monday)],
    ])
    #expect(words(read.days[monday]) == ["Scales 06:00 210"])
    #expect(read.days[monday]?.nightPiecesNotUsed == 1)
  }

  /// The owner deleted the night's Nap; the older export still holds it. 5 March is inside the
  /// newer export, so nothing of the older one comes back there.
  @Test func aNightInsideTheNewExportIsNotTakenFromTheOldOne() {
    let (first, middle, last) = (day(3, 4), day(3, 5), day(3, 6))
    let read = read([
      [first, middle, last].map { record("Scales", $0, "09:00", "09:30", 30) },
      [record("Nap", first, "23:00", "06:00", 420, end: middle)],
    ])
    #expect(words(read.days[first]) == ["Scales 09:00 30"])
    #expect(words(read.days[middle]) == ["Scales 09:00 30"])
    #expect(read.days[middle]?.nightPiecesNotUsed == 0)
  }

  @Test func twoNightsWithOneKeyAreBothRefusedOnADayNothingCovers() {
    let (sunday, monday) = (day(3, 9), day(3, 10))
    let read = read([
      [
        record("Nap", sunday, "23:00", "06:45", 465, end: monday),
        record("Nap", sunday, "23:00", "07:00", 480, end: monday),
      ]
    ])
    for touched in [sunday, monday] {
      #expect(read.days[touched]?.problems == [.duplicateKey: 2])
      #expect(read.days[touched]?.entries.isEmpty == true)
    }
  }

  /// The newer export's only record on the day has no time: the day is still its own.
  @Test func aRefusedTimeStillGivesTheDay() {
    let d = day(3, 30)
    let read = read([
      [record("Nap", d, "03:30", "05:00", 90)], [record("Scales", d, "09:00", "09:30", 30)],
    ])
    #expect(read.days[d]?.isCovered == true)
    #expect(read.days[d]?.problems == [.timeNotInZone: 1])
    #expect(read.days[d]?.entries.isEmpty == true)
  }

  /// Quadratic work here took minutes at the reader's caps. No time is asserted, only printed, and
  /// the count is small: 20,000 slowed the timing tests beside it on CI (PR #112).
  @Test func manyNightsOverOneMidnight() {
    let (sunday, monday) = (day(3, 9), day(3, 10))
    let nights = (0..<1_000).map {
      record("Nap \($0)", sunday, "23:00", "01:00", 120, end: monday)
    }
    let clock = ContinuousClock()
    var read = TimeLogImport(
      days: [:], beforeCutover: 0, isComplete: false,
      exports: TimeLogExportDays(
        from: sunday, days: [:], newest: nil, lastDay: nil, problemDays: [], recordDays: [],
        running: nil))
    let time = clock.measure { read = self.read([nights, nights]) }
    print("1,000 nights in two exports: \(time)")
    #expect(read.days[sunday]?.entries.count == 1_000)
    #expect(read.days[sunday]?.nightPiecesNotUsed == 0)
  }

  @Test func aDayWithOnlyANightPieceIsNotCovered() {
    let (sunday, monday) = (day(3, 9), day(3, 10))
    let read = read([[record("Nap", sunday, "23:00", "06:45", 465, end: monday)]])
    #expect(read.days[sunday]?.isCovered == false)
    #expect(words(read.days[sunday]) == ["Nap 23:00 60"])
  }

  /// A day whose records are all ignored, or refused, is still the export's.
  @Test func aDayOfIgnoredOrRefusedRecordsIsCovered() {
    let (first, second) = (day(3, 4), day(3, 5))
    let read = read([
      [
        record("Pause", first, "15:00", "15:10", 10),
        record("Etudes", second, "15:00", "15:10", 10),
      ]
    ])
    #expect(read.days[first]?.isCovered == true)
    #expect(read.days[second]?.isCovered == true)
  }

  @Test func anExportNotReadLeavesTheImportIncomplete() {
    let d = day(3, 4)
    let read = read(
      [[record("Scales", d, "09:00", "09:30", 30)]], unread: [.notDownloaded: 1])
    #expect(!read.isComplete)
    #expect(words(read.days[d]) == ["Scales 09:00 30"])
  }

  /// The same records in two exports count once.
  @Test func aRepeatedExportCountsItsRecordsOnce() {
    let d = day(3, 30)
    let export = [
      record("Nap", d, "03:30", "05:00", 90), record("Tram", d, "09:00", "09:10", 180),
      record("Scales", day(1, 10), "09:00", "09:30", 30),
    ]
    let read = read([export, export])
    #expect(read.days[d]?.problems == [.timeNotInZone: 1])
    #expect(read.days[d]?.notes == [.clockShifted: 1])
    #expect(read.beforeCutover == 1)
  }

  // MARK: The mapping

  @Test func aMappingRefusesWhatItCannotUse() {
    func refusal(_ rules: [TimeLogRule]) -> TimeLogMappingProblem? {
      do {
        _ = try TimeLogMapping.validated(from: day(2, 1), timeZone: Self.riga, rules: rules)
        return nil
      } catch {
        return error
      }
    }
    #expect(
      refusal([TimeLogRule(activity: "", target: .ignore, also: [], background: false)])
        == .emptyActivity)
    #expect(
      refusal([TimeLogRule(activity: "Nap", target: .lifeOps(nil), also: [], background: false)])
        == .uncategorisedLifeOps)
    #expect(
      refusal([
        TimeLogRule(activity: "\u{E9}tude", target: .ignore, also: [], background: false),
        TimeLogRule(activity: "e\u{301}tude", target: .line("violin"), also: [], background: false),
      ]) == .duplicateRule)
    let many = (0...TimeLogMapping.maxRules).map {
      TimeLogRule(activity: "Activity \($0)", target: .ignore, also: [], background: false)
    }
    #expect(refusal(many) == .tooManyRules)
    #expect(refusal(Array(many.dropLast())) == nil)
    #expect(
      refusal([TimeLogRule(activity: "Pause", target: .ignore, also: [], background: true)])
        == .backgroundIgnored)
  }

  /// TD: the background's names as U-10 joins them, and only the marked rules'.
  @Test func aMappingNamesItsBackgroundActivities() throws {
    let mapping = try TimeLogMapping.validated(
      from: day(2, 1), timeZone: Self.riga,
      rules: [
        TimeLogRule(activity: "Tram ", target: .lifeOps(.transport), also: [], background: true),
        TimeLogRule(activity: "e\u{301}tude", target: .line("violin"), also: [], background: true),
        TimeLogRule(activity: "Nap", target: .lifeOps(.sleep), also: [], background: false),
      ])
    #expect(mapping.backgroundNames == ["Tram", "\u{E9}tude"])
    func tram(_ background: Bool) throws -> TimeLogMapping {
      try TimeLogMapping.validated(
        from: day(2, 1), timeZone: Self.riga,
        rules: [
          TimeLogRule(
            activity: "Tram", target: .lifeOps(.transport), also: [], background: background)
        ])
    }
    #expect(try tram(false) != tram(true))
    #expect(try tram(false).backgroundNames.isEmpty)
  }

  /// A rule's `also` (LT2c-5): at most 20 words, each 1–120 characters; the same word in two
  /// rules is allowed.
  @Test func aMappingBoundsEachRulesAlsoWords() {
    func refusal(_ also: [String], twice: Bool = false) -> TimeLogMappingProblem? {
      var rules = [TimeLogRule(activity: "Scales", target: .ignore, also: also, background: false)]
      if twice {
        rules.append(
          TimeLogRule(activity: "Etudes", target: .ignore, also: also, background: false))
      }
      do {
        _ = try TimeLogMapping.validated(from: day(2, 1), timeZone: Self.riga, rules: rules)
        return nil
      } catch {
        return error
      }
    }
    let twenty = (1...TimeLogMapping.maxAlsoWords).map { "word \($0)" }
    #expect(refusal(twenty) == nil)
    #expect(refusal(twenty + ["one more"]) == .tooManyAlsoWords)
    #expect(refusal([""]) == .invalidAlsoWord)
    #expect(refusal(["   "]) == .invalidAlsoWord)
    #expect(refusal([String(repeating: "a", count: 120)]) == nil)
    #expect(refusal([String(repeating: "a", count: 121)]) == .invalidAlsoWord)
    // A repeat is dropped, not refused; the count is of the words as written (PR #126 round 1,
    // owner).
    #expect(refusal(["Practice", "practice"]) == nil)
    #expect(refusal(twenty + ["word 1"]) == .tooManyAlsoWords)
    #expect(refusal(["practice"], twice: true) == nil)
  }

  /// A word that folds to an earlier one, trimmed, is dropped; the first stays as written (PR #126
  /// round 1, owner).
  @Test func aRepeatedAlsoWordIsDropped() throws {
    let mapping = try TimeLogMapping.validated(
      from: day(2, 1), timeZone: Self.riga,
      rules: [
        TimeLogRule(
          activity: "Scales", target: .ignore,
          also: [
            "Drill", "drill", "\u{E9}tude", "E\u{301}TUDE", " drill ", "бой", "бои", "всё", "все",
          ], background: false)
      ])
    #expect(mapping.alsoWords.map(\.words) == [["Drill", "\u{E9}tude", "бой", "всё"]])
  }

  @Test func aMappingListsTheAlsoWordsInItsOrder() throws {
    let mapping = try TimeLogMapping.validated(
      from: day(2, 1), timeZone: Self.riga,
      rules: [
        TimeLogRule(
          activity: "Scales", target: .ignore, also: ["drill", "warm-up"], background: false),
        TimeLogRule(activity: "Pause", target: .ignore, also: [], background: false),
        TimeLogRule(activity: "Etudes", target: .ignore, also: ["drill"], background: false),
      ])
    #expect(mapping.alsoWords.map(\.activity) == ["Scales", "Etudes"])
    #expect(mapping.alsoWords.map(\.words) == [["drill", "warm-up"], ["drill"]])
  }
}
