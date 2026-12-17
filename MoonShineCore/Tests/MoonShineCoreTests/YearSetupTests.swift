import Foundation
import Testing

@testable import MoonShineCore

/// R1-Yc (`design/screens/year-review.md` § 3): the next year's setup and the year review's
/// questions. Moscow time; invented data, the problem rows from invented issues only (O5).
@Suite struct YearSetupTests {
  let calendar = TestWorld.calendar
  let now = TestWorld.date(2026, 12, 28)

  func day(_ m: Int, _ d: Int, _ y: Int = 2026) -> LocalDay { LocalDay(year: y, month: m, day: d)! }

  func quarterNote(_ world: inout TestWorld, _ year: Int, _ q: Int) -> NoteRef {
    world.note(
      "Years/\(year)-Q\(q)_focus.md", type: "quarter_focus", scale: .quarter,
      period: ReviewPeriod.quarter(year: year, quarter: q).horizon(calendar))
  }

  @discardableResult
  func artifact(
    _ world: inout TestWorld, _ key: String, status: ArtifactStatus = .inProgress,
    in note: NoteRef, carriedTo: String? = nil, serves: String? = nil
  ) -> Artifact {
    let artifact = Artifact(
      id: .generate(), refs: [], key: key, title: key, lineIDs: [], status: status,
      priority: false, noteID: note.id, carriedTo: carriedTo, serves: serves)
    world.workspace.artifacts.append(artifact)
    return artifact
  }

  func entry(_ line: Line, _ day: LocalDay) throws -> TimeEntry {
    try TimeEntry.validated(
      day: day, clock: nil, minutes: 30, subject: .line(line.id), source: .excel,
      sourceKey: SourceKey.workbook(day: day, section: nil, group: nil, item: line.key.rawValue))
  }

  /// (1) Only what is neither done, dropped nor carried: a `carried_to` or the same id in the
  /// next year note both carry it. Answered in the reviewed year note.
  @Test func askedAboutEveryYearArtifactLeftBehind() {
    var world = TestWorld()
    let year = world.yearNote(2026)
    let next = world.yearNote(2027)
    artifact(&world, "done", status: .done, in: year)
    artifact(&world, "dropped", status: .dropped, in: year)
    artifact(&world, "carried", in: year, carriedTo: "2027")
    artifact(&world, "same-id", status: .planned, in: year)
    let left = artifact(&world, "left", in: year)
    let planned = artifact(&world, "planned", status: .planned, in: year)
    artifact(&world, "same-id", in: next)

    let setup = Overview(workspace: world.workspace, now: now).yearSetup(of: 2026)
    #expect(
      setup.questions == [
        YearQuestion(kind: .notCarried(left), note: year.id),
        YearQuestion(kind: .notCarried(planned), note: year.id),
      ])
    #expect(setup.note == next)
    #expect(setup.artifacts.map(\.key) == ["same-id"])
  }

  /// (2) and (3) are the quarterly review's of Q4, in the budget note: a budgeted line with no
  /// hours over Q4 when the workbook covers it, and the Active tier above the plan's max.
  @Test func noHoursInQ4AndTooManyActiveLines() throws {
    var world = TestWorld()
    let budget = world.note("Hours_budget_by_line.md", type: "strategic")
    world.workspace.budgetNoteID = budget.id
    world.workspace.activeLines = ActiveLines(min: 1, max: 1)
    let math = world.line("math", budget: 4)
    let italian = world.line("italian", budget: 2)
    world.line("piano", state: .maintenance)
    let logged = LoggedTime(entries: [try entry(math, day(9, 30)), try entry(math, day(11, 3))])

    let setup = Overview(workspace: world.workspace, now: now, logged: logged).yearSetup(of: 2026)
    #expect(
      setup.questions == [
        YearQuestion(kind: .noHours(italian), note: budget.id),
        YearQuestion(
          kind: .tooManyActive(ActiveAbove(count: 2, rule: ActiveLines(min: 1, max: 1)!)),
          note: budget.id),
      ])
    #expect(setup.tiers.map(\.kind) == [.active, .maintenance])
    // No workbook day on or before 1 Oct: nothing is said about Q4's hours.
    let late = LoggedTime(entries: [try entry(math, day(10, 2))])
    let none = Overview(workspace: world.workspace, now: now, logged: late).yearSetup(of: 2026)
    #expect(!none.questions.contains { if case .noHours = $0.kind { true } else { false } })
  }

  /// (4) The next year note's and its Q1 note's problems, one row each, in the note where they
  /// are fixed: duplicates by line, a dangling `serves` by its value, a focus link by line, an
  /// unknown line by its key. Other notes' problems, and the reviewed year's, are not named.
  @Test func theNewNotesProblemsAreNamedInTheirNotes() {
    var world = TestWorld()
    let reviewed = world.yearNote(2026)
    let year = world.yearNote(2027)
    let q1 = quarterNote(&world, 2027, 1)
    let q2 = quarterNote(&world, 2027, 2)
    artifact(&world, "a26-01", in: reviewed, carriedTo: "2027")
    artifact(&world, "a27-01", in: year)
    artifact(&world, "a27-02", in: year)
    artifact(&world, "q1-01", in: q1, serves: "a27-01")
    artifact(&world, "q1-02", in: q1, serves: "a27-recital")
    artifact(&world, "q1-03", in: q1, serves: "a27-recital")
    artifact(&world, "q2-01", in: q2, serves: "a27-gone")
    func vault(
      _ path: String, _ line: Int?, _ kind: VaultProblem.Kind, _ key: String
    ) -> ImportIssue {
      .vault(path: path, line: line, problem: VaultProblem(kind, key: key))
    }
    world.workspace.issues = [
      vault(year.path, 22, .duplicateArtifactId, "artifacts.id"),
      vault(year.path, 14, .duplicateArtifactId, "artifacts.id"),
      vault(q1.path, 8, .unresolvedArtifactLink, "focus.artifact"),
      vault(q1.path, 30, .unresolvedArtifactLink, "artifacts.serves"),
      vault(q2.path, 5, .duplicateArtifactId, "artifacts.id"),
      vault(year.path, 3, .invalidValue, "artifacts.status"),
      .unknownLineKey("guitar", in: "a27-02"),
      .unknownLineKey("guitar", in: "a27-02"),
      .unknownLineKey("ukulele", in: "a26-01"),
    ]

    let setup = Overview(workspace: world.workspace, now: now).yearSetup(of: 2026)
    #expect(
      setup.questions == [
        YearQuestion(kind: .problem(.duplicateID(lines: [14, 22]), in: year), note: year.id),
        YearQuestion(kind: .problem(.unknownLine("guitar"), in: year), note: year.id),
        YearQuestion(kind: .problem(.unresolvedServes("a27-recital"), in: q1), note: q1.id),
        YearQuestion(kind: .problem(.unresolvedFocus(line: 8), in: q1), note: q1.id),
      ])
  }

  /// A `serves` row only where the reader reported one for that note (PR #106 round 1): with no
  /// year list read, it checked nothing, so nothing is said of the Q1 note's links.
  @Test func aServesRowOnlyWhereTheReaderReportedOne() {
    var world = TestWorld()
    world.yearNote(2026)
    let q1 = quarterNote(&world, 2027, 1)
    artifact(&world, "q1-01", in: q1, serves: "a27-01")
    let setup = { Overview(workspace: world.workspace, now: now).yearSetup(of: 2026) }
    #expect(setup().questions.isEmpty)
    world.workspace.issues = [
      .vault(
        path: q1.path, line: 12,
        problem: VaultProblem(.unresolvedArtifactLink, key: "artifacts.serves"))
    ]
    #expect(
      setup().questions == [
        YearQuestion(kind: .problem(.unresolvedServes("a27-01"), in: q1), note: q1.id)
      ])
  }

  /// An unknown line is stored by artifact key only, so it is named in a 2027 note only when
  /// no other stored note holds that key: a key carried as is may be the older note's problem
  /// (PR #106 round 1, owner; A8).
  @Test func anUnknownLineOnAKeyAnotherNoteHoldsIsNotNamed() {
    var world = TestWorld()
    let reviewed = world.yearNote(2026)
    let year = world.yearNote(2027)
    artifact(&world, "a-carried", in: reviewed)
    artifact(&world, "a-carried", in: year)
    artifact(&world, "a27-new", in: year)
    world.workspace.issues = [
      .unknownLineKey("guitar", in: "a-carried"),
      .unknownLineKey("cello", in: "a27-new"),
    ]
    let setup = Overview(workspace: world.workspace, now: now).yearSetup(of: 2026)
    #expect(
      setup.questions.filter { if case .problem = $0.kind { true } else { false } } == [
        YearQuestion(kind: .problem(.unknownLine("cello"), in: year), note: year.id)
      ])
  }

  /// A stored 2027 or Q1 note the last read rejected whole is still shown from the earlier
  /// read, so it gets its row first, opening the note (PR #106 round 1, owner). A problem that
  /// rejects only a value does not.
  @Test func aStoredNoteTheLastReadRejectedIsSaid() {
    var world = TestWorld()
    world.yearNote(2026)
    let year = world.yearNote(2027)
    let q1 = quarterNote(&world, 2027, 1)
    artifact(&world, "a27-01", in: year)
    artifact(&world, "q1-01", in: q1, serves: "a27-01")
    world.workspace.issues = [
      .vault(
        path: year.path, line: 3, problem: VaultProblem(.invalidValue, key: "artifacts.status")),
      .vault(path: q1.path, line: nil, problem: VaultProblem(.malformedYAML)),
      .vault(path: q1.path, line: 2, problem: VaultProblem(.yamlAnchor)),
    ]
    let setup = Overview(workspace: world.workspace, now: now).yearSetup(of: 2026)
    #expect(
      setup.questions == [YearQuestion(kind: .problem(.notRead, in: q1), note: q1.id)])
    #expect(setup.rejected.isEmpty)
  }

  /// C3: no next year note while the last read rejected whole notes, any of which may be it:
  /// their paths, once each, in issue order (owner, 2026-12-17).
  @Test func aRejectedNoteMayBeTheMissingYearNote() {
    var world = TestWorld()
    world.yearNote(2026)
    let overview = { Overview(workspace: world.workspace, now: now).yearSetup(of: 2026) }
    #expect(overview().rejected.isEmpty)
    world.workspace.issues = [
      .vault(path: "x.md", line: 2, problem: VaultProblem(.invalidValue, key: "artifacts.status"))
    ]
    #expect(overview().rejected.isEmpty)
    world.workspace.issues += [
      .vault(path: "y.md", line: nil, problem: VaultProblem(.malformedYAML)),
      .vault(path: "y.md", line: 4, problem: VaultProblem(.yamlAnchor)),
      .vault(path: "b.md", line: nil, problem: VaultProblem(.notUTF8)),
    ]
    #expect(overview().rejected == ["y.md", "b.md"])
    world.yearNote(2027)
    #expect(overview().rejected.isEmpty)
    #expect(overview().note != nil)
  }
}
