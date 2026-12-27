import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import OmniFocusAdapter

/// `fixtures/omnifocus.snapshot.json` at the repository root (synthetic data).
let fixtureURL = URL(filePath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appending(path: "fixtures/omnifocus.snapshot.json")

func fixtureDocument() throws -> SnapshotDocument {
  try JSONDecoder().decode(SnapshotDocument.self, from: readFile(fixtureURL))
}

@Suite struct SnapshotDecodingTests {
  @Test func decodesTheFixture() throws {
    let document = try fixtureDocument()
    #expect(document.schemaVersion == 1)
    #expect(document.mode == "full")
    #expect(document.defaultTimes?.planned == "09:00")
    #expect(document.folders.count == 13)
    // U-5 added `milestone`, `веха` and `срок`, so Demo reads in either language.
    #expect(document.tags.count == 17)
    #expect(document.projects.count == 22)
    #expect(document.tasks.count == 567)
  }

  @Test func fixtureSatisfiesEveryContractInvariant() throws {
    #expect(SnapshotValidator.violations(in: try fixtureDocument()) == [])
  }

  @Test func noTaskOrProjectCarriesNoteText() throws {
    let json = try #require(
      try JSONSerialization.jsonObject(with: readFile(fixtureURL)) as? [String: Any])
    for kind in ["tasks", "projects"] {
      let items = try #require(json[kind] as? [[String: Any]])
      #expect(items.allSatisfy { $0["note"] == nil && $0["noteText"] == nil })
    }
  }

  @Test func nonStringNameIsRejected() {
    let json =
      #"{"id":"x","name":1,"projectId":null,"parentTaskId":null,"tagIds":[],"status":"available","flagged":false,"effectiveFlagged":false,"added":"2026-07-06T10:00:00+03:00","modified":"2026-07-06T10:00:00+03:00","noteLength":0}"#
    #expect(throws: DecodingError.self) {
      try JSONDecoder().decode(SnapshotDocument.Task.self, from: Data(json.utf8))
    }
  }

  @Test func validatorReportsBrokenDocuments() throws {
    var document = try fixtureDocument()
    let index = try #require(document.tasks.firstIndex { $0.status == "completed" })
    document.tasks[index].completionDate = nil
    document.tasks[index].projectId = "prj-missing"
    document.tasks[index].modified = "2026-09-17T11:00:00"
    let violations = SnapshotValidator.violations(in: document)
    let path = "tasks[\(index)]"
    #expect(violations.contains(.init("\(path).projectId", "does not resolve")))
    #expect(violations.contains(.init("\(path).completionDate", "missing on a completed task")))
    #expect(violations.contains(.init("\(path).modified", "date without offset")))
  }

  @Test func errorsNameAPathAndARuleButNeverAValue() throws {
    var document = try fixtureDocument()
    let index = try #require(document.tasks.firstIndex { $0.status == "available" })
    let secrets = [
      document.tasks[index].id, document.tasks[index].name, "prj-secret", "Not a date",
    ]
    document.tasks[index].projectId = "prj-secret"
    document.tasks[index].dueDate = "Not a date"
    let invalid = String(describing: SnapshotValidator.violations(in: document))
    #expect(invalid.contains("tasks[\(index)].projectId: does not resolve"))
    document.tasks[index].projectId = nil
    document.tasks[index].dueDate = nil
    var described = [invalid]
    document.tasks[index].status = "Not a status"
    described.append(
      String(
        describing: #expect(throws: SnapshotError.badValue(path: "tasks[\(index)].status")) {
          try SnapshotMapper.map(document)
        } as Any))
    document.tasks[index].status = "available"
    // Shape-invalid, and shape-valid with an offset but out of range (the strict check).
    for date in ["2026-13-45T99:00:00+03:00", "2026-09-30T25:61:00+03:00"] {
      document.tasks[index].modified = date
      described.append(
        String(
          describing: #expect(throws: SnapshotError.badValue(path: "tasks[\(index)].modified")) {
            try SnapshotMapper.map(document)
          } as Any))
    }
    for secret in secrets + ["2026-13-45", "25:61", "Not a status"] {
      #expect(described.allSatisfy { !$0.contains(secret) })
    }
  }

  /// U-5: a project's own due date is decoded, offset-checked and mapped; a malformed one is
  /// refused naming its path, never its value.
  @Test func aProjectsDueDateIsDecodedCheckedAndMapped() throws {
    var document = try fixtureDocument()
    let index = try #require(document.projects.firstIndex { $0.dueDate != nil })
    let raw = try #require(document.projects[index].dueDate)
    let mapped = try SnapshotMapper.map(document)
    #expect(mapped.projects[index].dueAt == (try SnapshotMapper.date(raw, at: "")))
    #expect(mapped.projects.filter { $0.dueAt != nil }.count == 1)
    document.projects[index].dueDate = "2026-10-16T17:00:00"
    #expect(
      SnapshotValidator.violations(in: document).contains(
        .init("projects[\(index)].dueDate", "date without offset")))
    let secret = "2026-13-45T99:00:00+03:00"
    document.projects[index].dueDate = secret
    let described = String(
      describing: #expect(throws: SnapshotError.badValue(path: "projects[\(index)].dueDate")) {
        try SnapshotMapper.map(document)
      } as Any)
    #expect(!described.contains("2026-13-45"))
    document.projects[index].dueDate = nil
    #expect(try SnapshotMapper.map(document).projects[index].dueAt == nil)
  }

  /// U-5: a task with a repetition rule repeats; the others do not.
  @Test func aTaskWithARepetitionRuleRepeats() throws {
    let document = try fixtureDocument()
    let mapped = try SnapshotMapper.map(document)
    #expect(mapped.tasks.map(\.repeats) == document.tasks.map { $0.repetition != nil })
    #expect(mapped.tasks.contains { $0.repeats })
    #expect(mapped.tasks.contains { !$0.repeats })
  }

  /// Foundation's `DecodingError` can quote the payload (an oversized number verbatim, the
  /// offending character of malformed JSON); the snapshot error must not.
  @Test func decodingErrorsNameAPathButNeverQuoteThePayload() throws {
    let fixture = try readFileText(fixtureURL)
    let secretNumber = "98765432109876543210987"
    let oversized = try #require(fixture.firstRange(of: #""noteLength": 0"#))
    let cases: [(json: String, path: String, secret: String)] = [
      // Foundation rejects an oversized number while parsing, before any field is known.
      (
        fixture.replacingCharacters(in: oversized, with: #""noteLength": \#(secretNumber)"#),
        "document", secretNumber
      ),
      (
        fixture.replacingCharacters(in: oversized, with: #""noteLength": "SECRETTOKEN""#),
        "tasks[0].noteLength", "SECRETTOKEN"
      ),
      (#"{"schemaVersion": 1, "source": SECRETTOKEN"#, "document", "SECRETTOKEN"),
    ]
    for (json, path, secret) in cases {
      let error = #expect(throws: SnapshotError.undecodable(path: path)) {
        try SnapshotDocument.decode(Data(json.utf8))
      }
      #expect(!String(describing: error as Any).contains(secret))
    }
    let probe = #expect(throws: SnapshotError.undecodable(path: "taskCount")) {
      try ChangeProbe.decode(
        Data(
          #"{"schemaVersion":1,"source":"omnifocus","mode":"probe","generatedAt":"x","taskCount":"SECRETTOKEN"}"#
            .utf8))
    }
    #expect(!String(describing: probe as Any).contains("SECRETTOKEN"))
  }

  @Test func droppedTasksAreOnlyAllowedInAnIncrementalSnapshot() throws {
    var document = try fixtureDocument()
    let index = try #require(document.tasks.firstIndex { $0.status == "available" })
    document.tasks[index].status = "dropped"
    #expect(
      SnapshotValidator.violations(in: document) == [
        .init("tasks[\(index)].status", "dropped in a full snapshot")
      ])
    document.mode = "incremental"
    document.modifiedSince = "2026-09-30T20:00:00+03:00"
    #expect(SnapshotValidator.violations(in: document) == [])
  }

  @Test func anIncrementalSnapshotNeedsItsCutoffAndMayPointOutsideItself() throws {
    var document = try fixtureDocument()
    let index = try #require(document.tasks.firstIndex { $0.parentTaskId != nil })
    let parentIndex = try #require(
      document.tasks.firstIndex { $0.id == document.tasks[index].parentTaskId })
    let id = document.tasks[index].id
    document.tasks.remove(at: parentIndex)
    let child = try #require(document.tasks.firstIndex { $0.id == id })
    document.mode = "incremental"
    #expect(
      SnapshotValidator.violations(in: document) == [
        .init("modifiedSince", "missing in an incremental snapshot")
      ])
    document.modifiedSince = "2026-09-30T20:00:00+03:00"
    #expect(SnapshotValidator.violations(in: document) == [])
    document.mode = nil
    document.modifiedSince = nil
    #expect(
      SnapshotValidator.violations(in: document).contains(
        .init("tasks[\(child)].parentTaskId", "does not resolve")))
  }

  @Test func defaultTimesAreHoursAndMinutes() throws {
    var document = try fixtureDocument()
    document.defaultTimes = .init(due: "17:00", defer: "0:00", planned: nil)
    #expect(
      SnapshotValidator.violations(in: document) == [.init("defaultTimes.defer", "is not HH:mm")])
    document.defaultTimes?.defer = "00:00"
    document.defaultTimes?.planned = "09:00"
    #expect(SnapshotValidator.violations(in: document) == [])
  }

  @Test func anEstimateIsBetweenZeroAndAYear() throws {
    var document = try fixtureDocument()
    let path = "tasks[0].estimatedMinutes"
    for minutes in [-1, 525_601, Int.max] {
      document.tasks[0].estimatedMinutes = minutes
      #expect(
        SnapshotValidator.violations(in: document) == [.init(path, "is outside 0…525600")])
    }
    for minutes in [0, 45, 525_600] {
      document.tasks[0].estimatedMinutes = minutes
      #expect(SnapshotValidator.violations(in: document) == [])
    }
  }

  func probe() throws -> ChangeProbe {
    let json =
      #"{"schemaVersion":1,"source":"omnifocus","mode":"probe","generatedAt":"2026-09-30T21:00:00+03:00","taskCount":163,"latestModified":"2026-09-30T20:58:00+03:00"}"#
    return try JSONDecoder().decode(ChangeProbe.self, from: Data(json.utf8))
  }

  @Test func decodesAndValidatesAChangeProbe() throws {
    let probe = try probe()
    #expect(probe.taskCount == 163)
    #expect(probe.latestModified == "2026-09-30T20:58:00+03:00")
    #expect(SnapshotValidator.violations(in: probe) == [])
  }

  @Test func rejectsAMalformedChangeProbe() throws {
    var probe = try probe()
    probe.schemaVersion = 2
    probe.source = "things"
    probe.mode = "full"
    probe.generatedAt = "2026-09-30T21:00:00"
    probe.taskCount = -1
    probe.latestModified = "2026-09-30 20:58"
    #expect(
      SnapshotValidator.violations(in: probe) == [
        .init("schemaVersion", "unsupported"), .init("source", "is not omnifocus"),
        .init("mode", "is not probe"),
        .init("generatedAt", "is not an ISO 8601 date with offset"),
        .init("taskCount", "is negative"),
        .init("latestModified", "is not an ISO 8601 date with offset"),
      ])
  }

  @Test func aSnapshotFromAnotherSourceIsRejected() throws {
    var document = try fixtureDocument()
    document.source = "things"
    #expect(SnapshotValidator.violations(in: document) == [.init("source", "is not omnifocus")])
  }

  @Test func probeDatesMustParseNotJustEndInAnOffset() throws {
    var probe = try probe()
    probe.generatedAt = "not-a-date+03:00"
    probe.latestModified = "2026-09-30T25:61:00+03:00"
    #expect(
      SnapshotValidator.violations(in: probe) == [
        .init("generatedAt", "is not an ISO 8601 date with offset"),
        .init("latestModified", "is not an ISO 8601 date with offset"),
      ])
  }

  @Test func defaultTimesAreValidTwentyFourHourTimes() throws {
    var document = try fixtureDocument()
    document.defaultTimes = .init(due: "24:00", defer: "29:99", planned: "23:59")
    #expect(
      SnapshotValidator.violations(in: document) == [
        .init("defaultTimes.due", "is not HH:mm"), .init("defaultTimes.defer", "is not HH:mm"),
      ])
  }

  @Test func defaultTimesTakeOnlyASCIIDigits() throws {
    var document = try fixtureDocument()
    document.defaultTimes = .init(due: "0٩:00", defer: "1０:00", planned: "09:0٠")
    #expect(
      SnapshotValidator.violations(in: document) == [
        .init("defaultTimes.due", "is not HH:mm"), .init("defaultTimes.defer", "is not HH:mm"),
        .init("defaultTimes.planned", "is not HH:mm"),
      ])
  }

  @Test func completionBeforeTheWindowIsAViolation() throws {
    var document = try fixtureDocument()
    let index = try #require(document.tasks.firstIndex { $0.status == "completed" })
    document.tasks[index].completionDate = "2026-07-05T23:59:00+03:00"
    #expect(
      SnapshotValidator.violations(in: document) == [
        .init("tasks[\(index)].completionDate", "before the window")
      ])
  }
}

extension SnapshotDecodingTests {
  /// Snapshot-contract invariant 9 (S4-4c-3): a `YYYY-MM-DD` date that exists. The value is
  /// never quoted.
  @Test(arguments: [
    "2026-13-01", "2026-02-30", "2026-04-31", "2026-07-06T00:00", "x", "２０２６-07-06",
  ])
  func aWindowStartThatIsNotADateIsAViolation(value: String) throws {
    var document = try fixtureDocument()
    document.window.completedSince = value
    let found = SnapshotValidator.violations(in: document)
    #expect(found.contains(.init("window.completedSince", "is not a date YYYY-MM-DD")))
    #expect(!found.contains { $0.description.contains(value) })
  }

  @Test func aWindowStartThatExistsIsNoViolation() throws {
    var document = try fixtureDocument()
    document.window.completedSince = "2024-02-29"
    #expect(SnapshotValidator.violations(in: document) == [])
  }
}

@Suite struct SnapshotMapperTests {
  let source: TaskSourceSnapshot

  init() throws {
    source = try SnapshotMapper.map(try fixtureDocument())
  }

  @Test func folderPathStartsAtTheTopLevel() throws {
    let project = try #require(source.projects.first { $0.externalId == "prj-0046" })
    #expect(project.folderPath == ["Profession", "AI", "Workshops"])
    #expect(project.status == .active)
  }

  @Test func datesKeepTheirInstant() throws {
    let task = try #require(source.tasks.first { $0.externalId == "tsk-0167" })
    #expect(task.dueAt == Date(timeIntervalSince1970: 1_790_888_340))  // 2026-10-01T23:59+03:00
    #expect(task.effectiveDueAt == task.dueAt)
    #expect(task.flagged)
    #expect(source.timeZone.identifier == "Europe/Moscow")
    #expect(source.modifiedSince == nil)
  }

  @Test func ownAndEffectiveDatesStaySeparate() throws {
    // Inherits its project's due date, 2026-10-16T17:00+03:00.
    let inheritsDue = try #require(source.tasks.first { $0.externalId == "tsk-0097" })
    #expect(inheritsDue.dueAt == nil)
    #expect(inheritsDue.effectiveDueAt == Date(timeIntervalSince1970: 1_792_159_200))
    // Inherits its group's planned date, 2026-10-05T09:00+03:00.
    let inheritsPlanned = try #require(source.tasks.first { $0.externalId == "tsk-0172" })
    #expect(inheritsPlanned.plannedAt == nil)
    #expect(inheritsPlanned.effectivePlannedAt == Date(timeIntervalSince1970: 1_791_180_000))
  }

  @Test func anIncrementalDocumentMapsToAPartialSnapshotWithDroppedTasks() throws {
    var document = try fixtureDocument()
    document.mode = "incremental"
    document.modifiedSince = "2026-09-30T20:00:00+03:00"
    document.tasks = [try #require(document.tasks.first { $0.status == "available" })]
    document.tasks[0].status = "dropped"
    let partial = try SnapshotMapper.map(document)
    #expect(partial.modifiedSince == Date(timeIntervalSince1970: 1_790_787_600))
    #expect(partial.tasks.map(\.status) == [.dropped])
  }

  @Test func defaultTimesMapToTimesOfDay() throws {
    #expect(
      source.defaultTimes
        == DefaultTimeSettings(
          due: TimeOfDay(hour: 17, minute: 0), defer: TimeOfDay(hour: 6, minute: 0),
          planned: TimeOfDay(hour: 9, minute: 0)))
  }

  @Test func aMissingPlannedTimeIsAbsentAndMissingDefaultTimesAreNotRead() throws {
    var document = try fixtureDocument()
    document.defaultTimes?.planned = nil
    let withoutPlanned = try SnapshotMapper.map(document).defaultTimes
    #expect(withoutPlanned?.planned == nil)
    #expect(withoutPlanned?.due == TimeOfDay(hour: 17, minute: 0))
    document.defaultTimes = nil
    #expect(try SnapshotMapper.map(document).defaultTimes == nil)
  }

  @Test func theTimeParserRejectsWhatTheValidatorWould() throws {
    #expect(try SnapshotMapper.timeOfDay("00:00", at: "t") == TimeOfDay(hour: 0, minute: 0))
    #expect(try SnapshotMapper.timeOfDay("23:59", at: "t") == TimeOfDay(hour: 23, minute: 59))
    for bad in ["24:00", "0:00", "+1:00", "0٩:00", "1０:00", "09:60", "", "09:00 "] {
      #expect(throws: SnapshotError.badValue(path: "defaultTimes.due")) {
        try SnapshotMapper.timeOfDay(bad, at: "defaultTimes.due")
      }
    }
  }

  @Test func repeatOfIsCarriedThrough() throws {
    let task = try #require(source.tasks.first { $0.externalId == "tsk-0115.0" })
    #expect(task.repeatOfExternalId == "tsk-0115")
    #expect(task.status == .completed)
    #expect(task.completedAt != nil)
  }

  @Test func theWindowStartIsTheStartOfThatDayInTheSnapshotsZone() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = source.timeZone
    #expect(
      source.completedSince
        == calendar.date(from: DateComponents(year: 2026, month: 7, day: 6)))
  }
}

@Suite struct FixtureImportTests {
  /// A missing file throws: it never reads as an empty snapshot (LT3b, the read without
  /// `contentsOf:`). The path is under the temporary folder and never created.
  @Test func aMissingSnapshotFileThrows() async {
    let missing = FileManager.default.temporaryDirectory
      .appending(path: "moonshine-missing-\(UUID().uuidString)").appending(path: "snapshot.json")
    let provider = SnapshotFileTaskProvider(url: missing)
    await #expect(throws: (any Error).self) { try await provider.snapshot(modifiedSince: nil) }
  }

  func importFixture() async throws -> Workspace {
    let service = ImportService(
      tasks: SnapshotFileTaskProvider(url: fixtureURL), notes: DemoVault(), store: InMemoryStore(),
      importer: Importer(metaTagGroups: DemoMapping.metaTagGroups),
      vaultTimeZone: { DemoVault.calendar.timeZone }, workbook: nil,
      clock: .frozen(at: Date(timeIntervalSince1970: 1_790_791_200)))
    return try await service.run(ImportRequest(trigger: .manual))
  }

  func lineKey(_ assignment: LineAssignment, in workspace: Workspace) -> String {
    guard case .line(let id) = assignment else { return "life-ops" }
    return workspace.lines.first { $0.id == id }?.key.rawValue ?? "?"
  }

  @Test func everyProjectMapsToTheExpectedLine() async throws {
    let workspace = try await importFixture()
    let mapping = Dictionary(
      uniqueKeysWithValues: workspace.projects.map { ($0.title, lineKey($0.line, in: workspace)) })
    #expect(
      mapping == [
        // Project tag, project name (🤖), top-level folder (📐, 👨‍👩‍👧); Household, untagged in
        // the Home folder, falls to Life ops.
        "Daily practice": "core", "Daily mobility": "calisthenics",
        "Pull-up progression": "calisthenics", "Daily technique": "violin",
        "Bach Partita No. 2": "violin", "Études": "violin", "Recital prep": "violin",
        "Linear algebra textbook": "math", "Definitions deck": "math", "Eval toolkit": "ai",
        "Paper reading": "ai", "Workshop 2026": "ai", "Drift paper draft": "research",
        "Evenings": "family", "Weekends": "family", "Kids": "family", "Family projects": "family",
        "Italian B1": "italian", "Japanese basics": "japanese", "Repertoire upkeep": "piano",
        "Brush lettering basics": "calligraphy", "Household": "life-ops",
      ])
    #expect(workspace.issues == [])
  }

  @Test func inboxTasksGoToLifeOps() async throws {
    let workspace = try await importFixture()
    let inbox = workspace.tasks.filter { $0.projectID == nil }
    #expect(inbox.count == 5)
    #expect(inbox.allSatisfy { $0.line == .lifeOps })
  }

  @Test func rhythmAndProgressAreSeparable() async throws {
    let workspace = try await importFixture()
    let completed = workspace.tasks.filter { $0.status == .completed }
    #expect(completed.count == 512)
    #expect(completed.filter(\.isOccurrence).count == 382)
  }
}

@Suite struct SnapshotTimeTests {
  @Test func timeOfDayIsReadInTheDatesOwnOffset() {
    // Winter and summer dates in a zone with daylight saving time: both are 09:00 locally.
    #expect(SnapshotTime.localTimeOfDay("2026-01-15T09:00:00+01:00") == "09:00")
    #expect(SnapshotTime.localTimeOfDay("2026-07-15T09:00:00+02:00") == "09:00")
    #expect(SnapshotTime.localTimeOfDay("2026-07-15T17:30:00.000-04:00") == "17:30")
    #expect(SnapshotTime.localTimeOfDay("2026-07-15T23:59:59Z") == "23:59")
  }

  @Test func notAContractDateHasNoTimeOfDay() {
    #expect(SnapshotTime.localTimeOfDay("2026-07-15 09:00") == nil)
    #expect(SnapshotTime.localTimeOfDay("2026-07-15T25:61:00+02:00") == nil)
  }
}
