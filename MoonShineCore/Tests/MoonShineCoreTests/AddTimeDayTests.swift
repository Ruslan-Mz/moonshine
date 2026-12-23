import Foundation
import Testing

@testable import MoonShineCore

/// A day's stored time in the add-time window (`design/screens/add-time.md` § Layout 2; LT2c).
@Suite struct AddTimeDayTests {
  typealias A = AddTimeWorld

  static func day(_ entries: [TimeEntry], readState: AddTimeDay.ReadState) -> AddTimeDay {
    AddTimeDay(day: A.day, zone: A.zone, entries: entries, readState: readState)
  }

  @Test func blocksRunOnTwoLanesBySource() throws {
    let world = A()
    let day = Self.day(try world.storedEvening(), readState: .read)
    #expect(day.blocks.map(\.span.start) == [A.at(9, 0), A.at(9, 5), A.at(19, 20), A.at(20, 10)])
    #expect(day.blocks.map(\.lane) == [1, 2, 1, 1])
    #expect(day.blocks.allSatisfy { $0.fromPhone })
    #expect(day.blocks[1].subject == .line(world.core.id))
    #expect(day.entryCount == 4)
    #expect(day.lastEnd == A.at(21, 34))
    #expect(day.lastEndClock == A.clock(21, 34))
  }

  @Test func typedEarlierIsNotFromThePhone() throws {
    let world = A()
    let typed = try A.typed(.line(world.ai.id), name: "Reading", 7, 0, 7, 30)
    let day = Self.day([typed], readState: .read)
    #expect(day.blocks.map(\.fromPhone) == [false])
  }

  @Test func gapsLieBetweenBlocksOnly() throws {
    let day = Self.day(try A().storedEvening(), readState: .read)
    #expect(day.gaps == [A.span(9, 40, 19, 20), A.span(19, 45, 20, 10)])
  }

  @Test func theTailIsTheLastThreeItemsWithTheirGaps() throws {
    let world = A()
    let day = Self.day(try world.storedEvening(), readState: .read)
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
    let day = Self.day(entries, readState: .read)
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
      day: A.day, zone: A.zone,
      entries: [try A.phone(.lifeOps(.food), 8, 0, 8, 30, day: other), estimate],
      readState: .read)
    #expect(day.entryCount == 0)
    #expect(day.nextMorning.isEmpty)
    #expect(day.blocks.isEmpty)
    #expect(day.tail.isEmpty)
    #expect(day.lastEnd == nil)
    #expect(day.lastEndClock == nil)
  }

  @Test func anEntryEndingAtMidnightGivesNoGhost() throws {
    let span = DateInterval(start: A.at(23, 30), end: try #require(A.day.interval(in: A.zone)).end)
    let late = try TimeEntry.validated(
      day: A.day, clock: ClockSpan(start: span.start, end: span.end, timeZone: A.zone),
      minutes: 30, subject: .lifeOps(.sleep), source: .manual)
    let day = Self.day([late], readState: .read)
    #expect(day.lastEnd == span.end)
    #expect(day.lastEndClock == nil)
  }

  /// PR #115 round 1: the part of a typed row after midnight is checked against these; LT2c-3:
  /// up to 12:00, for the morning below a night.
  @Test func theNextMorningUpToNoonIsKeptForOverlaps() throws {
    let next = try #require(A.day.adding(days: 1))
    let entries = [
      try A.phone(.lifeOps(.sleep), 0, 10, 1, 0, day: next),
      try A.phone(.lifeOps(.food), 4, 0, 4, 30, day: next),
      try A.phone(.lifeOps(.food), 11, 59, 12, 30, day: next),
      try A.phone(.lifeOps(.food), 12, 0, 12, 30, day: next),
    ]
    let day = Self.day(entries, readState: .read)
    #expect(
      day.nextMorning.map(\.span) == [
        A.span(0, 10, 1, 0, day: next), A.span(4, 0, 4, 30, day: next),
        A.span(11, 59, 12, 30, day: next),
      ])
    #expect(day.blocks.isEmpty)
    #expect(day.entryCount == 0)
  }

  @Test func theReadStateIsKept() throws {
    for state in [AddTimeDay.ReadState.read, .partly(unread: 2), .unreadable] {
      #expect(Self.day([], readState: state).readState == state)
    }
  }

  @Test func printedFormsHoldNoTime() throws {
    let day = Self.day(try A().storedEvening(), readState: .read)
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
