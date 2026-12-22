import Foundation
import Testing

@testable import MoonShineCore

/// A day's stored time in the add-time window (`design/screens/add-time.md` § Layout 2; LT2c).
@Suite struct AddTimeDayTests {
  typealias A = AddTimeWorld

  @Test func blocksRunOnTwoLanesBySource() throws {
    let world = A()
    let day = AddTimeDay(day: A.day, entries: try world.storedEvening(), readState: .read)
    #expect(day.blocks.map(\.span.start) == [A.at(9, 0), A.at(9, 5), A.at(19, 20), A.at(20, 10)])
    #expect(day.blocks.map(\.lane) == [1, 2, 1, 1])
    #expect(day.blocks.allSatisfy { $0.fromPhone })
    #expect(day.blocks[1].subject == .line(world.core.id))
    #expect(day.entryCount == 4)
    #expect(day.lastEnd == A.at(21, 34))
    #expect(day.lastEndClock(in: A.zone) == A.clock(21, 34))
  }

  @Test func typedEarlierIsNotFromThePhone() throws {
    let world = A()
    let typed = try A.typed(.line(world.ai.id), name: "Reading", 7, 0, 7, 30)
    let day = AddTimeDay(day: A.day, entries: [typed], readState: .read)
    #expect(day.blocks.map(\.fromPhone) == [false])
  }

  @Test func gapsLieBetweenBlocksOnly() throws {
    let day = AddTimeDay(day: A.day, entries: try A().storedEvening(), readState: .read)
    #expect(day.gaps == [A.span(9, 40, 19, 20), A.span(19, 45, 20, 10)])
  }

  @Test func theTailIsTheLastThreeItemsWithTheirGaps() throws {
    let world = A()
    let day = AddTimeDay(day: A.day, entries: try world.storedEvening(), readState: .read)
    let tail = day.tail
    #expect(tail.count == 3)
    guard case .block(let food) = tail[0], case .gap(let gap) = tail[1],
      case .block(let last) = tail[2]
    else {
      Issue.record("block, gap, block")
      return
    }
    #expect(food.subject == .lifeOps(.food))
    #expect(gap == A.span(19, 45, 20, 10))
    #expect(last.span == A.span(20, 10, 21, 34))
  }

  @Test func entriesWithoutClockTimesCountButAreNotDrawn() throws {
    let world = A()
    let entries =
      try world.storedEvening() + [
        try A.workbook(.line(world.ai.id), minutes: 90),
        try A.workbook(.lifeOps(.sleep), minutes: 30),
      ]
    let day = AddTimeDay(day: A.day, entries: entries, readState: .read)
    #expect(day.entryCount == 6)
    #expect(day.untimedCount == 2)
    #expect(day.untimedMinutes == 120)
    #expect(day.blocks.count == 4)
  }

  @Test func otherDaysAndEstimatesAreLeftOut() throws {
    let world = A()
    let other = try #require(A.day.previous)
    let estimate = try TimeEntry.validated(
      day: A.day, clock: nil, minutes: 40, subject: .line(world.ai.id), source: .omnifocusEstimate)
    let day = AddTimeDay(
      day: A.day,
      entries: [try A.phone(.lifeOps(.food), 8, 0, 8, 30, day: other), estimate],
      readState: .read)
    #expect(day.entryCount == 0)
    #expect(day.blocks.isEmpty)
    #expect(day.tail.isEmpty)
    #expect(day.lastEnd == nil)
    #expect(day.lastEndClock(in: A.zone) == nil)
  }

  @Test func anEntryEndingAtMidnightGivesNoGhost() throws {
    let span = DateInterval(start: A.at(23, 30), end: try #require(A.day.interval(in: A.zone)).end)
    let late = try TimeEntry.validated(
      day: A.day, clock: ClockSpan(start: span.start, end: span.end, timeZone: A.zone),
      minutes: 30, subject: .lifeOps(.sleep), source: .manual)
    let day = AddTimeDay(day: A.day, entries: [late], readState: .read)
    #expect(day.lastEnd == span.end)
    #expect(day.lastEndClock(in: A.zone) == nil)
  }

  @Test func theReadStateIsKept() throws {
    for state in [AddTimeDay.ReadState.read, .partly(unread: 2), .unreadable] {
      #expect(AddTimeDay(day: A.day, entries: [], readState: state).readState == state)
    }
  }

  @Test func printedFormsHoldNoTime() throws {
    let day = AddTimeDay(day: A.day, entries: try A().storedEvening(), readState: .read)
    let values: [Any] = [day, try #require(day.blocks.first), try #require(day.tail.first)]
    for value in values {
      var dumped = ""
      dump(value, to: &dumped)
      for text in [String(describing: value), String(reflecting: value), dumped] {
        #expect(!text.contains("2027") && !text.contains("19") && !text.contains("lifeOps"))
      }
    }
  }
}
