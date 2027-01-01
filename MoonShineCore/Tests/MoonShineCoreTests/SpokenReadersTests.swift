import Foundation
import Testing

@testable import MoonShineCore

/// Code's readers of spoken times, lengths, parts of the day and days (spec Q19, Q20; plan LT1
/// revision 2, § 3.3). The phrases are invented.
@Suite struct SpokenReadersTests {
  static func t(_ h: Int, _ m: Int) -> ClockTime { ClockTime(hour: h, minute: m)! }
  static let today = LocalDay(year: 2027, month: 2, day: 3)!
  static func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDay { LocalDay(year: y, month: m, day: d)! }

  @Test(arguments: [
    ("с 20:40", 20, 40, false), ("до 21.25", 21, 25, false), ("Проснулся в 6:30", 6, 30, true),
    ("в 06:30", 6, 30, false), ("at 7", 7, 0, true), ("в 9 вечера", 21, 0, false),
    ("в 7 утра", 7, 0, false), ("at 6 pm", 18, 0, false), ("at 6pm", 18, 0, false),
    ("at 12 am", 0, 0, false), ("в 2 ночи", 2, 0, false), ("в 11 ночи", 23, 0, false),
    ("в 3 дня", 15, 0, false), ("from 0:10", 0, 10, false), ("until 10:15", 10, 15, true),
    ("в 12", 12, 0, true), ("woke at 6:05 a.m.", 6, 5, false), ("лёг в 22:00", 22, 0, false),
    // PR #117 round 1: an hour word between the number and the marker.
    ("в 9 часов вечера", 21, 0, false), ("с 7 часов утра", 7, 0, false),
    ("в 9 ч вечера", 21, 0, false), ("9 часов вечера", 21, 0, false),
    ("at 9 o'clock pm", 21, 0, false), ("в 9 часов", 9, 0, true),
    // Owner, PR #117 round 1: midnight and noon are said exactly and never open.
    ("в полночь", 0, 0, false), ("до полуночи", 0, 0, false), ("в полдень", 12, 0, false),
    ("около полудня", 12, 0, false), ("at midnight", 0, 0, false), ("at noon", 12, 0, false),
    ("at 12 noon", 12, 0, false), ("at 12 midnight", 0, 0, false),
  ])
  func aClockReads(_ span: String, _ h: Int, _ m: Int, _ twelveHour: Bool) {
    #expect(SpokenReaders.clock(span) == SpokenClock(Self.t(h, m), twelveHour: twelveHour))
  }

  @Test(arguments: [
    "в 25:00", "в 7:60", "около семи", "с 8 до 9", "8 минут", "проснулся 6", "в 13 утра", "",
    "at 3 noon", "от полудня до полуночи",
  ])
  func aClockOutsideTheTableIsNotRead(_ span: String) {
    #expect(SpokenReaders.clock(span) == nil)
  }

  @Test func anOpenHalfHasTwoTimes() {
    #expect(SpokenClock(Self.t(9, 0), twelveHour: true).halves == [Self.t(9, 0), Self.t(21, 0)])
    #expect(
      SpokenClock(Self.t(12, 30), twelveHour: true).halves == [Self.t(0, 30), Self.t(12, 30)])
    #expect(SpokenClock(Self.t(20, 40)).halves == [Self.t(20, 40)])
  }

  /// A6: a part of the day settles the half; a clock said in full keeps its time.
  @Test func aPartOfTheDaySettlesTheHalf() {
    let nine = SpokenClock(Self.t(9, 0), twelveHour: true)
    #expect(nine.settled(by: .evening) == Self.t(21, 0))
    #expect(nine.settled(by: .morning) == Self.t(9, 0))
    #expect(SpokenClock(Self.t(12, 0), twelveHour: true).settled(by: .night) == Self.t(0, 0))
    #expect(SpokenClock(Self.t(3, 0), twelveHour: true).settled(by: .afternoon) == Self.t(15, 0))
    #expect(SpokenClock(Self.t(7, 0), twelveHour: true).settled(by: .afternoon) == nil)
    #expect(SpokenClock(Self.t(20, 40)).settled(by: .morning) == Self.t(20, 40))
  }

  @Test(arguments: [
    ("8 минут", 8), ("25 мин", 25), ("1 час 20 минут", 80), ("1h20", 80), ("90 min", 90),
    ("2 hours", 120), ("1ч20", 80), ("полчаса", 30), ("полтора часа", 90), ("час", 60),
    ("четверть часа", 15), ("half an hour", 30), ("an hour", 60), ("an hour and a half", 90),
    ("a quarter of an hour", 15), ("двадцать минут", 20), ("двадцать пять минут", 25),
    ("five minutes", 5), ("twenty five minutes", 25), ("одну минуту", 1), ("на 40 минут", 40),
    ("for 45 minutes", 45), ("два часа", 120), ("1 minute", 1), ("час двадцать", 80),
    ("hour", 60),
  ])
  func aLengthReads(_ span: String, _ minutes: Int) {
    #expect(SpokenReaders.minutes(span) == minutes)
  }

  /// PR #117 round 1: «часа два» is "about two hours", not 62 minutes; a trailing number counts
  /// only after hours.
  @Test(arguments: [
    "минут двадцать с хвостиком", "0 минут", "25 часов", "", "много", "20:40", "часа два",
    "часов пять", "20", "8 минут 5", "час час",
  ])
  func aLengthOutsideTheTableIsNotRead(_ span: String) {
    #expect(SpokenReaders.minutes(span) == nil)
  }

  @Test(arguments: [
    ("вечером", DayPart.evening), ("утром", .morning), ("in the evening", .evening),
    ("днём", .afternoon), ("at night", .night), ("ночью", .night), ("this morning", .morning),
    ("вечера", .evening), ("утра", .morning),
  ])
  func aPartOfTheDayReads(_ span: String, _ part: DayPart) {
    #expect(SpokenReaders.part(span) == part)
  }

  @Test(arguments: ["потом", "утром и вечером", ""])
  func aPartOutsideTheTableIsNotRead(_ span: String) {
    #expect(SpokenReaders.part(span) == nil)
  }

  @Test(arguments: [
    ("вчера", DayRef.relative(-1)), ("yesterday", .relative(-1)), ("сегодня", .relative(0)),
    ("today", .relative(0)), ("позавчера", .relative(-2)),
    ("the day before yesterday", .relative(-2)), ("вчера вечером", .relative(-1)),
    ("yesterday evening", .relative(-1)), ("22 декабря", .date(month: 12, day: 22, year: nil)),
    ("22 декабря 2026", .date(month: 12, day: 22, year: 2026)),
    ("22.12", .date(month: 12, day: 22, year: nil)),
    ("22.12.2026", .date(month: 12, day: 22, year: 2026)),
    ("2026-12-22", .date(month: 12, day: 22, year: 2026)),
    ("22 December", .date(month: 12, day: 22, year: nil)),
    ("December 22", .date(month: 12, day: 22, year: nil)),
    ("December 22, 2026", .date(month: 12, day: 22, year: 2026)),
    ("1 мая", .date(month: 5, day: 1, year: nil)), ("3 Feb", .date(month: 2, day: 3, year: nil)),
    ("on 22 December", .date(month: 12, day: 22, year: nil)),
    ("yesterday in the morning", .relative(-1)),
  ])
  func aDayReads(_ span: String, _ day: DayRef) {
    #expect(SpokenReaders.day(span) == day)
  }

  /// Owner, 2026-12-22; WD: a weekday with a word that changes it is not read, nor `tonight`.
  @Test(arguments: [
    "last Monday", "в позапрошлый понедельник", "tonight", "на днях", "32.12", "22 декабрября",
    "22", "",
  ])
  func aDayOutsideTheTableIsNotRead(_ span: String) {
    #expect(SpokenReaders.day(span) == nil)
  }

  /// WD: a weekday alone, with a preposition or a part of the day, RU and EN.
  @Test(arguments: [
    ("в четверг", 3), ("пятница", 4), ("во вторник", 1), ("в субботу утром", 5), ("Вс", 6),
    ("on Friday", 4), ("Thu", 3), ("thurs.", 3), ("Saturday night", 5), ("SUN", 6),
    ("понедельник", 0), ("Mon", 0), ("On Friday in the morning", 4), ("Friday at night", 4),
  ])
  func aWeekdayReads(_ span: String, _ weekday: Int) {
    #expect(SpokenReaders.day(span) == .weekday(weekday))
  }

  /// WD: a word beside a weekday that changes it, or a date, leaves it unread; a range or a habit
  /// is no day.
  @Test(arguments: [
    "last Thursday", "в прошлый вторник", "в эту пятницу", "next Friday", "this Tuesday",
    "по четвергам", "со вторника", "Fridays", "пятница 5", "Friday, February 5",
  ])
  func aWeekdayWithAWordThatChangesItIsNotRead(_ span: String) {
    #expect(SpokenReaders.day(span) == nil)
  }

  /// WD: the latest such day not after today, today included.
  @Test func aWeekdayIsTheLatestNotAfterToday() {
    // Self.today is Wednesday 2027-02-03.
    #expect(DayRef.weekday(2).day(today: Self.today) == Self.today)
    #expect(DayRef.weekday(1).day(today: Self.today) == Self.day(2027, 2, 2))
    #expect(DayRef.weekday(0).day(today: Self.today) == Self.day(2027, 2, 1))
    #expect(DayRef.weekday(6).day(today: Self.today) == Self.day(2027, 1, 31))
    #expect(DayRef.weekday(3).day(today: Self.today) == Self.day(2027, 1, 28))
    // Across a year: 2027-01-01 is a Friday.
    #expect(DayRef.weekday(5).day(today: Self.day(2027, 1, 1)) == Self.day(2026, 12, 26))
    // Before the count's Monday: 2023-12-31 is a Sunday.
    #expect(DayRef.weekday(6).day(today: Self.day(2023, 12, 31)) == Self.day(2023, 12, 31))
    #expect(DayRef.weekday(4).day(today: Self.day(2023, 12, 31)) == Self.day(2023, 12, 29))
    #expect(DayRef.weekday(7).day(today: Self.today) == nil)
    #expect(DayRef.weekday(-1).day(today: Self.today) == nil)
  }

  /// WD: a part of the day with no day beside it, which is no day.
  @Test(arguments: [
    ("утром", DayPart.morning), ("ночью", .night), ("in the morning", .morning),
    ("at night", .night), ("Днём", .afternoon), ("in the afternoon", .afternoon),
  ])
  func aPartAloneReads(_ span: String, _ part: DayPart) {
    #expect(SpokenReaders.partOnly(span) == part)
  }

  @Test(arguments: [
    "вчера утром", "this morning", "last night", "tonight", "утром и днём", "прошлой ночью", "",
  ])
  func aPartWithAnotherWordIsNotAPartAlone(_ span: String) {
    #expect(SpokenReaders.partOnly(span) == nil)
  }

  @Test func aDayIsReadAgainstToday() {
    #expect(DayRef.relative(-1).day(today: Self.today) == Self.day(2027, 2, 2))
    #expect(DayRef.relative(0).day(today: Self.today) == Self.today)
    #expect(
      DayRef.date(month: 12, day: 22, year: nil).day(today: Self.today) == Self.day(2026, 12, 22))
    #expect(DayRef.date(month: 2, day: 3, year: nil).day(today: Self.today) == Self.today)
    #expect(DayRef.date(month: 2, day: 4, year: nil).day(today: Self.today) == Self.day(2026, 2, 4))
    #expect(
      DayRef.date(month: 2, day: 29, year: nil).day(today: Self.today) == Self.day(2024, 2, 29))
    #expect(DayRef.date(month: 2, day: 30, year: nil).day(today: Self.today) == nil)
    #expect(
      DayRef.date(month: 12, day: 22, year: 2026).day(today: Self.today) == Self.day(2026, 12, 22))
    #expect(DayRef.date(month: 2, day: 30, year: 2026).day(today: Self.today) == nil)
  }

  @Test func aClockIsReadByCodeAndModel() {
    let code = SpokenClock(Self.t(20, 40))
    #expect(
      SpokenReaders.read(Spoken(span: "с 20:40", model: .value(Self.t(20, 40)))) == .agreed(code))
    #expect(SpokenReaders.read(Spoken<ClockTime>(span: "с 20:40")) == .code(code))
    #expect(
      SpokenReaders.read(Spoken(span: "с 20:40", model: .value(Self.t(21, 0))))
        == .disagree(code: code, model: SpokenClock(Self.t(21, 0))))
    #expect(SpokenReaders.read(Spoken<ClockTime>(span: "около восьми")) == .unread)
    #expect(SpokenReaders.read(Spoken<ClockTime>(span: "с 20:40", model: .outOfRange)) == .unread)
  }

  /// A6: the model never picks the half; either half agrees and the half stays open.
  @Test func theModelNeverPicksTheHalf() {
    let nine = SpokenClock(Self.t(9, 0), twelveHour: true)
    #expect(SpokenReaders.read(Spoken(span: "в 9", model: .value(Self.t(21, 0)))) == .agreed(nine))
    #expect(SpokenReaders.read(Spoken(span: "в 9", model: .value(Self.t(9, 0)))) == .agreed(nine))
    #expect(
      SpokenReaders.read(Spoken(span: "в 9", model: .value(Self.t(10, 0))))
        == .disagree(code: nine, model: SpokenClock(Self.t(10, 0))))
  }

  /// Owner, PR #117 round 1: a time only the model read is open whatever its hour, and stays
  /// marked as the model's; a marker, a part of the day, the chain or the day settles it.
  @Test func aTimeOnlyTheModelReadIsOpen() {
    let eight = ReadValue.modelOnly(SpokenClock(Self.t(8, 0), twelveHour: true))
    #expect(SpokenReaders.read(Spoken(span: "около восьми", model: .value(Self.t(20, 0)))) == eight)
    #expect(SpokenReaders.read(Spoken(span: "около восьми", model: .value(Self.t(8, 0)))) == eight)
    #expect(
      SpokenReaders.read(Spoken(span: "к полвосьмого", model: .value(Self.t(19, 30))))
        == .modelOnly(SpokenClock(Self.t(7, 30), twelveHour: true)))
    let twelve = ReadValue.modelOnly(SpokenClock(Self.t(12, 0), twelveHour: true))
    for model in [Self.t(0, 0), Self.t(12, 0)] {
      #expect(SpokenReaders.read(Spoken(span: "около двенадцати", model: .value(model))) == twelve)
    }
    #expect(eight.value?.settled(by: .evening) == Self.t(20, 0))
    // Midnight is in code's table, so it is code's reading and not open.
    #expect(
      SpokenReaders.read(Spoken(span: "в полночь", model: .value(Self.t(0, 0))))
        == .agreed(SpokenClock(Self.t(0, 0))))
  }

  /// Owner, PR #117 round 1: the word behind a wake or a bed, from a fixed table.
  @Test(arguments: [
    ("проснулся", SpokenBoundary.wake), ("Проснулась", .wake), ("подъём", .wake), ("встал", .wake),
    ("встала", .wake), ("woke up", .wake), ("Woke", .wake), ("got up", .wake), ("лёг", .bed),
    ("лег", .bed), ("легла", .bed), ("лёг спать", .bed), ("заснул", .bed), ("заснула", .bed),
    ("уснул", .bed), ("уснула", .bed), ("отбой", .bed), ("went to bed", .bed),
    ("fell asleep", .bed),
  ])
  func aBoundaryWordReads(_ span: String, _ boundary: SpokenBoundary) {
    #expect(SpokenReaders.boundary(span) == boundary)
  }

  @Test(arguments: ["читал", "до 23:00", "спал", "лёг в 23:00", "went", "проснулся и встал", ""])
  func aBoundaryWordOutsideTheTableIsNotRead(_ span: String) {
    #expect(SpokenReaders.boundary(span) == nil)
  }

  @Test func aLengthIsReadByCodeAndModel() {
    #expect(SpokenReaders.read(Spoken(span: "8 минут", model: .value(8))) == .agreed(8))
    #expect(SpokenReaders.read(Spoken<Int>(span: "8 минут")) == .code(8))
    #expect(
      SpokenReaders.read(Spoken(span: "8 минут", model: .value(9))) == .disagree(code: 8, model: 9))
    #expect(SpokenReaders.read(Spoken(span: "минут десять", model: .value(10))) == .modelOnly(10))
    #expect(SpokenReaders.read(Spoken<Int>(span: "8 минут", model: .outOfRange)) == .unread)
  }

  /// Owner, 2026-12-22: a day code cannot read blocks, whatever the model says.
  @Test func aDayCodeCannotReadIsUnread() {
    let yesterday = Self.day(2027, 2, 2)
    #expect(
      SpokenReaders.read(Spoken(span: "вчера", model: .value(yesterday)), today: Self.today)
        == .agreed(yesterday))
    #expect(
      SpokenReaders.read(Spoken<LocalDay>(span: "вчера"), today: Self.today) == .code(yesterday))
    #expect(
      SpokenReaders.read(
        Spoken(span: "вчера", model: .value(Self.day(2027, 2, 1))), today: Self.today)
        == .disagree(code: yesterday, model: Self.day(2027, 2, 1)))
    #expect(
      SpokenReaders.read(
        Spoken(span: "в прошлый понедельник", model: .value(Self.day(2027, 2, 1))),
        today: Self.today)
        == .unread)
    #expect(SpokenReaders.read(Spoken<LocalDay>(span: "31.02"), today: Self.today) == .unread)
  }

  @Test func readingsPrintTheirTypeOnly() {
    #expect(String(describing: SpokenClock(Self.t(20, 40))) == "SpokenClock")
    #expect(String(describing: ReadValue.agreed(8)) == "ReadValue<Int>")
    #expect(String(describing: DayRef.relative(-1)) == "DayRef")
  }
}
