import Foundation
import Testing

@testable import MoonShineCore

/// The quarterly review (R1): the reviewed quarter, its weeks and default, and what happened to
/// each artifact of its note, with one plain fact. Moscow time; invented data.
@Suite struct PeriodReviewTests {
  let calendar = TestWorld.calendar
  let q3 = ReviewPeriod.quarter(year: 2026, quarter: 3)
  let q4 = ReviewPeriod.quarter(year: 2026, quarter: 4)

  func day(_ m: Int, _ d: Int, _ y: Int = 2026) -> LocalDay { LocalDay(year: y, month: m, day: d)! }

  // MARK: The period

  @Test func aQuarterHasAKeyNeighboursAndBounds() throws {
    #expect(q3.key == "2026-Q3")
    #expect(ReviewPeriod.year(2026).key == "2026")
    #expect(q4.next == .quarter(year: 2027, quarter: 1))
    #expect(ReviewPeriod.quarter(year: 2027, quarter: 1).previous == q4)
    #expect(ReviewPeriod(key: "2026-Q4") == q4)
    #expect(ReviewPeriod(key: "2027") == .year(2027))
    #expect(ReviewPeriod(key: "2026-Q5") == nil)
    #expect(ReviewPeriod(key: "2026-q4") == nil)
    #expect(q3 < q4)
    let horizon = try #require(q3.horizon(calendar))
    #expect(horizon.start == calendar.date(from: DateComponents(year: 2026, month: 7, day: 1)))
    #expect(horizon.end == calendar.date(from: DateComponents(year: 2026, month: 10, day: 1)))
  }

  /// Every ISO week meeting the quarter, a boundary week counting only its days inside it.
  @Test func q3And2026sQ4HaveFourteenWeeksWithPartialEnds() {
    let q3Weeks = q3.weeks(calendar)
    #expect(q3Weeks.count == 14)
    #expect(q3Weeks.first == ReviewWeek(week: ISOWeek(year: 2026, week: 27), days: 5))
    #expect(q3Weeks.last == ReviewWeek(week: ISOWeek(year: 2026, week: 40), days: 3))
    #expect(q3Weeks.map(\.days).reduce(0, +) == 92)

    // 2026 has 53 ISO weeks: Q4 runs W40 (from Thu 1 Oct) to W53 (to Thu 31 Dec).
    let q4Weeks = q4.weeks(calendar)
    #expect(q4Weeks.count == 14)
    #expect(q4Weeks.first == ReviewWeek(week: ISOWeek(year: 2026, week: 40), days: 4))
    #expect(q4Weeks.last == ReviewWeek(week: ISOWeek(year: 2026, week: 53), days: 4))
    #expect(q4Weeks.filter(\.isPartial).count == 2)
  }

  /// The previous quarter in the running one's first 14 days, else the running one (owner,
  /// 2026-12-26, U-13; replaces "the running one only in its last 21 days" of 2026-12-13): 14
  /// Oct still reviews Q3, 15 Oct is Q4's, and so is its middle.
  @Test func theDefaultQuarterTurnsFourteenDaysAfterTheStart() {
    let cases: [(Date, ReviewPeriod)] = [
      (TestWorld.date(2026, 10, 1, 0, 1), q3), (TestWorld.date(2026, 10, 1, 16, 20), q3),
      (TestWorld.date(2026, 10, 14, 23, 59), q3), (TestWorld.date(2026, 10, 15, 0, 1), q4),
      (TestWorld.date(2026, 11, 15), q4), (TestWorld.date(2026, 12, 10, 23, 59), q4),
      (TestWorld.date(2026, 12, 11, 0, 1), q4), (TestWorld.date(2026, 12, 31, 23, 59), q4),
      (TestWorld.date(2027, 1, 5), q4),
    ]
    for (now, expected) in cases {
      #expect(ReviewPeriod.defaultQuarter(now: now, calendar: calendar) == expected, "\(now)")
    }
  }

  // MARK: The notes

  func quarterNote(
    _ world: inout TestWorld, _ period: ReviewPeriod, path: String? = nil
  ) -> NoteRef {
    world.note(
      path ?? "Years/\(period.key)_focus.md", type: "quarter_focus", scale: .quarter,
      period: period.horizon(calendar))
  }

  @discardableResult
  func artifact(
    _ world: inout TestWorld, _ key: String, title: String? = nil, line: Line? = nil,
    status: ArtifactStatus = .inProgress, in note: NoteRef, done: LocalDay? = nil,
    carriedTo: String? = nil, serves: String? = nil
  ) -> Artifact {
    let artifact = Artifact(
      id: .generate(), refs: [], key: key, title: title ?? key,
      lineIDs: line.map { [$0.id] } ?? [], status: status, priority: false, noteID: note.id,
      done: done, carriedTo: carriedTo, serves: serves)
    world.workspace.artifacts.append(artifact)
    return artifact
  }

  /// One rule for every lookup: the first note by path of the period's type whose period is
  /// the reviewed one; a conflict copy that sorts first is the one the reader read.
  @Test func theNoteIsTheFirstByPathOfThePeriodsTypeAndScale() {
    var world = TestWorld()
    let original = quarterNote(&world, q3, path: "Years/Q3_2026_focus.md")
    let copy = quarterNote(&world, q3, path: "Years/Q3_2026_focus (conflict).md")
    world.note(
      "Years/Month.md", type: "quarter_focus", scale: .month,
      period: Horizon.containing(TestWorld.date(2026, 8, 1), scale: .month, calendar: calendar))
    let overview = Overview(workspace: world.workspace, now: TestWorld.date(2026, 10, 2))
    #expect(overview.note(for: q3)?.id == copy.id)
    #expect(overview.note(for: q3)?.id != original.id)
    #expect(overview.note(for: q4) == nil)
    let year = world.yearNote(2026)
    #expect(Overview(workspace: world.workspace, now: .now).note(for: .year(2026))?.id == year.id)
  }

  // MARK: Outcomes

  @Test func theOutcomeFollowsTheNoteAndEachHasOneFact() throws {
    var world = TestWorld()
    let violin = world.line("violin")
    let reviewed = quarterNote(&world, q3)
    let next = quarterNote(&world, q4)
    let year = world.yearNote(2026)
    let recital = artifact(&world, "a26-05", title: "Spring recital", in: year)
    artifact(
      &world, "allemande", line: violin, status: .done, in: reviewed, done: day(9, 18),
      carriedTo: "2026-Q4", serves: "a26-05")
    artifact(&world, "doneNoDay", status: .done, in: reviewed)
    artifact(&world, "renamed", title: "Programme", in: reviewed, carriedTo: "2026-Q4")
    artifact(&world, "same", title: "Same", in: reviewed, carriedTo: "2026-Q4")
    artifact(&world, "missing", in: reviewed, carriedTo: "2026-Q4")
    artifact(&world, "far", in: reviewed, carriedTo: "2027-Q1")
    artifact(&world, "dropped", status: .dropped, in: reviewed)
    artifact(&world, "open", in: reviewed, serves: "a26-99")
    artifact(&world, "renamed", title: "Programme, final", in: next)
    artifact(&world, "same", title: "Same", in: next)

    let review = Overview(workspace: world.workspace, now: TestWorld.date(2026, 10, 2))
      .review(of: q3)
    #expect(review.note?.id == reviewed.id)
    #expect(review.nextNote?.id == next.id)
    let byKey = Dictionary(uniqueKeysWithValues: review.outcomes.map { ($0.artifact.key, $0) })
    #expect(
      review.outcomes.map(\.artifact.key) == [
        "allemande", "doneNoDay", "renamed", "same", "missing", "far", "dropped", "open",
      ])
    // Done wins over a carry; its fact is its day; the year artifact it serves, by key.
    #expect(byKey["allemande"]?.outcome == .done)
    #expect(byKey["allemande"]?.evidence == .doneOn(day(9, 18)))
    #expect(byKey["allemande"]?.serves == recital)
    #expect(byKey["allemande"]?.line == violin)
    #expect(byKey["doneNoDay"]?.evidence == nil)
    #expect(byKey["renamed"]?.outcome == .carried(to: "2026-Q4"))
    #expect(
      byKey["renamed"]?.evidence == .continuesAs(title: "Programme, final", period: "2026-Q4"))
    #expect(byKey["same"]?.evidence == .inNote(period: "2026-Q4"))
    #expect(byKey["missing"]?.evidence == .notInNote(period: "2026-Q4"))
    // The carry's own period, not the next quarter's.
    #expect(byKey["far"]?.evidence == .noNote(period: "2027-Q1"))
    #expect(byKey["dropped"]?.outcome == .dropped)
    #expect(byKey["dropped"]?.evidence == nil)
    #expect(byKey["open"]?.outcome == .toDecide)
    #expect(byKey["open"]?.serves == nil)
  }

  /// An unfinished item says "to decide" in its running quarter's last 21 days (Q10 of
  /// 2026-12-13, since U-16 only once the quarter is in review; under way it is in focus).
  @Test func anUnfinishedItemOfTheRunningQuarterIsToDecide() {
    var world = TestWorld()
    let note = quarterNote(&world, q4)
    artifact(&world, "open", in: note)
    let review = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 20))
      .review(of: q4)
    #expect(review.outcomes.map(\.outcome) == [.toDecide])
  }

  /// To decide: the line's last activity on or before the quarter's end, never a later one; a
  /// paused line is paused now (the store does not know since when).
  @Test func toDecideTellsTheLinesLastActivityUpToTheQuartersEnd() {
    var world = TestWorld()
    let italian = world.line("italian")
    let math = world.line("math")
    let calligraphy = world.line("calligraphy", state: .paused)
    let japanese = world.line("japanese")
    let note = quarterNote(&world, q3)
    world.task("Lesson", line: .line(italian.id), completed: TestWorld.date(2026, 9, 2))
    world.task("December", line: .line(italian.id), completed: TestWorld.date(2026, 12, 10))
    world.task("Proof", line: .line(math.id), completed: TestWorld.date(2026, 9, 21))
    artifact(&world, "exam", line: italian, in: note)
    artifact(&world, "algebra", line: math, in: note)
    artifact(&world, "strokes", line: calligraphy, in: note)
    artifact(&world, "kana", line: japanese, in: note)
    artifact(&world, "none", in: note)
    let review = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 28))
      .review(of: q3)
    let evidence = review.outcomes.map(\.evidence)
    #expect(
      evidence == [.quietSince(day(9, 2)), .lastActivity(day(9, 21)), .paused, nil, nil])
  }

  /// Logged minutes count only inside the days the app reads (U-3): a quarter that ended
  /// before them shows completions alone.
  @Test func loggedDaysCountOnlyInsideTheReadWindow() throws {
    var world = TestWorld()
    let violin = world.line("violin")
    let note = quarterNote(&world, q3)
    artifact(&world, "etudes", line: violin, in: note)
    let entry = try TimeEntry.validated(
      day: day(9, 20), clock: nil, minutes: 45, subject: .line(violin.id), source: .excel,
      sourceKey: SourceKey.workbook(day: day(9, 20), section: nil, group: nil, item: "Violin"))
    let logged = LoggedTime(entries: [entry])
    let inside = Overview(
      workspace: world.workspace, now: TestWorld.date(2026, 10, 2), logged: logged)
    #expect(inside.review(of: q3).outcomes.first?.evidence == .lastActivity(day(9, 20)))
    // The read starts on 1 January of last year (R1-Y, C1): 2028 no longer reads 2026.
    let yearLater = Overview(
      workspace: world.workspace, now: TestWorld.date(2028, 1, 2), logged: logged)
    #expect(yearLater.review(of: q3).outcomes.first?.evidence == nil)
  }

  /// The running quarter's fact is counted to today, not to the quarter's end (round 1).
  @Test func aRunningQuartersFactIsCountedToToday() {
    var world = TestWorld()
    let violin = world.line("violin")
    let note = quarterNote(&world, q4)
    world.task("Scales", line: .line(violin.id), completed: TestWorld.date(2026, 12, 5))
    artifact(&world, "etudes", line: violin, in: note)
    let week = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 12))
    #expect(week.review(of: q4).outcomes.first?.evidence == .lastActivity(day(12, 5)))
    let fortnight = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 19))
    #expect(fortnight.review(of: q4).outcomes.first?.evidence == .quietSince(day(12, 5)))
  }

  /// Quiet as Lines says it: active lines only, never foundation or maintenance ones, from 14
  /// days to the quarter's last day (round 1).
  @Test func onlyAnActiveLineIsQuietAndOnlyFromFourteenDays() {
    var world = TestWorld()
    let thirteen = world.line("thirteen")
    let fourteen = world.line("fourteen")
    let core = world.line("core", foundation: true)
    let piano = world.line("piano", state: .maintenance)
    let note = quarterNote(&world, q3)
    for (line, done) in [(thirteen, 17), (fourteen, 16), (core, 1), (piano, 1)] {
      world.task("Done", line: .line(line.id), completed: TestWorld.date(2026, 9, done))
      artifact(&world, line.key.rawValue, line: line, in: note)
    }
    let review = Overview(workspace: world.workspace, now: TestWorld.date(2026, 12, 28))
      .review(of: q3)
    #expect(
      review.outcomes.map(\.evidence) == [
        .lastActivity(day(9, 17)), .quietSince(day(9, 16)), .lastActivity(day(9, 1)),
        .lastActivity(day(9, 1)),
      ])
  }

  /// The later of the last completion and the last logged day; a logged day after the quarter
  /// counts for nothing (round 1).
  @Test func theLaterOfCompletionAndLoggedDayWithinTheQuarter() throws {
    var world = TestWorld()
    let violin = world.line("violin")
    let note = quarterNote(&world, q3)
    artifact(&world, "etudes", line: violin, in: note)
    let logged = try [day(9, 10), day(10, 5)].map { day in
      try TimeEntry.validated(
        day: day, clock: nil, minutes: 45, subject: .line(violin.id), source: .excel,
        sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: "Violin"))
    }
    let now = TestWorld.date(2026, 10, 20)
    let onlyLogged = Overview(
      workspace: world.workspace, now: now, logged: LoggedTime(entries: logged))
    // 10 Sep is 20 days before the quarter's end: quiet, and 5 Oct is not counted.
    #expect(onlyLogged.review(of: q3).outcomes.first?.evidence == .quietSince(day(9, 10)))
    world.task("Scales", line: .line(violin.id), completed: TestWorld.date(2026, 9, 25))
    let both = Overview(workspace: world.workspace, now: now, logged: LoggedTime(entries: logged))
    #expect(both.review(of: q3).outcomes.first?.evidence == .lastActivity(day(9, 25)))
  }

  @Test func aQuarterOutsideOneToFourHasNoDays() {
    #expect(ReviewPeriod.quarter(year: 2026, quarter: 5).days == nil)
    #expect(ReviewPeriod.quarter(year: 2026, quarter: 0).weeks(calendar).isEmpty)
  }

  @Test func noNoteGivesNoOutcomes() {
    let review = Overview(workspace: TestWorld().workspace, now: TestWorld.date(2026, 10, 2))
      .review(of: q3)
    #expect(review.note == nil)
    #expect(review.outcomes.isEmpty)
  }

  /// From the earliest quarter note or `knownSince`, whichever is earlier, to the current one.
  @Test func theReviewableQuartersRunFromTheFirstNoteToNow() {
    var world = TestWorld()
    _ = quarterNote(&world, .quarter(year: 2026, quarter: 1))
    let overview = Overview(workspace: world.workspace, now: TestWorld.date(2026, 10, 2))
    #expect(overview.reviewableQuarters == .quarter(year: 2026, quarter: 1)...q4)
    #expect(
      Overview(workspace: TestWorld().workspace, now: TestWorld.date(2026, 10, 2))
        .reviewableQuarters == q4...q4)
    // `knownSince` reaches further back than any note (round 1).
    var known = TestWorld()
    known.workspace.completedSince = TestWorld.date(2026, 4, 15)
    #expect(
      Overview(workspace: known.workspace, now: TestWorld.date(2026, 10, 2)).reviewableQuarters
        == .quarter(year: 2026, quarter: 2)...q4)
  }

  /// A sync conflict copy stored on an earlier import and rejected on a later one keeps no
  /// artifact: the importer gave them to the note it read. The note shown is the first by path
  /// that holds artifacts, else the first by path (owner, 2026-12-14, PR #98 round 1, fix (a)).
  @Test func aCarriedCopyWithoutArtifactsGivesWayToTheNoteThatHasThem() {
    var world = TestWorld()
    let copy = quarterNote(&world, q3, path: "Years/Q3_2026_focus 2.md")
    let original = quarterNote(&world, q3, path: "Years/Q3_2026_focus.md")
    let overview = { Overview(workspace: world.workspace, now: TestWorld.date(2026, 10, 2)) }
    #expect(overview().note(for: q3)?.id == copy.id)
    artifact(&world, "allemande", in: original)
    #expect(overview().note(for: q3)?.id == original.id)
    #expect(overview().review(of: q3).outcomes.map(\.artifact.key) == ["allemande"])
  }
}
