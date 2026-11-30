import Foundation
import Testing

@testable import MoonShineCore

/// Action groups in Today's lists (U-1; `design/screens/today.md` § Action groups). Invented
/// titles only.
@Suite struct TodayGroupsTests {
  typealias W = TestWorld
  // Wednesday 2026-09-30, noon in Moscow.
  let now = W.date(2026, 9, 30)
  let today9 = W.date(2026, 9, 30, 9)
  let monday = W.date(2026, 9, 28, 9)

  /// `Title` for an item, `[Group: A, B 1/3]` for a group.
  func describe(_ entries: [TodayEntry]) -> [String] {
    entries.map {
      switch $0 {
      case .item(let item):
        item.task.title
      case .group(let group):
        "[\(group.head.title): \(group.children.map(\.task.title).joined(separator: ", "))"
          + " \(group.done)/\(group.total)]"
      }
    }
  }

  func overview(_ world: W) -> (TodayOverview, TaskAncestry) {
    (
      Overview(workspace: world.workspace, now: now).today(),
      TaskAncestry(tasks: world.workspace.tasks)
    )
  }

  @Test func twoChildrenBecomeOneGroupAtTheFirstChildsPlace() throws {
    var world = W()
    let violin = LineAssignment.line(world.line("violin").id)
    let group = world.task("Group A", line: violin)
    world.task("Child one", line: violin, parent: group.id, planned: today9)
    world.task("Loose task", line: violin, planned: today9)
    world.task("Child two", line: violin, parent: group.id, planned: today9)
    world.task("Child done", line: violin, parent: group.id, completed: W.date(2026, 9, 30, 8))
    world.task("Child later", line: violin, parent: group.id, planned: W.date(2026, 10, 2, 9))
    let (today, ancestry) = overview(world)
    let section = try #require(today.groups.first)
    #expect(
      describe(ancestry.entries(section.items, today: today)) == [
        "[Group A: Child one, Child two 1/3]", "Loose task",
      ])
    // Done today keeps its own order and rows.
    #expect(today.doneToday.map(\.task.title) == ["Child done"])
  }

  @Test func aChildAloneOnTodayStaysAnItem() throws {
    var world = W()
    let violin = LineAssignment.line(world.line("violin").id)
    let group = world.task("Group A", line: violin)
    world.task("Child one", line: violin, parent: group.id, planned: today9)
    world.task("Child later", line: violin, parent: group.id)
    let (today, ancestry) = overview(world)
    let section = try #require(today.groups.first)
    #expect(describe(ancestry.entries(section.items, today: today)) == ["Child one"])
  }

  @Test func onlyTheNearestGroupGroupsAndAncestorsAreNearestFirst() throws {
    var world = W()
    let violin = LineAssignment.line(world.line("violin").id)
    let outer = world.task("Outer", line: violin)
    let group = world.task("Group A", line: violin, parent: outer.id)
    let child = world.task("Child one", line: violin, parent: group.id, planned: today9)
    world.task("Child two", line: violin, parent: group.id, planned: today9)
    world.task("Sibling of A", line: violin, parent: outer.id, planned: today9)
    let (today, ancestry) = overview(world)
    let section = try #require(today.groups.first)
    #expect(
      describe(ancestry.entries(section.items, today: today)) == [
        "[Group A: Child one, Child two 0/2]", "Sibling of A",
      ])
    #expect(ancestry.ancestors(of: child).map(\.title) == ["Group A", "Outer"])
    #expect(ancestry.ancestors(of: outer).isEmpty)
    #expect(ancestry.groupPath(of: child.id) == ["Outer", "Group A"])
    #expect(ancestry.groupPath(of: group.id) == ["Outer"])
    #expect(ancestry.groupPath(of: outer.id).isEmpty)
    #expect(ancestry.groupPath(of: TaskItemID.generate()).isEmpty)
  }

  /// From earlier mixes lines: children group only when they share line and target.
  @Test func fromEarlierGroupsOnlyChildrenOfOneLine() {
    var world = W()
    let violin = LineAssignment.line(world.line("violin").id)
    let math = LineAssignment.line(world.line("math").id)
    let group = world.task("Group A", line: violin)
    world.task("On violin", line: violin, parent: group.id, planned: monday)
    world.task("On math", line: math, parent: group.id, planned: W.date(2026, 9, 28, 10))
    let mixed = overview(world)
    #expect(
      describe(mixed.1.entries(mixed.0.fromEarlier, today: mixed.0)) == ["On violin", "On math"])
    world.task("Violin again", line: violin, parent: group.id, planned: W.date(2026, 9, 29, 9))
    let (today, ancestry) = overview(world)
    #expect(
      describe(ancestry.entries(today.fromEarlier, today: today)) == [
        "[Group A: On violin, Violin again 0/3]", "On math",
      ])
  }

  /// Groups form within one list only (owner, 2026-11-30): Top 3 keeps its own order.
  @Test func childrenSplitAcrossListsStayItems() throws {
    var world = W()
    let violin = LineAssignment.line(world.line("violin").id)
    let math = LineAssignment.line(world.line("math").id)
    let group = world.task("Group A", line: violin)
    world.task("Flagged child", line: violin, parent: group.id, flagged: true)
    world.task("Section child", line: violin, parent: group.id, planned: today9)
    world.task("Math child", line: math, parent: group.id, planned: today9)
    let (today, ancestry) = overview(world)
    #expect(today.top.map(\.task.title) == ["Flagged child"])
    #expect(
      today.groups.map { describe(ancestry.entries($0.items, today: today)) } == [
        ["Section child"], ["Math child"],
      ])
  }

  @Test func theGroupsOwnItemIsLeftOutOnlyWhereItsGroupRowStands() throws {
    var world = W()
    let violin = LineAssignment.line(world.line("violin").id)
    let group = world.task("Group A", line: violin, planned: today9)
    world.task("Child one", line: violin, parent: group.id, planned: today9)
    world.task("Child two", line: violin, parent: group.id, planned: today9)
    let flaggedGroup = world.task("Group B", line: violin, flagged: true)
    world.task("B one", line: violin, parent: flaggedGroup.id, planned: today9)
    world.task("B two", line: violin, parent: flaggedGroup.id, planned: today9)
    let lonely = world.task("Group C", line: violin, planned: today9)
    world.task("C one", line: violin, parent: lonely.id, planned: today9)
    let (today, ancestry) = overview(world)
    let section = try #require(today.groups.first)
    #expect(
      describe(ancestry.entries(section.items, today: today)) == [
        "[Group A: Child one, Child two 0/2]", "[Group B: B one, B two 0/2]", "Group C", "C one",
      ])
    #expect(today.top.map(\.task.title) == ["Group B"])
  }

  @Test func aParentOutsideTheStoreOrACycleEndsTheWalk() throws {
    var world = W()
    let violin = LineAssignment.line(world.line("violin").id)
    let missing = TaskItemID.generate()
    let orphan = world.task("Orphan one", line: violin, parent: missing, planned: today9)
    world.task("Orphan two", line: violin, parent: missing, planned: today9)
    let (today, ancestry) = overview(world)
    let section = try #require(today.groups.first)
    #expect(
      describe(ancestry.entries(section.items, today: today)) == ["Orphan one", "Orphan two"])
    #expect(ancestry.ancestors(of: orphan).isEmpty)

    let (a, b) = (TaskItemID.generate(), TaskItemID.generate())
    let cycle = TaskAncestry(tasks: [
      Self.item(a, "Loop A", parent: b), Self.item(b, "Loop B", parent: a),
    ])
    #expect(
      cycle.ancestors(of: Self.item(a, "Loop A", parent: b)).map(\.title) == ["Loop B"])
  }

  /// Grouping only draws a list: every item of it is in its entries exactly once, as a row, as a
  /// group's child, or as the group's own task its group row stands for (PR #84 round 1).
  @Test func groupingDropsNoItemOfAList() throws {
    var world = W()
    let violin = LineAssignment.line(world.line("violin").id)
    let group = world.task("Group A", line: violin, planned: today9, estimate: 15)
    world.task("Child one", line: violin, parent: group.id, planned: today9, estimate: 20)
    world.task("Loose task", line: violin, planned: today9)
    world.task("Child two", line: violin, parent: group.id, planned: today9, estimate: 10)
    let other = world.task("Group B", line: violin)
    world.task("B one", line: violin, parent: other.id, planned: today9)
    world.task("B two", line: violin, parent: other.id, planned: today9)
    let (today, ancestry) = overview(world)
    let section = try #require(today.groups.first)
    let entries = ancestry.entries(section.items, today: today)
    let shown = entries.flatMap { entry -> [TaskItemID] in
      switch entry {
      case .item(let item): [item.task.id]
      case .group(let group):
        // The group's own task, when the list holds it, is what its row stands for.
        (section.items.contains { $0.task.id == group.head.id } ? [group.head.id] : [])
          + group.children.map(\.task.id)
      }
    }
    #expect(shown.sorted() == section.items.map(\.task.id).sorted())
    #expect(Set(shown).count == shown.count)
    #expect(today.totals == TodayTotals(open: 6, done: 0, estimateMinutes: 45))
  }

  static func item(_ id: TaskItemID, _ title: String, parent: TaskItemID?) -> TaskItem {
    TaskItem(
      id: id, refs: [], title: title, projectID: nil, parentTaskID: parent, tagIDs: [],
      status: .available, flagged: false, plannedAt: nil, deferUntil: nil, dueAt: nil,
      effectivePlannedAt: nil, effectiveDeferUntil: nil, effectiveDueAt: nil,
      estimateMinutes: nil, completedAt: nil, modifiedAt: nil, occurrenceOf: nil, line: .lifeOps)
  }
}
