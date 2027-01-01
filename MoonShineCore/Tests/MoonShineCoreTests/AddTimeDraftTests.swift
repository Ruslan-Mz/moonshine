import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// The add-time window's rows, checked and turned into one `LogEntries` command
/// (`design/screens/add-time.md`; LT2c plan revision 2). Invented names and times only.
@Suite struct AddTimeDraftTests {
  typealias A = AddTimeWorld

  let world = A()

  func check(
    _ rows: [(String, LineChoice, String)], now: Date = A.now, day: LocalDay = A.day,
    stored: [TimeEntry]? = nil, mapping: TimeLogMappingState = .absent,
    typed: [StoredRow<TimeEntry>] = []
  ) throws -> (AddTimeDraft, AddTimeCheck) {
    let draft = AddTimeDraft(day: day, rows)
    let context = try world.context(stored: stored, mapping: mapping, typed: typed, day: day)
    return (draft, draft.check(context, now: now))
  }

  static let berlin = TimeZone(identifier: "Europe/Berlin")!

  /// A Berlin day with these stored entries, checked long after.
  func berlin(_ rows: [(String, LineChoice, String)], on day: LocalDay, stored: [TimeEntry] = [])
    -> AddTimeCheck
  {
    let context = AddTimeContext(
      zone: Self.berlin, lines: world.lines,
      activities: ActivityLines(mapping: .absent, lines: world.lines, typed: [], phone: []),
      stored: AddTimeDay(day: day, zone: Self.berlin, entries: stored, readState: .read))
    return AddTimeDraft(day: day, rows).check(context, now: Date(timeIntervalSince1970: 2e9))
  }

  func overlap(_ subject: TimeSubject, _ span: DateInterval, _ minutes: Int, same: Bool = false)
    -> AddTimeFact
  {
    .overlap(AddTimeOverlap(subject: subject, span: span, minutes: minutes, sameEntry: same))
  }

  func refusal(_ row: (String, LineChoice, String), now: Date = A.now) throws -> AddTimeRefusal? {
    let (_, checked) = try check([row], now: now)
    #expect(checked.command == nil || checked.rows.first?.refusal == nil)
    return checked.rows.first?.refusal
  }

  // MARK: The day

  @Test func theDefaultDayIsYesterdayUntilFour() {
    let day = A.day
    let before = day.previous!
    #expect(AddTimeDraft.defaultDay(now: A.at(3, 59), zone: A.zone) == before)
    #expect(AddTimeDraft.defaultDay(now: A.at(4, 0), zone: A.zone) == day)
    #expect(AddTimeDraft.defaultDay(now: A.at(0, 0), zone: A.zone) == before)
    #expect(AddTimeDraft.defaultDay(now: A.at(23, 59), zone: A.zone) == day)
  }

  /// Critic finding 2: a draft typed at 23:50 is still there at 00:30.
  @Test func aDraftIsKeptUntilTheDefaultDayChanges() throws {
    let before = try #require(A.day.previous)
    let draft = AddTimeDraft(day: before)
    #expect(!draft.isStale(now: A.at(23, 50, day: before), zone: A.zone))
    #expect(!draft.isStale(now: A.at(0, 30), zone: A.zone))
    #expect(draft.isStale(now: A.at(4, 0), zone: A.zone))
  }

  // MARK: Rows

  @Test func aMinutesRowIsStoredWithoutClockTimes() throws {
    let (draft, checked) = try check([("Woodwork", .fromActivity, "25")])
    let row = try #require(checked.rows.first)
    #expect(row.refusal == nil)
    #expect(row.facts == [.notMapped])
    #expect(row.subject == .unmapped)
    #expect(row.minutes == 25)
    #expect(row.span == nil)
    let command = try #require(checked.command)
    #expect(command.id == draft.commandID)
    let entry = try #require(command.entries.first)
    #expect(entry.id == draft.rows[0].entryID)
    #expect(entry.value.day == A.day)
    #expect(entry.value.clock == nil)
    #expect(entry.value.minutes == 25)
    #expect(entry.value.subject == .unmapped)
    #expect(entry.value.source == .manual)
    #expect(entry.value.activity == "Woodwork")
  }

  @Test func aChosenLineIsStored() throws {
    let (_, checked) = try check([("Dishes", .chosen(.lifeOps(.house)), "15")])
    #expect(checked.rows.first?.facts == [])
    #expect(checked.command?.entries.first?.value.subject == .lifeOps(.house))
    #expect(checked.command?.entries.first?.value.activity == "Dishes")
  }

  @Test func theActivitysLineFillsTheRow() throws {
    let mapping = try world.mapping([
      TimeLogRule(activity: "Italian", target: .line("italian"), also: [], background: false)
    ])
    let (_, checked) = try check([("Italian", .fromActivity, "25")], mapping: .read(mapping))
    #expect(checked.rows.first?.subject == .line(world.italian.id))
    #expect(checked.command?.entries.first?.value.subject == .line(world.italian.id))
  }

  @Test func theMappingsFactsReachTheRow() throws {
    let mapping = try world.mapping([
      TimeLogRule(activity: "Idle", target: .ignore, also: [], background: false),
      TimeLogRule(activity: "Guitar", target: .line("guitar"), also: [], background: false),
    ])
    let (_, checked) = try check(
      [("Idle", .fromActivity, "10"), ("Guitar", .fromActivity, "20")], mapping: .read(mapping))
    #expect(checked.rows[0].facts == [.ignoredByMapping])
    #expect(checked.rows[1].facts == [.mappingLineMissing, .notMapped])
    #expect(checked.command?.entries.count == 2)
  }

  /// LT2c-5 brief § 5: a named row with no time yet is refused, and still says what its name's line
  /// is, so Not mapped shows while it is typed; the time's facts wait for a time that reads.
  @Test func aRefusedRowKeepsItsNamesFacts() throws {
    let mapping = try world.mapping([
      TimeLogRule(activity: "Idle", target: .ignore, also: [], background: false),
      TimeLogRule(activity: "Guitar", target: .line("guitar"), also: [], background: false),
    ])
    let (_, checked) = try check(
      [
        ("Woodwork", .fromActivity, ""), ("Idle", .fromActivity, ""),
        ("Guitar", .fromActivity, "abc"), ("Dishes", .chosen(.lifeOps(.house)), ""),
      ], mapping: .read(mapping))
    #expect(checked.rows.map(\.refusal) == [.noTime, .noTime, .unreadable, .noTime])
    #expect(checked.rows[0].facts == [.notMapped])
    #expect(checked.rows[1].facts == [.ignoredByMapping])
    #expect(checked.rows[2].facts == [.mappingLineMissing, .notMapped])
    #expect(checked.rows[3].facts == [])
    // PR #126 round 1: a row with no name says nothing of a name.
    let (_, nameless) = try check([("", .chosen(.unmapped), "20")])
    #expect(nameless.rows[0].refusal == .noActivity)
    #expect(nameless.rows[0].facts == [])
  }

  @Test func aChainStartsAtTheLastStoredEntry() throws {
    let (_, checked) = try check([
      ("Core practice", .chosen(.line(world.core.id)), "+40"),
      ("Woodwork", .fromActivity, "25"),
      ("Reading", .chosen(.line(world.ai.id)), "-22:30"),
    ])
    #expect(checked.rows[0].ghost == A.clock(21, 34))
    #expect(checked.rows[0].span == A.span(21, 34, 22, 14))
    #expect(checked.rows[0].facts == [.chained(from: A.clock(21, 34), stored: true)])
    // A minutes row does not move the chain.
    #expect(checked.rows[2].ghost == A.clock(22, 14))
    #expect(checked.rows[2].span == A.span(22, 14, 22, 30))
    #expect(checked.rows[2].facts == [.chained(from: A.clock(22, 14), stored: false)])
    #expect(checked.command?.entries.count == 3)
  }

  @Test func aRangeFromTheGhostIsChainedToo() throws {
    let (_, checked) = try check([("Core practice", .chosen(.line(world.core.id)), "21:34–22:14")])
    #expect(checked.rows[0].facts == [.chained(from: A.clock(21, 34), stored: true)])
  }

  @Test func aDayWithNothingStoredHasNoGhost() throws {
    let (_, checked) = try check(
      [("Core practice", .chosen(.line(world.core.id)), "+40")], stored: [])
    #expect(checked.rows[0].ghost == nil)
    #expect(checked.rows[0].refusal == .unreadable)
  }

  @Test func theClockIsReadWhenChecked() throws {
    let draft = AddTimeDraft([("Reading", .chosen(.line(world.ai.id)), "21:00-21:40")])
    let context = try world.context()
    #expect(draft.check(context, now: A.at(20, 0)).rows[0].refusal == .inTheFuture)
    #expect(draft.check(context, now: A.at(22, 0)).rows[0].refusal == nil)
  }

  // MARK: Overlaps

  @Test func anOverlapWithAStoredEntryIsAFact() throws {
    let (_, checked) = try check([("Paper reading", .chosen(.line(world.ai.id)), "19:30–20:00")])
    let food = AddTimeOverlap(
      subject: .lifeOps(.food), span: A.span(19, 20, 19, 45), minutes: 15, sameEntry: false)
    #expect(checked.rows[0].facts == [.overlap(food)])
    #expect(checked.command?.entries.count == 1)
  }

  @Test func theSameLineByAtLeastHalfLooksLikeTheSameEntry() throws {
    let stored = [try A.phone(.lifeOps(.food), 10, 0, 10, 30)]
    let food = LineChoice.chosen(.lifeOps(.food))
    let half = try check([("Lunch", food, "10:15-11:15")], stored: stored).1
    let less = try check([("Lunch", food, "10:16-11:16")], stored: stored).1
    let other = try check([("Lunch", .chosen(.lifeOps(.cooking)), "10:15-11:15")], stored: stored)
    let span = A.span(10, 0, 10, 30)
    #expect(half.rows[0].facts.contains(overlap(.lifeOps(.food), span, 15, same: true)))
    #expect(less.rows[0].facts.contains(overlap(.lifeOps(.food), span, 14)))
    #expect(other.1.rows[0].facts.contains(overlap(.lifeOps(.food), span, 15)))
  }

  @Test func twoTypedRowsOverlapEachOther() throws {
    let (_, checked) = try check([
      ("Reading", .chosen(.line(world.ai.id)), "21:40-22:00"),
      ("Violin", .chosen(.line(world.core.id)), "21:50-22:10"),
    ])
    #expect(
      checked.rows[0].facts.contains(overlap(.line(world.core.id), A.span(21, 50, 22, 10), 10)))
    #expect(checked.rows[1].facts.contains(overlap(.line(world.ai.id), A.span(21, 40, 22, 0), 10)))
  }

  /// Not-mapped entries are never "the same entry": their names may differ.
  @Test func notMappedIsNeverTheSameEntry() throws {
    let stored = [try A.phone(.unmapped, 10, 0, 10, 30)]
    let (_, checked) = try check([("Woodwork", .fromActivity, "10:00-10:30")], stored: stored)
    #expect(checked.rows[0].facts.contains(overlap(.unmapped, A.span(10, 0, 10, 30), 30)))
  }

  // MARK: Midnight

  @Test func aRangeAcrossMidnightIsTwoEntries() throws {
    let before = try #require(A.day.previous)
    let (draft, checked) = try check(
      [("Reading", .chosen(.line(world.ai.id)), "23:40–00:20")], now: A.at(0, 30), day: before,
      stored: [])
    #expect(checked.rows[0].facts == [.splitsAtMidnight(before: 20, after: 20)])
    #expect(checked.rows[0].minutes == 40)
    let entries = try #require(checked.command?.entries)
    #expect(entries.map(\.id) == [draft.rows[0].entryID, draft.rows[0].nextDayEntryID])
    #expect(entries.map(\.value.day) == [before, A.day])
    #expect(entries.map(\.value.minutes) == [20, 20])
    #expect(entries[0].value.clock?.start == A.at(23, 40, day: before))
    #expect(entries[1].value.clock?.end == A.at(0, 20))
  }

  @Test func aRangeEndingAtMidnightIsOneEntry() throws {
    let (_, checked) = try check(
      [("Reading", .chosen(.line(world.ai.id)), "23:40-00:00")],
      now: A.at(23, 59).addingTimeInterval(60))
    #expect(checked.rows[0].facts == [])
    #expect(checked.command?.entries.map(\.value.minutes) == [20])
  }

  @Test func afterMidnightTodayIsInTheFuture() throws {
    #expect(try refusal(("Reading", .chosen(.line(world.ai.id)), "23:40-00:20")) == .inTheFuture)
  }

  // MARK: Refusals

  @Test func eachRowSaysWhatItLacks() throws {
    let ai = LineChoice.chosen(.line(world.ai.id))
    #expect(try refusal(("", ai, "25")) == .noActivity)
    #expect(try refusal(("Reading", ai, "")) == .noTime)
    #expect(try refusal(("Reading", ai, "22:14–")) == .noTime)
    #expect(try refusal(("Reading", ai, "0")) == .zero)
    #expect(try refusal(("Reading", ai, "22:7")) == .unreadable)
    #expect(
      try refusal(("Reading", ai, "22:30-21:40"))
        == .endBeforeStart(start: A.clock(22, 30), end: A.clock(21, 40)))
    #expect(try refusal(("Reading", ai, "1500")) == .overADay)
    #expect(try refusal(("Reading", ai, "22:30-22:50")) == .inTheFuture)
    #expect(try refusal(("Reading", .unknown("guitar"), "25")) == .unknownLine)
    #expect(try refusal(("Reading", .chosen(.line(LineID.generate())), "25")) == .unknownLine)
    #expect(try refusal(("Reading", .chosen(.lifeOps(nil)), "25")) == .unknownLine)
    #expect(try refusal(("Read\u{202E}ing", ai, "25")) == .nameNotStorable)
    #expect(try refusal(("Read\ning", ai, "25")) == .nameNotStorable)
    #expect(try refusal((String(repeating: "a", count: 201), ai, "25")) == .nameNotStorable)
  }

  @Test func oneRefusedRowStoresNothing() throws {
    let (_, checked) = try check([
      ("Woodwork", .fromActivity, "25"), ("Italian podcast", .fromActivity, ""),
    ])
    #expect(checked.command == nil)
    #expect(checked.listProblem == nil)
    #expect(checked.refusedCount == 1)
    #expect(checked.rows[0].refusal == nil)
  }

  @Test func emptyRowsAreIgnored() throws {
    let (_, checked) = try check([
      ("", .fromActivity, ""), ("Woodwork", .fromActivity, "25"),
      ("  ", .chosen(.line(world.ai.id)), " "),
    ])
    #expect(checked.rows.map(\.isEmpty) == [true, false, true])
    #expect(checked.rows.allSatisfy { $0.refusal == nil })
    #expect(checked.command?.entries.count == 1)
    #expect(checked.rowCount == 1)
  }

  @Test func onlyEmptyRowsStoreNothingAndSayNothing() throws {
    let (_, checked) = try check([("", .chosen(.line(world.ai.id)), ""), ("", .fromActivity, "")])
    #expect(checked.command == nil)
    #expect(checked.listProblem == .nothingToStore)
    #expect(checked.refusedCount == 0)
  }

  @Test func moreThanTwoHundredEntriesAreRefused() throws {
    let many = Array(repeating: ("Woodwork", LineChoice.fromActivity, "5"), count: 201)
    #expect(try check(many).1.listProblem == .tooManyRows)
    #expect(try check(Array(many.prefix(200))).1.command?.entries.count == 200)
    let before = try #require(A.day.previous)
    let split = Array(
      repeating: ("Reading", LineChoice.chosen(.line(world.ai.id)), "23:58-00:01"), count: 101)
    let checked = try check(split, now: A.at(4, 0), day: before, stored: []).1
    #expect(checked.listProblem == .tooManyRows)
    #expect(checked.command == nil)
  }

  @Test func theSummaryCountsRowsMinutesAndClockTimes() throws {
    let (_, checked) = try check([
      ("Core practice", .chosen(.line(world.core.id)), "+40"), ("Woodwork", .fromActivity, "25"),
      ("Paper reading", .chosen(.line(world.ai.id)), "19:30–20:00"),
      ("Dishes", .chosen(.lifeOps(.house)), "15"), ("", .fromActivity, ""),
    ])
    #expect(checked.rowCount == 4)
    #expect(checked.minutes == 110)
    #expect(checked.withClockTimes == 2)
  }

  // MARK: Clock changes

  @Test func aSkippedTimeDoesNotReadAndARepeatedOneTakesTheFirst() throws {
    let riga = try #require(TimeZone(identifier: "Europe/Riga"))
    let spring = try #require(LocalDay(year: 2031, month: 3, day: 30))
    let autumn = try #require(LocalDay(year: 2031, month: 10, day: 26))
    let later = Date(timeIntervalSince1970: 2_000_000_000)
    func context(_ day: LocalDay) -> AddTimeContext {
      AddTimeContext(
        zone: riga, lines: world.lines,
        activities: ActivityLines(mapping: .absent, lines: world.lines, typed: [], phone: []),
        stored: AddTimeDay(day: day, zone: riga, entries: [], readState: .read))
    }
    let ai = LineChoice.chosen(.line(world.ai.id))
    let skipped = AddTimeDraft(day: spring, [("Reading", ai, "03:10-03:40")])
    #expect(skipped.check(context(spring), now: later).rows[0].refusal == .unreadable)
    let across = AddTimeDraft(day: spring, [("Reading", ai, "02:30-04:30")])
    #expect(across.check(context(spring), now: later).command?.entries.first?.value.minutes == 60)
    let repeated = AddTimeDraft(day: autumn, [("Reading", ai, "03:10-03:40")])
    let entry = try #require(repeated.check(context(autumn), now: later).command?.entries.first)
    #expect(entry.value.minutes == 30)
    // 03:10 EEST, the first pass, is 00:10 UTC.
    #expect(entry.value.clock?.start == Date(timeIntervalSince1970: 1_950_739_800))
    #expect(entry.value.clock?.timeZone.identifier == "Europe/Riga")
  }

  /// PR #115 round 1: `+40` is 40 elapsed minutes, whichever way the clock changes between.
  @Test func plusIsElapsedAcrossAClockChange() throws {
    let ai = LineChoice.chosen(.line(world.ai.id))
    let autumn = try #require(LocalDay(year: 2027, month: 10, day: 31))
    let fallBack = berlin([("Reading", ai, "02:00-02:40"), ("Reading", ai, "+40")], on: autumn)
    #expect(fallBack.rows[1].refusal == nil)
    #expect(fallBack.rows[1].minutes == 40)
    // 02:40 CEST, then 40 minutes: 02:20 CET.
    #expect(fallBack.rows[1].span?.end == Date(timeIntervalSince1970: 1_824_945_600))
    let spring = try #require(LocalDay(year: 2027, month: 3, day: 28))
    let forward = berlin([("Reading", ai, "01:00-01:40"), ("Reading", ai, "+40")], on: spring)
    #expect(forward.rows[1].refusal == nil)
    #expect(forward.rows[1].minutes == 40)
    // 01:40 CET, then 40 minutes: 03:20 CEST.
    #expect(forward.rows[1].span?.end == Date(timeIntervalSince1970: 1_806_196_800))
  }

  /// PR #115 round 1: a stored end in the hour the clock repeats starts the chain at its own
  /// instant, not at the first time the clock showed it.
  @Test func aChainStartsAtTheStoredEndsInstant() throws {
    let autumn = try #require(LocalDay(year: 2027, month: 10, day: 31))
    // 02:00–02:30 CET, the hour's second pass.
    let night = try TimeEntry.validated(
      day: autumn,
      clock: ClockSpan(
        start: Date(timeIntervalSince1970: 1_824_944_400),
        end: Date(timeIntervalSince1970: 1_824_946_200), timeZone: Self.berlin),
      minutes: 30, subject: .lifeOps(.sleep), source: .manual)
    let checked = berlin(
      [("Reading", .chosen(.line(world.ai.id)), "-03:00")], on: autumn, stored: [night])
    #expect(checked.rows[0].refusal == nil)
    #expect(checked.rows[0].span?.start == Date(timeIntervalSince1970: 1_824_946_200))
    #expect(checked.rows[0].minutes == 30)
    #expect(checked.rows[0].facts.first == .chained(from: A.clock(2, 30), stored: true))
  }

  @Test func aChainedEndPastFourTheNextMorningIsRefused() throws {
    let tomorrow = A.at(6, 0, day: try #require(A.day.adding(days: 1)))
    let (_, checked) = try check(
      [("Reading", .chosen(.line(world.ai.id)), "+8h")], now: tomorrow)
    #expect(checked.rows[0].refusal == .endsAfterNextMorning)
    #expect(checked.rows[0].span == nil)
  }

  // MARK: The owner's decisions (PR #115 round 1)

  /// The artboards' evening: a back-filled 19:30–20:00 after 22:14 does not pull the chain back.
  @Test func theGhostIsTheLatestEndSoFar() throws {
    let (_, checked) = try check([
      ("Core practice", .chosen(.line(world.core.id)), "21:34–22:14"),
      ("Woodwork", .fromActivity, "25"),
      ("Paper reading", .chosen(.line(world.ai.id)), "19:30–20:00"),
      ("Dishes", .chosen(.lifeOps(.house)), "15"),
      ("Italian", .chosen(.line(world.italian.id)), "+25"),
    ])
    let after = A.clock(22, 14)
    #expect(checked.rows.map(\.ghost) == [A.clock(21, 34), after, after, after, after])
    #expect(checked.rows[4].span == A.span(22, 14, 22, 39))
    #expect(checked.rows[4].facts == [.chained(from: A.clock(22, 14), stored: false)])
    #expect(checked.command?.entries.count == 5)
  }

  /// The chain runs on into the next morning, and its rows are stored on that day.
  @Test func theChainGoesOnAfterMidnight() throws {
    let before = try #require(A.day.previous)
    let ai = LineChoice.chosen(.line(world.ai.id))
    func evening(_ last: String) throws -> AddTimeCheck {
      try check(
        [("Reading", ai, "21:00-23:40"), ("Reading", ai, "-00:20"), ("Violin", ai, last)],
        now: A.at(2, 0), day: before, stored: []
      ).1
    }
    for last in ["+30", "-00:50"] {
      let checked = try evening(last)
      let row = checked.rows[2]
      #expect(row.refusal == nil, "\(last)")
      #expect(row.ghost == A.clock(0, 20))
      #expect(row.span == A.span(0, 20, 0, 50))
      #expect(row.facts == [.chained(from: A.clock(0, 20), stored: false), .onTheNextDay])
      #expect(checked.command?.entries.last?.value.day == A.day)
      #expect(checked.command?.entries.last?.value.minutes == 30)
    }
    // Past 04:00 the chain stops.
    let late = try evening("+4h")
    #expect(late.rows[2].refusal == .endsAfterNextMorning)
    #expect(try evening("-04:30").rows[2].refusal == .endsAfterNextMorning)
  }

  // MARK: The night in one list (LT2c-3; the decisions file's invented night)

  static let asleep = LineChoice.chosen(.lifeOps(.sleep))

  /// `22:05–22:50`, `+9`, `+21`, Sleep `-7:05`, then `rows`, checked the next morning.
  func night(
    _ rows: [(String, LineChoice, String)] = [], sleep: LineChoice = asleep,
    before: [(String, LineChoice, String)] = [], now: Date? = nil,
    mapping: TimeLogMappingState = .absent, stored: [TimeEntry] = []
  ) throws -> AddTimeCheck {
    let ai = LineChoice.chosen(.line(world.ai.id))
    let next = try #require(A.day.adding(days: 1))
    let evening: [(String, LineChoice, String)] = [
      ("Reading", ai, "22:05–22:50"), ("Dishes", .chosen(.lifeOps(.house)), "+9"),
      ("Italian", ai, "+21"), ("Sleep", sleep, "-7:05"),
    ]
    return try check(
      before + evening + rows, now: now ?? A.at(9, 0, day: next), stored: stored,
      mapping: mapping
    ).1
  }

  @Test func theNightIsOneList() throws {
    let next = try #require(A.day.adding(days: 1))
    let ai = LineChoice.chosen(.line(world.ai.id))
    let checked = try night([("Tea", .chosen(.lifeOps(.food)), "+15"), ("Reading", ai, "+12")])
    #expect(checked.rows.allSatisfy { $0.refusal == nil })
    #expect(checked.rows[3].facts.contains(.splitsAtMidnight(before: 40, after: 425)))
    #expect(checked.rows[4].span == A.span(7, 5, 7, 20, day: next))
    #expect(checked.rows[4].facts == [.chained(from: A.clock(7, 5), stored: false), .onTheNextDay])
    #expect(checked.rows[5].span == A.span(7, 20, 7, 32, day: next))
    let entries = try #require(checked.command?.entries)
    #expect(entries.count == 7)
    #expect(entries.suffix(2).allSatisfy { $0.value.day == next })
  }

  @Test func aNightEndsByNoon() throws {
    let ai = LineChoice.chosen(.line(world.ai.id))
    let next = try #require(A.day.adding(days: 1))
    let long = try check(
      [("Reading", ai, "22:05–22:50"), ("Sleep", Self.asleep, "-12:30")],
      now: A.at(13, 0, day: next), stored: []
    ).1
    #expect(long.rows[1].refusal == .endsAfterNoon(sleep: true))
    // The span's path as well as the parse's, for both sentences (PR #121 round 1).
    let chained = try check(
      [("Reading", ai, "22:05–22:50"), ("Sleep", Self.asleep, "+14h")],
      now: A.at(13, 0, day: next), stored: []
    ).1
    #expect(chained.rows[1].refusal == .endsAfterNoon(sleep: true))
    let after = try night([
      ("Tea", .chosen(.lifeOps(.food)), "+6h"), ("Reading", ai, "-05:00"),
      ("Reading", ai, "23:00–13:00"),
    ])
    #expect(after.rows[3].refusal == nil)
    #expect(after.rows[4].refusal == .endsAfterNoon(sleep: false))
    #expect(after.rows[5].refusal == .endBeforeStart(start: A.clock(7, 5), end: A.clock(5, 0)))
    // The wrong way round has no length: no wrap past midnight in the row or the total.
    #expect(after.rows[5].minutes == nil)
    #expect(after.rows[6].refusal == .endsAfterNoon(sleep: false))
  }

  /// PR #121 round 1: the 12:00 cut of a plain range below a night.
  @Test func aPlainRangeFromNoonIsTheChosenDay() throws {
    let ai = LineChoice.chosen(.line(world.ai.id))
    let food = LineChoice.chosen(.lifeOps(.food))
    let next = try #require(A.day.adding(days: 1))
    let checked = try night(
      [("Tea", food, "11:59–12:00"), ("Reading", ai, "12:00–12:30")], now: A.at(13, 0, day: next))
    #expect(checked.rows[4].refusal == nil)
    #expect(checked.rows[4].span == A.span(11, 59, 12, 0, day: next))
    #expect(checked.rows[4].facts.contains(.onTheNextDay))
    #expect(checked.rows[5].refusal == nil)
    #expect(checked.rows[5].span == A.span(12, 0, 12, 30))
    #expect(!checked.rows[5].facts.contains(.onTheNextDay))
  }

  /// Every row that is not Sleep, and not below a night, keeps 04:00.
  @Test func otherRowsKeepFour() throws {
    let ai = LineChoice.chosen(.line(world.ai.id))
    let next = try #require(A.day.adding(days: 1))
    let wrong = try check(
      [("Reading", ai, "22:05–23:20"), ("Reading", ai, "-7:05")], now: A.at(9, 0, day: next),
      stored: []
    ).1
    #expect(wrong.rows[1].refusal == .endBeforeStart(start: A.clock(23, 20), end: A.clock(7, 5)))
    // A nap is no night: the evening after it keeps 04:00.
    let nap = try check(
      [
        ("Nap", Self.asleep, "14:00–14:40"), ("Reading", ai, "22:00–22:30"), ("Reading", ai, "+8h"),
      ],
      now: A.at(9, 0, day: next), stored: []
    ).1
    #expect(nap.rows[0].refusal == nil)
    #expect(nap.rows[2].refusal == .endsAfterNextMorning)
    // A sleep that ends at midnight ends on the chosen day: no night (PR #121 round 1).
    let midnight = try check(
      [
        ("Sleep", Self.asleep, "23:00–00:00"), ("Reading", ai, "00:20–00:50"),
        ("Reading", ai, "+8h"),
      ],
      now: A.at(9, 0, day: next), stored: []
    ).1
    #expect(midnight.rows[0].refusal == nil)
    #expect(midnight.rows[1].span == A.span(0, 20, 0, 50))
    #expect(midnight.rows[2].refusal == .endsAfterNextMorning)
  }

  /// Decision 2: below a night a plain range starting before 12:00 is the next morning.
  @Test func aPlainRangeBelowANightIsTheNextMorning() throws {
    let ai = LineChoice.chosen(.line(world.ai.id))
    let food = LineChoice.chosen(.lifeOps(.food))
    let next = try #require(A.day.adding(days: 1))
    let checked = try night(
      [("Tea", food, "07:05–07:20"), ("Tea", food, "06:00–06:20"), ("Reading", ai, "19:30–20:00")],
      before: [("Reading", ai, "00:20–00:50")])
    #expect(checked.rows.allSatisfy { $0.refusal == nil })
    #expect(checked.rows[0].span == A.span(0, 20, 0, 50))
    #expect(!checked.rows[0].facts.contains(.onTheNextDay))
    #expect(checked.rows[5].span == A.span(7, 5, 7, 20, day: next))
    // It starts at the sleep's own end: the chain (PR #121 round 1).
    #expect(checked.rows[5].facts == [.chained(from: A.clock(7, 5), stored: false), .onTheNextDay])
    #expect(checked.rows[6].span == A.span(6, 0, 6, 20, day: next))
    #expect(checked.rows[6].facts.contains(.onTheNextDay))
    let sleep = DateInterval(start: A.at(23, 20), end: A.at(7, 5, day: next))
    #expect(checked.rows[6].facts.contains(overlap(.lifeOps(.sleep), sleep, 20)))
    #expect(checked.rows[7].span == A.span(19, 30, 20, 0))
    #expect(checked.rows[7].facts.isEmpty)
  }

  /// The subject decides, not the name: the line chosen, or the phone app's rule.
  @Test func theSubjectDecidesTheNight() throws {
    let unmapped = try night(sleep: .chosen(.unmapped))
    #expect(
      unmapped.rows[3].refusal == .endBeforeStart(start: A.clock(23, 20), end: A.clock(7, 5)))
    #expect(try night().rows[3].refusal == nil)
    let mapping = try world.mapping([
      TimeLogRule(activity: "Sleep", target: .lifeOps("sleep"), also: [], background: false)
    ])
    #expect(try night(sleep: .fromActivity, mapping: .read(mapping)).rows[3].refusal == nil)
  }

  @Test func theNightsMorningIsNotInTheFuture() throws {
    let food = LineChoice.chosen(.lifeOps(.food))
    let next = try #require(A.day.adding(days: 1))
    let checked = try night(
      [("Tea", food, "+15"), ("Tea", food, "+21")], now: A.at(7, 25, day: next))
    #expect(checked.rows[4].refusal == nil)
    #expect(checked.rows[5].refusal == .inTheFuture)
  }

  @Test func theNightsMorningMeetsTheStoredOne() throws {
    let food = LineChoice.chosen(.lifeOps(.food))
    let next = try #require(A.day.adding(days: 1))
    let breakfast = try A.phone(.lifeOps(.food), 7, 10, 7, 30, day: next)
    let checked = try night([("Tea", food, "+15")], stored: [breakfast])
    #expect(
      checked.rows[4].facts.contains(
        overlap(.lifeOps(.food), A.span(7, 10, 7, 30, day: next), 10, same: true)))
  }

  /// PR #121 round 1, O1: a bed after midnight. A Sleep row's plain range that starts before 06:00
  /// is the next morning once the ghost reached 18:00 on the chosen day, or past its midnight; it
  /// then starts a night.
  @Test func aBedAfterMidnightIsTheNextMorning() throws {
    let ai = LineChoice.chosen(.line(world.ai.id))
    let food = LineChoice.chosen(.lifeOps(.food))
    let next = try #require(A.day.adding(days: 1))
    let now = A.at(9, 0, day: next)
    let bed = ("Sleep", Self.asleep, "00:45–07:30")
    // After a typed evening row; the rows below follow on the next day.
    let typed = try check(
      [("Reading", ai, "21:00–22:30"), bed, ("Tea", food, "+15"), ("Tea", food, "08:00–08:10")],
      now: now, stored: []
    ).1
    #expect(typed.rows.allSatisfy { $0.refusal == nil })
    #expect(typed.rows[1].span == A.span(0, 45, 7, 30, day: next))
    #expect(typed.rows[1].facts == [.onTheNextDay])
    #expect(typed.rows[2].span == A.span(7, 30, 7, 45, day: next))
    #expect(typed.rows[3].span == A.span(8, 0, 8, 10, day: next))
    #expect(typed.rows[3].facts == [.onTheNextDay])
    let entries = try #require(typed.command?.entries)
    #expect(entries.suffix(3).allSatisfy { $0.value.day == next })
    // After a stored evening only: the list holds the bed alone.
    let evening = try A.phone(.lifeOps(.food), 20, 0, 21, 0)
    let alone = try check([bed], now: now, stored: [evening]).1
    #expect(alone.rows[0].span == A.span(0, 45, 7, 30, day: next))
    #expect(alone.command?.entries.first?.value.day == next)
    // After a chained row past midnight.
    let chained = try check(
      [("Reading", ai, "22:00–23:40"), ("Reading", ai, "-00:30"), bed], now: now, stored: []
    ).1
    #expect(chained.rows[2].span == A.span(0, 45, 7, 30, day: next))
    // With no ghost the bed is the chosen day's own early morning.
    let none = try check([bed], now: now, stored: []).1
    #expect(none.rows[0].span == A.span(0, 45, 7, 30))
    #expect(none.rows[0].facts.isEmpty)
  }

  /// O1's bounds: the ghost at 17:59 and at 18:00, a start at 05:59 and at 06:00, and the subject.
  @Test func aBedAfterMidnightHasExactBounds() throws {
    let ai = LineChoice.chosen(.line(world.ai.id))
    let food = LineChoice.chosen(.lifeOps(.food))
    let next = try #require(A.day.adding(days: 1))
    let now = A.at(9, 0, day: next)
    func bed(_ time: String, ghost: (Int, Int), subject: LineChoice = Self.asleep) throws
      -> AddTimeCheck
    {
      let stored = try A.phone(.lifeOps(.food), 17, 0, ghost.0, ghost.1)
      return try check(
        [("Sleep", subject, time), ("Tea", food, "08:00–08:10")], now: now, stored: [stored]
      ).1
    }
    let early = try bed("00:45–07:30", ghost: (17, 59))
    #expect(early.rows[0].span == A.span(0, 45, 7, 30))
    #expect(early.rows[1].span == A.span(8, 0, 8, 10))
    let late = try bed("00:45–07:30", ghost: (18, 0))
    #expect(late.rows[0].span == A.span(0, 45, 7, 30, day: next))
    #expect(late.rows[1].span == A.span(8, 0, 8, 10, day: next))
    #expect(try bed("05:59–07:30", ghost: (21, 0)).rows[0].span == A.span(5, 59, 7, 30, day: next))
    // A start at 06:00 or later is a nap of the chosen day, as is a daytime one.
    #expect(try bed("06:00–07:30", ghost: (21, 0)).rows[0].span == A.span(6, 0, 7, 30))
    #expect(try bed("13:00–13:30", ghost: (21, 0)).rows[0].span == A.span(13, 0, 13, 30))
    // The subject decides, never the name.
    let other = try bed("00:45–01:30", ghost: (21, 0), subject: ai)
    #expect(other.rows[0].span == A.span(0, 45, 1, 30))
    #expect(other.rows[0].facts.isEmpty)
  }

  /// PR #121 round 1, O2: a minutes-only row below a night is stored on the next day.
  @Test func aMinutesRowBelowANightIsTheNextDay() throws {
    let food = LineChoice.chosen(.lifeOps(.food))
    let next = try #require(A.day.adding(days: 1))
    let checked = try night([("Tea", food, "10"), ("Tea", food, "+15")])
    #expect(checked.rows.allSatisfy { $0.refusal == nil })
    #expect(checked.rows[4].span == nil)
    #expect(checked.rows[4].minutes == 10)
    #expect(checked.rows[4].facts == [.onTheNextDay])
    // It does not move the ghost.
    #expect(checked.rows[5].span == A.span(7, 5, 7, 20, day: next))
    let entries = try #require(checked.command?.entries)
    // Four evening rows give five entries: the sleep splits at midnight.
    #expect(entries.count == 7)
    let tea = entries[5]
    #expect(tea.value.minutes == 10)
    #expect(tea.value.day == next)
    #expect(tea.value.clock == nil)
    // Its own day decides the future check.
    let early = try night([("Tea", food, "10")], now: A.at(23, 30))
    #expect(early.rows[4].refusal == .inTheFuture)
  }

  /// O2: after midnight with no Sleep row above, a minutes row stays on the chosen day.
  @Test func aMinutesRowAfterMidnightIsTheChosenDay() throws {
    let before = try #require(A.day.previous)
    let ai = LineChoice.chosen(.line(world.ai.id))
    let (_, checked) = try check(
      [("Reading", ai, "23:40-00:20"), ("Tea", .chosen(.lifeOps(.food)), "10")], now: A.at(2, 0),
      day: before, stored: [])
    #expect(checked.rows[1].refusal == nil)
    #expect(checked.rows[1].facts.isEmpty)
    #expect(checked.command?.entries.last?.value.day == before)
  }

  /// A plain range after midnight is the chosen day's early morning, never the chain.
  @Test func aPlainRangeAfterMidnightIsTheDaysMorning() throws {
    let before = try #require(A.day.previous)
    let ai = LineChoice.chosen(.line(world.ai.id))
    let (_, checked) = try check(
      [("Reading", ai, "23:40-00:20"), ("Reading", ai, "00:20-00:50")], now: A.at(2, 0),
      day: before, stored: [])
    #expect(checked.rows[1].facts == [])
    #expect(checked.rows[1].span == A.span(0, 20, 0, 50, day: before))
  }

  /// Sleep is typed as minutes: eight hours or more is no clock span, never refused.
  @Test func aLongMinutesRowIsAccepted() throws {
    let sleep = LineChoice.chosen(.lifeOps(.sleep))
    let (_, checked) = try check([("Sleep", sleep, "8h"), ("Nap", sleep, "7:45")])
    #expect(checked.rows.allSatisfy { $0.refusal == nil })
    #expect(checked.command?.entries.map(\.value.minutes) == [480, 465])
  }

  // MARK: Round 1's other fixes (PR #115)

  @Test func aRefusedRowIsStillDrawnAndStillOverlaps() throws {
    let (_, checked) = try check([
      ("", .chosen(.line(world.ai.id)), "21:40–22:20"),
      ("Reading", .unknown("guitar"), "21:00–21:40"),
      ("Violin", .chosen(.line(world.core.id)), "21:30–21:50"),
    ])
    #expect(checked.rows[0].refusal == .noActivity)
    #expect(checked.rows[0].span == A.span(21, 40, 22, 20))
    #expect(checked.rows[1].refusal == .unknownLine)
    #expect(checked.rows[1].span == A.span(21, 0, 21, 40))
    #expect(checked.withClockTimes == 3)
    #expect(checked.rows[2].facts.contains(overlap(.line(world.ai.id), A.span(21, 40, 22, 20), 10)))
  }

  @Test func theAfterMidnightPartOverlapsTheNextMorning() throws {
    let before = try #require(A.day.previous)
    let morning = try A.phone(.lifeOps(.sleep), 0, 10, 1, 0)
    let (_, checked) = try check(
      [("Reading", .chosen(.line(world.ai.id)), "23:30–01:00")], now: A.at(1, 30), day: before,
      stored: [morning])
    #expect(checked.rows[0].facts.contains(overlap(.lifeOps(.sleep), A.span(0, 10, 1, 0), 50)))
  }

  @Test func theLargestOverlapIsTheOneSaid() throws {
    let (_, checked) = try check([("Reading", .chosen(.line(world.core.id)), "19:00-20:20")])
    #expect(
      checked.rows[0].facts.filter {
        if case .overlap = $0 { true } else { false }
      } == [overlap(.lifeOps(.food), A.span(19, 20, 19, 45), 25)])
  }

  @Test func anyRowOnADayAfterTodayIsInTheFuture() throws {
    let tomorrow = try #require(A.day.adding(days: 1))
    let (_, checked) = try check([("Woodwork", .fromActivity, "25")], day: tomorrow)
    #expect(checked.rows[0].refusal == .inTheFuture)
  }

  /// A read of another day gives no ghost and no overlaps.
  @Test func aContextOfAnotherDayIsNotUsed() throws {
    let draft = AddTimeDraft([
      ("Core practice", .chosen(.line(world.core.id)), "+40"),
      ("Paper reading", .chosen(.line(world.ai.id)), "19:30–20:00"),
    ])
    let other = try #require(A.day.previous)
    let stale = try world.context(stored: try world.storedEvening(), day: other)
    let checked = draft.check(
      AddTimeContext(
        zone: A.zone, lines: world.lines, activities: stale.activities,
        stored: AddTimeDay(
          day: other, zone: A.zone, entries: try world.storedEvening(), readState: .read)),
      now: A.now)
    #expect(checked.rows[0].ghost == nil)
    #expect(checked.rows[0].refusal == .unreadable)
    #expect(checked.rows[1].facts == [])
  }

  @Test func aRowWithoutATimeIsNotCountedYet() throws {
    let (_, checked) = try check([("Woodwork", .fromActivity, "25"), ("Ital", .fromActivity, "")])
    #expect(checked.rowCount == 1)
    #expect(checked.minutes == 25)
  }

  @Test func aNewestLineThatIsGoneIsRefused() throws {
    let gone = StoredRow(
      id: .generate(), value: try A.typed(.line(LineID.generate()), name: "Woodwork"),
      recordedAt: A.at(20, 0))
    let (_, checked) = try check([("Woodwork", .fromActivity, "25")], typed: [gone])
    #expect(checked.rows[0].refusal == .unknownLine)
  }

  // MARK: Ids

  @Test func theSameDraftGivesTheSameCommand() throws {
    let draft = AddTimeDraft([("Woodwork", .fromActivity, "25")])
    let context = try world.context()
    #expect(draft.check(context, now: A.now).command == draft.check(context, now: A.now).command)
  }

  @Test func anEditKeepsTheRowsIds() throws {
    var draft = AddTimeDraft([("Woodwork", .fromActivity, "25")])
    let row = draft.rows[0]
    draft.update(row.id) { $0.time = "30" }
    #expect(draft.rows[0].entryID == row.entryID)
    #expect(draft.rows[0].time == "30")
    draft.update(row.id) { $0 = AddTimeRow(activity: "Other", time: "5") }
    #expect(draft.rows[0].id == row.id)
    #expect(draft.rows[0].activity == "Woodwork")
    #expect(draft.rows[0].time == "30")
  }

  @Test func renewedIdsKeepTheText() throws {
    var draft = AddTimeDraft([("Woodwork", .fromActivity, "25")])
    let before = draft
    draft.renewIDs()
    #expect(draft.commandID != before.commandID)
    #expect(draft.rows[0].id != before.rows[0].id)
    #expect(draft.rows[0].entryID != before.rows[0].entryID)
    #expect(draft.rows[0].nextDayEntryID != before.rows[0].nextDayEntryID)
    #expect(draft.rows[0].activity == "Woodwork")
    #expect(draft.rows[0].time == "25")
    #expect(draft.madeFor == before.madeFor)
  }

  @Test func rowsAreInsertedAndRemoved() {
    var draft = AddTimeDraft(day: A.day)
    let first = draft.rows[0].id
    let third = draft.insertRow()
    let second = draft.insertRow(after: first)
    #expect(draft.rows.map(\.id) == [first, second, third])
    draft.removeRow(second)
    #expect(draft.rows.map(\.id) == [first, third])
  }

  // MARK: Every kind, named (critic finding 4)

  @Test func everyEntryProblemIsARowRefusal() {
    let expected: [(TimeEntryProblem, AddTimeRefusal)] = [
      (.minutesOutOfRange, .overADay), (.clockNotWholeMinutes, .unreadable),
      (.endNotAfterStart, .unreadable), (.minutesDisagreeWithClock, .unreadable),
      (.startNotOnDay, .unreadable), (.crossesMidnight, .unreadable), (.dayNotInZone, .unreadable),
      (.clockOnWorkbookEntry, .unreadable), (.workbookKeyMissing, .unreadable),
      (.workbookKeyOnOtherSource, .unreadable), (.sourceKeyDayDiffers, .unreadable),
      (.timeLogWithoutClock, .unreadable), (.timeLogKeyMissing, .unreadable),
      (.timeLogKeyOnOtherSource, .unreadable), (.timeLogKeyStartDiffers, .unreadable),
      (.unmappedSubjectForSource, .unreadable), (.activityMissing, .noActivity),
      (.activityInvalid, .nameNotStorable), (.activityOnOtherSource, .unreadable),
      (.uncategorisedLifeOpsForSource, .unknownLine), (.lifeOpsFromEstimate, .unreadable),
      (.zoneWithoutIdentifier, .unreadable),
    ]
    for (problem, refusal) in expected {
      #expect(AddTimeDraft.refusal(problem) == refusal, "\(problem.rawValue)")
    }
  }

  @Test func everyListProblemIsNamed() {
    #expect(AddTimeDraft.listProblem(.empty) == .nothingToStore)
    #expect(AddTimeDraft.listProblem(.tooMany) == .tooManyRows)
    #expect(AddTimeDraft.listProblem(.sourceNotAllowed) == .notAccepted)
    #expect(AddTimeDraft.listProblem(.boundaryOnOtherDay) == .notAccepted)
  }

  // MARK: The store (LT2b's contract, through the window's command)

  @Test func aConfirmedListIsStoredOnceAndUndoneExactly() async throws {
    let store = InMemoryStore(timeZone: A.zone)
    let phone = Identified(try A.phone(.lifeOps(.food), 19, 20, 19, 45))
    try await store.apply(TimeChange(insertedEntries: [phone]), at: A.now)
    let bus = CommandBus(store: store, now: { A.now })
    let (_, checked) = try check([
      ("Woodwork", .fromActivity, "25"), ("Reading", .chosen(.line(world.ai.id)), "19:30-20:00"),
    ])
    let command = try #require(checked.command)
    #expect(try await bus.run(command) == .done)
    #expect(try await bus.run(command) == .alreadyDone)
    let stored = await store.timeEntries(in: A.day...A.day)
    #expect(stored.rows.count == 3)
    #expect(try await bus.undo(command.id) == .undone)
    let left = await store.timeEntries(in: A.day...A.day)
    #expect(left.rows.map(\.id) == [phone.id])
  }

  // MARK: Printed forms (critic finding 8)

  @Test func printedFormsHoldNoNameAndNoTime() throws {
    let (draft, checked) = try check([("Secret-woodwork", .unknown("Secret-line"), "21:34–22:14")])
    let values: [Any] = [
      draft, draft.rows[0], checked, checked.rows[0], LineChoice.unknown("Secret-line"),
      try world.context(),
      AddTimeRefusal.endBeforeStart(start: A.clock(22, 30), end: A.clock(21, 40)),
      AddTimeFact.chained(from: A.clock(21, 34), stored: true),
    ]
    for value in values {
      var dumped = ""
      dump(value, to: &dumped)
      for text in [String(describing: value), String(reflecting: value), dumped] {
        #expect(!text.contains("Secret") && !text.contains("21") && !text.contains("22"))
      }
    }
  }
}
