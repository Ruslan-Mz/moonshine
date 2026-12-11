import Foundation
import Testing

@testable import MoonShineCore

/// Line detail's Ahead (U-5, `design/screens/line-detail.md` § Ahead), on invented data.
@Suite struct AheadTests {
  typealias W = TestWorld
  /// Wednesday of ISO week 40, noon.
  static let now = W.date(2026, 9, 30)

  /// Noon `days` calendar days from today (negative: before).
  static func day(_ days: Int, hour: Int = 12) -> Date {
    let start = W.calendar.startOfDay(for: now)
    let date = W.calendar.date(byAdding: .day, value: days, to: start)!
    return W.calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date)!
  }

  struct Fixture {
    var world = W()
    let violin: LineAssignment
    let cello: LineAssignment
    let milestone: TagID
    let deadline: TagID

    init() {
      violin = .line(world.line("violin").id)
      cello = .line(world.line("cello").id)
      milestone = world.tag("milestone").id
      deadline = world.tag("deadline").id
    }

    func ahead(
      _ line: LineAssignment? = nil, deadlineRule: DeadlineRule = .allDueDates,
      milestoneRule: MilestoneRule = .english
    ) throws -> LineAhead {
      guard case .line(let id) = line ?? violin else { throw CancellationError() }
      let overview = Overview(
        workspace: world.workspace, now: AheadTests.now, deadlineRule: deadlineRule,
        milestoneRule: milestoneRule)
      return try #require(overview.lineDetail(id)).ahead
    }
  }

  static let tagged = DeadlineRule(mode: .dueDateAndTag, tag: "", fallback: "deadline")

  // MARK: Milestones

  @Test func aTaggedGroupIsAMilestoneWithItsDatedStepsInDateOrder() throws {
    var f = Fixture()
    let recital = f.world.task(
      "Recital", line: f.violin, due: Self.day(20), tags: [f.milestone])
    f.world.task("Hall", line: f.violin, parent: recital.id, due: Self.day(9))
    f.world.task("Program", line: f.violin, parent: recital.id, due: Self.day(3))
    f.world.task("Undated", line: f.violin, parent: recital.id)
    f.world.task(
      "Posters", line: f.violin, parent: recital.id, due: Self.day(-2), completed: Self.day(-3))
    let ahead = try f.ahead()
    let milestone = try #require(ahead.milestones.first)
    #expect(ahead.milestones.count == 1)
    #expect(milestone.source == .task(recital.id))
    #expect(milestone.title == "Recital")
    #expect(milestone.due == Self.day(20))
    #expect(milestone.daysLeft == 20)
    #expect(milestone.steps.map(\.task.title) == ["Posters", "Program", "Hall"])
    #expect(milestone.steps.map(\.isDone) == [true, false, false])
    #expect(milestone.done == 1)
    #expect(milestone.total == 3)
    #expect(ahead.nearest == milestone)
  }

  /// Nothing is guessed: a dated group without the tag is an ordinary task.
  @Test func anUntaggedDatedGroupIsNoMilestoneButMayBeANextTask() throws {
    var f = Fixture()
    let group = f.world.task("Concert", line: f.violin, due: Self.day(5))
    f.world.task("Tune", line: f.violin, parent: group.id, due: Self.day(4))
    let ahead = try f.ahead()
    #expect(ahead.milestones.isEmpty)
    #expect(ahead.nearest == nil)
    #expect(ahead.next.map(\.task.title) == ["Tune", "Concert"])
  }

  /// A tag on the project makes the project the milestone; its tasks are its steps.
  @Test func aTaggedDatedProjectIsTheMilestoneNotItsTasks() throws {
    var f = Fixture()
    let exam = f.world.project("Exam", line: f.violin, tags: [f.milestone], due: Self.day(30))
    f.world.task("Scales", line: f.violin, project: exam.id, due: Self.day(10))
    f.world.task("Etude", line: f.violin, project: exam.id, inheritedDue: Self.day(30))
    let ahead = try f.ahead()
    #expect(ahead.milestones.map(\.source) == [.project(exam.id)])
    #expect(ahead.milestones.first?.title == "Exam")
    #expect(ahead.milestones.first?.steps.map(\.task.title) == ["Scales"])
    // The inherited due date is no own date: `Etude` is no step and no next task.
    #expect(ahead.next.isEmpty)
  }

  @Test func aTagOnTheParentOrProjectDoesNotMakeAChildAMilestone() throws {
    var f = Fixture()
    let project = f.world.project("Etudes", line: f.violin, tags: [f.milestone])
    f.world.task("Etude 1", line: f.violin, project: project.id, due: Self.day(2))
    let ahead = try f.ahead()
    // An undated project is no milestone, and its tasks stay ordinary.
    #expect(ahead.milestones.isEmpty)
    #expect(ahead.next.map(\.task.title) == ["Etude 1"])
  }

  @Test func aMilestoneNeedsItsOwnDueDate() throws {
    var f = Fixture()
    let project = f.world.project("Season", line: f.violin, due: Self.day(40))
    f.world.task(
      "Inherits", line: f.violin, project: project.id, inheritedDue: Self.day(40),
      tags: [f.milestone])
    #expect(try f.ahead().milestones.isEmpty)
  }

  /// Critic finding 10: the matcher trims the ends and ignores case.
  @Test func theTagIsMatchedTrimmedAndCaseIgnored() throws {
    var f = Fixture()
    let odd = f.world.tag("  MileStone ").id
    f.world.task("Odd", line: f.violin, due: Self.day(3), tags: [odd])
    #expect(try f.ahead().milestones.map(\.title) == ["Odd"])
    let russian = MilestoneRule(tag: "", fallback: "веха")
    #expect(try f.ahead(milestoneRule: russian).milestones.isEmpty)
    let veha = f.world.tag("Веха").id
    f.world.task("Release", line: f.violin, due: Self.day(4), tags: [veha])
    #expect(try f.ahead(milestoneRule: russian).milestones.map(\.title) == ["Release"])
  }

  @Test func doneAndDroppedMilestonesAreHidden() throws {
    var f = Fixture()
    f.world.task(
      "Done", line: f.violin, due: Self.day(3), completed: Self.day(-1), tags: [f.milestone])
    f.world.task(
      "Dropped", line: f.violin, status: .dropped, due: Self.day(3), tags: [f.milestone])
    f.world.project(
      "Finished", line: f.violin, tags: [f.milestone], status: .done, due: Self.day(3))
    f.world.project(
      "Abandoned", line: f.violin, tags: [f.milestone], status: .dropped, due: Self.day(3))
    f.world.project(
      "Waiting", line: f.violin, tags: [f.milestone], status: .onHold, due: Self.day(3))
    f.world.task("Blocked", line: f.violin, status: .blocked, due: Self.day(3), tags: [f.milestone])
    #expect(try f.ahead().milestones.map(\.title) == ["Waiting", "Blocked"])
  }

  @Test func onlyTheLinesOwnMilestonesAndSteps() throws {
    var f = Fixture()
    let recital = f.world.task("Recital", line: f.violin, due: Self.day(8), tags: [f.milestone])
    f.world.task("Cello part", line: f.cello, parent: recital.id, due: Self.day(4))
    f.world.task("Violin part", line: f.violin, parent: recital.id, due: Self.day(5))
    f.world.task("Cello gig", line: f.cello, due: Self.day(6), tags: [f.milestone])
    // PR #94 round 1: a project milestone of another line, nearer than Recital.
    f.world.project("Cello exam", line: f.cello, tags: [f.milestone], due: Self.day(2))
    let ahead = try f.ahead()
    #expect(ahead.milestones.map(\.title) == ["Recital"])
    #expect(ahead.nearest?.title == "Recital")
    #expect(ahead.milestones.first?.steps.map(\.task.title) == ["Violin part"])
    #expect(try f.ahead(f.cello).milestones.map(\.title) == ["Cello exam", "Cello gig"])
  }

  /// PR #94 round 1: a damaged store whose parent chain loops or breaks still has an Ahead.
  @Test func aCyclicOrBrokenParentChainEnds() throws {
    var f = Fixture()
    // A's parent is B, B's parent is A; C's parent is not in the workspace.
    let a = TaskItemID.generate()
    let b = TaskItemID.generate()
    for (id, parent, title, days) in [(a, b, "A", 1), (b, a, "B", 2)] {
      f.world.workspace.tasks.append(
        TaskItem(
          id: id, refs: [], title: title, projectID: nil, parentTaskID: parent, tagIDs: [],
          status: .available, flagged: false, plannedAt: nil, deferUntil: nil,
          dueAt: Self.day(days), effectivePlannedAt: nil, effectiveDeferUntil: nil,
          effectiveDueAt: Self.day(days), estimateMinutes: nil, completedAt: nil,
          modifiedAt: nil, occurrenceOf: nil, line: f.violin))
    }
    f.world.task("C", line: f.violin, parent: .generate(), due: Self.day(3))
    let ahead = try f.ahead()
    #expect(ahead.milestones.isEmpty)
    #expect(ahead.next.map(\.task.title) == ["A", "B", "C"])
  }

  /// Critic finding 7: an open nested milestone is its own and not a step; a done one is an
  /// ordinary step; a project's steps leave out what sits under an open milestone group.
  @Test func nestedMilestonesStopTheWalk() throws {
    var f = Fixture()
    let tour = f.world.project("Tour", line: f.violin, tags: [f.milestone], due: Self.day(50))
    let leg = f.world.task(
      "First leg", line: f.violin, project: tour.id, due: Self.day(20), tags: [f.milestone])
    f.world.task("Visa", line: f.violin, project: tour.id, parent: leg.id, due: Self.day(10))
    let deeper = f.world.task("Packing", line: f.violin, project: tour.id, parent: leg.id)
    f.world.task("Cases", line: f.violin, project: tour.id, parent: deeper.id, due: Self.day(15))
    let rehearsal = f.world.task(
      "Rehearsal", line: f.violin, project: tour.id, due: Self.day(-5), completed: Self.day(-5),
      tags: [f.milestone])
    f.world.task(
      "Parts", line: f.violin, project: tour.id, parent: rehearsal.id, due: Self.day(-6),
      completed: Self.day(-6))
    f.world.task("Tickets", line: f.violin, project: tour.id, due: Self.day(25))
    let ahead = try f.ahead()
    #expect(ahead.milestones.map(\.title) == ["First leg", "Tour"])
    try #require(ahead.milestones.count == 2)
    #expect(ahead.milestones[0].steps.map(\.task.title) == ["Visa", "Cases"])
    // The done nested milestone and its done child are ordinary steps of the project.
    #expect(ahead.milestones[1].steps.map(\.task.title) == ["Parts", "Rehearsal", "Tickets"])
    #expect(ahead.milestones[1].done == 2)
  }

  @Test func occurrencesAndDroppedTasksAreNoSteps() throws {
    var f = Fixture()
    let recital = f.world.task("Recital", line: f.violin, due: Self.day(8), tags: [f.milestone])
    let live = f.world.task(
      "Run-through", line: f.violin, parent: recital.id, due: Self.day(2), repeats: true)
    f.world.task(
      "Run-through", line: f.violin, parent: recital.id, due: Self.day(-5),
      completed: Self.day(-5), occurrenceOf: live.id, repeats: true)
    f.world.task(
      "Dropped", line: f.violin, parent: recital.id, status: .dropped, due: Self.day(3))
    let steps = try #require(try f.ahead().milestones.first).steps
    #expect(steps.map(\.task.id) == [live.id])
  }

  // MARK: The window

  @Test func theWindowIsTodayAndTheNext56Days() throws {
    var f = Fixture()
    f.world.task("Inside", line: f.violin, due: Self.day(56, hour: 23), tags: [f.milestone])
    f.world.task("Outside", line: f.violin, due: Self.day(57, hour: 0), tags: [f.milestone])
    let ahead = try f.ahead()
    #expect(ahead.milestones.map(\.title) == ["Inside"])
    #expect(ahead.milestones.first?.daysLeft == 56)
  }

  /// Owner, 2026-12-10, answer 1: a far milestone shows with all its steps when an open step
  /// falls inside the window.
  @Test func aFarMilestoneShowsWhenAnOpenStepIsInside() throws {
    var f = Fixture()
    let far = f.world.task("Premiere", line: f.violin, due: Self.day(70), tags: [f.milestone])
    f.world.task("Book hall", line: f.violin, parent: far.id, due: Self.day(5))
    f.world.task("Rehearse", line: f.violin, parent: far.id, due: Self.day(65))
    let farther = f.world.task(
      "Album", line: f.violin, due: Self.day(90), tags: [f.milestone])
    f.world.task(
      "Demo", line: f.violin, parent: farther.id, due: Self.day(4), completed: Self.day(-1))
    f.world.task("Master", line: f.violin, parent: farther.id, due: Self.day(80))
    let ahead = try f.ahead()
    #expect(ahead.milestones.map(\.title) == ["Premiere"])
    #expect(ahead.milestones.first?.daysLeft == 70)
    #expect(ahead.milestones.first?.steps.map(\.task.title) == ["Book hall", "Rehearse"])
    // A step of a milestone is never a next task, even when its milestone is hidden.
    #expect(ahead.next.isEmpty)
  }

  /// PR #94 round 1: only a step inside the window brings a far milestone in; a past-due open
  /// step does not (the spec's "when past due" is the milestone's own day).
  @Test func aPastDueStepDoesNotBringAFarMilestoneIn() throws {
    var f = Fixture()
    let far = f.world.task("Premiere", line: f.violin, due: Self.day(200), tags: [f.milestone])
    f.world.task("Book hall", line: f.violin, parent: far.id, due: Self.day(-30))
    let ahead = try f.ahead()
    #expect(ahead.milestones.isEmpty)
    // The header still names it (PR #94 round 1, decision 3).
    #expect(ahead.nearest?.title == "Premiere")
  }

  /// PR #94 round 1, decision 3: the header names the line's first open milestone whatever
  /// its distance; Ahead keeps its 8 weeks.
  @Test func theHeaderNamesAFarMilestoneThatAheadLeavesOut() throws {
    var f = Fixture()
    f.world.project("Exam", line: f.violin, tags: [f.milestone], due: Self.day(90))
    f.world.task("Audition", line: f.violin, due: Self.day(120), tags: [f.milestone])
    f.world.task("Ordinary", line: f.violin, due: Self.day(3))
    let ahead = try f.ahead()
    #expect(ahead.milestones.isEmpty)
    #expect(ahead.nearest?.title == "Exam")
    #expect(ahead.nearest?.daysLeft == 90)
    #expect(ahead.next.map(\.task.title) == ["Ordinary"])
    #expect(try f.ahead(f.cello).nearest == nil)
  }

  /// Owner, 2026-12-10, answer 4: a past-due milestone stays and is the header's when first.
  @Test func aPastDueMilestoneStaysAndLeadsTheHeader() throws {
    var f = Fixture()
    f.world.task("Release", line: f.violin, due: Self.day(-40), tags: [f.milestone])
    f.world.task("Launch", line: f.violin, due: Self.day(3), tags: [f.milestone])
    let ahead = try f.ahead()
    #expect(ahead.milestones.map(\.title) == ["Release", "Launch"])
    #expect(ahead.milestones.first?.daysLeft == -40)
    #expect(ahead.nearest?.title == "Release")
  }

  @Test func tiesPutProjectsFirstThenSourceOrder() throws {
    var f = Fixture()
    f.world.task("Task B", line: f.violin, due: Self.day(3), tags: [f.milestone])
    f.world.task("Task A", line: f.violin, due: Self.day(3, hour: 8), tags: [f.milestone])
    f.world.project("Project", line: f.violin, tags: [f.milestone], due: Self.day(3, hour: 8))
    let ahead = try f.ahead()
    #expect(ahead.milestones.map(\.title) == ["Project", "Task A", "Task B"])
  }

  /// Ahead shows for a paused line too, with the same words (owner, 2026-12-10, answer 7).
  @Test func aPausedLineHasItsAhead() throws {
    var world = W()
    let paused = world.line("calligraphy", state: .paused)
    let milestone = world.tag("milestone").id
    world.task("Exhibit", line: .line(paused.id), due: Self.day(10), tags: [milestone])
    let detail = Overview(workspace: world.workspace, now: Self.now).lineDetail(paused.id)
    #expect(detail?.ahead.milestones.map(\.title) == ["Exhibit"])
  }

  // MARK: Hard dates

  /// Critic finding 5: amber 6 days before the due day, not 7; on the day and after it while
  /// open (owner, 2026-12-10, answer 3).
  @Test func aHardDateIsAmberFromSixDaysBeforeItsDay() throws {
    for days in [-3, -1, 0, 1, 6, 7, 20] {
      var f = Fixture()
      f.world.task("Due", line: f.violin, due: Self.day(days, hour: 23), tags: [f.milestone])
      let milestone = try #require(try f.ahead().milestones.first)
      #expect(milestone.daysLeft == days)
      #expect(milestone.isUrgent == (days <= 6), "\(days) days")
    }
  }

  /// The active deadline rule decides: all due dates, or only a tagged milestone.
  @Test func theDeadlineRuleDecidesWhichMilestonesTurnAmber() throws {
    var f = Fixture()
    f.world.task("Plain", line: f.violin, due: Self.day(2), tags: [f.milestone])
    f.world.task("Hard", line: f.violin, due: Self.day(3), tags: [f.milestone, f.deadline])
    f.world.project("Plain project", line: f.violin, tags: [f.milestone], due: Self.day(4))
    f.world.project(
      "Hard project", line: f.violin, tags: [f.milestone, f.deadline], due: Self.day(5))
    let all = try f.ahead().milestones
    #expect(all.map(\.isUrgent) == [true, true, true, true])
    let tagged = try f.ahead(deadlineRule: Self.tagged).milestones
    #expect(tagged.map(\.title) == ["Plain", "Hard", "Plain project", "Hard project"])
    #expect(tagged.map(\.isUrgent) == [false, true, false, true])
  }

  // MARK: Next

  @Test func nextHoldsThreeNearestDatedTasksOutsideEveryMilestone() throws {
    var f = Fixture()
    let recital = f.world.task("Recital", line: f.violin, due: Self.day(8), tags: [f.milestone])
    f.world.task("Step", line: f.violin, parent: recital.id, due: Self.day(1))
    let exam = f.world.project("Exam", line: f.violin, tags: [f.milestone], due: Self.day(200))
    f.world.task("Exam task", line: f.violin, project: exam.id, planned: Self.day(1))
    f.world.task("Fourth", line: f.violin, due: Self.day(9))
    f.world.task("Second", line: f.violin, planned: Self.day(2))
    f.world.task("First", line: f.violin, due: Self.day(0, hour: 18))
    f.world.task("Third", line: f.violin, planned: Self.day(5), due: Self.day(7))
    f.world.task("Undated", line: f.violin)
    f.world.task("Cello", line: f.cello, due: Self.day(1))
    let next = try f.ahead().next
    #expect(next.map(\.task.title) == ["First", "Second", "Third"])
    #expect(next.map(\.kind) == [.due, .planned, .planned])
    #expect(next.map(\.date) == [Self.day(0, hour: 18), Self.day(2), Self.day(5)])
  }

  /// Critic finding 6: the earliest own date on or after today's start; an earlier date alone
  /// is From earlier's on Today.
  @Test func aNextTasksDateIsItsEarliestOwnDateFromToday() throws {
    var f = Fixture()
    f.world.task(
      "Blocked", line: f.violin, status: .blocked, planned: Self.day(-1), due: Self.day(5))
    f.world.task("Past", line: f.violin, planned: Self.day(-2))
    f.world.task("Tonight", line: f.violin, planned: Self.day(0, hour: 0))
    f.world.task("Too far", line: f.violin, due: Self.day(57, hour: 0))
    f.world.task("Edge", line: f.violin, due: Self.day(56, hour: 23))
    let next = try f.ahead().next
    #expect(next.map(\.task.title) == ["Tonight", "Blocked", "Edge"])
    try #require(next.count == 3)
    #expect(next[1].kind == .due)
    #expect(next[1].date == Self.day(5))
  }

  /// Owner, 2026-12-10, answer 2: a repeating task is never a next task.
  @Test func repeatingAndDoneTasksAreNeverNext() throws {
    var f = Fixture()
    f.world.task("Daily scales", line: f.violin, planned: Self.day(1), repeats: true)
    f.world.task("Done", line: f.violin, due: Self.day(1), completed: Self.day(0, hour: 9))
    f.world.task("Dropped", line: f.violin, status: .dropped, due: Self.day(1))
    f.world.task("Ordinary", line: f.violin, due: Self.day(2))
    #expect(try f.ahead().next.map(\.task.title) == ["Ordinary"])
  }

  /// PR #94 round 1, decision 1: a child of a repeating action group repeats with it, at any
  /// depth; a child of a group that does not repeat is an ordinary next task.
  @Test func aChildOfARepeatingGroupIsNeverNext() throws {
    var f = Fixture()
    let weekly = f.world.task("Weekly review", line: f.violin, repeats: true)
    f.world.task("Inbox", line: f.violin, parent: weekly.id, planned: Self.day(1))
    let inner = f.world.task("Files", line: f.violin, parent: weekly.id)
    f.world.task("Desktop", line: f.violin, parent: inner.id, planned: Self.day(2))
    let group = f.world.task("Concert", line: f.violin)
    f.world.task("Tune", line: f.violin, parent: group.id, due: Self.day(4))
    #expect(try f.ahead().next.map(\.task.title) == ["Tune"])
  }

  /// PR #94 round 1: a near top-level milestone is a milestone, never also a next task.
  @Test func aMilestoneIsNeverNext() throws {
    var f = Fixture()
    f.world.task("Recital", line: f.violin, due: Self.day(2), tags: [f.milestone])
    f.world.task("Ordinary", line: f.violin, due: Self.day(3))
    let ahead = try f.ahead()
    #expect(ahead.milestones.map(\.title) == ["Recital"])
    #expect(ahead.next.map(\.task.title) == ["Ordinary"])
  }

  @Test func aLineWithNothingDatedHasAnEmptyAhead() throws {
    var f = Fixture()
    f.world.task("Undated", line: f.violin)
    #expect(try f.ahead() == LineAhead.none)
  }
}
