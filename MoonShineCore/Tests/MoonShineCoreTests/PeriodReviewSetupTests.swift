import Foundation
import Testing

@testable import MoonShineCore

/// The quarterly review's setup and questions (R1b): the next quarter's tiers, its artifacts,
/// "Questions for this review" and when Today offers the review. Moscow time; invented data.
@Suite struct PeriodReviewSetupTests {
  let calendar = TestWorld.calendar
  let q3 = ReviewPeriod.quarter(year: 2026, quarter: 3)
  let q4 = ReviewPeriod.quarter(year: 2026, quarter: 4)
  let q1 = ReviewPeriod.quarter(year: 2027, quarter: 1)

  func day(_ m: Int, _ d: Int, _ y: Int = 2026) -> LocalDay { LocalDay(year: y, month: m, day: d)! }

  func quarterNote(_ world: inout TestWorld, _ period: ReviewPeriod) -> NoteRef {
    world.note(
      "Years/\(period.key)_focus.md", type: "quarter_focus", scale: .quarter,
      period: period.horizon(calendar))
  }

  @discardableResult
  func artifact(
    _ world: inout TestWorld, _ key: String, status: ArtifactStatus = .inProgress,
    priority: Bool = false, in note: NoteRef, carriedTo: String? = nil, serves: String? = nil
  ) -> Artifact {
    let artifact = Artifact(
      id: .generate(), refs: [], key: key, title: key, lineIDs: [], status: status,
      priority: priority, noteID: note.id, carriedTo: carriedTo, serves: serves)
    world.workspace.artifacts.append(artifact)
    return artifact
  }

  func entry(_ line: Line, _ day: LocalDay, source: TimeEntrySource = .excel) throws -> TimeEntry {
    try TimeEntry.validated(
      day: day, clock: nil, minutes: 30, subject: .line(line.id), source: source,
      sourceKey: source == .excel
        ? SourceKey.workbook(day: day, section: nil, group: nil, item: line.key.rawValue) : nil)
  }

  // MARK: The invite

  /// The previous quarter in the first 14 days, the current one in the last 21, nil between:
  /// the quarter's middle is the default one (U-13) and still has no invite.
  @Test func todayOffersTheReviewInTheFirstFourteenAndTheLastTwentyOneDays() {
    let all = ReviewPeriod.quarter(year: 2025, quarter: 1)...q1
    let cases: [(Date, ReviewPeriod?)] = [
      (TestWorld.date(2026, 10, 1), q3), (TestWorld.date(2026, 10, 14, 23, 59), q3),
      (TestWorld.date(2026, 10, 15, 0, 1), nil), (TestWorld.date(2026, 11, 15), nil),
      (TestWorld.date(2026, 12, 10, 23, 59), nil),
      (TestWorld.date(2026, 12, 11, 0, 1), q4), (TestWorld.date(2026, 12, 31), q4),
      (TestWorld.date(2027, 1, 1), q4),
    ]
    for (now, expected) in cases {
      #expect(ReviewPeriod.invite(now: now, calendar: calendar, bounds: all) == expected, "\(now)")
    }
  }

  /// Never a quarter the stepper would clamp away: a store known since 3 Oct, no Q3 note.
  @Test func theInviteStaysInsideTheReviewableQuarters() {
    var world = TestWorld()
    world.workspace.completedSince = TestWorld.date(2026, 10, 3)
    let now = TestWorld.date(2026, 10, 5)
    let overview = Overview(workspace: world.workspace, now: now)
    #expect(overview.reviewableQuarters == q4...q4)
    #expect(
      ReviewPeriod.invite(now: now, calendar: calendar, bounds: overview.reviewableQuarters)
        == nil)
  }

  // MARK: The setup

  /// Today's lines by tier in vault order, a paused foundation line paused on purpose; the
  /// next note's artifacts with what was carried in and the year artifact of the next year.
  @Test func theSetupGroupsTodaysLinesAndListsTheNextNote() {
    var world = TestWorld()
    let core = world.line("core", foundation: true, floor: 3)
    let violin = world.line("violin")
    let piano = world.line("piano", state: .maintenance)
    let rest = world.line("rest", state: .paused, foundation: true)
    let math = world.line("math")
    let reviewed = quarterNote(&world, q4)
    let next = quarterNote(&world, q1)
    let year = world.yearNote(2027)
    let exam = artifact(&world, "a27-01", in: year)
    artifact(&world, "programme", in: reviewed, carriedTo: "2027-Q1")
    artifact(&world, "etudes", in: reviewed, carriedTo: "2027-Q2")
    let carried = artifact(&world, "programme", in: next, serves: "a27-01")
    let etudes = artifact(&world, "etudes", in: next)
    let fresh = artifact(&world, "fresh", in: next, serves: "a27-99")

    let review = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 20))
      .review(of: q4)
    #expect(
      review.setup == [
        SetupTier(kind: .foundation, lines: [core]),
        SetupTier(kind: .active, lines: [violin, math]),
        SetupTier(kind: .maintenance, lines: [piano]),
        SetupTier(kind: .paused, lines: [rest]),
      ])
    #expect(
      review.nextArtifacts == [
        NextArtifact(artifact: carried, serves: exam, carriedFrom: "2026-Q4"),
        NextArtifact(artifact: etudes, serves: nil, carriedFrom: nil),
        NextArtifact(artifact: fresh, serves: nil, carriedFrom: nil),
      ])
  }

  /// Only the Active tier counts, and only above `max`; no rule, no row.
  @Test func theActiveRowShowsOnlyAboveMax() throws {
    var world = TestWorld()
    world.line("core", foundation: true)
    world.line("violin")
    world.line("math")
    world.line("rest", state: .paused)
    let overview = { Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 20)) }
    #expect(overview().review(of: q4).activeAbove == nil)
    world.workspace.activeLines = ActiveLines(min: 1, max: 2)
    #expect(overview().review(of: q4).activeAbove == nil)
    world.line("italian")
    let rule = try #require(ActiveLines(min: 1, max: 2))
    #expect(overview().review(of: q4).activeAbove == ActiveAbove(count: 3, rule: rule))
  }

  // MARK: Questions

  /// In order (a) to decide, (b) too many active, (c) year steps, (d) budgets, (e) no hours
  /// with (f) the line's next action; each with the note it is answered in.
  @Test func theQuestionsComeInOrderWithTheirNotes() throws {
    var world = TestWorld()
    let budget = world.note("Hours_budget.md")
    world.workspace.budgetNoteID = budget.id
    world.workspace.activeLines = ActiveLines(min: 1, max: 1)
    let italian = world.line("italian", budget: 2)
    let math = world.line("math", budget: 4)
    // A parent is not a next action; its first child is, before a later task.
    let parent = world.task("Grammar", line: .line(italian.id))
    let chapter = world.task("Chapter 3", line: .line(italian.id), parent: parent.id)
    world.task("Book a lesson", line: .line(italian.id))
    let reviewed = quarterNote(&world, q3)
    let next = quarterNote(&world, q4)
    let year = world.yearNote(2026)
    let open = artifact(&world, "open", in: reviewed)
    artifact(&world, "finished", status: .done, in: reviewed)
    let step = artifact(&world, "a26-01", priority: true, in: year)
    artifact(&world, "a26-02", status: .done, priority: true, in: year)
    artifact(&world, "a26-03", status: .dropped, priority: true, in: year)
    artifact(&world, "a26-04", priority: true, in: year)
    artifact(&world, "a26-05", in: year)
    artifact(&world, "served", in: next, serves: "a26-04")
    let logged = LoggedTime(entries: [try entry(math, day(6, 30)), try entry(math, day(8, 3))])

    let review = Overview(
      workspace: world.workspace, now: TestWorld.date(2026, 10, 2), logged: logged
    ).review(of: q3)
    let rule = try #require(ActiveLines(min: 1, max: 1))
    #expect(
      review.questions == [
        ReviewQuestion(kind: .decide(open), note: reviewed.id, nextAction: nil),
        ReviewQuestion(
          kind: .tooManyActive(ActiveAbove(count: 2, rule: rule)), note: budget.id,
          nextAction: nil),
        ReviewQuestion(kind: .yearStep(step, next: q4), note: year.id, nextAction: nil),
        ReviewQuestion(kind: .budgets(next: q4), note: budget.id, nextAction: nil),
        ReviewQuestion(kind: .noHours(italian), note: budget.id, nextAction: chapter),
      ])
  }

  /// (c) reads the year note of the next quarter's year: Q4's review asks of 2027's note, and
  /// nothing without one.
  @Test func yearStepsComeFromTheNextQuartersYear() {
    var world = TestWorld()
    let reviewed = quarterNote(&world, q4)
    artifact(&world, "done", status: .done, in: reviewed)
    let this = world.yearNote(2026)
    artifact(&world, "a26-01", priority: true, in: this)
    let overview = { Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 20)) }
    #expect(overview().review(of: q4).questions.isEmpty)
    let next = world.yearNote(2027)
    let step = artifact(&world, "a27-01", priority: true, in: next)
    #expect(
      overview().review(of: q4).questions == [
        ReviewQuestion(kind: .yearStep(step, next: q1), note: next.id, nextAction: nil)
      ])
  }

  /// (e) only when the data days start on the quarter's first day (owner, 2026-12-14, R1b
  /// decisions 1 (b)); hours from the ledger, any source; never a paused line or one without
  /// a budget; a line without a next action has no link.
  @Test func noHoursOnlyWhenTheDataCoversTheWholeQuarter() throws {
    var world = TestWorld()
    let italian = world.line("italian", budget: 2)
    let math = world.line("math", budget: 4)
    world.line("rest", state: .paused, budget: 1)
    world.line("piano")
    let japanese = world.line("japanese", budget: 1)
    let now = TestWorld.date(2026, 10, 2)
    let review = { (entries: [TimeEntry]) in
      Overview(workspace: world.workspace, now: now, logged: LoggedTime(entries: entries))
        .review(of: self.q3).questions.map(\.kind)
    }
    // No data at all, and data from 28 Sep only: no rows.
    #expect(review([]) == [])
    #expect(review([try entry(math, day(9, 28))]) == [])
    // Data from before the quarter: every budgeted line without Q3 hours, paused left out.
    let whole = [try entry(math, day(6, 30)), try entry(math, day(9, 28))]
    #expect(review(whole) == [.noHours(italian), .noHours(japanese)])
    // A native entry counts as hours, as the ledger shows it.
    let native = try entry(italian, day(8, 12), source: .dictation)
    #expect(review(whole + [native]) == [.noHours(japanese)])
    // The data days start at the workbook's first day (§ 2): a native entry before the
    // quarter does not make a workbook from 28 Sep cover it (PR #103 round 1).
    let early = try entry(italian, day(6, 30), source: .dictation)
    #expect(review([early, try entry(math, day(9, 28))]) == [])
  }

  /// The rule's two edges (PR #103 round 1): a workbook from exactly the quarter's first day
  /// covers it; a quarter that starts before the days the app reads asks nothing, whatever the
  /// ledger holds.
  @Test func noHoursAtTheEdgesOfTheDataDays() throws {
    var world = TestWorld()
    world.line("italian", budget: 2)
    let math = world.line("math", budget: 4)
    let logged = LoggedTime(entries: [try entry(math, day(7, 1)), try entry(math, day(8, 3))])
    let onTime = Overview(
      workspace: world.workspace, now: TestWorld.date(2026, 10, 2), logged: logged)
    #expect(onTime.review(of: q3).questions.count == 1)
    // On 2 Jan 2028 the app reads from 1 Jan 2027 (365 days back, but no later than 1 January of
    // last year: R1-Y C1), after 1 Jul 2026.
    let late = Overview(
      workspace: world.workspace, now: TestWorld.date(2028, 1, 2), logged: logged)
    #expect(late.review(of: q3).questions.isEmpty)
  }

  /// A row whose note is not known keeps its place with no link; (d) needs the budget note.
  @Test func anUnknownBudgetNoteKeepsTheRowWithoutALink() throws {
    var world = TestWorld()
    world.workspace.activeLines = ActiveLines(min: 1, max: 1)
    world.line("violin")
    world.line("math")
    let review = Overview(workspace: world.workspace, now: TestWorld.date(2026, 10, 2))
      .review(of: q3)
    #expect(review.questions.map(\.note) == [nil])
    #expect(review.questions.map(\.kind).count == 1)
  }
}
