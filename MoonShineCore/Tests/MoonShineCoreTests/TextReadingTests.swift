import Foundation
import Testing

@testable import MoonShineCore

/// Log by text's reading (spec LT1b; plan `lt1-plan.md` revision 2 §4 and `p2-lt1b-plan.md`).
/// Every text and name here is invented.
@Suite struct TextReadingTests {
  typealias A = AddTimeWorld

  let world = A()
  static let d = A.day
  static let next = A.day.adding(days: 1)!

  static func at(_ h: Int, _ m: Int, day: LocalDay = d) -> Date { A.at(h, m, day: day) }
  /// On the next day.
  static func n(_ h: Int, _ m: Int) -> Date { A.at(h, m, day: next) }

  static func clock(_ span: String, _ model: String? = nil) -> Spoken<ClockTime> {
    let value = model.flatMap { text -> ClockTime? in
      let parts = text.split(separator: ":").compactMap { Int($0) }
      return ClockTime(hour: parts[0], minute: parts[1])
    }
    return Spoken(span: span, model: value.map { .value($0) } ?? .none)
  }

  static func minutes(_ span: String) -> Spoken<Int> { Spoken(span: span) }

  static func activity(
    _ name: String, then: String? = nil, part: String? = nil, start: String? = nil,
    end: String? = nil, duration: String? = nil, candidates: [String] = []
  ) -> ExtractedItem {
    .activity(
      ExtractedActivity(
        name: name, then: then, part: part, start: start.map { clock($0) },
        end: end.map { clock($0) }, duration: duration.map { minutes($0) },
        candidates: candidates))
  }

  func context(
    mapping: TimeLogMappingState = .absent, lines: LinesRead? = nil,
    typed: [StoredRow<TimeEntry>] = []
  ) -> TextReadingContext {
    TextReadingContext(
      zone: A.zone, lines: lines ?? .read(world.lines),
      activities: ActivityLines(mapping: mapping, lines: world.lines, typed: typed, phone: []),
      stored: [])
  }

  func read(
    _ text: String, _ items: [ExtractedItem], day: Spoken<LocalDay>? = nil, now: Date,
    context: TextReadingContext? = nil, change: (inout TextReading) -> Void = { _ in }
  ) -> TextReadingCheck {
    var reading = TextReading(
      text: text, extraction: .success(TextExtraction(items: items, day: day)))
    change(&reading)
    return reading.recheck(context ?? self.context(), now: now)
  }

  // MARK: An invented evening and morning (PR #120 round 1, O2)

  static let evening =
    "Настольная игра с 19:15 до 20:05, потом мыл посуду 12 минут, потом слушал подкаст 35 минут. "
    + "Проснулся в 7:10, слушал радио до 7:45, потом разминка 15 минут и встал."

  static func eveningItems(candidates: [String] = ["ai"]) -> [ExtractedItem] {
    [
      activity("Настольная игра", start: "с 19:15", end: "до 20:05"),
      activity("мыл посуду", then: "потом", duration: "12 минут"),
      activity("слушал подкаст", then: "потом", duration: "35 минут", candidates: candidates),
      .wake(word: "Проснулся", at: clock("в 7:10")),
      activity("слушал радио", end: "до 7:45"),
      activity("разминка", then: "потом", duration: "15 минут"),
      .wake(word: "встал", at: nil),
    ]
  }

  @Test func anEveningAndAMorningSpanTwoDays() throws {
    let check = read(Self.evening, Self.eveningItems(), now: Self.n(8, 30))
    #expect(check.problems.isEmpty)
    #expect(check.day == Self.d)
    #expect(
      check.rows.map(\.kind) == [
        .activity, .activity, .activity, .sleep, .wake, .activity, .activity,
      ])
    #expect(check.rows.allSatisfy { $0.problems.isEmpty })
    let spans = check.rows.map(\.span)
    #expect(spans[0] == DateInterval(start: Self.at(19, 15), end: Self.at(20, 5)))
    #expect(spans[1] == DateInterval(start: Self.at(20, 5), end: Self.at(20, 17)))
    #expect(spans[2] == DateInterval(start: Self.at(20, 17), end: Self.at(20, 52)))
    #expect(spans[3] == DateInterval(start: Self.at(20, 52), end: Self.n(7, 10)))
    #expect(check.rows[4].at == Self.n(7, 10))
    #expect(spans[5] == DateInterval(start: Self.n(7, 10), end: Self.n(7, 45)))
    #expect(spans[6] == DateInterval(start: Self.n(7, 45), end: Self.n(8, 0)))
    #expect(check.rows[1].facts.contains(.chained))
    #expect(check.rows[2].subject == .line(world.ai.id))
    #expect(check.rows[2].facts.contains(.proposed))
    #expect(check.rows[0].facts.contains(.notMapped))
    #expect(check.rows[3].subject == .lifeOps(.sleep))
    #expect(check.rows[3].facts.contains(.derivedSleep))
    #expect(check.rows[3].facts.contains(.splitsAtMidnight(before: 188, after: 430)))
    // «встал» beside «проснулся» is no second boundary, and its missing time does not block.
    #expect(check.rows[4].facts.contains(.riseNotBoundary))
    let command = try #require(check.command)
    #expect(command.entries.count == 7)
    #expect(command.entries.allSatisfy { $0.value.source == .dictation })
    #expect(command.boundaries.map(\.value.kind) == [.wake])
    #expect(command.boundaries[0].value.day == Self.next)
  }

  @Test func idsStayAcrossRechecks() {
    var reading = TextReading(
      text: Self.evening, extraction: .success(TextExtraction(items: Self.eveningItems())))
    let now = Self.n(8, 30)
    let first = reading.recheck(context(), now: now)
    reading.pick(first.rows[0].id, subject: .line(world.core.id))
    let second = reading.recheck(context(), now: now)
    #expect(first.rows.map(\.id) == second.rows.map(\.id))
    #expect(first.command?.id == second.command?.id)
    #expect(first.command?.entries.map(\.id) == second.command?.entries.map(\.id))
    #expect(second.rows[0].subject == .line(world.core.id))
  }

  // MARK: The day and the open first clock time (spec :199-200; owner, PR #117 round 1)

  @Test func anOpenFirstClockTakesTheLatestHalfNotAfterNow() {
    let text = "с 9 до 10 читал"
    let items = [Self.activity("читал", start: "с 9", end: "до 10")]
    let afternoon = read(text, items, now: Self.at(15, 0))
    #expect(afternoon.rows[0].span == DateInterval(start: Self.at(9, 0), end: Self.at(10, 0)))
    #expect(afternoon.rows[0].facts.contains(.halfAssumed))
    let morning = read(text, items, now: Self.at(8, 0))
    let before = Self.d.previous!
    #expect(morning.day == before)
    #expect(
      morning.rows[0].span
        == DateInterval(start: Self.at(21, 0, day: before), end: Self.at(22, 0, day: before)))
  }

  @Test func aGivenDayTakesItsLaterHalfNotAfterNow() {
    let text = "3 февраля с 9 до 10 читал"
    let check = read(
      text, [Self.activity("читал", start: "с 9", end: "до 10")],
      day: Spoken(span: "3 февраля"), now: Self.n(10, 0))
    #expect(check.day == Self.d)
    #expect(check.rows[0].span == DateInterval(start: Self.at(21, 0), end: Self.at(22, 0)))
    #expect(check.rows[0].facts.contains(.halfAssumed))
  }

  @Test func aPartOfTheDaySettlesTheHalf() {
    let check = read(
      "вечером с 9 до 10 читал",
      [Self.activity("читал", part: "вечером", start: "с 9", end: "до 10")],
      now: Self.at(23, 0))
    #expect(check.rows[0].span == DateInterval(start: Self.at(21, 0), end: Self.at(22, 0)))
    #expect(!check.rows[0].facts.contains(.halfAssumed))
  }

  /// S1: a clock only the model read is open, and stays marked.
  @Test func aModelOnlyFirstClockIsOpenAndMarked() {
    let item = ExtractedItem.activity(
      ExtractedActivity(
        name: "читал", start: Self.clock("около восьми", "08:00"),
        duration: Self.minutes("полчаса")))
    let check = read("около восьми читал полчаса", [item], now: Self.at(22, 40))
    #expect(check.rows[0].span == DateInterval(start: Self.at(20, 0), end: Self.at(20, 30)))
    #expect(check.rows[0].facts.contains(.modelRead))
    #expect(check.rows[0].facts.contains(.halfAssumed))
  }

  @Test func anOpenEndIsTheFirstHalfAfterTheStart() {
    let check = read(
      "с 23:00 до 1 читал", [Self.activity("читал", start: "с 23:00", end: "до 1")],
      now: Self.n(2, 0))
    #expect(
      check.rows[0].span
        == DateInterval(start: Self.at(23, 0), end: Self.n(1, 0)))
    #expect(check.rows[0].facts.contains(.splitsAtMidnight(before: 60, after: 60)))
  }

  @Test func aDayCodeCannotReadBlocks() {
    let check = read(
      "в прошлый понедельник с 20:00 до 21:00 читал",
      [Self.activity("читал", start: "с 20:00", end: "до 21:00")],
      day: Spoken(span: "в прошлый понедельник"), now: Self.at(22, 40))
    #expect(check.problems == [.dayUnread])
    #expect(check.command == nil)
  }

  // MARK: Weekdays, and a part of the day given as the day (WD)

  static let monday = LocalDay(year: 2027, month: 2, day: 1)!
  static let tuesday = LocalDay(year: 2027, month: 2, day: 2)!

  static func span(_ from: Date, _ to: Date) -> DateInterval { DateInterval(start: from, end: to) }

  @Test func aWeekdayGivesTheDay() throws {
    let check = read(
      "в понедельник с 20:00 до 21:00 читал",
      [Self.activity("читал", start: "с 20:00", end: "до 21:00")],
      day: Spoken(span: "в понедельник"), now: Self.at(22, 40))
    #expect(check.problems.isEmpty)
    #expect(check.day == Self.monday)
    #expect(
      check.rows[0].span
        == Self.span(Self.at(20, 0, day: Self.monday), Self.at(21, 0, day: Self.monday)))
    #expect(try #require(check.command).entries.count == 1)
  }

  @Test func aWeekdayThatIsTodayIsToday() {
    let check = read(
      "в четверг с 20:00 до 21:00 читал",
      [Self.activity("читал", start: "с 20:00", end: "до 21:00")],
      day: Spoken(span: "в четверг"), now: Self.n(22, 40))
    #expect(check.problems.isEmpty)
    #expect(check.day == Self.next)
  }

  /// A weekday is the day the text names: the morning after the wake is the day after it.
  @Test func aWeekdayEveningAndItsMorning() throws {
    let text =
      "В понедельник настольная игра с 20:00 до 21:10. Проснулся в 7:05, потом зарядка 10 минут."
    let items: [ExtractedItem] = [
      Self.activity("настольная игра", start: "с 20:00", end: "до 21:10"),
      .wake(word: "Проснулся", at: Self.clock("в 7:05")),
      Self.activity("зарядка", then: "потом", duration: "10 минут"),
    ]
    let check = read(text, items, day: Spoken(span: "В понедельник"), now: Self.at(22, 40))
    #expect(check.problems.isEmpty)
    #expect(check.day == Self.monday)
    #expect(check.rows.map(\.kind) == [.activity, .sleep, .wake, .activity])
    #expect(
      check.rows[0].span
        == Self.span(Self.at(20, 0, day: Self.monday), Self.at(21, 10, day: Self.monday)))
    #expect(check.rows[2].at == Self.at(7, 5, day: Self.tuesday))
    #expect(
      check.rows[3].span
        == Self.span(Self.at(7, 5, day: Self.tuesday), Self.at(7, 15, day: Self.tuesday)))
    #expect(try #require(check.command).boundaries.map(\.value.day) == [Self.tuesday])
  }

  @Test func aPartGivenAsTheDaySettlesTheFirstClock() {
    let check = read(
      "утром с 7 до 7:45 бегал", [Self.activity("бегал", start: "с 7", end: "до 7:45")],
      day: Spoken(span: "утром"), now: Self.at(21, 0))
    #expect(check.problems.isEmpty)
    #expect(check.rows[0].span == Self.span(Self.at(7, 0), Self.at(7, 45)))
    #expect(!check.rows[0].facts.contains(.halfAssumed))
  }

  /// The text's part settles the first clock's row only; later rows follow the chain.
  @Test func theTextsPartSettlesTheFirstRowOnly() {
    let items: [ExtractedItem] = [
      Self.activity("читал", start: "с 11", end: "до 12"),
      .wake(word: "Проснулся", at: Self.clock("в 8:40")),
      Self.activity("гулял", start: "с 9", end: "до 10"),
    ]
    let check = read(
      "Ночью с 11 до 12 читал. Проснулся в 8:40, с 9 до 10 гулял.", items,
      day: Spoken(span: "Ночью"), now: Self.n(10, 30))
    #expect(check.problems.isEmpty)
    #expect(check.rows.map(\.kind) == [.activity, .sleep, .wake, .activity])
    #expect(check.rows[0].span == Self.span(Self.at(23, 0), Self.n(0, 0)))
    #expect(!check.rows[0].facts.contains(.halfAssumed))
    #expect(check.rows[2].at == Self.n(8, 40))
    #expect(check.rows[3].span == Self.span(Self.n(9, 0), Self.n(10, 0)))
  }

  /// Owner (wd-decisions 1): a wake's clock takes no part, so it keeps its assumed half.
  @Test func aWakeFirstTakesNoPart() throws {
    let items: [ExtractedItem] = [
      Self.activity("смотрели кино"),
      .wake(word: "Проснулся", at: Self.clock("в 10")),
      Self.activity("зарядка", then: "потом", duration: "10 минут"),
    ]
    let check = read(
      "Ночью смотрели кино. Проснулся в 10, потом зарядка 10 минут.", items,
      day: Spoken(span: "Ночью"), now: Self.n(11, 30))
    #expect(!check.problems.contains(.dayUnread))
    let wake = try #require(check.rows.first { $0.kind == .wake })
    #expect(wake.at == Self.n(10, 0))
    #expect(wake.facts.contains(.halfAssumed))
  }

  @Test func aPartAfterTheFirstClockSettlesNothing() {
    let check = read(
      "с 10 до 11 гулял, ночью читал 30 минут",
      [
        Self.activity("гулял", start: "с 10", end: "до 11"),
        Self.activity("читал", duration: "30 минут"),
      ],
      day: Spoken(span: "ночью"), now: Self.at(21, 0))
    #expect(!check.problems.contains(.dayUnread))
    #expect(check.rows[0].span == Self.span(Self.at(10, 0), Self.at(11, 0)))
    #expect(check.rows[0].facts.contains(.halfAssumed))
  }

  @Test func aRowsOwnPartComesFirst() {
    let check = read(
      "утром встал поздно, днём с 2 до 3 читал",
      [Self.activity("читал", part: "днём", start: "с 2", end: "до 3")],
      day: Spoken(span: "утром"), now: Self.at(20, 0))
    #expect(check.problems.isEmpty)
    #expect(check.rows[0].span == Self.span(Self.at(14, 0), Self.at(15, 0)))
    #expect(!check.rows[0].facts.contains(.halfAssumed))
  }

  /// When code and the model disagree, the text's part says which of code's halves is offered.
  @Test func theTextsPartSetsTheOffer() {
    let item = ExtractedItem.activity(
      ExtractedActivity(name: "гулял", start: Self.clock("с 7", "20:00"), end: Self.clock("до 8")))
    let check = read(
      "Утром с 7 до 8 гулял", [item], day: Spoken(span: "Утром"), now: Self.at(21, 0))
    let offer = TextRowProblem.valuesDisagree(
      field: .start, code: .clock(ClockTime(hour: 7, minute: 0)!),
      model: .clock(ClockTime(hour: 20, minute: 0)!))
    #expect(check.rows[0].problems.contains(offer))
  }

  /// Owner (wd-decisions 2): a day with a part settles the first clock too.
  @Test func aDayWithAPartSettlesTheFirstClock() {
    let before = Self.d.previous!
    let check = read(
      "вчера утром с 9 до 10 читал", [Self.activity("читал", start: "с 9", end: "до 10")],
      day: Spoken(span: "вчера утром"), now: Self.at(22, 0))
    #expect(check.problems.isEmpty)
    #expect(check.day == before)
    #expect(
      check.rows[0].span == Self.span(Self.at(9, 0, day: before), Self.at(10, 0, day: before)))
    #expect(!check.rows[0].facts.contains(.halfAssumed))
  }

  @Test func theOwnersDayStandsAndThePartSettles() {
    let check = read(
      "утром с 7 до 8 бегал", [Self.activity("бегал", start: "с 7", end: "до 8")],
      day: Spoken(span: "утром"), now: Self.at(22, 0)
    ) { $0.day = Self.monday }
    #expect(check.problems.isEmpty)
    #expect(check.day == Self.monday)
    #expect(
      check.rows[0].span
        == Self.span(Self.at(7, 0, day: Self.monday), Self.at(8, 0, day: Self.monday)))
  }

  /// The text's part settles the row's first clock only; its end follows the start (PR #143 round
  /// 1).
  @Test func theTextsPartSettlesTheFirstClockOnly() {
    let before = Self.d.previous!
    let yesterday = read(
      "Вчера утром с 11 до 4 рисовал", [Self.activity("рисовал", start: "с 11", end: "до 4")],
      day: Spoken(span: "Вчера утром"), now: Self.at(20, 0))
    #expect(yesterday.problems.isEmpty)
    #expect(
      yesterday.rows[0].span
        == Self.span(Self.at(11, 0, day: before), Self.at(16, 0, day: before)))
    let today = read(
      "Утром с 9 до 5 читал", [Self.activity("читал", start: "с 9", end: "до 5")],
      day: Spoken(span: "Утром"), now: Self.at(20, 0))
    #expect(today.rows[0].problems.isEmpty)
    #expect(today.rows[0].span == Self.span(Self.at(9, 0), Self.at(17, 0)))
  }

  /// Owner (wd-decisions 1): a wake that says the first clock keeps the text's part from the rows
  /// after it too (PR #143 round 1).
  @Test func aWakeFirstKeepsThePartFromTheRowsAfter() throws {
    let items: [ExtractedItem] = [
      Self.activity("смотрели кино", duration: "90 минут"),
      .wake(word: "Проснулся", at: Self.clock("в 7:05")),
      Self.activity("гулял", start: "с 9", end: "до 10"),
    ]
    let check = read(
      "Ночью смотрели кино 90 минут. Проснулся в 7:05, с 9 до 10 гулял.", items,
      day: Spoken(span: "Ночью"), now: Self.n(10, 30))
    let walk = try #require(check.rows.first { $0.item == 2 })
    #expect(walk.problems.isEmpty)
    #expect(walk.span == Self.span(Self.n(9, 0), Self.n(10, 0)))
  }

  /// The owner's pick of the half the text's part offered holds when the list is read again: why
  /// the part is given in one pass (PR #143 round 1).
  @Test func aPickOfThePartsHalfHoldsOnRecheck() throws {
    let items: [ExtractedItem] = [
      .activity(
        ExtractedActivity(
          name: "гулял", start: Self.clock("с 7", "20:00"), duration: Self.minutes("30 минут"))),
      Self.activity("читал", start: "с 9", end: "до 10"),
    ]
    var reading = TextReading(
      text: "Утром с 7 гулял 30 минут, с 9 до 10 читал",
      extraction: .success(TextExtraction(items: items, day: Spoken(span: "Утром"))))
    let seven = try #require(ClockTime(hour: 7, minute: 0))
    let eight = try #require(ClockTime(hour: 20, minute: 0))
    let first = reading.recheck(context(), now: Self.at(21, 0))
    #expect(
      first.rows[0].problems.contains(
        .valuesDisagree(field: .start, code: .clock(seven), model: .clock(eight))))
    reading.settle(first.rows[0].id, .start, to: .clock(seven))
    let second = reading.recheck(context(), now: Self.at(21, 0))
    #expect(second.rows[0].problems.isEmpty)
    #expect(second.rows[0].span == Self.span(Self.at(7, 0), Self.at(7, 30)))
    #expect(second.rows[1].span == Self.span(Self.at(9, 0), Self.at(10, 0)))
  }

  /// Deleting the row that took the text's part gives the part to no other row, so a pick made
  /// there still holds (PR #143 round 1).
  @Test func deletingTheFirstRowGivesThePartToNoOther() throws {
    let items: [ExtractedItem] = [
      Self.activity("бегал", start: "с 7", end: "до 8"),
      .activity(
        ExtractedActivity(
          name: "читал", start: Self.clock("с 9", "20:00"), end: Self.clock("до 10"))),
    ]
    var reading = TextReading(
      text: "Утром с 7 до 8 бегал, с 9 до 10 читал",
      extraction: .success(TextExtraction(items: items, day: Spoken(span: "Утром"))))
    let first = reading.recheck(context(), now: Self.at(23, 0))
    let evening = try #require(ClockTime(hour: 21, minute: 0))
    reading.settle(first.rows[1].id, .start, to: .clock(evening))
    reading.delete(first.rows[0].id)
    let second = reading.recheck(context(), now: Self.at(23, 0))
    let row = try #require(second.rows.first { $0.item == 1 })
    #expect(row.problems.isEmpty)
    #expect(row.span == Self.span(Self.at(21, 0), Self.at(22, 0)))
  }

  /// A wake's time the owner typed says a clock, so the text's part goes to no later row (PR #143
  /// round 1).
  @Test func aWakeWithATypedTimeSaysAClock() throws {
    let items: [ExtractedItem] = [
      .wake(word: "проснулся", at: nil),
      Self.activity("гулял", start: "с 9", end: "до 10"),
    ]
    var reading = TextReading(
      text: "Ночью проснулся, с 9 до 10 гулял.",
      extraction: .success(TextExtraction(items: items, day: Spoken(span: "Ночью"))))
    let first = reading.recheck(context(), now: Self.n(10, 30))
    let wake = try #require(first.rows.first { $0.kind == .wake })
    reading.edit(wake.id, time: "07:05")
    let second = reading.recheck(context(), now: Self.n(10, 30))
    let walk = try #require(second.rows.first { $0.item == 1 })
    #expect(walk.problems.isEmpty)
    #expect(walk.span == Self.span(Self.n(9, 0), Self.n(10, 0)))
  }

  /// A part the model gives as the day that the text does not say blocks, as any such day (PR #143
  /// round 1).
  @Test func aPartNotInTheTextBlocks() {
    let check = read(
      "с 7 до 7:45 бегал", [Self.activity("бегал", start: "с 7", end: "до 7:45")],
      day: Spoken(span: "утром"), now: Self.at(21, 0))
    #expect(check.problems == [.dayUnread])
  }

  // MARK: The night of a named day (owner, PR #143 round 1)

  static let saturday = LocalDay(year: 2027, month: 1, day: 30)!
  static let sunday = LocalDay(year: 2027, month: 1, day: 31)!

  /// The review's first two cases: a clock after midnight moves to the next day and says so; one
  /// before midnight stays, and the row after it runs on.
  @Test func theNightOfANamedDayRunsIntoTheNextMorning() {
    let items = [Self.activity("read", start: "from 1", end: "to 2")]
    let check = read(
      "Saturday night I read from 1 to 2", items, day: Spoken(span: "Saturday night"),
      now: Self.at(10, 0))
    #expect(check.problems.isEmpty)
    #expect(check.day == Self.saturday)
    #expect(
      check.rows[0].span
        == Self.span(Self.at(1, 0, day: Self.sunday), Self.at(2, 0, day: Self.sunday)))
    #expect(check.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    let before = read(
      "Saturday night I read from 11 to 1", [Self.activity("read", start: "from 11", end: "to 1")],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(
      before.rows[0].span
        == Self.span(Self.at(23, 0, day: Self.saturday), Self.at(1, 0, day: Self.sunday)))
    #expect(!before.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
  }

  /// The review's third case, and midnight itself.
  @Test func yesterdaysNightFromMidnightIsToday() {
    let yesterday = Self.d.previous!
    for start in ["с 12", "с полуночи"] {
      let check = read(
        "Вчера ночью \(start) до 1 читал", [Self.activity("читал", start: start, end: "до 1")],
        day: Spoken(span: "Вчера ночью"), now: Self.at(10, 0))
      #expect(check.problems.isEmpty, "\(start)")
      #expect(check.day == yesterday, "\(start)")
      #expect(check.rows[0].span == Self.span(Self.at(0, 0), Self.at(1, 0)), "\(start)")
      #expect(check.rows[0].facts.contains(.nightAfterDay(yesterday)), "\(start)")
    }
  }

  /// «Сегодня ночью» said in the morning is the night that just ended: today's small hours.
  @Test func tonightsSmallHoursSaidInTheMorningStayToday() {
    let check = read(
      "Сегодня ночью с 2 до 3 не спал", [Self.activity("не спал", start: "с 2", end: "до 3")],
      day: Spoken(span: "Сегодня ночью"), now: Self.at(8, 0))
    #expect(check.problems.isEmpty)
    #expect(check.rows[0].span == Self.span(Self.at(2, 0), Self.at(3, 0)))
    #expect(!check.rows[0].facts.contains(.nightAfterDay(Self.d)))
  }

  /// A row's own «ночью» beside a day the text names moves the same way.
  @Test func aRowsOwnNightMovesToo() {
    let yesterday = Self.d.previous!
    let check = read(
      "Вчера ночью с 1 до 2 читал",
      [Self.activity("читал", part: "ночью", start: "с 1", end: "до 2")],
      day: Spoken(span: "Вчера"), now: Self.at(10, 0))
    #expect(check.problems.isEmpty)
    #expect(check.rows[0].span == Self.span(Self.at(1, 0), Self.at(2, 0)))
    #expect(check.rows[0].facts.contains(.nightAfterDay(yesterday)))
  }

  /// The row after the moved one follows it on the same day, and carries no fact of its own.
  @Test func theRowAfterTheMovedOneFollowsOnTheSameDay() {
    let items = [
      Self.activity("читал", start: "с 1", end: "до 2"),
      Self.activity("слушал музыку", then: "потом", start: "с 2:30", end: "до 3"),
    ]
    let check = read(
      "В субботу ночью с 1 до 2 читал, потом с 2:30 до 3 слушал музыку", items,
      day: Spoken(span: "В субботу ночью"), now: Self.at(10, 0))
    #expect(check.problems.isEmpty)
    #expect(
      check.rows[1].span
        == Self.span(Self.at(2, 30, day: Self.sunday), Self.at(3, 0, day: Self.sunday)))
    #expect(!check.rows[1].facts.contains(.nightAfterDay(Self.saturday)))
  }

  /// The owner's ⌘[ one day back: the night of the Friday, on the Saturday morning.
  @Test func theOwnersDayOneBackMovesTheNightWithIt() {
    let friday = LocalDay(year: 2027, month: 1, day: 29)!
    let check = read(
      "Saturday night I read from 1 to 2", [Self.activity("read", start: "from 1", end: "to 2")],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0)
    ) { $0.day = friday }
    #expect(check.problems.isEmpty)
    #expect(check.day == friday)
    #expect(
      check.rows[0].span
        == Self.span(Self.at(1, 0, day: Self.saturday), Self.at(2, 0, day: Self.saturday)))
    #expect(check.rows[0].facts.contains(.nightAfterDay(friday)))
  }

  // MARK: The night's edges (owner, WD-2)

  static func sun(_ h: Int, _ m: Int) -> Date { at(h, m, day: sunday) }
  static func sat(_ h: Int, _ m: Int) -> Date { at(h, m, day: saturday) }

  /// Saturday's night, read from 1 to 2 and walked from `walk` to 3; said on Wednesday.
  static func nightReading(walk: String = "from 2:30", readStart: Spoken<ClockTime>? = nil)
    -> TextReading
  {
    let read = ExtractedItem.activity(
      ExtractedActivity(name: "read", start: readStart ?? clock("from 1"), end: clock("to 2")))
    return TextReading(
      text: "Saturday night I read from 1 to 2, walked \(walk) to 3",
      extraction: .success(
        TextExtraction(
          items: [read, activity("walked", start: walk, end: "to 3")],
          day: Spoken(span: "Saturday night"))))
  }

  /// A corrected time of the moved row keeps the night: before 06:00 on the morning, with the
  /// fact; later on the named day, without it.
  @Test func correctingTheMovedRowKeepsTheNight() {
    var reading = Self.nightReading()
    let first = reading.recheck(context(), now: Self.at(10, 0))
    reading.edit(first.rows[0].id, time: "01:00-02:15")
    let early = reading.recheck(context(), now: Self.at(10, 0))
    #expect(early.rows[0].span == Self.span(Self.sun(1, 0), Self.sun(2, 15)))
    #expect(early.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    #expect(early.rows[1].span == Self.span(Self.sun(2, 30), Self.sun(3, 0)))
    reading.edit(first.rows[0].id, time: "23:40-00:20")
    let late = reading.recheck(context(), now: Self.at(10, 0))
    #expect(late.rows[0].span == Self.span(Self.sat(23, 40), Self.sun(0, 20)))
    #expect(!late.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    #expect(late.rows[1].span == Self.span(Self.sun(2, 30), Self.sun(3, 0)))
  }

  @Test func correctingARowSpokenBeforeMidnightIntoTheNight() {
    var reading = TextReading(
      text: "Saturday night I read from 11 to 1",
      extraction: .success(
        TextExtraction(
          items: [Self.activity("read", start: "from 11", end: "to 1")],
          day: Spoken(span: "Saturday night"))))
    let first = reading.recheck(context(), now: Self.at(10, 0))
    reading.edit(first.rows[0].id, time: "00:40-01:20")
    let check = reading.recheck(context(), now: Self.at(10, 0))
    #expect(check.rows[0].span == Self.span(Self.sun(0, 40), Self.sun(1, 20)))
    #expect(check.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
  }

  /// The limit counts from the day the row stands on.
  @Test func aMovedNightMayEndAfterFour() {
    let check = read(
      "Saturday night I read from 3 to 5", [Self.activity("read", start: "from 3", end: "to 5")],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(check.rows[0].problems.isEmpty)
    #expect(check.rows[0].span == Self.span(Self.sun(3, 0), Self.sun(5, 0)))
  }

  @Test func aWholeDayToldFromItsSmallHours() {
    let text =
      "Saturday night I read from 01:00 to 02:00, then walked from 08:00 to 09:00, "
      + "then cooked from 13:00 to 14:00"
    let items = [
      Self.activity("read", start: "from 01:00", end: "to 02:00"),
      Self.activity("walked", then: "then", start: "from 08:00", end: "to 09:00"),
      Self.activity("cooked", then: "then", start: "from 13:00", end: "to 14:00"),
    ]
    let check = read(text, items, day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(check.rows.allSatisfy { $0.problems.isEmpty })
    #expect(
      check.rows.map(\.span) == [
        Self.span(Self.sun(1, 0), Self.sun(2, 0)), Self.span(Self.sun(8, 0), Self.sun(9, 0)),
        Self.span(Self.sun(13, 0), Self.sun(14, 0)),
      ])
    let friday = LocalDay(year: 2027, month: 1, day: 29)!
    let back = read(text, items, day: Spoken(span: "Saturday night"), now: Self.at(10, 0)) {
      $0.day = friday
    }
    #expect(back.rows.allSatisfy { $0.problems.isEmpty })
    #expect(
      back.rows.map(\.span) == [
        Self.span(Self.sat(1, 0), Self.sat(2, 0)), Self.span(Self.sat(8, 0), Self.sat(9, 0)),
        Self.span(Self.sat(13, 0), Self.sat(14, 0)),
      ])
  }

  /// A deleted moved row changes itself alone, and the first row after it on the morning says why
  /// (owner, wd2-decisions 1).
  @Test(arguments: ["from 02:30", "from 2:30"])
  func deletingTheMovedRowLeavesTheRest(_ walk: String) throws {
    var reading = Self.nightReading(walk: walk)
    let first = reading.recheck(context(), now: Self.at(10, 0))
    reading.delete(first.rows[0].id)
    let check = reading.recheck(context(), now: Self.at(10, 0))
    let row = try #require(check.rows.first { $0.item == 1 })
    #expect(row.span == Self.span(Self.sun(2, 30), Self.sun(3, 0)))
    #expect(row.facts.contains(.nightAfterDay(Self.saturday)))
    #expect(check.day == Self.saturday)
  }

  /// A moved row with no span of its own keeps the fact, and the rows after it stay (owner,
  /// wd2-decisions 1).
  @Test(arguments: ["45", "", "25:00"])
  func aMovedRowWithoutASpanLeavesTheRest(_ typed: String) {
    var reading = Self.nightReading()
    let first = reading.recheck(context(), now: Self.at(10, 0))
    reading.edit(first.rows[0].id, time: typed)
    let check = reading.recheck(context(), now: Self.at(10, 0))
    #expect(check.rows[0].span == nil)
    #expect(check.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    #expect(check.rows[1].span == Self.span(Self.sun(2, 30), Self.sun(3, 0)))
  }

  @Test func aMovedRowWithNoEndAnchorsAtItsStart() {
    let check = read(
      "Saturday night I read from 1, walked from 2:30 to 3",
      [
        Self.activity("read", start: "from 1"),
        Self.activity("walked", start: "from 2:30", end: "to 3"),
      ],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(check.rows[1].span == Self.span(Self.sun(2, 30), Self.sun(3, 0)))
  }

  /// While the moved row's start waits for a pick, the night is judged on the half the part offers:
  /// the rows after it stay on the morning, and the row says nothing until it is picked; the other
  /// half ends the night (owner, wd2-decisions 2).
  @Test func whileTheStartWaitsTheRowsStayOnTheMorning() throws {
    var reading = Self.nightReading(readStart: Self.clock("from 1", "20:00"))
    let waiting = reading.recheck(context(), now: Self.at(10, 0))
    #expect(!waiting.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    #expect(waiting.rows[1].span == Self.span(Self.sun(2, 30), Self.sun(3, 0)))
    let one = try #require(ClockTime(hour: 1, minute: 0))
    reading.settle(waiting.rows[0].id, .start, to: .clock(one))
    let picked = reading.recheck(context(), now: Self.at(10, 0))
    #expect(picked.rows[0].span == Self.span(Self.sun(1, 0), Self.sun(2, 0)))
    #expect(picked.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    let evening = try #require(ClockTime(hour: 20, minute: 0))
    reading.settle(waiting.rows[0].id, .start, to: .clock(evening))
    let other = reading.recheck(context(), now: Self.at(10, 0))
    #expect(other.rows[0].span?.start == Self.sat(20, 0))
    #expect(!other.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
  }

  /// With no night, a deleted row whose start waits for a pick leaves the next row first, with its
  /// assumed half, as before.
  @Test func deletingARowThatWaitsForAPickKeepsTheHalfAssumed() {
    let items: [ExtractedItem] = [
      .activity(
        ExtractedActivity(
          name: "читал", start: Self.clock("с 9", "20:00"), duration: Self.minutes("30 минут"))),
      Self.activity("гулял", start: "с 11", end: "до 12"),
    ]
    var reading = TextReading(
      text: "с 9 читал 30 минут, с 11 до 12 гулял",
      extraction: .success(TextExtraction(items: items)))
    let first = reading.recheck(context(), now: Self.at(22, 0))
    reading.delete(first.rows[0].id)
    let check = reading.recheck(context(), now: Self.at(22, 0))
    #expect(check.rows[0].span == Self.span(Self.at(11, 0), Self.at(12, 0)))
    #expect(check.rows[0].facts.contains(.halfAssumed))
  }

  /// Outside the night a deleted row changes its followers, as before.
  @Test func anEveningWithNoNightKeepsItsChain() {
    var reading = TextReading(
      text: "читал с 20:00 до 21:25, потом гулял 30 минут",
      extraction: .success(
        TextExtraction(items: [
          Self.activity("читал", start: "с 20:00", end: "до 21:25"),
          Self.activity("гулял", then: "потом", duration: "30 минут"),
        ])))
    let first = reading.recheck(context(), now: Self.at(22, 0))
    reading.delete(first.rows[0].id)
    let check = reading.recheck(context(), now: Self.at(22, 0))
    #expect(check.rows[0].span == nil)
    #expect(check.rows[0].minutes == 30)
    #expect(check.rows[0].facts.contains(.noAnchor))
  }

  @Test func theNightIsJudgedOnTheClockThePartSettled() {
    let item = ExtractedItem.activity(
      ExtractedActivity(
        name: "read", start: Self.clock("from 11", "20:00"), end: Self.clock("to 1")))
    let check = read(
      "Saturday night I read from 11 to 1", [item], day: Spoken(span: "Saturday night"),
      now: Self.at(10, 0))
    #expect(!check.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
  }

  @Test func theNightEndsAtSix() {
    let before = read(
      "Saturday night I read from 5:30 to 6",
      [Self.activity("read", start: "from 5:30", end: "to 6")],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(before.rows[0].span == Self.span(Self.sun(5, 30), Self.sun(6, 0)))
    #expect(before.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    let six = read(
      "Saturday night I read from 06:00 to 07:00",
      [Self.activity("read", start: "from 06:00", end: "to 07:00")],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(six.rows[0].span == Self.span(Self.sat(6, 0), Self.sat(7, 0)))
    #expect(!six.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
  }

  // MARK: The night's edges, PR #147 round 1

  /// A night of three rows, read and walked and stretched; said on Wednesday.
  static func nightOfThree() -> TextReading {
    TextReading(
      text: "Saturday night I read from 1 to 2, walked from 2:30 to 3, stretched from 3:10 to 3:30",
      extraction: .success(
        TextExtraction(
          items: [
            activity("read", start: "from 1", end: "to 2"),
            activity("walked", start: "from 2:30", end: "to 3"),
            activity("stretched", start: "from 3:10", end: "to 3:30"),
          ], day: Spoken(span: "Saturday night"))))
  }

  /// A row corrected and then deleted: its typed time goes with it, and the rows after it stay.
  @Test func correctedThenDeletedLeavesTheRest() throws {
    var reading = Self.nightReading()
    let first = reading.recheck(context(), now: Self.at(10, 0))
    reading.edit(first.rows[0].id, time: "23:10-23:50")
    reading.delete(first.rows[0].id)
    let check = reading.recheck(context(), now: Self.at(10, 0))
    let walk = try #require(check.rows.first { $0.item == 1 })
    #expect(walk.span == Self.span(Self.sun(2, 30), Self.sun(3, 0)))
    var late = TextReading(
      text: "Saturday night I read from 11 to 1, walked from 1:40 to 2",
      extraction: .success(
        TextExtraction(
          items: [
            Self.activity("read", start: "from 11", end: "to 1"),
            Self.activity("walked", start: "from 1:40", end: "to 2"),
          ], day: Spoken(span: "Saturday night"))))
    let before = late.recheck(context(), now: Self.at(10, 0))
    late.edit(before.rows[0].id, time: "00:25-01:05")
    late.delete(before.rows[0].id)
    let after = late.recheck(context(), now: Self.at(10, 0))
    let lateWalk = try #require(after.rows.first { $0.item == 1 })
    #expect(lateWalk.span == Self.span(Self.sun(1, 40), Self.sun(2, 0)))
  }

  /// A start typed over one code could not read judges the night.
  @Test func aTypedStartOverAnUnreadStartJudgesTheNight() {
    var reading = TextReading(
      text: "Saturday night I read from late to 2",
      extraction: .success(
        TextExtraction(
          items: [Self.activity("read", start: "from late", end: "to 2")],
          day: Spoken(span: "Saturday night"))))
    let first = reading.recheck(context(), now: Self.at(10, 0))
    reading.edit(first.rows[0].id, time: "01:05-01:50")
    let check = reading.recheck(context(), now: Self.at(10, 0))
    #expect(check.rows[0].span == Self.span(Self.sun(1, 5), Self.sun(1, 50)))
    #expect(check.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
  }

  /// In an hour a spring clock change skips, the night's row blocks and the rows after it stay on
  /// the morning.
  @Test func aSkippedHourBlocksAndTheNightHolds() throws {
    let berlin = try #require(TimeZone(identifier: "Europe/Berlin"))
    let saturday = try #require(LocalDay(year: 2027, month: 3, day: 27))
    let sunday = try #require(LocalDay(year: 2027, month: 3, day: 28))
    let now = try #require(
      WallTime.on(
        ClockTime(hour: 10, minute: 0)!, day: LocalDay(year: 2027, month: 3, day: 31)!,
        in: berlin))
    let context = TextReadingContext(
      zone: berlin, lines: .read(world.lines),
      activities: ActivityLines(mapping: .absent, lines: world.lines, typed: [], phone: []),
      stored: [])
    let check = read(
      "Saturday night I read from 2:30 to 4, walked from 04:10 to 05:00",
      [
        Self.activity("read", start: "from 2:30", end: "to 4"),
        Self.activity("walked", start: "from 04:10", end: "to 05:00"),
      ],
      day: Spoken(span: "Saturday night"), now: now, context: context)
    #expect(check.day == saturday)
    #expect(check.rows[0].problems.contains(.clockNotOnDay))
    let walk = try #require(check.rows.first { $0.item == 1 })
    #expect(
      walk.span?.start == WallTime.on(ClockTime(hour: 4, minute: 10)!, day: sunday, in: berlin))
  }

  /// A row said before the night's row stays on the named day, as said and as typed.
  @Test func aRowSaidBeforeTheNightStaysOnTheNamedDay() {
    var reading = TextReading(
      text: "Saturday night I cooked 30 minutes, then read from 1 to 2",
      extraction: .success(
        TextExtraction(
          items: [
            Self.activity("cooked", duration: "30 minutes"),
            Self.activity("read", then: "then", start: "from 1", end: "to 2"),
          ], day: Spoken(span: "Saturday night"))))
    let first = reading.recheck(context(), now: Self.at(10, 0))
    #expect(first.rows[0].day == Self.saturday)
    #expect(first.rows[1].span == Self.span(Self.sun(1, 0), Self.sun(2, 0)))
    reading.edit(first.rows[0].id, time: "22:10-23:25")
    let typed = reading.recheck(context(), now: Self.at(10, 0))
    #expect(typed.rows[0].span == Self.span(Self.sat(22, 10), Self.sat(23, 25)))
    #expect(typed.rows[1].span == Self.span(Self.sun(1, 0), Self.sun(2, 0)))
  }

  /// The row says the move while it stands on the morning, a value waiting for a pick or not;
  /// pinned to another day it says nothing.
  @Test func theFactFollowsTheRowsDay() {
    let waitingEnd = read(
      "Saturday night I read from 1 to 2",
      [
        .activity(
          ExtractedActivity(
            name: "read", start: Self.clock("from 1"), end: Self.clock("to 2", "05:00")))
      ],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(waitingEnd.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    let waitingLength = read(
      "Saturday night I read from 1 40 minutes",
      [
        .activity(
          ExtractedActivity(
            name: "read", start: Self.clock("from 1"),
            duration: Spoken(span: "40 minutes", model: .value(14))))
      ],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(waitingLength.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    var pinned = Self.nightReading()
    let first = pinned.recheck(context(), now: Self.at(10, 0))
    pinned.edit(first.rows[0].id, time: "45")
    pinned.pin(first.rows[0].id, day: Self.saturday)
    let check = pinned.recheck(context(), now: Self.at(10, 0))
    #expect(check.rows[0].day == Self.saturday)
    #expect(!check.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
  }

  /// The rows after the night's row, deleted or with no span, go on from its spoken end.
  @Test func theRowsAfterGoOnFromTheSpokenEnd() throws {
    func reading() -> TextReading {
      TextReading(
        text: "Saturday night I read from 1 to 2, then walked 30 minutes",
        extraction: .success(
          TextExtraction(
            items: [
              Self.activity("read", start: "from 1", end: "to 2"),
              Self.activity("walked", then: "then", duration: "30 minutes"),
            ], day: Spoken(span: "Saturday night"))))
    }
    var deleted = reading()
    let first = deleted.recheck(context(), now: Self.at(10, 0))
    deleted.delete(first.rows[0].id)
    let gone = deleted.recheck(context(), now: Self.at(10, 0))
    let walk = try #require(gone.rows.first { $0.item == 1 })
    #expect(walk.span == Self.span(Self.sun(2, 0), Self.sun(2, 30)))
    var minutes = reading()
    let said = minutes.recheck(context(), now: Self.at(10, 0))
    minutes.edit(said.rows[0].id, time: "45")
    let short = minutes.recheck(context(), now: Self.at(10, 0))
    #expect(short.rows[1].span == Self.span(Self.sun(2, 0), Self.sun(2, 30)))
  }

  /// After a delete the fact goes once, to the first row on the morning, and only when the deleted
  /// row stood on it.
  @Test func theFactAfterADeleteGoesOnce() {
    var three = Self.nightOfThree()
    let first = three.recheck(context(), now: Self.at(10, 0))
    three.delete(first.rows[0].id)
    let check = three.recheck(context(), now: Self.at(10, 0))
    #expect(check.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    #expect(!check.rows[1].facts.contains(.nightAfterDay(Self.saturday)))
    var evening = TextReading(
      text: "Saturday night I read from 11 to 11:30, walked from 11:40 to 12",
      extraction: .success(
        TextExtraction(
          items: [
            Self.activity("read", start: "from 11", end: "to 11:30"),
            Self.activity("walked", start: "from 11:40", end: "to 12"),
          ], day: Spoken(span: "Saturday night"))))
    let said = evening.recheck(context(), now: Self.at(10, 0))
    evening.delete(said.rows[0].id)
    let after = evening.recheck(context(), now: Self.at(10, 0))
    #expect(after.rows[0].span == Self.span(Self.sat(23, 40), Self.sun(0, 0)))
    #expect(!after.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
  }

  /// A time typed over a row that waits for a pick says the move; a waiting end anchors the rows
  /// after it at the offered end.
  @Test func aWaitingRowTypedOrWithAWaitingEnd() {
    var typed = Self.nightReading(readStart: Self.clock("from 1", "20:00"))
    let first = typed.recheck(context(), now: Self.at(10, 0))
    typed.edit(first.rows[0].id, time: "01:05-01:50")
    let check = typed.recheck(context(), now: Self.at(10, 0))
    #expect(check.rows[0].facts.contains(.nightAfterDay(Self.saturday)))
    let waitingEnd = read(
      "Saturday night I read from 1 to 2, then walked 30 minutes",
      [
        .activity(
          ExtractedActivity(
            name: "read", start: Self.clock("from 1"), end: Self.clock("to 2", "05:00"))),
        Self.activity("walked", then: "then", duration: "30 minutes"),
      ],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(waitingEnd.rows[1].span == Self.span(Self.sun(2, 0), Self.sun(2, 30)))
  }

  /// Owner (pr147-round1): the rows after the night's row stay where the text puts them, whatever
  /// the owner types on that row; the first of them on the morning says why.
  @Test func correctingTheNightsRowLeavesTheRowsAfter() {
    var walk = TextReading(
      text: "Saturday night I read from 1 to 2, walked from 7 to 8",
      extraction: .success(
        TextExtraction(
          items: [
            Self.activity("read", start: "from 1", end: "to 2"),
            Self.activity("walked", start: "from 7", end: "to 8"),
          ], day: Spoken(span: "Saturday night"))))
    let said = walk.recheck(context(), now: Self.at(10, 0))
    walk.edit(said.rows[0].id, time: "20:10-20:35")
    let evening = walk.recheck(context(), now: Self.at(10, 0))
    #expect(evening.rows[0].span == Self.span(Self.sat(20, 10), Self.sat(20, 35)))
    #expect(evening.rows[1].span == Self.span(Self.sun(7, 0), Self.sun(8, 0)))
    #expect(evening.rows[1].facts.contains(.nightAfterDay(Self.saturday)))
    var whole = TextReading(
      text: "Saturday night I read from 01:00 to 02:00, then walked from 08:00 to 09:00, "
        + "then cooked from 13:00 to 14:00",
      extraction: .success(
        TextExtraction(
          items: [
            Self.activity("read", start: "from 01:00", end: "to 02:00"),
            Self.activity("walked", then: "then", start: "from 08:00", end: "to 09:00"),
            Self.activity("cooked", then: "then", start: "from 13:00", end: "to 14:00"),
          ], day: Spoken(span: "Saturday night"))))
    let first = whole.recheck(context(), now: Self.at(10, 0))
    whole.edit(first.rows[0].id, time: "23:20-23:55")
    let check = whole.recheck(context(), now: Self.at(10, 0))
    #expect(check.rows[0].span == Self.span(Self.sat(23, 20), Self.sat(23, 55)))
    #expect(check.rows[1].problems.isEmpty)
    #expect(check.rows[1].span == Self.span(Self.sun(8, 0), Self.sun(9, 0)))
    #expect(check.rows[2].span == Self.span(Self.sun(13, 0), Self.sun(14, 0)))
  }

  /// A row that says only an end is judged on it.
  @Test func theNightIsJudgedOnAnEndAlone() {
    let check = read(
      "Saturday night I read to 2, walked from 2:30 to 3",
      [
        Self.activity("read", end: "to 2"),
        Self.activity("walked", start: "from 2:30", end: "to 3"),
      ],
      day: Spoken(span: "Saturday night"), now: Self.at(10, 0))
    #expect(check.rows[1].span == Self.span(Self.sun(2, 30), Self.sun(3, 0)))
  }

  /// A row's own part settles its first clock only; an end that says a part itself keeps it
  /// (owner, PR #143 round 1).
  @Test func aRowsOwnPartLeavesItsEndAlone() {
    let long = read(
      "утром с 11 до 4 рисовал",
      [Self.activity("рисовал", part: "утром", start: "с 11", end: "до 4")], now: Self.at(20, 0))
    #expect(long.rows[0].span == Self.span(Self.at(11, 0), Self.at(16, 0)))
    let said = read(
      "утром с 9 до 11 ночью гулял",
      [Self.activity("гулял", part: "утром", start: "с 9", end: "до 11 ночью")],
      now: Self.at(23, 30))
    #expect(said.rows[0].span == Self.span(Self.at(9, 0), Self.at(23, 0)))
  }

  /// The owner's day clears a day code cannot read, and the span's part still settles.
  @Test func theOwnersDayClearsAnUnreadDayWithAPart() {
    let check = read(
      "в прошлый понедельник утром с 9 до 10 читал",
      [Self.activity("читал", start: "с 9", end: "до 10")],
      day: Spoken(span: "в прошлый понедельник утром"), now: Self.at(22, 0)
    ) { $0.day = Self.monday }
    #expect(check.problems.isEmpty)
    #expect(check.command != nil)
    #expect(
      check.rows[0].span
        == Self.span(Self.at(9, 0, day: Self.monday), Self.at(10, 0, day: Self.monday)))
  }

  @Test func noClockAtAllTakesTheDefaultDay() {
    let check = read(
      "читал 30 минут", [Self.activity("читал", duration: "30 минут")], now: Self.at(22, 40))
    #expect(check.day == Self.d)
    #expect(check.rows[0].minutes == 30)
    #expect(check.rows[0].span == nil)
    #expect(check.rows[0].facts.contains(.noAnchor))
    #expect(check.command?.entries.first?.value.clock == nil)
  }

  // MARK: The chain (A2, A3; owner, 2026-12-22)

  @Test func aStartIsNearestTheChainsEnd() {
    let sameEvening = read(
      "читал с 20:00 до 21:25, потом с 21:25 до 22:00 гулял",
      [
        Self.activity("читал", start: "с 20:00", end: "до 21:25"),
        Self.activity("гулял", then: "потом", start: "с 21:25", end: "до 22:00"),
      ], now: Self.at(22, 40))
    #expect(sameEvening.rows[1].span == DateInterval(start: Self.at(21, 25), end: Self.at(22, 0)))
    #expect(
      !sameEvening.rows[1].facts.contains(where: { if case .gap = $0 { true } else { false } }))

    let earlier = read(
      "читал с 20:00 до 21:00, а до этого гулял с 19:00 до 20:00",
      [
        Self.activity("читал", start: "с 20:00", end: "до 21:00"),
        Self.activity("гулял", start: "с 19:00", end: "до 20:00"),
      ], now: Self.at(22, 40))
    #expect(earlier.rows[1].span == DateInterval(start: Self.at(19, 0), end: Self.at(20, 0)))
    #expect(
      !earlier.rows[1].facts.contains(where: { if case .overlap = $0 { true } else { false } }))

    let afterMidnight = read(
      "читал с 23:00 до 23:50, потом гулял с 0:10 до 0:40",
      [
        Self.activity("читал", start: "с 23:00", end: "до 23:50"),
        Self.activity("гулял", then: "потом", start: "с 0:10", end: "до 0:40"),
      ], now: Self.n(1, 0))
    #expect(
      afterMidnight.rows[1].span
        == DateInterval(start: Self.n(0, 10), end: Self.n(0, 40)))
    #expect(afterMidnight.rows[1].facts.contains(.gap(minutes: 20)))
  }

  /// A row that goes back before midnight from the first clock time starts on the day before D,
  /// and splits at midnight; only a start after D is refused (PR #121, the architect).
  @Test func aRowBackBeforeMidnightStartsTheDayBefore() {
    let check = read(
      "гулял с 0:40 до 1:10, а до этого читал с 23:15 до 0:30",
      [
        Self.activity("гулял", start: "с 0:40", end: "до 1:10"),
        Self.activity("читал", start: "с 23:15", end: "до 0:30"),
      ], now: Self.n(2, 0))
    #expect(check.day == Self.next)
    #expect(check.rows[1].problems.isEmpty)
    #expect(check.rows[1].span == DateInterval(start: Self.at(23, 15), end: Self.n(0, 30)))
    #expect(check.rows[1].facts.contains(.splitsAtMidnight(before: 45, after: 30)))
  }

  @Test func theTimeRulesOfTheAddTimeWindowHold() {
    func problems(_ text: String, _ item: ExtractedItem) -> [TextRowProblem] {
      let check = read(text, [item], now: Self.at(23, 50))
      #expect(check.command == nil)
      return check.rows.first?.problems ?? []
    }
    let zero = Self.activity("читал", start: "с 21:00", end: "до 21:00")
    #expect(problems("с 21:00 до 21:00 читал", zero) == [.zero])
    let backwards = Self.activity("читал", start: "с 21:00", end: "до 20:30")
    #expect(problems("с 21:00 до 20:30 читал", backwards) == [.endBeforeStart])
    let day = Self.activity("читал", start: "с 21:00", duration: "1440 минут")
    #expect(problems("с 21:00 читал 1440 минут", day) == [.overADay])
    #expect(
      problems("с 21:00 читал", Self.activity("читал", start: "с 21:00")) == [.noTime])
  }

  @Test func minutesChainAfterTheWake() {
    let check = read(
      "Проснулся в 6:30, зарядка 15 минут",
      [
        .wake(word: "Проснулся", at: Self.clock("в 6:30")),
        Self.activity("зарядка", duration: "15 минут"),
      ],
      now: Self.at(8, 0))
    #expect(check.rows.map(\.kind) == [.wake, .activity])
    #expect(check.rows[1].span == DateInterval(start: Self.at(6, 30), end: Self.at(6, 45)))
    #expect(check.rows[1].facts.contains(.chained))
    #expect(check.command != nil)
  }

  @Test func anEndAfterNowBlocks() {
    let check = read(
      "с 22:00 до 23:30 читал", [Self.activity("читал", start: "с 22:00", end: "до 23:30")],
      now: Self.at(23, 0))
    #expect(check.rows[0].problems == [.endsAfterNow])
    #expect(check.command == nil)
  }

  // MARK: Sleep, wake and bed (A8; owner, 2026-12-22)

  @Test func aBedAloneStartsTheSleep() throws {
    let check = read(
      "Лёг в 23:10, проснулся в 6:30",
      [
        .bed(word: "Лёг", at: Self.clock("в 23:10")),
        .wake(word: "проснулся", at: Self.clock("в 6:30")),
      ],
      now: Self.n(8, 0))
    #expect(check.rows.map(\.kind) == [.bed, .sleep, .wake])
    #expect(
      check.rows[1].span
        == DateInterval(start: Self.at(23, 10), end: Self.n(6, 30)))
    let command = try #require(check.command)
    #expect(command.boundaries.map(\.value.kind) == [.bed, .wake])
    #expect(command.boundaries[0].value.day == Self.d)
  }

  @Test func aBedBeforeTheEveningsEndStartsNothing() {
    let check = read(
      "читал с 22:00 до 23:30, лёг в 23:00, проснулся в 6:30",
      [
        Self.activity("читал", start: "с 22:00", end: "до 23:30"),
        .bed(word: "лёг", at: Self.clock("в 23:00")),
        .wake(word: "проснулся", at: Self.clock("в 6:30")),
      ], now: Self.n(8, 0))
    #expect(check.rows[1].facts.contains(.bedBeforeEnd))
    #expect(check.rows[2].span?.start == Self.at(23, 30))
  }

  @Test func noSleepRowWithoutAGapToTell() {
    let atTheEnd = read(
      "читал с 22:00 до 23:30, проснулся в 23:30",
      [
        Self.activity("читал", start: "с 22:00", end: "до 23:30"),
        .wake(word: "проснулся", at: Self.clock("в 23:30")),
      ], now: Self.at(23, 50))
    #expect(atTheEnd.rows.map(\.kind) == [.activity, .wake])
    #expect(atTheEnd.rows[1].facts.contains(.endAfterWake))

    // `06:30` with its zero is not open: an open `6:30` would be 18:30 the same evening.
    let tooLong = read(
      "читал с 13:00 до 14:00, проснулся в 06:30",
      [
        Self.activity("читал", start: "с 13:00", end: "до 14:00"),
        .wake(word: "проснулся", at: Self.clock("в 06:30")),
      ], now: Self.n(8, 0))
    #expect(tooLong.rows.map(\.kind) == [.activity, .wake])
    #expect(tooLong.rows[1].facts.contains(.sleepGapTooLong(minutes: 990)))

    let unknown = read(
      "гулял 30 минут, проснулся в 6:30",
      [
        Self.activity("гулял", duration: "30 минут"),
        .wake(word: "проснулся", at: Self.clock("в 6:30")),
      ],
      now: Self.at(8, 0))
    #expect(unknown.rows[1].facts.contains(.sleepGapUnknown))
  }

  /// S2: the boundary's word is checked against code's table.
  @Test func aBoundaryWordMustSayItsKind() {
    let mismatch = read(
      "проснулся в 6:30", [.bed(word: "проснулся", at: Self.clock("в 6:30"))], now: Self.at(8, 0))
    #expect(mismatch.rows[0].problems == [.boundaryWordMismatch])
    #expect(mismatch.command == nil)
    let unread = read(
      "зевнул в 6:30", [.wake(word: "зевнул", at: Self.clock("в 6:30"))], now: Self.at(8, 0))
    #expect(unread.rows[0].problems == [.boundaryWordUnread])
    let noTime = read("проснулся", [.wake(word: "проснулся", at: nil)], now: Self.at(8, 0))
    #expect(noTime.rows[0].problems == [.boundaryWithoutTime])
  }

  /// An empty name or word blocks its own row only, and is never searched for in the text (PR
  /// #123, the architect's finding before the merge).
  @Test func anEmptyNameOrWordBlocksItsRowOnly() {
    let check = read(
      "с 9:00 до 10:00, потом обед 30 минут, в 23:00",
      [
        Self.activity("", start: "с 9:00", end: "до 10:00"),
        Self.activity("обед", then: "потом", duration: "30 минут"),
        .bed(word: "", at: Self.clock("в 23:00")),
      ], now: Self.n(8, 0))
    #expect(check.problems.isEmpty)
    #expect(check.rows.map(\.kind) == [.activity, .activity, .bed])
    #expect(check.rows[0].problems == [.nameNotStorable])
    #expect(check.rows[0].spans.first == .some(nil))
    #expect(check.rows[1].problems.isEmpty)
    #expect(check.rows[2].problems == [.boundaryWordUnread])
    #expect(check.rows[2].spans.first == .some(nil))
    #expect(check.command == nil)
  }

  @Test func aRiseWithoutAWakeIsTheWake() {
    let check = read(
      "встал в 7:00", [.wake(word: "встал", at: Self.clock("в 7:00"))], now: Self.at(8, 0))
    #expect(check.rows.map(\.kind) == [.wake])
    #expect(check.command?.boundaries.count == 1)
  }

  // MARK: Subjects (A4, O4, history)

  @Test func anUnreadableLookupOrLinesBlockEverything() {
    let items = [Self.activity("читал", start: "с 20:00", end: "до 21:00")]
    let alias = read(
      "читал с 20:00 до 21:00", items, now: Self.at(22, 40), context: context(mapping: .invalid))
    #expect(alias.problems == [.mappingUnreadable])
    #expect(alias.command == nil)
    let lines = read(
      "читал с 20:00 до 21:00", items, now: Self.at(22, 40), context: context(lines: .unreadable))
    #expect(lines.problems == [.linesUnreadable])
    #expect(lines.command == nil)
  }

  @Test func theLookupComesBeforeAnyCandidate() throws {
    let mapping = try world.mapping([
      TimeLogRule(activity: "Idle", target: .ignore, also: [], background: false),
      TimeLogRule(activity: "Guitar", target: .line("guitar"), also: [], background: false),
    ])
    let check = read(
      "Idle с 20:00 до 21:00, Guitar с 21:00 до 21:30",
      [
        Self.activity("Idle", start: "с 20:00", end: "до 21:00", candidates: ["ai"]),
        Self.activity("Guitar", start: "с 21:00", end: "до 21:30", candidates: ["ai"]),
      ], now: Self.at(22, 40), context: context(mapping: .read(mapping)))
    #expect(check.rows[0].subject == .unmapped)
    #expect(check.rows[0].facts.contains(.ignoredByMapping))
    #expect(!check.rows[0].facts.contains(.proposed))
    #expect(check.rows[1].facts.contains(.mappingLineMissing))
    #expect(check.rows[1].subject == .line(world.ai.id))
    #expect(check.rows[1].facts.contains(.proposed))
  }

  @Test func aLinesOwnNameAndAnUnknownCandidate() {
    let check = read(
      "Italian с 20:00 до 21:00, читал с 21:00 до 21:30",
      [
        Self.activity("Italian", start: "с 20:00", end: "до 21:00", candidates: ["ai"]),
        Self.activity("читал", start: "с 21:00", end: "до 21:30", candidates: ["nothing"]),
      ], now: Self.at(22, 40))
    #expect(check.rows[0].subject == .line(world.italian.id))
    #expect(!check.rows[0].facts.contains(.proposed))
    #expect(check.rows[1].subject == .unmapped)
    #expect(check.rows[1].facts.contains(.proposalUnknown))
    #expect(check.rows[1].facts.contains(.notMapped))
  }

  /// A line left out of the request is never a candidate, though the workspace has it (plan
  /// revision 2 § 3.3).
  @Test func aCandidateTheModelWasNotSentIsUnknown() {
    let items = [Self.activity("читал", start: "с 20:00", end: "до 21:00", candidates: ["ai"])]
    var keys = A.sentAll.lineKeys
    keys.remove(world.ai.key.rawValue)
    let reading = TextReading(
      text: "читал с 20:00 до 21:00", extraction: .success(TextExtraction(items: items)),
      sent: SentToModel(lineKeys: keys, categoryKeys: A.sentAll.categoryKeys, names: []),
      capture: nil)
    let check = reading.recheck(context(), now: Self.at(22, 40))
    #expect(check.rows[0].subject == .unmapped)
    #expect(check.rows[0].facts.contains(.proposalUnknown))
  }

  /// A line left out whose key is also a category's: the candidate is the category that was sent,
  /// never the line that was not (PR #123 round 1).
  @Test func aLeftOutLineWithACategorysKeyIsNotProposed() {
    var world = A()
    let house = world.world.line("house", emoji: "🧹")
    let items = [Self.activity("убирал", start: "с 20:00", end: "до 21:00", candidates: ["house"])]
    let sent = SentToModel(
      lineKeys: Set(world.lines.filter { $0.id != house.id }.map(\.key.rawValue)),
      categoryKeys: Set(LifeCategoryKey.defaults.map(\.rawValue)), names: [])
    let reading = TextReading(
      text: "убирал с 20:00 до 21:00", extraction: .success(TextExtraction(items: items)),
      sent: sent, capture: nil)
    let context = TextReadingContext(
      zone: A.zone, lines: .read(world.lines),
      activities: ActivityLines(mapping: .absent, lines: world.lines, typed: [], phone: []),
      stored: [])
    let check = reading.recheck(context, now: Self.at(22, 40))
    #expect(check.rows[0].subject == .lifeOps(.house))
    #expect(check.rows[0].subject != .line(house.id))
  }

  /// The command names the capture, so the store deletes it with the command (§ 3.6).
  @Test func theCommandCarriesTheCapture() throws {
    let capture = CaptureID.generate()
    let items = [Self.activity("Italian", start: "с 20:00", end: "до 21:00")]
    let reading = TextReading(
      text: "Italian с 20:00 до 21:00", extraction: .success(TextExtraction(items: items)),
      sent: A.sentAll, capture: capture)
    let check = reading.recheck(context(), now: Self.at(22, 40))
    #expect(try #require(check.command).capture == capture)
  }

  @Test func twoCandidatesBlockUntilTheOwnerPicks() throws {
    let items = [
      Self.activity("читал", start: "с 20:00", end: "до 21:00", candidates: ["ai", "core"])
    ]
    var reading = TextReading(
      text: "читал с 20:00 до 21:00", extraction: .success(TextExtraction(items: items)))
    let check = reading.recheck(context(), now: Self.at(22, 40))
    #expect(check.rows[0].problems == [.subjectAmbiguous])
    #expect(check.rows[0].candidates == [.line(world.ai.id), .line(world.core.id)])
    #expect(check.command == nil)
    reading.pick(check.rows[0].id, subject: .line(world.core.id))
    let picked = reading.recheck(context(), now: Self.at(22, 40))
    #expect(try #require(picked.command).entries[0].value.subject == .line(world.core.id))
    #expect(picked.rows[0].facts.contains(.edited))
  }

  @Test func historyCountsDictatedEntriesAndCompletionsStayTyped() throws {
    let dictated = try TimeEntry.validated(
      day: Self.d, clock: nil, minutes: 30, subject: .line(world.core.id), source: .dictation,
      activity: "читал")
    let typed = [StoredRow(id: .generate(), value: dictated, recordedAt: Self.at(21, 0))]
    let context = context(typed: typed)
    let check = read(
      "читал с 20:00 до 21:00", [Self.activity("читал", start: "с 20:00", end: "до 21:00")],
      now: Self.at(22, 40), context: context)
    #expect(check.rows[0].subject == .line(world.core.id))
    #expect(check.rows[0].facts.contains(.fromHistory))
    #expect(context.activities.completions(for: "чит", categoryNames: [:]).isEmpty)
  }

  // MARK: The owner's decisions (A5)

  @Test func aDeletedSleepIsNotDerivedAgain() throws {
    var reading = TextReading(
      text: Self.evening, extraction: .success(TextExtraction(items: Self.eveningItems())))
    let now = Self.n(8, 30)
    let first = reading.recheck(context(), now: now)
    let sleep = try #require(first.rows.first { $0.kind == .sleep })
    reading.delete(sleep.id)
    let second = reading.recheck(context(), now: now)
    #expect(!second.rows.contains { $0.kind == .sleep })
    #expect(!second.rows.map(\.id).contains(sleep.id))
    #expect(try #require(second.command).entries.count == 5)
  }

  @Test func anEditedEveningMovesTheSleep() throws {
    var reading = TextReading(
      text: Self.evening, extraction: .success(TextExtraction(items: Self.eveningItems())))
    let now = Self.n(8, 30)
    let first = reading.recheck(context(), now: now)
    reading.edit(first.rows[2].id, time: "-22:30")
    let second = reading.recheck(context(), now: now)
    #expect(second.rows[2].span == DateInterval(start: Self.at(20, 17), end: Self.at(22, 30)))
    #expect(second.rows[2].facts.contains(.edited))
    #expect(second.rows[3].span?.start == Self.at(22, 30))
    #expect(second.command?.entries.allSatisfy { !$0.value.edited } == true)
  }

  @Test func aPinnedDayMovesARowWithoutClockTimes() throws {
    var reading = TextReading(
      text: "читал 30 минут",
      extraction: .success(TextExtraction(items: [Self.activity("читал", duration: "30 минут")])))
    let first = reading.recheck(context(), now: Self.at(22, 40))
    let before = Self.d.previous!
    reading.pin(first.rows[0].id, day: before)
    let second = reading.recheck(context(), now: Self.at(22, 40))
    #expect(second.rows[0].day == before)
    #expect(try #require(second.command).entries[0].value.day == before)
  }

  // MARK: Refusals carry kinds only (A10)

  @Test func aReplyThatDoesNotReadIsAKind() {
    let reading = TextReading(text: "читал", extraction: .failure(.notJSON))
    let check = reading.recheck(context(), now: Self.at(22, 40))
    #expect(check.problems == [.extraction(.notJSON)])
    #expect(check.rows.isEmpty)
    #expect(check.command == nil)
  }

  @Test func aSpanNotInTheTextBlocksItsRow() {
    let check = read(
      "читал с 20:00 до 21:00", [Self.activity("писал", start: "с 20:00", end: "до 21:00")],
      now: Self.at(22, 40))
    #expect(check.rows[0].problems.contains(.spanNotInText))
    #expect(check.command == nil)
  }

  @Test func aDisagreeingValueBlocks() {
    let item = ExtractedItem.activity(
      ExtractedActivity(
        name: "читал", start: Self.clock("с 20:00", "20:30"), end: Self.clock("до 21:00")))
    let check = read("читал с 20:00 до 21:00", [item], now: Self.at(22, 40))
    #expect(
      check.rows[0].problems == [
        .valuesDisagree(field: .start, code: .clock(A.clock(20, 0)), model: .clock(A.clock(20, 30)))
      ])
    #expect(check.command == nil)
  }

  /// The reading holds the owner's text and the reply: no printed form shows a word of them.
  @Test func everyPrintedFormNamesTheTypeOnly() throws {
    let text = "Зюзюкал с 20:00 до 21:00"
    let items = [Self.activity("Зюзюкал", start: "с 20:00", end: "до 21:00")]
    let reading = TextReading(text: text, extraction: .success(TextExtraction(items: items)))
    let check = reading.recheck(context(), now: Self.at(22, 40))
    let command = try #require(check.command)
    #expect(String(describing: check) == "TextReadingCheck")
    #expect(String(describing: check.rows[0]) == "TextRow")
    for printed in [
      String(describing: reading), String(reflecting: reading), String(reflecting: check),
      String(describing: command), String(reflecting: command),
    ] {
      #expect(!printed.contains("Зюзюк"))
    }
  }

  // MARK: Round 1 of PR #120

  /// A rise word that reaches the chain is the only wake, and Sleep runs to it.
  @Test func aLoneRiseWordDerivesTheSleep() {
    let check = read(
      "читал с 22:00 до 23:00, встал в 7:00",
      [
        Self.activity("читал", start: "с 22:00", end: "до 23:00"),
        .wake(word: "встал", at: Self.clock("в 7:00")),
      ], now: Self.n(8, 0))
    #expect(check.rows.map(\.kind) == [.activity, .sleep, .wake])
    #expect(check.rows[1].span == DateInterval(start: Self.at(23, 0), end: Self.n(7, 0)))
  }

  @Test func deletingTheFirstRowKeepsTheRest() throws {
    let items = [
      Self.activity("читал", start: "с 20:00", end: "до 21:00"),
      Self.activity("гулял", start: "с 21:00", end: "до 22:00"),
    ]
    var reading = TextReading(
      text: "читал с 20:00 до 21:00, гулял с 21:00 до 22:00",
      extraction: .success(TextExtraction(items: items)))
    let first = reading.recheck(context(), now: Self.at(22, 40))
    reading.delete(first.rows[0].id)
    let second = reading.recheck(context(), now: Self.at(22, 40))
    #expect(second.rows.count == 1)
    #expect(second.rows[0].span == DateInterval(start: Self.at(21, 0), end: Self.at(22, 0)))
    #expect(try #require(second.command).entries.map(\.id) == [first.command?.entries[1].id])
  }

  @Test func aClockAfterARowWithoutAStartIsOnD() {
    let check = read(
      "читал до 19:00, гулял с 19:00 до 20:00",
      [
        Self.activity("читал", end: "до 19:00"),
        Self.activity("гулял", start: "с 19:00", end: "до 20:00"),
      ], now: Self.at(22, 40))
    #expect(check.rows[0].problems == [.noTime])
    #expect(check.rows[1].problems.isEmpty)
    #expect(check.rows[1].span == DateInterval(start: Self.at(19, 0), end: Self.at(20, 0)))
  }

  @Test func deletingAnActivityChainsTheNextFromTheOneBefore() throws {
    var reading = TextReading(
      text: Self.evening, extraction: .success(TextExtraction(items: Self.eveningItems())))
    let now = Self.n(8, 30)
    let first = reading.recheck(context(), now: now)
    reading.delete(first.rows[1].id)
    let second = reading.recheck(context(), now: now)
    #expect(!second.rows.map(\.id).contains(first.rows[1].id))
    #expect(second.rows[1].span == DateInterval(start: Self.at(20, 5), end: Self.at(20, 40)))
    let command = try #require(second.command)
    #expect(command.entries.count == 6)
    #expect(!command.entries.map(\.id).contains(first.command?.entries[1].id))
  }

  /// With the «проснулся» row deleted, its «встал» is the wake again: here with no time, so it
  /// blocks rather than leave the morning without a wake.
  @Test func deletingTheWakeBringsTheRiseBack() throws {
    var reading = TextReading(
      text: Self.evening, extraction: .success(TextExtraction(items: Self.eveningItems())))
    let now = Self.n(8, 30)
    let first = reading.recheck(context(), now: now)
    let wake = try #require(first.rows.first { $0.kind == .wake })
    reading.delete(wake.id)
    let second = reading.recheck(context(), now: now)
    #expect(!second.rows.map(\.id).contains(wake.id))
    let rise = try #require(second.rows.first { $0.kind == .wake })
    #expect(rise.problems == [.boundaryWithoutTime])
    #expect(second.command == nil)
  }

  @Test func theMappingAndHistoryBeatADifferentCandidate() throws {
    let mapping = try world.mapping([
      TimeLogRule(activity: "Reading", target: .line("core"), also: [], background: false)
    ])
    let phone = read(
      "Reading с 20:00 до 21:00",
      [Self.activity("Reading", start: "с 20:00", end: "до 21:00", candidates: ["ai"])],
      now: Self.at(22, 40), context: context(mapping: .read(mapping)))
    #expect(phone.rows[0].subject == .line(world.core.id))
    #expect(!phone.rows[0].facts.contains(.proposed))

    let dictated = try TimeEntry.validated(
      day: Self.d, clock: nil, minutes: 30, subject: .line(world.core.id), source: .dictation,
      activity: "читал")
    let typed = [StoredRow(id: .generate(), value: dictated, recordedAt: Self.at(21, 0))]
    let history = read(
      "читал с 20:00 до 21:00",
      [Self.activity("читал", start: "с 20:00", end: "до 21:00", candidates: ["ai"])],
      now: Self.at(22, 40), context: context(typed: typed))
    #expect(history.rows[0].subject == .line(world.core.id))
    #expect(history.rows[0].facts.contains(.fromHistory))
    #expect(!history.rows[0].facts.contains(.proposed))
  }

  @Test func sleepIsDerivedUpToFourteenHours() {
    func read(end: String) -> TextReadingCheck {
      self.read(
        "читал с 15:00 \(end), проснулся в 06:30",
        [
          Self.activity("читал", start: "с 15:00", end: end),
          .wake(word: "проснулся", at: Self.clock("в 06:30")),
        ], now: Self.n(8, 0))
    }
    #expect(read(end: "до 16:30").rows.map(\.kind) == [.activity, .sleep, .wake])
    let over = read(end: "до 16:29")
    #expect(over.rows.map(\.kind) == [.activity, .wake])
    #expect(over.rows[1].facts.contains(.sleepGapTooLong(minutes: 841)))
  }

  @Test func overlapsAndTheNextMorningsLimit() {
    let overlap = read(
      "читал с 20:00 до 21:00, гулял с 20:30 до 21:30",
      [
        Self.activity("читал", start: "с 20:00", end: "до 21:00"),
        Self.activity("гулял", start: "с 20:30", end: "до 21:30"),
      ], now: Self.at(22, 40))
    #expect(overlap.rows[1].facts.contains(.overlap(minutes: 30)))

    let late = read(
      "с 23:00 читал 6 часов", [Self.activity("читал", start: "с 23:00", duration: "6 часов")],
      now: Self.n(8, 0))
    #expect(late.rows[0].problems == [.endsAfterNextMorning])
  }

  @Test func aPinAfterTodayBlocksAndIsMarked() throws {
    var reading = TextReading(
      text: "читал 30 минут",
      extraction: .success(TextExtraction(items: [Self.activity("читал", duration: "30 минут")])))
    let first = reading.recheck(context(), now: Self.at(22, 40))
    reading.pin(first.rows[0].id, day: Self.next)
    let second = reading.recheck(context(), now: Self.at(22, 40))
    #expect(second.rows[0].problems == [.endsAfterNow])
    #expect(second.rows[0].facts.contains(.edited))
  }

  @Test func everyRowDeletedIsNothingToStore() {
    var reading = TextReading(
      text: "читал 30 минут",
      extraction: .success(TextExtraction(items: [Self.activity("читал", duration: "30 минут")])))
    let first = reading.recheck(context(), now: Self.at(22, 40))
    reading.delete(first.rows[0].id)
    let second = reading.recheck(context(), now: Self.at(22, 40))
    #expect(second.problems == [.nothingToStore])
    #expect(second.command == nil)
  }

  // MARK: Round 1's owner decisions (O3, O4, O5)

  /// O3: Sleep moves through the evening's last row, a bed or the wake; its own time is not edited.
  @Test func anEditOnTheSleepRowDoesNothing() throws {
    var reading = TextReading(
      text: Self.evening, extraction: .success(TextExtraction(items: Self.eveningItems())))
    let now = Self.n(8, 30)
    let first = reading.recheck(context(), now: now)
    let sleep = try #require(first.rows.first { $0.kind == .sleep })
    reading.edit(sleep.id, time: "-06:30")
    let second = reading.recheck(context(), now: now)
    let after = try #require(second.rows.first { $0.kind == .sleep })
    #expect(after.span == sleep.span)
    #expect(!after.facts.contains(.edited))
    #expect(second.command?.entries.map(\.value) == first.command?.entries.map(\.value))
  }

  /// O4: a disagreeing wake is corrected by one clock time; Sleep follows it.
  @Test func aWakesTimeIsCorrectedByOneClockTime() throws {
    let items: [ExtractedItem] = [
      Self.activity("читал", start: "с 22:00", end: "до 23:00"),
      .wake(word: "проснулся", at: Self.clock("в 6:30", "07:30")),
    ]
    var reading = TextReading(
      text: "читал с 22:00 до 23:00, проснулся в 6:30",
      extraction: .success(TextExtraction(items: items)))
    let first = reading.recheck(context(), now: Self.n(8, 0))
    let wake = try #require(first.rows.first { $0.kind == .wake })
    // Code's open «6:30» is offered as its half nearest the model's 07:30.
    #expect(
      wake.problems == [
        .valuesDisagree(field: .at, code: .clock(A.clock(6, 30)), model: .clock(A.clock(7, 30)))
      ])
    reading.edit(wake.id, time: "6:30")
    let second = reading.recheck(context(), now: Self.n(8, 0))
    let fixed = try #require(second.rows.first { $0.kind == .wake })
    #expect(fixed.problems.isEmpty)
    #expect(fixed.at == Self.n(6, 30))
    #expect(fixed.facts.contains(.edited))
    #expect(second.rows.first { $0.kind == .sleep }?.span?.end == Self.n(6, 30))
    #expect(second.command != nil)
  }

  /// O4: «потом лёг» with no time takes the owner's; the bed starts Sleep.
  @Test func aBedWithoutTimeTakesTheOwners() throws {
    let items: [ExtractedItem] = [
      Self.activity("читал", start: "с 22:00", end: "до 23:00"),
      .bed(word: "лёг", at: nil),
      .wake(word: "проснулся", at: Self.clock("в 06:30")),
    ]
    var reading = TextReading(
      text: "читал с 22:00 до 23:00, потом лёг, проснулся в 06:30",
      extraction: .success(TextExtraction(items: items)))
    let first = reading.recheck(context(), now: Self.n(8, 0))
    #expect(first.rows[1].problems == [.boundaryWithoutTime])
    reading.edit(first.rows[1].id, time: "23:30")
    let second = reading.recheck(context(), now: Self.n(8, 0))
    #expect(second.rows[1].problems.isEmpty)
    #expect(second.rows[1].at == Self.at(23, 30))
    #expect(second.rows[2].span?.start == Self.at(23, 30))
    #expect(try #require(second.command).boundaries.map(\.value.kind) == [.bed, .wake])
  }

  /// O4: the edit is exact and comes before D: «6:30» is 06:30, never 18:30.
  @Test func anEditedFirstClockIsExact() throws {
    let items: [ExtractedItem] = [.wake(word: "проснулся", at: Self.clock("в 6:30"))]
    var reading = TextReading(
      text: "проснулся в 6:30", extraction: .success(TextExtraction(items: items)))
    let first = reading.recheck(context(), now: Self.at(20, 0))
    #expect(first.rows[0].at == Self.at(18, 30))
    reading.edit(first.rows[0].id, time: "6:30")
    let second = reading.recheck(context(), now: Self.at(20, 0))
    #expect(second.rows[0].at == Self.at(6, 30))
    #expect(!second.rows[0].facts.contains(.halfAssumed))
  }

  /// O4: another text is unread; a word problem stays whatever the time.
  @Test func anEditKeepsTheWordsProblems() throws {
    var unread = TextReading(
      text: "проснулся в 6:30",
      extraction: .success(
        TextExtraction(items: [.wake(word: "проснулся", at: Self.clock("в 6:30"))])))
    let id = unread.recheck(context(), now: Self.at(8, 0)).rows[0].id
    unread.edit(id, time: "утром")
    #expect(unread.recheck(context(), now: Self.at(8, 0)).rows[0].problems == [.valueUnread])

    var mismatch = TextReading(
      text: "проснулся в 23:00",
      extraction: .success(
        TextExtraction(items: [.bed(word: "проснулся", at: Self.clock("в 23:00"))])))
    let bed = mismatch.recheck(context(), now: Self.at(23, 50)).rows[0].id
    mismatch.edit(bed, time: "23:00")
    let check = mismatch.recheck(context(), now: Self.at(23, 50))
    #expect(check.rows[0].problems == [.boundaryWordMismatch])
  }

  static let waking: [ExtractedItem] = [
    activity("читал", start: "с 22:00", end: "до 23:00"),
    .wake(word: "проснулся", at: clock("в 3:00")),
    .bed(word: "уснул", at: clock("в 3:30")),
    .wake(word: "проснулся", at: clock("в 07:00")),
  ]
  static let wakingText =
    "читал с 22:00 до 23:00, проснулся в 3:00, уснул в 3:30, проснулся в 07:00"

  /// O5: each stretch has its Sleep row; the night's last wake is its only wake boundary.
  @Test func aNightWakingGivesTwoSleepRows() throws {
    let check = read(Self.wakingText, Self.waking, now: Self.n(8, 0))
    try #require(check.rows.map(\.kind) == [.activity, .sleep, .wake, .bed, .sleep, .wake])
    #expect(check.rows[1].span == DateInterval(start: Self.at(23, 0), end: Self.n(3, 0)))
    #expect(check.rows[4].span == DateInterval(start: Self.n(3, 30), end: Self.n(7, 0)))
    #expect(check.rows[2].facts.contains(.nightWaking))
    #expect(check.rows[3].facts.contains(.nightWaking))
    let command = try #require(check.command)
    #expect(command.boundaries.map(\.value.kind) == [.wake])
    #expect(command.boundaries[0].value.at == Self.n(7, 0))
  }

  @Test func eachSleepRowIsDeletedAlone() throws {
    var reading = TextReading(
      text: Self.wakingText, extraction: .success(TextExtraction(items: Self.waking)))
    let now = Self.n(8, 0)
    let first = reading.recheck(context(), now: now)
    #expect(first.rows.map(\.id) == reading.recheck(context(), now: now).rows.map(\.id))
    var second = reading
    reading.delete(first.rows[1].id)
    #expect(
      reading.recheck(context(), now: now).rows.map(\.kind)
        == [.activity, .wake, .bed, .sleep, .wake])
    second.delete(first.rows[4].id)
    let checked = second.recheck(context(), now: now)
    try #require(checked.rows.map(\.kind) == [.activity, .sleep, .wake, .bed, .wake])
    #expect(checked.rows[1].id == first.rows[1].id)
  }

  /// O5: a sleep that starts in the day is stored, and is not the day's wake.
  @Test func aDaytimeSleepIsNoBoundary() throws {
    let items: [ExtractedItem] = [
      .wake(word: "проснулся", at: Self.clock("в 07:10")),
      Self.activity("слушал радио", end: "до 7:45"),
      .bed(word: "лёг", at: Self.clock("в 14:00")),
      .wake(word: "проснулся", at: Self.clock("в 15:00")),
    ]
    let check = read(
      "проснулся в 07:10, слушал радио до 7:45, лёг в 14:00, проснулся в 15:00", items,
      now: Self.at(16, 0))
    try #require(check.rows.map(\.kind) == [.wake, .activity, .bed, .sleep, .wake])
    #expect(check.rows[3].span == DateInterval(start: Self.at(14, 0), end: Self.at(15, 0)))
    #expect(check.rows[2].facts.contains(.daytimeSleep))
    #expect(check.rows[4].facts.contains(.daytimeSleep))
    let command = try #require(check.command)
    #expect(command.boundaries.map(\.value.at) == [Self.at(7, 10)])
  }

  /// O5: «встал» after a night waking is the night's wake.
  @Test func aRiseAfterANightWakingIsTheWake() throws {
    let items: [ExtractedItem] = [
      Self.activity("читал", start: "с 22:00", end: "до 23:00"),
      .wake(word: "Проснулся", at: Self.clock("в 3:00")),
      .bed(word: "уснул", at: Self.clock("в 3:30")),
      .wake(word: "встал", at: Self.clock("в 07:00")),
    ]
    let check = read(
      "читал с 22:00 до 23:00, Проснулся в 3:00, уснул в 3:30, встал в 07:00", items,
      now: Self.n(8, 0))
    try #require(check.rows.map(\.kind) == [.activity, .sleep, .wake, .bed, .sleep, .wake])
    #expect(try #require(check.command).boundaries.map(\.value.at) == [Self.n(7, 0)])
  }

  /// O5: a waking before midnight is the same night; its first bed is the bed.
  @Test func aWakingBeforeMidnightIsTheSameNight() throws {
    let items: [ExtractedItem] = [
      .bed(word: "лёг", at: Self.clock("в 22:00")),
      .wake(word: "проснулся", at: Self.clock("в 23:00")),
      .bed(word: "уснул", at: Self.clock("в 23:30")),
      .wake(word: "проснулся", at: Self.clock("в 07:00")),
    ]
    let check = read(
      "лёг в 22:00, проснулся в 23:00, уснул в 23:30, проснулся в 07:00", items,
      now: Self.n(8, 0))
    try #require(check.rows.map(\.kind) == [.bed, .sleep, .wake, .bed, .sleep, .wake])
    let command = try #require(check.command)
    #expect(command.boundaries.map(\.value.at) == [Self.at(22, 0), Self.n(7, 0)])
    #expect(check.rows[2].facts.contains(.nightWaking))
    #expect(check.rows[3].facts.contains(.nightWaking))
  }

  /// O5: rows between a waking and the next bed are stored; Sleep restarts at the bed.
  @Test func rowsDuringAWakingAreKept() throws {
    let items: [ExtractedItem] = [
      Self.activity("читал", start: "с 22:00", end: "до 23:00"),
      .wake(word: "проснулся", at: Self.clock("в 3:00")),
      Self.activity("пил воду", duration: "10 минут"),
      .bed(word: "уснул", at: Self.clock("в 3:30")),
      .wake(word: "проснулся", at: Self.clock("в 07:00")),
    ]
    let check = read(
      "читал с 22:00 до 23:00, проснулся в 3:00, пил воду 10 минут, уснул в 3:30, "
        + "проснулся в 07:00", items, now: Self.n(8, 0))
    try #require(
      check.rows.map(\.kind) == [.activity, .sleep, .wake, .activity, .bed, .sleep, .wake])
    #expect(check.rows[3].span == DateInterval(start: Self.n(3, 0), end: Self.n(3, 10)))
    #expect(check.rows[5].span == DateInterval(start: Self.n(3, 30), end: Self.n(7, 0)))
    #expect(try #require(check.command).boundaries.count == 1)
  }

  // MARK: PR #120 round 2

  /// R1: a nap said alone is no boundary; nor is a late night, whose wake comes from Sleep's end.
  @Test func aNapAloneIsNoBoundary() throws {
    let nap = read(
      "лёг в 14:00, проснулся в 15:00",
      [
        .bed(word: "лёг", at: Self.clock("в 14:00")),
        .wake(word: "проснулся", at: Self.clock("в 15:00")),
      ], now: Self.at(16, 0))
    try #require(nap.rows.map(\.kind) == [.bed, .sleep, .wake])
    #expect(nap.rows[0].facts.contains(.daytimeSleep))
    #expect(nap.rows[2].facts.contains(.daytimeSleep))
    #expect(try #require(nap.command).boundaries.isEmpty)

    let late = read(
      "лёг в 06:30, проснулся в 13:00",
      [
        .bed(word: "лёг", at: Self.clock("в 06:30")),
        .wake(word: "проснулся", at: Self.clock("в 13:00")),
      ], now: Self.at(14, 0))
    try #require(late.rows.map(\.kind) == [.bed, .sleep, .wake])
    #expect(late.rows[1].span == DateInterval(start: Self.at(6, 30), end: Self.at(13, 0)))
    let command = try #require(late.command)
    #expect(command.boundaries.isEmpty)
    #expect(command.entries.count == 1)
  }

  /// R2: a sleep from 17:30 that crosses midnight is a night, not a daytime sleep.
  @Test func aSleepThatCrossesMidnightIsANight() throws {
    let items: [ExtractedItem] = [
      .bed(word: "Лёг", at: Self.clock("в 17:30")),
      .wake(word: "проснулся", at: Self.clock("в 3:00")),
      .bed(word: "уснул", at: Self.clock("в 3:30")),
      .wake(word: "проснулся", at: Self.clock("в 7:00")),
    ]
    let check = read(
      "Лёг в 17:30, проснулся в 3:00, уснул в 3:30, проснулся в 7:00", items, now: Self.n(8, 0))
    try #require(check.rows.map(\.kind) == [.bed, .sleep, .wake, .bed, .sleep, .wake])
    #expect(!check.rows.contains { $0.facts.contains(.daytimeSleep) })
    #expect(check.rows[2].facts.contains(.nightWaking))
    #expect(check.rows[3].facts.contains(.nightWaking))
    #expect(
      try #require(check.command).boundaries.map(\.value.at) == [Self.at(17, 30), Self.n(7, 0)])
  }

  /// R2: a sleep after a row that ends in the day, with no bed said, is a daytime sleep too.
  @Test func aSleepAfterADaytimeRowIsDaytime() throws {
    let check = read(
      "обедал с 13:00 до 14:00, проснулся в 15:00",
      [
        Self.activity("обедал", start: "с 13:00", end: "до 14:00"),
        .wake(word: "проснулся", at: Self.clock("в 15:00")),
      ], now: Self.at(16, 0))
    try #require(check.rows.map(\.kind) == [.activity, .sleep, .wake])
    #expect(check.rows[2].facts.contains(.daytimeSleep))
    #expect(try #require(check.command).boundaries.isEmpty)
  }

  /// A: a waking with no evening before it is still one night.
  @Test func aWakingWithNoEveningIsOneNight() throws {
    let check = read(
      "проснулся в 3:00, уснул в 3:30, проснулся в 07:00",
      [
        .wake(word: "проснулся", at: Self.clock("в 3:00")),
        .bed(word: "уснул", at: Self.clock("в 3:30")),
        .wake(word: "проснулся", at: Self.clock("в 07:00")),
      ], now: Self.n(8, 0))
    try #require(check.rows.map(\.kind) == [.wake, .bed, .sleep, .wake])
    #expect(check.rows[0].facts.contains(.nightWaking))
    #expect(check.rows[1].facts.contains(.nightWaking))
    #expect(try #require(check.command).boundaries.map(\.value.at) == [Self.n(7, 0)])
  }

  /// A and the Low at `:317`: a later wake with nothing before it is judged from the wake before.
  @Test func aSecondWakeAloneIsJudgedFromTheFirst() throws {
    let check = read(
      "Проснулся в 7:10, проснулся в 15:00",
      [
        .wake(word: "Проснулся", at: Self.clock("в 7:10")),
        .wake(word: "проснулся", at: Self.clock("в 15:00")),
      ], now: Self.at(16, 0))
    try #require(check.rows.map(\.kind) == [.wake, .wake])
    #expect(check.rows[1].facts.contains(.daytimeSleep))
    #expect(check.rows[1].facts.contains(.sleepGapUnknown))
    #expect(try #require(check.command).boundaries.map(\.value.at) == [Self.at(7, 10)])
  }

  /// A: a whole day is two nights: the morning's wake, then the evening's bed and the next wake.
  @Test func aWholeDayIsTwoNights() throws {
    let check = read(
      "проснулся в 07:00, работал с 9:00 до 18:00, лёг в 23:00, проснулся в 07:30",
      [
        .wake(word: "проснулся", at: Self.clock("в 07:00")),
        Self.activity("работал", start: "с 9:00", end: "до 18:00"),
        .bed(word: "лёг", at: Self.clock("в 23:00")),
        .wake(word: "проснулся", at: Self.clock("в 07:30")),
      ], now: Self.n(8, 0), change: { $0.day = Self.d })
    try #require(check.rows.map(\.kind) == [.wake, .activity, .bed, .sleep, .wake])
    #expect(!check.rows.contains { $0.facts.contains(.nightWaking) })
    #expect(
      try #require(check.command).boundaries.map(\.value.at)
        == [Self.at(7, 0), Self.at(23, 0), Self.n(7, 30)])
  }

  /// B: of two beds on one bed day only the first is the boundary; Sleep starts at the last.
  @Test func aLaterBedIsNoBoundary() throws {
    let night = read(
      "лёг в 22:30, уснул в 23:20, проснулся в 07:00",
      [
        .bed(word: "лёг", at: Self.clock("в 22:30")),
        .bed(word: "уснул", at: Self.clock("в 23:20")),
        .wake(word: "проснулся", at: Self.clock("в 07:00")),
      ], now: Self.n(8, 0))
    try #require(night.rows.map(\.kind) == [.bed, .bed, .sleep, .wake])
    #expect(night.rows[2].span == DateInterval(start: Self.at(23, 20), end: Self.n(7, 0)))
    #expect(night.rows[1].facts.contains(.laterBed))
    #expect(!night.rows[1].facts.contains(.nightWaking))
    #expect(
      try #require(night.command).boundaries.map(\.value.at) == [Self.at(22, 30), Self.n(7, 0)])

    let beds = read(
      "лёг в 22:30, уснул в 23:20",
      [
        .bed(word: "лёг", at: Self.clock("в 22:30")),
        .bed(word: "уснул", at: Self.clock("в 23:20")),
      ], now: Self.at(23, 50))
    try #require(beds.rows.map(\.kind) == [.bed, .bed])
    #expect(beds.rows[1].facts.contains(.laterBed))
    #expect(try #require(beds.command).boundaries.map(\.value.at) == [Self.at(22, 30)])
  }

  /// C: the dropped «встал» marks the wake it follows, with a time or without.
  @Test func aDroppedRiseMarksTheWakeItFollows() throws {
    let check = read(
      Self.wakingText + " и встал", Self.waking + [.wake(word: "встал", at: nil)],
      now: Self.n(8, 0))
    try #require(check.rows.map(\.kind) == [.activity, .sleep, .wake, .bed, .sleep, .wake])
    #expect(!check.rows[2].facts.contains(.riseNotBoundary))
    #expect(check.rows[5].facts.contains(.riseNotBoundary))

    let timeless = read(
      "проснулся и встал",
      [.wake(word: "проснулся", at: nil), .wake(word: "встал", at: nil)], now: Self.at(8, 0))
    try #require(timeless.rows.map(\.kind) == [.wake])
    #expect(timeless.rows[0].facts.contains(.riseNotBoundary))
  }
}

extension AddTimeWorld {
  /// Every line of the world and every default category, and no names.
  static var sentAll: SentToModel {
    SentToModel(
      lineKeys: Set(AddTimeWorld().lines.map(\.key.rawValue)),
      categoryKeys: Set(LifeCategoryKey.defaults.map(\.rawValue)), names: [])
  }
}

extension TextReading {
  /// A reading the model was sent everything for, from no capture.
  init(text: String, extraction: Result<TextExtraction, ExtractionProblem>) {
    self.init(text: text, extraction: extraction, sent: AddTimeWorld.sentAll, capture: nil)
  }
}
