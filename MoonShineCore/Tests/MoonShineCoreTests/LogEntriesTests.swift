import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// `LogEntries` and the named activity it may hold (spec LT2b). Invented data only.
@Suite struct LogEntriesTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  let day = LocalDay(year: 2031, month: 3, day: 4)!
  let line = TimeSubject.line(
    LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!))
  /// 2031-03-04 05:10 UTC.
  let wakeAt = Date(timeIntervalSince1970: 1_930_367_400)

  private func entry(
    _ source: TimeEntrySource = .manual, subject: TimeSubject? = nil, activity: String? = nil
  ) throws -> TimeEntry {
    try TimeEntry.validated(
      day: day, clock: nil, minutes: 30, subject: subject ?? line, source: source,
      sourceKey: source == .excel
        ? SourceKey.workbook(day: day, section: nil, group: "Group B", item: "Item C") : nil,
      activity: activity)
  }

  private func activityProblem(
    _ activity: String?, subject: TimeSubject? = nil, source: TimeEntrySource = .manual
  ) -> TimeEntryProblem? {
    do {
      _ = try entry(source, subject: subject, activity: activity)
      return nil
    } catch {
      return error as? TimeEntryProblem
    }
  }

  private func wake(_ source: DayBoundary.Source) throws -> DayBoundary {
    let own = try #require(LocalDay(containing: wakeAt, timeZone: Self.riga))
    return try DayBoundary.validated(
      kind: .wake, at: wakeAt, timeZone: Self.riga, day: own, source: source)
  }

  private func problem(
    _ entries: [TimeEntry], _ boundaries: [DayBoundary] = []
  ) -> LogEntriesProblem? {
    do throws(LogEntriesProblem) {
      _ = try LogEntries(
        id: .generate(), entries: entries.map { Identified($0) },
        boundaries: boundaries.map { Identified($0) })
      return nil
    } catch {
      return error
    }
  }

  @Test func aListHoldsBetweenOneAndTwoHundredRows() throws {
    let row = try entry()
    let boundary = try wake(.dictation)
    #expect(problem([]) == .empty)
    #expect(problem([row]) == nil)
    #expect(problem([], [boundary]) == nil)
    #expect(problem(Array(repeating: row, count: 199), [boundary]) == nil)
    #expect(problem(Array(repeating: row, count: 200), [boundary]) == .tooMany)
  }

  @Test func onlyTypedAndDictatedRowsAreConfirmed() throws {
    for source in [TimeEntrySource.manual, .dictation] {
      #expect(problem([try entry(source)]) == nil)
    }
    for source in [TimeEntrySource.timer, .excel, .calendar, .health, .omnifocusEstimate] {
      #expect(problem([try entry(), try entry(source)]) == .sourceNotAllowed)
    }
    #expect(problem([try entry()], [try wake(.health)]) == .sourceNotAllowed)
  }

  /// U-19b: a typed boundary is confirmed as a dictated one is, and only these two are taken away.
  @Test func onlyStatedBoundariesAreConfirmedAndReplaced() throws {
    #expect(problem([], [try wake(.manual)]) == nil)
    func replacing(_ source: DayBoundary.Source, with new: [DayBoundary] = []) throws -> LogEntries
    {
      try LogEntries(
        id: .generate(), entries: [], boundaries: new.map { Identified($0) },
        replacingBoundaries: [
          StoredRow(id: .generate(), value: try wake(source), recordedAt: wakeAt)
        ])
    }
    #expect(throws: LogEntriesProblem.sourceNotAllowed) { try replacing(.health) }
    for source in [DayBoundary.Source.manual, .dictation] {
      let cleared = try replacing(source)
      #expect(cleared.run.kind == .deleteEntries)
      #expect(cleared.run.change.removedBoundaries == cleared.replacingBoundaries.map(\.id))
      #expect(cleared.run.undo.restoredBoundaries == cleared.replacingBoundaries.map(\.id))
      #expect(try replacing(source, with: [try wake(.manual)]).run.kind == .editEntries)
    }
    let row = Identified(try entry())
    let gone = StoredRow(
      id: DayBoundaryID.generate(), value: try wake(.manual), recordedAt: wakeAt)
    #expect(throws: LogEntriesProblem.tooMany) {
      try LogEntries(
        id: .generate(), entries: Array(repeating: row, count: 200), boundaries: [],
        replacingBoundaries: [gone])
    }
  }

  /// `DayBoundary.validated` takes either day for a bed; a command takes only the rule's.
  @Test func aBoundaryIsConfirmedOnTheDayTheRuleGivesIt() throws {
    let before = try #require(day.previous)
    func bed(_ hour: Int, _ minute: Int, on day: LocalDay) throws -> DayBoundary {
      let at = try #require(
        Calendar.iso8601(in: Self.riga).date(
          from: DateComponents(year: 2031, month: 3, day: 4, hour: hour, minute: minute)))
      return try DayBoundary.validated(
        kind: .bed, at: at, timeZone: Self.riga, day: day, source: .dictation)
    }
    #expect(problem([], [try bed(1, 0, on: before)]) == nil)
    #expect(problem([], [try bed(22, 30, on: day)]) == nil)
    #expect(problem([], [try bed(1, 0, on: day)]) == .boundaryOnOtherDay)
    #expect(problem([], [try bed(22, 30, on: before)]) == .boundaryOnOtherDay)
  }

  /// The owner's words stay out of every printed form (CLAUDE.md rule 5).
  @Test func aNameIsInNoPrintedForm() throws {
    let planted = "planted-activity-9b2e"
    let row = Identified(try entry(activity: planted))
    let list = try LogEntries(id: .generate(), entries: [row], boundaries: [])
    for value in [row.value, row, list, list.run] as [Any] {
      var dumped = ""
      dump(value, to: &dumped)
      for text in ["\(value)", String(reflecting: value), dumped] {
        #expect(!text.contains(planted))
      }
    }
    #expect("\(row.value)" == "TimeEntry(manual)")
  }

  @Test func theBusRunsAndUndoesAtItsClocksTime() async throws {
    let store = InMemoryStore()
    let clock = SettableClock(Date(timeIntervalSince1970: 1_930_000_000))
    let bus = CommandBus(store: store, now: clock.clock.wall)
    let list = try LogEntries(id: .generate(), entries: [Identified(try entry())], boundaries: [])
    #expect(try await bus.run(list) == .done)
    clock.advance(by: .seconds(60))
    #expect(try await bus.undo(list.id) == .undone)
    guard case .read(let logged)? = await store.commands(limit: 1).first else {
      Issue.record("no command logged")
      return
    }
    #expect(logged.kind == .logEntries)
    #expect(logged.origin == .owner)
    #expect(logged.autonomy == .confirm)
    #expect(logged.recordedAt == Date(timeIntervalSince1970: 1_930_000_000))
    #expect(logged.undoneAt == Date(timeIntervalSince1970: 1_930_000_060))
    #expect(await store.timeEntries(in: day...day).rows.isEmpty)
  }

  // MARK: - The activity's name

  @Test func aTypedOrDictatedActivityWithNoLineNeedsItsName() {
    for source in [TimeEntrySource.manual, .dictation] {
      #expect(activityProblem(nil, subject: .unmapped, source: source) == .activityMissing)
      #expect(activityProblem("Woodwork", subject: .unmapped, source: source) == nil)
      #expect(activityProblem("Scales", source: source) == nil)
      #expect(activityProblem(nil, source: source) == nil)
    }
  }

  @Test func otherSourcesCarryNoName() {
    for source in [TimeEntrySource.timer, .excel, .calendar, .health, .omnifocusEstimate] {
      #expect(activityProblem("Scales", source: source) == .activityOnOtherSource)
    }
  }

  @Test func aNameIsTrimmedAndComposed() throws {
    let kept = try entry(activity: " Re\u{301}sume\u{301}\n").activity
    #expect(kept.map { Array($0.unicodeScalars) } == Array("R\u{E9}sum\u{E9}".unicodeScalars))
  }

  /// Joined emoji hold U+200D, a format character: an ordinary name, unlike a control character.
  @Test func aNameIsVisibleTextOnOneLine() throws {
    let family = "👨\u{200D}👩\u{200D}👧 Park"
    #expect(try entry(activity: family).activity == family)
    for bad in [
      "", "  ", "\u{200B}", "\u{200D}\u{FE0F}", "a\u{0}b", "a\tb", "a\nb", "a\u{85}b",
      "a\u{2028}b", "a\u{2029}b",
      // Blank letters, the blank braille cell and a code point with no character.
      "\u{3164}", "\u{115F}", "\u{FFA0}", "\u{2800}", "\u{0378}", "\u{3164}\u{2800} \u{200B}",
    ] {
      #expect(activityProblem(bad) == .activityInvalid, "\(bad.unicodeScalars.map(\.value))")
    }
  }

  /// A bidi control could show a name in another order than it is stored (owner, PR #111 round 1).
  /// The workbook's and aTimeLogger's names are their keys' item.
  @Test(arguments: TimeEntrySource.allCases)
  func noSourceTakesANameWithABidiControl(source: TimeEntrySource) throws {
    let refused: [ClosedRange<UInt32>] = [
      0x061C...0x061C, 0x200E...0x200F, 0x202A...0x202E, 0x2066...0x2069,
    ]
    for value in refused.joined() {
      let name = "Scales \(try #require(Unicode.Scalar(value))) slow"
      let key: SourceKey? =
        switch source {
        case .excel: .workbook(day: day, section: nil, group: "Group B", item: name)
        case .atimelogger:
          .atimelogger(day: day, start: SourceKey.Start(hour: 7, minute: 10), activity: name)
        default: nil
        }
      // 07:10 to 07:40 in Riga.
      let clock =
        source == .atimelogger
        ? ClockSpan(start: wakeAt, end: wakeAt.addingTimeInterval(1_800), timeZone: Self.riga) : nil
      #expect(throws: TimeEntryProblem.activityInvalid, "\(value)") {
        try TimeEntry.validated(
          day: day, clock: clock, minutes: 30, subject: line, source: source, sourceKey: key,
          activity: key == nil ? name : nil)
      }
    }
  }

  /// Names written right to left need no control.
  @Test func aNameInARightToLeftScriptIsKept() throws {
    #expect(try entry(activity: "קריאה Scales").activity == "קריאה Scales")
  }

  @Test func aNameHoldsTwoHundredScalars() {
    #expect(activityProblem(String(repeating: "a", count: 200)) == nil)
    #expect(activityProblem(String(repeating: "a", count: 201)) == .activityInvalid)
    // Three scalars, one character.
    #expect(activityProblem(String(repeating: "👩\u{200D}🌾", count: 66)) == nil)
    #expect(activityProblem(String(repeating: "👩\u{200D}🌾", count: 67)) == .activityInvalid)
  }
}
