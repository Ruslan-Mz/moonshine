import Foundation
import Testing

@testable import MoonShineCore
@testable import MoonShineMac

/// Log by text's words (LT4b-1), EN and RU, and which value a fact names. Every text, name and
/// time is invented.
@MainActor @Suite struct LogTextWordsTests {
  static let english = Locale(identifier: "en_GB")
  static let russian = Locale(identifier: "ru_RU")
  static let zone = TimeZone(identifier: "Europe/Berlin")!
  static let evening = LocalDay(year: 2026, month: 4, day: 14)!

  static func at(_ hour: Int, _ minute: Int, _ day: LocalDay = evening) -> Date {
    day.interval(in: zone)!.start.addingTimeInterval(Double(hour * 60 + minute) * 60)
  }
  static let noon = at(12, 0, evening.adding(days: 1)!)

  static func clock(_ span: String, _ value: String? = nil) -> Spoken<ClockTime> {
    let pieces = value?.split(separator: ":").compactMap { Int($0) } ?? []
    let time = pieces.count == 2 ? ClockTime(hour: pieces[0], minute: pieces[1]) : nil
    return Spoken(span: span, model: time.map { .value($0) } ?? .none)
  }
  static func activity(
    _ name: String, start: Spoken<ClockTime>? = nil, end: Spoken<ClockTime>? = nil,
    duration: Spoken<Int>? = nil
  ) -> ExtractedItem {
    .activity(
      ExtractedActivity(
        name: name, then: nil, part: nil, start: start, end: end, duration: duration,
        candidates: []))
  }

  /// Each row's facts and problems, in words.
  struct Said {
    let rows: [TextRow]
    let words: [LogTextRowWords]
    func facts(_ index: Int) -> [String] { rows[index].facts.compactMap(words[index].fact) }
    func problems(_ index: Int) -> [String] { rows[index].problems.map(words[index].problem) }
  }

  static func said(
    _ text: String, _ items: [ExtractedItem], _ locale: Locale = english, now: Date = noon,
    _ change: (inout TextReading, [TextRow]) -> Void = { _, _ in }
  ) -> Said {
    var reading = TextReading(
      text: text, extraction: .success(TextExtraction(items: items)),
      sent: SentToModel(lineKeys: [], categoryKeys: [], names: []), capture: nil)
    let context = TextReadingContext(
      zone: zone, lines: .read([]),
      activities: ActivityLines(mapping: .absent, lines: [], typed: [], phone: []), stored: [])
    change(&reading, reading.recheck(context, now: now).rows)
    let rows = reading.recheck(context, now: now).rows
    return Said(
      rows: rows,
      words: rows.map {
        LogTextRowWords(
          row: $0, rows: rows, reading: reading, lines: [], zone: zone, now: now, locale: locale)
      })
  }

  static let failures: [AIFailure] = [
    .noConsent, .mappingUnreadable, .linesUnreadable, .leftOutUnreadable, .leftOutStale, .noKey,
    .keyUnreadable, .notConfigured, .endpointRefused, .offline, .timeout, .insecure, .redirected,
    .unauthorized, .billing, .modelNotFound, .rateLimited, .overloaded, .rejected, .serverError,
    .refused, .cutOff, .noReply, .other,
  ]
  static let boundaryRow = said("slept at 22:30", [.bed(word: "slept", at: clock("at 22:30"))])

  /// Said in both languages, and no key stands for its Russian.
  static func isSaid(_ words: (Locale) -> String) -> Bool {
    let (en, ru) = (words(english), words(russian))
    return !en.isEmpty && !ru.isEmpty && en != ru && !(en + ru).contains("%")
      && ru.contains { ("а"..."я").contains($0) }
  }

  // MARK: Every kind has its words

  @Test func everyTroubleHasItsWords() {
    for failure in Self.failures {
      #expect(Self.isSaid { LogTextWords.trouble(.assistant(failure), $0) }, "\(failure)")
    }
    for trouble in [LogText.Trouble.reply(.notJSON), .notKept, .choicesChanged, .demo] {
      #expect(Self.isSaid { LogTextWords.trouble(trouble, $0) })
    }
    #expect(
      LogTextWords.failure(.insecure, Self.english)
        == "The connection to api.anthropic.com couldn’t be trusted, so it was closed.")
  }

  /// `settings-assistant.md` § Arriving from Log by text, and the owner's answer on the address.
  @Test func everyFailureHasItsNextStep() {
    let settings: [AIFailure: SettingsRow] = [
      .noConsent: .assistantConsent, .noKey: .assistantKey, .keyUnreadable: .assistantKey,
      .unauthorized: .assistantKey, .notConfigured: .assistantModel,
      .modelNotFound: .assistantModel, .leftOutStale: .assistantLines,
      .leftOutUnreadable: .assistantLines,
    ]
    for failure in Self.failures {
      let next = LogTextWords.next(failure)
      if let row = settings[failure] {
        #expect(next == .openSettings(row), "\(failure)")
      } else if failure == .endpointRefused {
        #expect(next == .openSettings(nil))
      } else {
        #expect(
          next == ([.refused, .cutOff].contains(failure) ? .editText : .readAgain), "\(failure)")
      }
    }
  }

  @Test func everyProblemAndFactHasItsWords() throws {
    let reading = TextReading(
      text: "a", extraction: .failure(.notJSON),
      sent: SentToModel(lineKeys: [], categoryKeys: [], names: []), capture: nil)
    for problem: TextReadingProblem in [
      .extraction(.noItems), .mappingUnreadable, .linesUnreadable, .dayUnread, .nothingToStore,
      .list(.tooMany), .list(.empty),
    ] {
      #expect(Self.isSaid { LogTextWords.problem(problem, of: reading, $0) }, "\(problem)")
    }
    func words(_ locale: Locale) -> LogTextRowWords {
      Self.said("slept at 22:30", [.bed(word: "slept", at: Self.clock("at 22:30"))], locale)
        .words[0]
    }
    let overlap = AddTimeOverlap(
      subject: .unmapped, span: DateInterval(start: Self.at(20, 0), end: Self.at(21, 0)),
      minutes: 20, sameEntry: false)
    for fact: TextRowFact in [
      .spansOutOfOrder, .chained, .noAnchor, .halfAssumed, .derivedSleep, .sleepGapUnknown,
      .sleepGapTooLong(minutes: 900), .endAfterWake, .bedBeforeEnd, .riseNotBoundary,
      .nightWaking, .daytimeSleep, .laterBed, .gap(minutes: 10), .overlap(minutes: 15),
      .overlapsStored(overlap), .splitsAtMidnight(before: 20, after: 30), .notMapped,
      .ignoredByMapping, .mappingLineMissing, .fromHistory, .proposed, .proposalUnknown,
      .proposedName, .knownNameUnknown, .edited,
    ] {
      #expect(Self.isSaid { words($0).fact(fact) ?? "" }, "\(fact)")
    }
    let saturday = try #require(LocalDay(year: 2027, month: 2, day: 6))
    #expect(Self.isSaid { words($0).fact(.nightAfterDay(saturday)) ?? "" })
    let clock = try #require(ClockTime(hour: 21, minute: 15))
    for problem: TextRowProblem in [
      .spanNotInText, .valueUnread, .clockNotOnDay, .boundaryWithoutTime, .boundaryWordUnread,
      .boundaryWordMismatch, .noTime, .zero, .endBeforeStart, .overADay, .endsAfterNextMorning,
      .endsAfterNow, .subjectAmbiguous, .unknownLine, .nameNotStorable,
      .valuesDisagree(field: .start, code: .clock(clock), model: .clock(clock)),
    ] {
      #expect(Self.isSaid { words($0).problem(problem) }, "\(problem)")
    }
  }

  // MARK: Which value a fact names

  @Test func aHalfTakenNamesTheWordsAndTheTime() {
    let said = Self.said(
      "sanding from 7:20 to 8:05",
      [Self.activity("sanding", start: Self.clock("from 7:20"), end: Self.clock("to 8:05"))],
      now: Self.at(23, 0))
    #expect(
      said.facts(0).contains(
        "“from 7:20”: morning or evening isn’t said · taken as 19:20"))
  }

  /// The day named and the one after it, over a month's end, with the value marked.
  @Test func aNightNamesBothItsDays() throws {
    let named = try #require(LocalDay(year: 2027, month: 1, day: 31))
    func words(_ locale: Locale) -> String? {
      Self.said("slept at 22:30", [.bed(word: "slept", at: Self.clock("at 22:30"))], locale)
        .words[0].fact(.nightAfterDay(named))
    }
    #expect(words(Self.english) == "the night after Sun 31 Jan · taken as Mon 1 Feb")
    #expect(words(Self.russian) == "ночь после вс, 31 янв. · взято пн, 1 февр.")
    #expect(LogTextWords.place(.nightAfterDay(named)) == .start)
  }

  /// Each value only the model read, and none that code read too.
  @Test func aValueTheAssistantReadIsNamed() {
    let said = Self.said(
      "sanding from 19:10 till nine-ish, sweeping a good while",
      [
        Self.activity(
          "sanding", start: Self.clock("from 19:10", "19:10"),
          end: Self.clock("till nine-ish", "21:05")),
        Self.activity("sweeping", duration: Spoken(span: "a good while", model: .value(50))),
      ])
    #expect(said.facts(0).contains("“till nine-ish” read by the assistant as 21:05"))
    #expect(said.facts(1).contains("“a good while” read by the assistant as 50 min"))
  }

  @Test func whatCannotBeReadIsQuoted() {
    let items = [
      Self.activity("sanding", start: Self.clock("from 19:10"), end: Self.clock("till whenever"))
    ]
    let text = "sanding from 19:10 till whenever"
    #expect(
      Self.said(text, items).problems(0) == ["“till whenever” can’t be read as a time. Type it."])
    let typed = Self.said(text, items) { $0.edit($1[0].id, time: " 7x ") }
    #expect(typed.problems(0) == ["“7x” can’t be read as a time. Type it."])
    let word = Self.said("crashed at 22:30", [.bed(word: "crashed", at: Self.clock("at 22:30"))])
    #expect(word.problems(0) == ["“crashed”: a bedtime or a waking?"])
  }

  /// The end as Core takes it, said and typed.
  @Test func anEndBeforeItsStartNamesBoth() {
    let items = [
      Self.activity("sanding", start: Self.clock("from 22:00"), end: Self.clock("to 9:00"))
    ]
    let text = "sanding from 22:00 to 9:00"
    #expect(
      Self.said(text, items).problems(0) == ["The end, 09:00, is before the start, 22:00."])
    let typed = Self.said(text, items) { $0.edit($1[0].id, time: "21:00-20:15") }
    #expect(typed.problems(0) == ["The end, 20:15, is before the start, 21:00."])
  }

  /// The start not said is where Core's chain is: after a bedtime, and after a waking under a row
  /// with clock times (PR #146 round 1).
  @Test func anEndBeforeAChainedStartNamesTheChainsStart() {
    let bed = Self.said(
      "sanding from 21:00 to 22:15, went to bed at 22:50, reading till 22:30",
      [
        Self.activity("sanding", start: Self.clock("from 21:00"), end: Self.clock("to 22:15")),
        .bed(word: "went to bed", at: Self.clock("at 22:50")),
        Self.activity("reading", end: Self.clock("till 22:30")),
      ])
    #expect(bed.problems(2) == ["The end, 22:30, is before the start, 22:50."])
    let wake = Self.said(
      "sanding from 02:00 to 02:30, woke up at 20:40, reading till 20:10",
      [
        Self.activity("sanding", start: Self.clock("from 02:00"), end: Self.clock("to 02:30")),
        .wake(word: "woke up", at: Self.clock("at 20:40")),
        Self.activity("reading", end: Self.clock("till 20:10")),
      ], now: Self.at(23, 0))
    #expect(wake.rows.map(\.kind) == [.activity, .wake, .activity])
    #expect(
      wake.problems(2) == ["The end, 20:10, is before the start, 20:40."])
  }

  /// A row with no time yet says none of the facts about it, and no sentence that ends in nothing.
  @Test func aRowWithNoTimeSaysNothingOfIt() {
    let open = Self.said(
      "sanding from 7:20", [Self.activity("sanding", start: Self.clock("from 7:20"))])
    #expect(open.rows[0].facts.contains(.halfAssumed))
    #expect(open.rows[0].problems == [.noTime])
    #expect(open.words[0].fact(.halfAssumed) == nil)
    let read = Self.said(
      "sanding from nine-ish",
      [Self.activity("sanding", start: Self.clock("from nine-ish", "21:05"))])
    #expect(read.rows[0].facts.contains(.modelRead))
    #expect(read.words[0].fact(.modelRead) == nil)
  }

  /// 2026-03-29 has no 02:30 in Berlin.
  @Test func aTimeTheClockSkipsIsNamedWithItsDay() {
    let day = LocalDay(year: 2026, month: 3, day: 29)!
    func said(_ locale: Locale) -> [String] {
      Self.said(
        "sanding from 02:30 to 04:00",
        [Self.activity("sanding", start: Self.clock("from 02:30"), end: Self.clock("to 04:00"))],
        locale, now: Self.at(20, 0, day)
      ) { reading, _ in reading.day = day }.problems(0)
    }
    #expect(
      said(Self.english) == [
        "There is no 02:30 on Sun 29 Mar: the clock moves forward. Type another time."
      ])
    // Inside a Russian sentence the weekday is lowercase; macOS gives it a capital.
    #expect(said(Self.russian).first?.hasPrefix("В вс, 29 мар") == true)
  }

  @Test func sleepSaysWhereItStartsAndHowItSplits() {
    let night = Self.said(
      "sanding from 21:00 to 22:15, went to bed at 22:50, woke up at 06:40",
      [
        Self.activity("sanding", start: Self.clock("from 21:00"), end: Self.clock("to 22:15")),
        .bed(word: "went to bed", at: Self.clock("at 22:50")),
        .wake(word: "woke up", at: Self.clock("at 06:40")),
      ])
    #expect(night.rows.map(\.kind) == [.activity, .bed, .sleep, .wake])
    #expect(night.facts(1).contains("no entry · 35 min"))
    #expect(night.facts(2).contains("from bedtime to waking"))
    #expect(night.facts(2).contains("1 h 10 min on Tue, 6 h 40 min on Wed"))
    let early = Self.said(
      "sanding from 21:00 to 23:10, went to bed at 22:50, woke up at 06:40",
      [
        Self.activity("sanding", start: Self.clock("from 21:00"), end: Self.clock("to 23:10")),
        .bed(word: "went to bed", at: Self.clock("at 22:50")),
        .wake(word: "woke up", at: Self.clock("at 06:40")),
      ])
    #expect(
      early.facts(1).contains("the row above ends at 23:10, after this · sleep starts at 23:10"))
    #expect(early.facts(2).contains("from the row above to waking"))
  }

  /// `log-by-text.md` § Facts: twelve ask for a look, the others are quiet.
  @Test func theMarksAreTheDesigns() throws {
    let day = try #require(LocalDay(year: 2027, month: 2, day: 6))
    let overlap = AddTimeOverlap(
      subject: .unmapped, span: DateInterval(start: Self.at(20, 0), end: Self.at(21, 0)),
      minutes: 20, sameEntry: false)
    let marked: [TextRowFact] = [
      .halfAssumed, .nightAfterDay(day), .modelRead, .proposed, .proposedName, .spansOutOfOrder,
      .overlap(minutes: 15), .overlapsStored(overlap), .bedBeforeEnd, .sleepGapUnknown,
      .sleepGapTooLong(minutes: 900), .endAfterWake,
    ]
    let quiet: [TextRowFact] = [
      .chained, .noAnchor, .gap(minutes: 10), .splitsAtMidnight(before: 20, after: 30),
      .derivedSleep, .nightWaking, .laterBed, .daytimeSleep, .riseNotBoundary, .fromHistory,
      .notMapped, .ignoredByMapping, .mappingLineMissing, .proposalUnknown, .knownNameUnknown,
      .edited,
    ]
    #expect(marked.filter { LogTextWords.place($0) == nil }.isEmpty)
    #expect(quiet.filter { LogTextWords.place($0) != nil }.isEmpty)
    #expect(marked.filter(LogTextWords.isQuiet).isEmpty)
  }

  /// No press in Demo would read a text, so none is offered.
  @Test func demoOffersNoButton() {
    #expect(LogTextWords.next(.demo) == nil)
    #expect(LogTextWords.next(.notKept) == .readAgain)
  }
}
