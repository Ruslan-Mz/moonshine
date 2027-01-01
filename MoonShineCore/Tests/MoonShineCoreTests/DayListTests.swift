import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// U-19a: the day's list (⌘E), its items, and an entry opened for a change. Invented names and
/// times only; none is the brief's or the architect's.
@Suite struct DayListTests {
  typealias A = AddTimeWorld

  let world = A()
  static let wednesday = A.day
  static let tuesday = A.day.previous!
  static let monday = A.day.previous!.previous!
  static let recorded = A.at(8, 0)

  /// A typed or dictated entry from `start` to `end` in the zone, stored as one row, or as two at
  /// midnight (as the window stores it).
  static func rows(
    _ subject: TimeSubject, _ name: String?, from start: Date, to end: Date,
    source: TimeEntrySource = .manual, recorded: Date = recorded
  ) throws -> [StoredRow<TimeEntry>] {
    try TimeLogClock.days(of: DateInterval(start: start, end: end), in: A.zone).map { part in
      StoredRow(
        id: .generate(),
        value: try TimeEntry.validated(
          day: part.day,
          clock: ClockSpan(start: part.span.start, end: part.span.end, timeZone: A.zone),
          minutes: Int(part.span.duration / 60), subject: subject, source: source,
          activity: name),
        recordedAt: recorded)
    }
  }

  static func row(_ value: TimeEntry) -> StoredRow<TimeEntry> {
    StoredRow(id: .generate(), value: value, recordedAt: recorded)
  }

  var carving: TimeSubject { .line(world.italian.id) }

  /// Tue 23:20 – Wed 00:10, stored as two rows.
  func night() throws -> [StoredRow<TimeEntry>] {
    try Self.rows(
      carving, "Whittling", from: A.at(23, 20, day: Self.tuesday),
      to: A.at(0, 10, day: Self.wednesday))
  }

  // MARK: The items

  @Test func aSpanSplitAtMidnightIsOneItemOnBothItsDays() throws {
    let pair = try night()
    #expect(pair.count == 2)
    for day in [Self.tuesday, Self.wednesday] {
      let items = DayList.items(pair, day: day)
      #expect(items.count == 1, "\(day)")
      #expect(items.first?.rows.map(\.id) == pair.map(\.id))
      #expect(items.first?.minutes == 50)
      #expect(
        items.first?.span
          == DateInterval(
            start: A.at(23, 20, day: Self.tuesday), end: A.at(0, 10, day: Self.wednesday)))
    }
  }

  /// Each item's row ids, on `day`.
  static func ids(_ rows: [StoredRow<TimeEntry>], _ day: LocalDay) -> [[TimeEntryID]] {
    DayList.items(rows, day: day).map { $0.rows.map(\.id) }
  }

  /// Rows that meet at midnight are one entry only when one confirmation stored them: the same
  /// source, subject, name and time of recording (PR #145 round 1: the ids, not the count).
  @Test func twoConfirmationsOrTwoSubjectsMeetingAtMidnightAreTwoItems() throws {
    let before = try Self.rows(
      carving, "Whittling", from: A.at(23, 30, day: Self.tuesday),
      to: A.at(0, 0, day: Self.wednesday))
    let after = try Self.rows(
      carving, "Whittling", from: A.at(0, 0), to: A.at(0, 25), recorded: A.at(9, 0))
    #expect(Self.ids(before + after, Self.wednesday) == [after.map(\.id)])
    #expect(Self.ids(before + after, Self.tuesday) == [before.map(\.id)])
    let other = try Self.rows(.lifeOps(.food), "Tea", from: A.at(0, 0), to: A.at(0, 25))
    #expect(Self.ids(before + other, Self.wednesday) == [other.map(\.id)])
    let renamed = try Self.rows(carving, "Sanding", from: A.at(0, 0), to: A.at(0, 25))
    #expect(Self.ids(before + renamed, Self.wednesday) == [renamed.map(\.id)])
    let told = try Self.rows(
      carving, "Whittling", from: A.at(0, 0), to: A.at(0, 25), source: .dictation)
    #expect(Self.ids(before + told, Self.wednesday) == [told.map(\.id)])
  }

  /// A phone row from `start` to `end`, as one import stores it: its name is in its source key.
  static func phoneRow(_ name: String, from start: Date, to end: Date) throws
    -> StoredRow<TimeEntry>
  {
    let day = try #require(LocalDay(containing: start, timeZone: A.zone))
    return row(
      try TimeEntry.validated(
        day: day, clock: ClockSpan(start: start, end: end, timeZone: A.zone),
        minutes: Int(end.timeIntervalSince(start) / 60), subject: .lifeOps(.house),
        source: .atimelogger,
        sourceKey: SourceKey.atimelogger(
          day: day, start: TimeLogClock.start(start, in: A.zone), activity: name)))
  }

  /// Two of the phone's activities that meet at midnight are two entries; one activity its import
  /// split there is one (PR #145 round 1).
  @Test func twoPhoneActivitiesMeetingAtMidnightAreTwoItems() throws {
    let evening = try Self.phoneRow(
      "Knitting", from: A.at(23, 0, day: Self.tuesday), to: A.at(0, 0))
    let night = try Self.phoneRow("Reading", from: A.at(0, 0), to: A.at(0, 40))
    #expect(Self.ids([evening, night], Self.wednesday) == [[night.id]])
    #expect(Self.ids([evening, night], Self.tuesday) == [[evening.id]])
    let rest = try Self.phoneRow("Knitting", from: A.at(0, 0), to: A.at(0, 40))
    #expect(Self.ids([evening, rest], Self.wednesday) == [[evening.id, rest.id]])
  }

  /// The footer's figure is Time's Tracked for the day: only the day's own rows, so a pair counts
  /// its part of each day, through the hours ledger, so typed minutes count over the workbook's
  /// on one line, never beside them (PR #145 round 1).
  @Test func theDaysTrackedTimeIsItsOwnRowsNativeOverTheWorkbook() throws {
    let pair = try night()
    let typed = Self.row(try A.typed(carving, name: "Whittling", minutes: 30))
    let book = Self.row(try A.workbook(carving, minutes: 90))
    let rows = pair + [typed, book]
    #expect(DayList.tracked(rows, day: Self.tuesday) == 40)
    #expect(DayList.tracked(rows, day: Self.wednesday) == 40)
    #expect(DayList.tracked([book], day: Self.wednesday) == 90)
    #expect(DayList.tracked(rows, day: Self.monday) == 0)
  }

  @Test func itemsGoByTimeWithTheUntimedLast() throws {
    let late = try Self.rows(carving, "Whittling", from: A.at(20, 0), to: A.at(20, 40))
    let early = try Self.rows(.line(world.core.id), "Breath", from: A.at(7, 5), to: A.at(7, 30))
    let untimed = Self.row(try A.typed(.line(world.ai.id), name: "Paper", minutes: 25))
    let items = DayList.items(late + [untimed] + early, day: Self.wednesday)
    #expect(items.map(\.rows.first!.id) == [early[0].id, late[0].id, untimed.id])
  }

  @Test func eachItemSaysWhereItIsFromAndWhatMayBeDone() throws {
    let typed = try Self.rows(carving, "Whittling", from: A.at(18, 0), to: A.at(18, 20))
    let told = try Self.rows(
      carving, "Sanding", from: A.at(18, 30), to: A.at(18, 50), source: .dictation)
    let codesNight = try Self.rows(
      .lifeOps(.sleep), nil, from: A.at(1, 5), to: A.at(6, 35), source: .dictation)
    let phone = Self.row(try A.phone(.lifeOps(.food), 12, 0, 12, 30, name: "Lunch"))
    let book = Self.row(try A.workbook(.line(world.ai.id), minutes: 90))
    let items = DayList.items(typed + told + codesNight + [phone, book], day: Self.wednesday)
    func item(_ id: TimeEntryID) -> DayListItem? { items.first { $0.rows.first?.id == id } }
    #expect(item(typed[0].id)?.from == .typed)
    #expect(item(typed[0].id)?.use == .changeable)
    #expect(item(told[0].id)?.from == .typed)
    #expect(item(told[0].id)?.use == .changeable)
    #expect(item(codesNight[0].id)?.use == .madeByCode)
    #expect(item(phone.id)?.from == .phone)
    #expect(item(phone.id)?.use == .readOnly)
    #expect(item(book.id)?.from == .workbook)
    #expect(item(book.id)?.use == .readOnly)
  }

  @Test func anotherDaysRowsAndEstimatesAreNoItems() throws {
    let tuesday = try Self.rows(
      carving, "Whittling", from: A.at(18, 0, day: Self.tuesday),
      to: A.at(18, 20, day: Self.tuesday))
    let estimate = Self.row(
      try TimeEntry.validated(
        day: Self.wednesday, clock: nil, minutes: 20, subject: .line(world.ai.id),
        source: .omnifocusEstimate))
    #expect(DayList.items(tuesday + [estimate], day: Self.wednesday).isEmpty)
  }

  // MARK: An entry opened

  func context(_ stored: [StoredRow<TimeEntry>]) -> DayListEdit.Context {
    DayListEdit.Context(
      zone: A.zone, lines: world.lines,
      activities: ActivityLines(mapping: .absent, lines: world.lines, typed: [], phone: []),
      stored: stored)
  }

  func item(_ rows: [StoredRow<TimeEntry>], day: LocalDay = wednesday) throws -> DayListItem {
    try #require(DayList.items(rows, day: day).first)
  }

  func opened(_ rows: [StoredRow<TimeEntry>], day: LocalDay = wednesday, time: String) throws
    -> (DayListEdit, DayListEdit.Check)
  {
    var edit = DayListEdit(item: try item(rows, day: day))
    edit.time = time
    return (edit, edit.check(context(rows), now: A.now))
  }

  @Test func theFieldsOpenWithTheEntrysOwnValues() throws {
    let pair = try night()
    let edit = DayListEdit(item: try item(pair))
    #expect(edit.activity == "Whittling")
    #expect(edit.line == .chosen(carving))
    #expect(edit.time == "23:20–00:10")
    let untimed = Self.row(try A.typed(.line(world.ai.id), name: "Paper", minutes: 25))
    #expect(DayListEdit(item: try item([untimed])).time == "25")
  }

  /// F1: opened on its second day, the pair keeps its first day.
  @Test func aPairOpenedOnItsSecondDayKeepsItsDay() throws {
    let pair = try night()
    let (edit, checked) = try opened(pair, day: Self.wednesday, time: "2320 0030")
    #expect(checked.refusal == nil)
    #expect(
      checked.span
        == DateInterval(
          start: A.at(23, 20, day: Self.tuesday), end: A.at(0, 30, day: Self.wednesday)))
    let command = try #require(checked.command)
    #expect(command.replacing.map(\.id) == pair.map(\.id))
    #expect(command.entries.map(\.id) == [edit.entryID, edit.nextDayEntryID])
    #expect(command.entries.map(\.value.day) == [Self.tuesday, Self.wednesday])
    #expect(command.run.kind == .editEntries)
    #expect(!checked.facts.contains { if case .onDay = $0 { true } else { false } })
  }

  /// F1: a Sleep's start goes to the neighbour day when it lies nearer to the stored start there,
  /// and the row says the day.
  @Test func aSleepsStartGoesToTheNearerNeighbourDay() throws {
    let sleep = try Self.rows(
      .lifeOps(.sleep), "Sleep", from: A.at(0, 35), to: A.at(7, 10), source: .manual)
    let (_, back) = try opened(sleep, time: "2355 0710")
    #expect(back.refusal == nil)
    #expect(
      back.span
        == DateInterval(start: A.at(23, 55, day: Self.tuesday), end: A.at(7, 10)))
    #expect(back.facts.contains(.onDay(Self.tuesday)))
    #expect(back.command?.entries.map(\.value.day) == [Self.tuesday, Self.wednesday])
    let (_, same) = try opened(sleep, time: "0040 0710")
    #expect(same.span == DateInterval(start: A.at(0, 40), end: A.at(7, 10)))
    #expect(!same.facts.contains(.onDay(Self.tuesday)))
  }

  /// A daytime entry's start stays on its day, whatever the clock says; no evening rule applies.
  @Test func aDaytimeEntryStaysOnItsDay() throws {
    let walk = try Self.rows(.lifeOps(.transport), "Stroll", from: A.at(14, 0), to: A.at(14, 30))
    let (_, checked) = try opened(walk, time: "0105 0135")
    #expect(checked.span == DateInterval(start: A.at(1, 5), end: A.at(1, 35)))
    #expect(checked.refusal == nil)
  }

  /// F1: an entry that starts before 04:00 may go to the day before, when its start lies nearer
  /// there; one that starts at 04:00 stays (PR #145 round 1).
  @Test func anEarlyStartGoesToTheNearerDayBefore() throws {
    let late = try Self.rows(carving, "Whittling", from: A.at(0, 20), to: A.at(0, 50))
    let (_, back) = try opened(late, time: "2350 0050")
    #expect(
      back.span == DateInterval(start: A.at(23, 50, day: Self.tuesday), end: A.at(0, 50)))
    #expect(back.command?.entries.map(\.value.day) == [Self.tuesday, Self.wednesday])
    let edge = try Self.rows(carving, "Whittling", from: A.at(3, 59), to: A.at(4, 30))
    #expect(try opened(edge, time: "2350 0350").1.span?.start == A.at(23, 50, day: Self.tuesday))
    let four = try Self.rows(carving, "Whittling", from: A.at(4, 0), to: A.at(4, 30))
    #expect(try opened(four, time: "2350 0030").1.span?.start == A.at(23, 50))
  }

  /// The time is read in the entry's own zone, not the workspace's (PR #145 round 1).
  @Test func theTimeIsReadInTheEntrysOwnZone() throws {
    let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = tokyo
    let start = try #require(
      calendar.date(from: DateComponents(year: 2027, month: 2, day: 3, hour: 14, minute: 0)))
    let away = Self.row(
      try TimeEntry.validated(
        day: Self.wednesday, clock: ClockSpan(start: start, end: start + 1800, timeZone: tokyo),
        minutes: 30, subject: carving, source: .manual, activity: "Whittling"))
    let (_, checked) = try opened([away], time: "1400 1440")
    #expect(checked.span == DateInterval(start: start, end: start + 2400))
    #expect(checked.command?.entries.first?.value.clock?.timeZone == tokyo)
  }

  /// A line the workspace no longer has is refused, as in the rows (PR #145 round 1).
  @Test func aLineThatIsGoneIsRefused() throws {
    let walk = try Self.rows(.lifeOps(.transport), "Stroll", from: A.at(14, 0), to: A.at(14, 30))
    var edit = DayListEdit(item: try item(walk))
    edit.line = .chosen(.line(LineID(uuid: UUID())))
    edit.time = "1400 1420"
    let checked = edit.check(context(walk), now: A.now)
    #expect(checked.refusal == .unknownLine)
    #expect(checked.command == nil)
  }

  /// A change across midnight says how it splits (PR #145 round 1).
  @Test func aChangeAcrossMidnightSaysHowItSplits() throws {
    let evening = try Self.rows(
      carving, "Whittling", from: A.at(21, 0, day: Self.tuesday),
      to: A.at(21, 30, day: Self.tuesday))
    let (_, checked) = try opened(evening, day: Self.tuesday, time: "2330 0030")
    #expect(checked.refusal == nil)
    #expect(checked.facts.contains(.splitsAtMidnight(before: 30, after: 30)))
    #expect(checked.command?.entries.map(\.value.day) == [Self.tuesday, Self.wednesday])
  }

  /// An entry without clock times stored on a day after today is refused (PR #145 round 1).
  @Test func anUntimedEntryOfALaterDayIsRefused() throws {
    let thursday = try #require(Self.wednesday.adding(days: 1))
    let ahead = Self.row(try A.typed(carving, name: "Whittling", minutes: 25, day: thursday))
    let checked = try opened([ahead], day: thursday, time: "30").1
    #expect(checked.refusal == .inTheFuture)
    #expect(checked.command == nil)
  }

  /// While the time is as it opened, the stored rows keep their spans and minutes: a rename never
  /// reads the time again (PR #145 round 1). A row that ends after 04:00 below a night, and an
  /// hour the clock shows twice, would not read back as stored.
  @Test func aRenameKeepsTheStoredTime() throws {
    let long = try Self.rows(
      carving, "Whittling", from: A.at(22, 0, day: Self.tuesday), to: A.at(6, 0))
    var edit = DayListEdit(item: try item(long, day: Self.tuesday))
    edit.activity = "Carving"
    let checked = edit.check(context(long), now: A.now)
    #expect(checked.refusal == nil)
    #expect(checked.span == DateInterval(start: A.at(22, 0, day: Self.tuesday), end: A.at(6, 0)))
    let entries = try #require(checked.command?.entries)
    #expect(entries.map(\.value.minutes) == long.map(\.value.minutes))
    #expect(entries.map(\.value.clock) == long.map(\.value.clock))
    #expect(entries.map(\.value.activity) == ["Carving", "Carving"])
    #expect(entries.map(\.id) == [edit.entryID, edit.nextDayEntryID])

    let rome = try #require(TimeZone(identifier: "Europe/Rome"))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = rome
    // 01:30, then 90 minutes to the second 02:00 of the night the clocks go back.
    let start = try #require(
      calendar.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 1, minute: 30)))
    let autumn = try #require(LocalDay(year: 2026, month: 10, day: 25))
    let twice = Self.row(
      try TimeEntry.validated(
        day: autumn, clock: ClockSpan(start: start, end: start + 5400, timeZone: rome),
        minutes: 90, subject: carving, source: .manual, activity: "Whittling"))
    var renamed = DayListEdit(item: try item([twice], day: autumn))
    renamed.activity = "Carving"
    let kept = renamed.check(context([twice]), now: A.now)
    #expect(kept.refusal == nil)
    #expect(kept.command?.entries.map(\.value.minutes) == [90])
    #expect(kept.span == DateInterval(start: start, end: start + 5400))
  }

  @Test func anEntryWithoutClockTimesKeepsItsDay() throws {
    let untimed = Self.row(
      try A.typed(.line(world.ai.id), name: "Paper", minutes: 25, day: Self.tuesday))
    let (_, checked) = try opened([untimed], day: Self.tuesday, time: "35")
    #expect(checked.refusal == nil)
    #expect(checked.minutes == 35)
    #expect(checked.command?.entries.map(\.value.day) == [Self.tuesday])
    #expect(checked.command?.entries.map(\.value.clock) == [nil])
  }

  /// F4: a dictated entry stays dictated, and every new row is `edited`.
  @Test func theSourceIsKeptAndTheRowIsEdited() throws {
    let told = try Self.rows(
      carving, "Sanding", from: A.at(18, 30), to: A.at(18, 50), source: .dictation)
    let (_, checked) = try opened(told, time: "1830 1900")
    let entries = try #require(checked.command?.entries)
    #expect(entries.map(\.value.source) == [.dictation])
    #expect(entries.map(\.value.edited) == [true])
    #expect(entries.map(\.value.activity) == ["Sanding"])
  }

  /// F1: its own rows are never an overlap; another entry is.
  @Test func anEntryNeverOverlapsItself() throws {
    let walk = try Self.rows(.lifeOps(.transport), "Stroll", from: A.at(14, 0), to: A.at(14, 30))
    let (_, alone) = try opened(walk, time: "1400 1440")
    #expect(!alone.facts.contains { if case .overlap = $0 { true } else { false } })
    let call = Self.row(try A.phone(.line(world.ai.id), 14, 20, 15, 0, name: "Call"))
    var edit = DayListEdit(item: try item(walk))
    edit.time = "1400 1440"
    let checked = edit.check(context(walk + [call]), now: A.now)
    #expect(checked.facts.contains { if case .overlap = $0 { true } else { false } })
  }

  @Test func theRowsRefusalsHold() throws {
    let walk = try Self.rows(.lifeOps(.transport), "Stroll", from: A.at(14, 0), to: A.at(14, 30))
    #expect(try opened(walk, time: "").1.refusal == .noTime)
    #expect(try opened(walk, time: "1400 1400").1.refusal == .zero)
    #expect(try opened(walk, time: "25:9").1.refusal == .unreadable)
    #expect(try opened(walk, time: "2230 2300").1.refusal == .inTheFuture)
    #expect(try opened(walk, time: "+20").1.refusal == .unreadable)
    var nameless = DayListEdit(item: try item(walk))
    nameless.activity = " "
    nameless.time = "1400 1420"
    #expect(nameless.check(context(walk), now: A.now).refusal == .noActivity)
    for refused in ["", "1400 1400", "2230 2300"] {
      #expect(try opened(walk, time: refused).1.command == nil, "\(refused)")
    }
  }

  @Test func aNewCommandIdForEveryAction() throws {
    let walk = try Self.rows(.lifeOps(.transport), "Stroll", from: A.at(14, 0), to: A.at(14, 30))
    let item = try item(walk)
    #expect(DayListEdit(item: item).commandID != DayListEdit(item: item).commandID)
    let one = try #require(DayListEdit.delete(item))
    let two = try #require(DayListEdit.delete(item))
    #expect(one.id != two.id)
  }

  @Test func aDeleteTakesTheWholeItemAndOnlyATypedOne() throws {
    let pair = try night()
    let delete = try #require(DayListEdit.delete(try item(pair)))
    #expect(delete.replacing.map(\.id) == pair.map(\.id))
    #expect(delete.entries.isEmpty)
    #expect(delete.run.kind == .deleteEntries)
    let codesNight = try Self.rows(
      .lifeOps(.sleep), nil, from: A.at(1, 5), to: A.at(6, 35), source: .dictation)
    #expect(DayListEdit.delete(try item(codesNight)) != nil)
    let phone = Self.row(try A.phone(.lifeOps(.food), 12, 0, 12, 30, name: "Lunch"))
    #expect(DayListEdit.delete(try item([phone])) == nil)
  }

  // MARK: The commands' rules

  @Test func aListThatReplacesIsAnEditOrADelete() throws {
    let walk = try Self.rows(.lifeOps(.transport), "Stroll", from: A.at(14, 0), to: A.at(14, 30))
    let new = Identified(try A.typed(.lifeOps(.transport), name: "Stroll", minutes: 20))
    #expect(try LogEntries(id: .generate(), entries: [new], boundaries: []).run.kind == .logEntries)
    let edit = try LogEntries(id: .generate(), entries: [new], boundaries: [], replacing: walk)
    #expect(edit.run.kind == .editEntries)
    #expect(edit.run.removed.map(\.id) == walk.map(\.id))
    #expect(edit.run.undo.restoredEntries == walk.map(\.id))
    #expect(edit.run.change.removedEntries == walk.map(\.id))
    #expect(edit.run.undo.change.restoredEntries == walk.map(\.id))
    #expect(edit.run.undo.change.removedEntries == [new.id])
    let phone = Self.row(try A.phone(.lifeOps(.food), 12, 0, 12, 30, name: "Lunch"))
    #expect(throws: LogEntriesProblem.sourceNotAllowed) {
      try LogEntries(id: .generate(), entries: [], boundaries: [], replacing: [phone])
    }
    #expect(throws: LogEntriesProblem.empty) {
      try LogEntries(id: .generate(), entries: [], boundaries: [], replacing: [])
    }
  }

  @Test func aRestoreThatRepeatsOrUndoesItsOwnRemovalIsRefused() {
    let id = TimeEntryID.generate()
    #expect(TimeChange(restoredEntries: [id, id]).conflict == .notStored)
    #expect(TimeChange(removedEntries: [id], restoredEntries: [id]).conflict == .notStored)
    #expect(TimeChange(restoredEntries: [id]).conflict == nil)
    #expect(!TimeChange(restoredEntries: [id]).isEmpty)
  }

  /// The in-memory store, as the contract tests check both: a delete undone is the same row.
  @Test func anUndoBringsTheSameRowBack() async throws {
    let store = InMemoryStore(timeZone: A.zone)
    let walk = try Self.rows(.lifeOps(.transport), "Stroll", from: A.at(14, 0), to: A.at(14, 30))
    try await store.apply(
      TimeChange(insertedEntries: walk.map { Identified($0.value, id: $0.id) }), at: A.now)
    let wednesday = Self.wednesday...Self.wednesday
    let stored = await store.timeEntries(in: wednesday).rows
    let delete = try #require(DayListEdit.delete(try item(stored)))
    #expect(try await store.run(delete.run, at: A.now) == .done)
    #expect(await store.timeEntries(in: wednesday).rows.isEmpty)
    #expect(try await store.undo(delete.id, at: A.now) == .undone)
    #expect(await store.timeEntries(in: wednesday).rows.map(\.id) == walk.map(\.id))
  }

  /// F3 in Core: a command built with a removed row of the phone is refused by the store.
  @Test func theStoreRefusesToRemoveARowThatIsNotTyped() async throws {
    let store = InMemoryStore(timeZone: A.zone)
    let phone = Identified(try A.phone(.lifeOps(.food), 12, 0, 12, 30, name: "Lunch"))
    try await store.apply(TimeChange(insertedEntries: [phone]), at: A.now)
    let run = CommandRun(
      id: .generate(), kind: .deleteEntries, origin: .owner, autonomy: .confirm, entries: [],
      boundaries: [], removed: [phone], capture: nil)
    await #expect(throws: CommandRefused.notTyped) { try await store.run(run, at: A.now) }
    let wednesday = Self.wednesday...Self.wednesday
    #expect(await store.timeEntries(in: wednesday).rows.map(\.id) == [phone.id])
  }
}
