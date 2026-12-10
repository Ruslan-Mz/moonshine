import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// Action groups in Today's table (U-1; `design/screens/today.md` § Action groups), on a
/// workspace built here. Invented titles only.
@Suite struct TodayGroupsScreenTests {
  static let zone = TimeZone(identifier: "Europe/Moscow")!
  static let calendar = Calendar.iso8601(in: zone)

  static func date(_ m: Int, _ d: Int, _ h: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: m, day: d, hour: h))!
  }

  /// Wednesday 2026-09-30, noon.
  static let now = date(9, 30)
  static let today9 = date(9, 30, 9)
  static let monday = date(9, 28, 9)

  static let violin = Line(
    id: .generate(), refs: [], key: "violin", name: "Violin", emoji: "🎻", block: "Creative",
    state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
  static let math = Line(
    id: .generate(), refs: [], key: "math", name: "Math", emoji: "📐", block: "Creative",
    state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules())
  static let project = Project(
    id: .generate(), refs: [], title: "Invented project", status: .active, tagIDs: [],
    line: .line(violin.id))

  static func make(
    _ title: String, line: Line = violin, lifeOps: Bool = false, project: ProjectID? = nil,
    parent: TaskItemID? = nil, planned: Date? = nil, estimate: Int? = nil,
    id: TaskItemID = .generate(), done: Bool = false, flagged: Bool = false
  ) -> TaskItem {
    TaskItem(
      id: id, refs: [], title: title, projectID: project, parentTaskID: parent,
      tagIDs: [], status: done ? .completed : .available, flagged: flagged, plannedAt: planned,
      deferUntil: nil, dueAt: nil, effectivePlannedAt: planned, effectiveDeferUntil: nil,
      effectiveDueAt: nil, estimateMinutes: estimate, completedAt: done ? now : nil,
      modifiedAt: nil, occurrenceOf: nil, line: lifeOps ? .lifeOps : .line(line.id))
  }

  /// A group whose own task is on Today with two of its children, in From earlier, in Life ops
  /// and in a line section; `grouped: false` is the same data with no parent links.
  static func headerData(grouped: Bool) -> [TaskItem] {
    let early = make("Earlier group", planned: monday, estimate: 15)
    let ops = make("Ops group", lifeOps: true, planned: today9, estimate: 25)
    let line = make("Line group", planned: today9, estimate: 35)
    let parent = { (group: TaskItem) in grouped ? group.id : nil }
    return [
      early, make("Early one", parent: parent(early), planned: monday, estimate: 10),
      make("Early two", parent: parent(early), planned: monday),
      ops, make("Ops one", lifeOps: true, parent: parent(ops), planned: today9, estimate: 20),
      make("Ops two", lifeOps: true, parent: parent(ops), planned: today9, estimate: 5),
      line, make("Line one", parent: parent(line), planned: today9, estimate: 30),
      make("Line two", parent: parent(line), planned: today9),
    ]
  }

  static func screen(_ tasks: [TaskItem]) -> (Overview, TodayScreen) {
    let workspace = Workspace(
      timeZone: zone, lines: [violin, math], projects: [project], tasks: tasks)
    let overview = Overview(workspace: workspace, now: now)
    return (overview, TodayScreen(overview))
  }

  static func groups(_ entries: [TodayScreen.Entry]) -> [TodayScreen.ActionGroup] {
    entries.compactMap { if case .group(let group) = $0 { group } else { nil } }
  }

  @Test func theTraceNamesTheGroupsOnlyWhereNoGroupRowDoes() throws {
    let p = Self.project.id
    let outer = Self.make("Outer step", project: p)
    let groupA = Self.make("Group A", project: p, parent: outer.id)
    let one = Self.make("A one", project: p, parent: groupA.id, planned: Self.today9, estimate: 20)
    let two = Self.make("A two", project: p, parent: groupA.id, planned: Self.today9)
    let groupB = Self.make("Group B", project: p, parent: outer.id)
    let lone = Self.make("B alone", project: p, parent: groupB.id, planned: Self.today9)
    let groupC = Self.make("Group C")
    let loose = Self.make("C alone", parent: groupC.id, planned: Self.today9)
    let (_, screen) = Self.screen([outer, groupA, one, two, groupB, lone, groupC, loose])
    let section = try #require(screen.sections.first)
    let group = try #require(Self.groups(section.entries).first)
    #expect(group.title == "Group A")
    #expect(group.trace == ["Invented project › Outer step", "🎻 Violin"])
    #expect(group.done == 0 && group.total == 2)
    #expect(group.children.map(\.trace) == [[], []])
    #expect(group.children.map(\.inGroup) == ["Group A", "Group A"])
    #expect(group.estimateMinutes == 20)
    let rows = section.entries.compactMap { if case .row(let row) = $0 { row } else { nil } }
    #expect(
      rows.map(\.trace) == [
        ["Invented project › Outer step › Group B", "🎻 Violin"], ["Group C", "🎻 Violin"],
      ])
    #expect(rows.map(\.inGroup) == [nil, nil])
  }

  @Test func aGroupsEstimateIsItsChildrensSum() {
    #expect(TodayScreen.estimateSum([20, nil, 10, 0, -5]) == 30)
    #expect(TodayScreen.estimateSum([nil, 0]) == nil)
    #expect(TodayScreen.estimateSum([]) == nil)
    #expect(TodayScreen.estimateSum([.max, 5]) == .max)
  }

  @Test func aRailClickOpensTheGroupInsideItsDisclosure() throws {
    let group = Self.make("Group A")
    let one = Self.make("A one", parent: group.id, planned: Self.monday)
    let two = Self.make("A two", parent: group.id, planned: Self.monday)
    let (_, screen) = Self.screen([group, one, two])
    let id = try #require(screen.groupIDs.first)
    #expect(screen.groupIDs.count == 1)
    let reveal = try #require(screen.reveal(one.id))
    #expect(reveal.row == .task(one.id))
    #expect(reveal.opens == [.disclosure(.fromEarlier), .group(id)])
  }

  @Test func aRailClickOnTheGroupsOwnTaskSelectsTheGroupRow() throws {
    let group = Self.make("Group A", planned: Self.today9)
    let one = Self.make("A one", parent: group.id, planned: Self.today9)
    let two = Self.make("A two", parent: group.id, planned: Self.today9)
    let (_, screen) = Self.screen([group, one, two])
    let reveal = try #require(screen.reveal(group.id))
    let id = try #require(screen.groupIDs.first)
    #expect(id.head == group.id)
    #expect(reveal.row == .group(id))
    #expect(reveal.opens == [])
    #expect(screen.groupIDs == [id])
  }

  /// A selected group row gives its own task's rail rows the selection, as its task row did
  /// before U-1 (PR #84 round 1).
  @Test func aSelectedGroupRowSelectsItsOwnTaskOnTheRail() {
    let head = TaskItemID.generate()
    let id = TodayScreen.GroupID(head: head, list: .lifeOps, line: .lifeOps)
    #expect(TodayTableRow.ID.group(id).railTask == head)
    #expect(TodayTableRow.ID.fromEarlier.railTask == nil)
    let row = TaskItemID.generate()
    let selected: TodayTableRow.ID = .task(row)
    #expect(selected.railTask == row)
  }

  @Test func aGroupSplitAcrossTwoSectionsHasTwoIDs() {
    let group = Self.make("Group A")
    let tasks = [Self.violin, Self.violin, Self.math, Self.math].enumerated().map {
      Self.make("Child \($0.offset)", line: $0.element, parent: group.id, planned: Self.today9)
    }
    let (_, screen) = Self.screen([group] + tasks)
    let ids = screen.sections.flatMap { Self.groups($0.entries) }.map(\.id)
    #expect(ids.count == 2)
    #expect(Set(ids).count == 2)
    #expect(Set(ids.map(\.head)) == [group.id])
    // Each row keeps its own collapsed state (PR #84 round 1).
    #expect(Set(ids.map(\.storageKey)).count == 2)
  }

  /// The collapsed state is the group's own: its first child leaving the list (done, it moves to
  /// Done today) neither changes its row id nor reopens it (U-2, #84 round 2).
  @Test func aGroupKeepsItsIDWhenItsFirstChildIsDone() throws {
    let group = Self.make("Group A")
    let first = TaskItemID.generate()
    let children = { (done: Bool) in
      [
        Self.make("A one", parent: group.id, planned: Self.today9, id: first, done: done),
        Self.make("A two", parent: group.id, planned: Self.today9),
        Self.make("A three", parent: group.id, planned: Self.today9),
      ]
    }
    let open = children(false)
    var done = children(true)
    done[1] = open[1]
    done[2] = open[2]
    let (_, before) = Self.screen([group] + open)
    let (_, after) = Self.screen([group] + done)
    let id = try #require(before.groupIDs.first)
    try #require(before.groupIDs.count == 1 && after.groupIDs.count == 1)
    #expect(after.groupIDs.first == id)
    #expect(after.groupIDs.first?.storageKey == id.storageKey)
    #expect(after.doneToday.map(\.id) == [first])
  }

  /// In From earlier, which mixes lines, one group's children on two lines are two rows with
  /// two ids and two keys.
  @Test func aGroupOnTwoLinesInFromEarlierHasTwoIDs() {
    let group = Self.make("Group A")
    let tasks = [Self.violin, Self.violin, Self.math, Self.math].enumerated().map {
      Self.make("Child \($0.offset)", line: $0.element, parent: group.id, planned: Self.monday)
    }
    let (_, screen) = Self.screen([group] + tasks)
    let ids = Self.groups(screen.fromEarlierEntries).map(\.id)
    #expect(ids.count == 2)
    #expect(Set(ids).count == 2)
    #expect(Set(ids.map(\.storageKey)).count == 2)
    #expect(Set(ids.map(\.head)) == [group.id])
  }

  /// One group on one line, two children planned earlier and two today, is a row in From earlier
  /// and a row in its line section: the same head and line, told apart only by the list, so two
  /// ids and two keys (PR #91 round 1).
  @Test func aGroupInFromEarlierAndItsSectionHasTwoIDs() throws {
    let group = Self.make("Group A")
    let tasks = [Self.monday, Self.monday, Self.today9, Self.today9].enumerated().map {
      Self.make("Child \($0.offset)", parent: group.id, planned: $0.element)
    }
    let (_, screen) = Self.screen([group] + tasks)
    let earlier = try #require(Self.groups(screen.fromEarlierEntries).first?.id)
    let section = try #require(
      screen.sections.flatMap { Self.groups($0.entries) }.first?.id)
    #expect(earlier.head == section.head)
    #expect(earlier.line == section.line)
    #expect(earlier != section)
    #expect(earlier.storageKey != section.storageKey)
    #expect(Set(screen.groupIDs) == [earlier, section])
  }

  /// A group whose children Show all lifts into Top 3 keeps its collapsed state through the
  /// toggle: the stored rows are trimmed to the group rows with and without Show all (owner,
  /// PR #91 round 1).
  @Test func aShowAllToggleKeepsACollapsedGroup() throws {
    let group = Self.make("Group A")
    let others = (0..<3).map {
      Self.make("Flagged \($0)", line: Self.math, planned: Self.today9, flagged: true)
    }
    let children = (0..<2).map {
      Self.make("Child \($0)", parent: group.id, planned: Self.today9, flagged: true)
    }
    let (overview, fewer) = Self.screen(others + [group] + children)
    let all = TodayScreen(overview, showAllFlagged: true)
    let id = try #require(fewer.groupIDs.first)
    try #require(fewer.groupIDs.count == 1)
    try #require(all.groupIDs.isEmpty)
    let collapsed = CollapsedGroups(text: "").setting(
      id.storageKey, expanded: false, shown: [id.storageKey])
    for showAll in [true, false] {
      let kept = TodayScreen.keptGroupIDs(
        overview, shown: showAll ? all : fewer, showAllFlagged: showAll)
      #expect(collapsed.trimmed(to: Set(kept.map(\.storageKey))).contains(id.storageKey))
    }
  }

  /// Every header counts as before U-1, a group's own task and its estimate included; the group
  /// row shows only its children's sum (owner, 2026-11-30, PR #84 round 1).
  @Test func theHeadersCountAsWithoutGroups() throws {
    let (_, grouped) = Self.screen(Self.headerData(grouped: true))
    let (_, plain) = Self.screen(Self.headerData(grouped: false))
    try #require(grouped.groupIDs.count == 3 && plain.groupIDs.isEmpty)
    #expect(grouped.fromEarlierCount == plain.fromEarlierCount)
    #expect(grouped.fromEarlierCount == 3)
    #expect(grouped.lifeOpsCount == plain.lifeOpsCount)
    #expect(grouped.lifeOpsCount == 3)
    #expect(grouped.lifeOpsEstimateMinutes == plain.lifeOpsEstimateMinutes)
    #expect(grouped.lifeOpsEstimateMinutes == 50)
    #expect(grouped.totals == plain.totals)
    let groups = Self.groups(grouped.lifeOpsEntries)
    #expect(groups.map(\.estimateMinutes) == [25])
  }

  @Test func aLineSectionCountsAsWithoutGroups() throws {
    let (_, grouped) = Self.screen(Self.headerData(grouped: true))
    let (_, plain) = Self.screen(Self.headerData(grouped: false))
    let section = try #require(grouped.sections.first)
    let same = try #require(plain.sections.first)
    #expect(section.taskCount == same.taskCount)
    #expect(section.taskCount == 3)
    #expect(section.estimateMinutes == same.estimateMinutes)
    #expect(section.estimateMinutes == 65)
    #expect(Self.groups(section.entries).map(\.estimateMinutes) == [30])
  }
}
