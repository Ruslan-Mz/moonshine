import Foundation
import Testing

@testable import MoonShineCore

@Suite struct DerivedTimeTests {
  let riga = TimeZone(identifier: "Europe/Riga")!
  let violinID = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)
  let day = LocalDay(year: 2026, month: 11, day: 20)!

  private var noon: Date {
    Calendar.iso8601(in: riga).date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 12))!
  }

  private func id(_ number: Int) -> TaskItemID {
    TaskItemID(uuid: UUID(uuidString: String(format: "00000000-0000-7000-8000-%012d", number))!)
  }

  private func item(
    _ number: Int, parent: Int? = nil, status: TaskItemStatus = .completed, estimate: Int? = 30,
    completed: Date? = nil, line: LineAssignment? = nil
  ) -> TaskItem {
    TaskItem(
      id: id(number), refs: [], title: "Task \(number)", projectID: nil,
      parentTaskID: parent.map(id), tagIDs: [], status: status, flagged: false, plannedAt: nil,
      deferUntil: nil, dueAt: nil, effectivePlannedAt: nil, effectiveDeferUntil: nil,
      effectiveDueAt: nil, estimateMinutes: estimate,
      completedAt: status == .completed ? (completed ?? noon) : nil, modifiedAt: nil,
      occurrenceOf: nil, line: line ?? .line(violinID))
  }

  private func derived(_ tasks: [TaskItem], in zone: TimeZone? = nil) -> [TimeEntry] {
    DerivedTime.entries(tasks: tasks, timeZone: zone ?? riga)
  }

  @Test func aCompletedLeafGivesItsEstimate() throws {
    let entry = try #require(derived([item(1)]).first)
    #expect(entry.day == day)
    #expect(entry.minutes == 30)
    #expect(entry.clock == nil)
    #expect(entry.source == .omnifocusEstimate)
    #expect(entry.subject == .line(violinID))
    #expect(entry.task == id(1))
  }

  @Test func aGroupWhoseChildHasAnEstimateCountsOnlyTheChild() {
    let entries = derived([item(1, estimate: 60), item(2, parent: 1, estimate: 20)])
    #expect(entries.map(\.minutes) == [20])
  }

  @Test func aGroupWhoseChildrenHaveNoEstimateCountsItself() {
    let entries = derived([
      item(1, estimate: 60), item(2, parent: 1, estimate: nil), item(3, parent: 1, estimate: 0),
    ])
    #expect(entries.map(\.minutes) == [60])
  }

  @Test func anyDescendantWithAnEstimateHoldsBackItsAncestors() {
    let dropped = derived([
      item(1, estimate: 60), item(2, parent: 1, status: .dropped, estimate: 15),
    ])
    #expect(dropped.isEmpty)
    let open = derived([
      item(1, estimate: 60), item(2, parent: 1, status: .available, estimate: 15),
    ])
    #expect(open.isEmpty)
    let grandchild = derived([
      item(1, estimate: 60), item(2, parent: 1, estimate: nil), item(3, parent: 2, estimate: 5),
    ])
    #expect(grandchild.map(\.minutes) == [5])
  }

  @Test func onlyCompletedTasksGiveTime() {
    #expect(derived([item(1, status: .available), item(2, status: .blocked)]).isEmpty)
    #expect(derived([item(3, status: .dropped)]).isEmpty)
    #expect(
      derived([item(4, estimate: 0), item(5, estimate: nil), item(6, estimate: -10)]).isEmpty)
  }

  @Test func anEstimateIsCappedAtADay() {
    #expect(derived([item(1, estimate: 525_600)]).map(\.minutes) == [1_440])
  }

  @Test func aTaskOnAParentCycleGivesNothing() {
    // Task 2 has no estimate, so only the cycle itself can hold task 1 back.
    #expect(derived([item(1, parent: 2), item(2, parent: 1, estimate: nil)]).isEmpty)
    // A task below the cycle still counts, and the walk from it ends.
    let below = derived([
      item(1, parent: 2, estimate: nil), item(2, parent: 1, estimate: nil),
      item(3, parent: 1, estimate: 10),
    ])
    #expect(below.map(\.task) == [id(3)])
  }

  @Test func aLifeOpsTaskGivesNoTime() {
    // Owner, 2026-11-29 (PR #80 round 1): Life ops has no budget and calibration is per line.
    let entries = derived([item(1, line: .lifeOps), item(2, estimate: 20)])
    #expect(entries.map(\.task) == [id(2)])
    #expect(entries.first?.subject == .line(violinID))
  }

  @Test func theDayIsTheCompletionsLocalDay() throws {
    let lateEvening = try #require(
      Calendar.iso8601(in: riga).date(
        from: DateComponents(year: 2026, month: 11, day: 20, hour: 23, minute: 30)))
    let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
    #expect(derived([item(1, completed: lateEvening)]).first?.day == day)
    #expect(
      derived([item(1, completed: lateEvening)], in: tokyo).first?.day
        == LocalDay(year: 2026, month: 11, day: 21))
  }

  @Test func aTaskListedTwiceCountsOnce() {
    #expect(derived([item(1), item(1)]).count == 1)
  }
}
