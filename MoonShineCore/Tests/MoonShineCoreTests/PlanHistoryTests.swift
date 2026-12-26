import Foundation
import Testing

@testable import MoonShineCore

/// The record of what was planned (BH; `docs/specs/phase-2-plan.md`): one record a day, written
/// only when a clean read finds a change. Invented lines, numbers and days.
@Suite struct PlanHistoryTests {
  static func id(_ n: UInt8) -> LineID {
    LineID(uuid: UUID(uuid: (n, 0, 0, 0, 0, 0, 0x70, 0, 0x80, 0, 0, 0, 0, 0, 0, n)))
  }
  static let harp = id(1)
  static let chess = id(2)
  static let rowing = id(3)

  static func day(_ month: Int, _ day: Int, year: Int = 2027) -> LocalDay {
    LocalDay(year: year, month: month, day: day)!
  }

  static func line(
    _ id: LineID, _ state: LineState = .active, budget: Double? = 6, floor: Double? = nil
  ) -> LinePlan {
    LinePlan(lineID: id, state: state, budgetHoursPerWeek: budget, floorHoursPerDay: floor)
  }

  static let lines = [line(harp, budget: 6), line(chess, budget: 3, floor: 0.5)]

  static func read(_ lines: [LinePlan] = lines, sleep: SleepRead = .hours(8)) -> PlanRead {
    PlanRead(lines: lines, sleep: sleep)
  }

  static func record(
    _ day: LocalDay, _ lines: [LinePlan] = lines, sleep: Double? = 8
  ) -> PlanRecord {
    PlanRecord(day: day, content: PlanContent(lines: lines, sleepHoursPerDay: sleep))
  }

  /// `damaged`: stored days that did not read back.
  static func stored(_ records: [PlanRecord], damaged: [LocalDay] = []) -> StoredPlans {
    StoredPlans(
      records: records, newestDay: (records.map(\.day) + damaged).max(),
      unreadable: damaged.count, unreadableDays: damaged.sorted())
  }

  // 1
  @Test func theFirstCleanReadWritesARecordFromItsDay() {
    let change = PlanHistory.change(for: Self.read(), on: Self.day(1, 4), stored: .empty)
    #expect(change == .record(Self.record(Self.day(1, 4))))
  }

  // 2
  @Test func aReadThatChangesNothingWritesNothing() {
    let stored = Self.stored([Self.record(Self.day(1, 4))])
    #expect(PlanHistory.change(for: Self.read(), on: Self.day(1, 9), stored: stored) == .nothing)
    #expect(PlanHistory.change(for: Self.read(), on: Self.day(1, 4), stored: stored) == .nothing)
  }

  // 3
  @Test func aChangedBudgetFloorStateOrSleepWritesARecord() {
    let stored = Self.stored([Self.record(Self.day(1, 4))])
    let chess = Self.lines[1]
    let changes: [PlanRead] = [
      Self.read([Self.line(Self.harp, budget: 7), chess]),
      Self.read([Self.line(Self.harp, budget: 6, floor: 0.25), chess]),
      Self.read([Self.line(Self.harp, .paused, budget: 6), chess]),
      Self.read([Self.line(Self.harp, budget: nil), chess]),
      Self.read(sleep: .hours(7)),
    ]
    for read in changes {
      let change = PlanHistory.change(for: read, on: Self.day(1, 9), stored: stored)
      let sleep: Double? = if case .hours(let h) = read.sleep { h } else { nil }
      #expect(change == .record(Self.record(Self.day(1, 9), read.lines, sleep: sleep)))
    }
  }

  // 4
  @Test func aReorderAloneWritesARecord() {
    let stored = Self.stored([Self.record(Self.day(1, 4))])
    let reordered = Array(Self.lines.reversed())
    #expect(
      PlanHistory.change(for: Self.read(reordered), on: Self.day(1, 9), stored: stored)
        == .record(Self.record(Self.day(1, 9), reordered)))
  }

  // 5
  @Test func twoChangesOnOneDayLeaveOneRecordTheLast() {
    let first = Self.record(Self.day(1, 4))
    let changedToday = Self.record(Self.day(1, 9), [Self.line(Self.harp, budget: 7)])
    let stored = Self.stored([first, changedToday])
    let again = [Self.line(Self.harp, budget: 9)]
    #expect(
      PlanHistory.change(for: Self.read(again), on: Self.day(1, 9), stored: stored)
        == .record(Self.record(Self.day(1, 9), again)))
  }

  // 6
  @Test func aChangeUndoneOnItsDayLeavesNoRecordForThatDay() {
    let first = Self.record(Self.day(1, 4))
    let changedToday = Self.record(Self.day(1, 9), [Self.line(Self.harp, budget: 7)])
    let stored = Self.stored([first, changedToday])
    #expect(
      PlanHistory.change(for: Self.read(), on: Self.day(1, 9), stored: stored)
        == .removeDay(Self.day(1, 9)))
    // The first record of all, changed on its day, is replaced: there is nothing before it.
    let only = Self.stored([changedToday])
    #expect(
      PlanHistory.change(for: Self.read(), on: Self.day(1, 9), stored: only)
        == .record(Self.record(Self.day(1, 9))))
  }

  // 7
  @Test func aClockBehindTheNewestDayWritesIntoIt() {
    let stored = Self.stored([Self.record(Self.day(1, 4)), Self.record(Self.day(1, 9), [])])
    let changed = [Self.line(Self.rowing)]
    #expect(
      PlanHistory.change(for: Self.read(changed), on: Self.day(1, 8), stored: stored)
        == .record(Self.record(Self.day(1, 9), changed)))
  }

  // 8
  @Test func aDamagedNewestDayIsRewrittenTodayOrFollowedByANewDay() {
    // Today's row does not read back: a changed read replaces it, and one equal to the record
    // before removes it.
    let today = Self.stored([Self.record(Self.day(1, 4))], damaged: [Self.day(1, 9)])
    let changed = [Self.line(Self.harp, budget: 7)]
    #expect(
      PlanHistory.change(for: Self.read(changed), on: Self.day(1, 9), stored: today)
        == .record(Self.record(Self.day(1, 9), changed)))
    #expect(
      PlanHistory.change(for: Self.read(), on: Self.day(1, 9), stored: today)
        == .removeDay(Self.day(1, 9)))
    // A damaged earlier day is followed by a new one, even with nothing changed since the record
    // before it.
    let earlier = Self.stored([Self.record(Self.day(1, 4))], damaged: [Self.day(1, 6)])
    #expect(
      PlanHistory.change(for: Self.read(), on: Self.day(1, 9), stored: earlier)
        == .record(Self.record(Self.day(1, 9))))
    // Only a damaged day, nothing readable: rewritten as the first record.
    let none = Self.stored([], damaged: [Self.day(1, 9)])
    #expect(
      PlanHistory.change(for: Self.read(), on: Self.day(1, 9), stored: none)
        == .record(Self.record(Self.day(1, 9))))
  }

  // 9
  @Test func aDayBeforeTheFirstRecordSaysSoAndNamesIt() {
    let stored = Self.stored([Self.record(Self.day(1, 4)), Self.record(Self.day(2, 1), [])])
    #expect(
      PlanHistory.plan(on: Self.day(12, 31, year: 2026), in: stored)
        == .beforeFirst(first: Self.day(1, 4)))
    #expect(PlanHistory.plan(on: Self.day(1, 4), in: .empty) == PlanOnDay.none)
  }

  // 10
  @Test func thePlanOnADayIsTheNewestRecordOnOrBeforeIt() {
    let first = Self.record(Self.day(1, 4))
    let second = Self.record(Self.day(3, 15), [Self.line(Self.harp, budget: 2)])
    let stored = Self.stored([first, second])
    #expect(PlanHistory.plan(on: Self.day(1, 4), in: stored) == .plan(first))
    #expect(PlanHistory.plan(on: Self.day(3, 14), in: stored) == .plan(first))
    #expect(PlanHistory.plan(on: Self.day(3, 15), in: stored) == .plan(second))
    #expect(PlanHistory.plan(on: Self.day(11, 2), in: stored) == .plan(second))
    // The order given does not matter.
    #expect(PlanHistory.plan(on: Self.day(2, 2), in: Self.stored([second, first])) == .plan(first))
  }

  // 32 (PR #128 round 1, the owner's (b))
  @Test func aDayOnOrAfterADamagedRecordIsUnknownUntilTheNextReadableOne() {
    let first = Self.record(Self.day(1, 4))
    let third = Self.record(Self.day(3, 1), [Self.line(Self.harp, budget: 2)])
    let stored = Self.stored([first, third], damaged: [Self.day(2, 1)])
    #expect(PlanHistory.plan(on: Self.day(1, 31), in: stored) == .plan(first))
    #expect(PlanHistory.plan(on: Self.day(2, 1), in: stored) == .unknown(from: Self.day(2, 1)))
    #expect(PlanHistory.plan(on: Self.day(2, 28), in: stored) == .unknown(from: Self.day(2, 1)))
    // A readable record after the damaged one answers as usual.
    #expect(PlanHistory.plan(on: Self.day(3, 1), in: stored) == .plan(third))
    #expect(PlanHistory.plan(on: Self.day(6, 1), in: stored) == .plan(third))
  }

  // 33
  @Test func aDamagedFirstRecordStillStartsThePlan() {
    let later = Self.record(Self.day(3, 1))
    let stored = Self.stored([later], damaged: [Self.day(1, 4)])
    #expect(PlanHistory.plan(on: Self.day(1, 3), in: stored) == .beforeFirst(first: Self.day(1, 4)))
    #expect(PlanHistory.plan(on: Self.day(1, 4), in: stored) == .unknown(from: Self.day(1, 4)))
    #expect(PlanHistory.plan(on: Self.day(2, 9), in: stored) == .unknown(from: Self.day(1, 4)))
    // Only damaged days: still not "no day stored".
    let only = Self.stored([], damaged: [Self.day(1, 4)])
    #expect(PlanHistory.plan(on: Self.day(1, 9), in: only) == .unknown(from: Self.day(1, 4)))
  }

  // 34 (the architect's finding, the same fact in `change`)
  @Test func anUndoOnTheDayAfterADamagedRecordKeepsTodaysRecord() {
    // 1/4 readable, 1/6 damaged, 1/9 changed today; the read goes back to 1/4's plan.
    let changedToday = Self.record(Self.day(1, 9), [Self.line(Self.harp, budget: 7)])
    let stored = Self.stored(
      [Self.record(Self.day(1, 4)), changedToday], damaged: [Self.day(1, 6)])
    #expect(
      PlanHistory.change(for: Self.read(), on: Self.day(1, 9), stored: stored)
        == .record(Self.record(Self.day(1, 9))))
  }

  // 11
  @Test func aLineThatLeavesAndComesBackWithItsKey() {
    var stored = Self.stored([Self.record(Self.day(1, 4))])
    let without = [Self.lines[1]]
    let left = PlanHistory.change(for: Self.read(without), on: Self.day(1, 9), stored: stored)
    #expect(left == .record(Self.record(Self.day(1, 9), without)))
    stored = Self.stored([Self.record(Self.day(1, 4)), Self.record(Self.day(1, 9), without)])
    // Back with its key, so with its id: the record holds it again.
    #expect(
      PlanHistory.change(for: Self.read(), on: Self.day(2, 1), stored: stored)
        == .record(Self.record(Self.day(2, 1))))
  }

  // 12
  @Test func aPausedLineIsRecordedWithItsState() {
    let paused = [Self.line(Self.harp, .paused, budget: 6, floor: 1)]
    #expect(
      PlanHistory.change(for: Self.read(paused), on: Self.day(1, 4), stored: .empty)
        == .record(Self.record(Self.day(1, 4), paused)))
  }

  // 13
  @Test func anInvalidSleepKeepsTheNewestRecordsSleepAndOnTheFirstRecordIsNone() {
    let stored = Self.stored([Self.record(Self.day(1, 4), sleep: 6.5)])
    let kept = Self.read(sleep: .kept)
    #expect(PlanHistory.change(for: kept, on: Self.day(1, 9), stored: stored) == .nothing)
    let changed = [Self.line(Self.harp, budget: 1)]
    #expect(
      PlanHistory.change(for: Self.read(changed, sleep: .kept), on: Self.day(1, 9), stored: stored)
        == .record(Self.record(Self.day(1, 9), changed, sleep: 6.5)))
    #expect(
      PlanHistory.change(for: Self.read(sleep: .kept), on: Self.day(1, 4), stored: .empty)
        == .record(Self.record(Self.day(1, 4), sleep: nil)))
  }

  // 14
  @Test func anAbsentSleepClearsIt() {
    let stored = Self.stored([Self.record(Self.day(1, 4), sleep: 6.5)])
    #expect(
      PlanHistory.change(for: Self.read(sleep: .none), on: Self.day(1, 9), stored: stored)
        == .record(Self.record(Self.day(1, 9), sleep: nil)))
  }

  // 15
  @Test func aPlanPrintsNoValue() {
    // Every value planted where only that type holds it: the sleep in the content and the read,
    // the day in the record, the change, the answer and the stored list.
    let lines = [Self.line(Self.harp, budget: 37, floor: 4.25)]
    let record = Self.record(Self.day(1, 4), lines, sleep: 13.25)
    let stored = Self.stored([record], damaged: [Self.day(1, 9)])
    let values: [Any] = [
      record, record.content, Self.read(lines, sleep: .hours(13.25)), SleepRead.hours(13.25),
      lines[0], PlanChange.record(record), PlanChange.removeDay(Self.day(1, 4)),
      PlanOnDay.plan(record), PlanOnDay.beforeFirst(first: Self.day(1, 4)),
      PlanOnDay.unknown(from: Self.day(1, 4)), stored,
    ]
    for value in values {
      for printed in [String(describing: value), String(reflecting: value)] {
        for planted in ["37", "4.25", "13.25", "2027"] {
          #expect(!printed.contains(planted), "\(type(of: value))")
        }
      }
    }
  }

  // 31
  @Test func aValueOutOfItsRangeWritesNothing() {
    let stored = Self.stored([Self.record(Self.day(1, 4))])
    let reads = [
      Self.read([Self.line(Self.harp, budget: 168.5)]),
      Self.read([Self.line(Self.harp, budget: -1)]),
      Self.read([Self.line(Self.harp, floor: 24.5)]),
      Self.read([Self.line(Self.harp, floor: -0.5)]),
      Self.read([Self.line(Self.harp, budget: .nan)]),
      Self.read(sleep: .hours(0)),
      Self.read(sleep: .hours(25)),
      Self.read(sleep: .hours(.infinity)),
    ]
    for read in reads {
      #expect(PlanHistory.change(for: read, on: Self.day(1, 9), stored: stored) == .nothing)
    }
    // The edges are values.
    let edges = Self.read([Self.line(Self.harp, budget: 168, floor: 24)], sleep: .hours(24))
    #expect(PlanHistory.change(for: edges, on: Self.day(1, 9), stored: stored) != .nothing)
    let zeros = Self.read([Self.line(Self.harp, budget: 0, floor: 0)])
    #expect(PlanHistory.change(for: zeros, on: Self.day(1, 9), stored: stored) != .nothing)
  }

  // 26
  @Test func aDayWithoutALocalDayWritesNothing() {
    #expect(PlanHistory.change(for: Self.read(), on: nil, stored: .empty) == .nothing)
  }
}
