import Foundation
import Testing

@testable import MoonShineCore

@Suite struct ImporterTests {
  /// Invented meta groups, as a mapping file would name them.
  static let groups: Set<String> = ["Rhythm", "Effort", "Charge"]
  let now = Date(timeIntervalSince1970: 1_790_000_000)

  let vault = VaultSnapshot(
    lines: .read(
      [
        SourceLine(
          key: "violin", name: "Violin", block: "Creative", state: .active, tags: ["violin"]),
        SourceLine(
          key: "morning", name: "Morning", block: "Foundation", state: .active, tags: ["Dawn"]),
      ], complete: true),
    artifacts: [
      SourceArtifact(
        key: "a26-02", periodKey: "2026", title: "Partita", lineKeys: ["violin"],
        status: .inProgress,
        notePath: "Years/Artifacts_2026.md"),
      SourceArtifact(
        key: "a26-09", periodKey: "2026", title: "Orphan", lineKeys: ["cello"], status: .planned,
        notePath: "Years/Artifacts_2026.md"),
    ],
    notes: [
      SourceNote(
        path: "Years/Artifacts_2026.md", title: "Artifacts 2026", type: "year_artifacts",
        scale: .year)
    ], unread: .nothing, budgetNote: nil, sleep: .kept)

  func snapshot(
    _ tasks: [SourceTask], projects: [SourceProject] = [],
    defaultTimes: DefaultTimeSettings? = DefaultTimeSettings(), extraTags: [SourceTag] = [],
    completedSince: Date? = nil
  ) -> TaskSourceSnapshot {
    TaskSourceSnapshot(
      provider: .omnifocus, generatedAt: now, timeZone: TimeZone(identifier: "Europe/Moscow")!,
      defaultTimes: defaultTimes,
      tags: [
        SourceTag(externalId: "t-violin", name: "violin"),
        SourceTag(externalId: "t-cycle", name: "Rhythm"),
        SourceTag(externalId: "t-morning", name: "Dawn", parentExternalId: "t-cycle"),
        SourceTag(externalId: "t-time", name: "Effort"),
        SourceTag(externalId: "t-time-low", name: "Low", parentExternalId: "t-time"),
        SourceTag(externalId: "t-energy", name: "Charge"),
        SourceTag(externalId: "t-energy-low", name: "Low", parentExternalId: "t-energy"),
      ] + extraTags,
      projects: projects, tasks: tasks, completedSince: completedSince)
  }

  func run(
    _ source: TaskSourceSnapshot, identities: inout IdentityMap,
    stored: Workspace = Workspace(timeZone: .gmt)
  ) -> Workspace {
    Importer(metaTagGroups: Self.groups).makeWorkspace(
      tasks: source, vault: vault, stored: stored, approvedLineRemovals: [],
      identities: &identities, now: now)
  }

  func run(_ source: TaskSourceSnapshot, stored: Workspace) -> Workspace {
    var identities = IdentityMap()
    return run(source, identities: &identities, stored: stored)
  }

  func run(_ source: TaskSourceSnapshot) -> Workspace {
    var identities = IdentityMap()
    return run(source, identities: &identities)
  }

  func task(_ workspace: Workspace, _ externalId: String) throws -> TaskItem {
    try #require(workspace.tasks.first { $0.refs.contains { $0.externalId == externalId } })
  }

  @Test func childrenOfMetaGroupsAreMetaAndNeverMapALine() throws {
    let ws = run(
      snapshot([SourceTask(externalId: "x", name: "Stretch", tagExternalIds: ["t-morning"])]))
    #expect(try task(ws, "x").line == .lifeOps)
    #expect(
      ws.tags.filter(\.isMeta).map(\.name).sorted() == [
        "Charge", "Dawn", "Effort", "Low", "Low", "Rhythm",
      ])
  }

  /// "n of m groups found": the current mapping's names, counted among the shown workspace's
  /// top-level tag names, whatever groups it was imported under, so n never exceeds m (PR #50
  /// round 1).
  @Test func aMappedGroupCountsAsFoundOnlyWhenATopLevelTagHasItsName() {
    let ws = run(snapshot([]))
    #expect(ws.groupsFound(["Rhythm", "Absent", "Dawn"]) == 1)
    #expect(ws.groupsFound(Self.groups) == 3)
    #expect(ws.groupsFound(["Rhythm", "Effort"]) == 2)
    #expect(ws.groupsFound(["Rhythm", "violin"]) == 2)
    #expect(ws.groupsFound([]) == 0)
  }

  @Test func twoTopLevelTagsWithOneNameCountOnce() {
    let ws = run(snapshot([], extraTags: [SourceTag(externalId: "t-cycle-2", name: "Rhythm")]))
    #expect(ws.tags.filter { $0.parentID == nil && $0.name == "Rhythm" }.count == 2)
    #expect(ws.groupsFound(["Rhythm"]) == 1)
  }

  /// The groups come only from the mapping file: with none, no tag is meta and a tag under a
  /// former group maps its line like any other.
  @Test func withoutMappedGroupsNoTagIsMeta() throws {
    var identities = IdentityMap()
    let ws = Importer(metaTagGroups: []).makeWorkspace(
      tasks: snapshot([SourceTask(externalId: "x", name: "Stretch", tagExternalIds: ["t-morning"])]
      ),
      vault: vault, stored: Workspace(timeZone: .gmt), approvedLineRemovals: [],
      identities: &identities, now: now)
    #expect(ws.tags.filter(\.isMeta).isEmpty)
    let morning = try #require(ws.lines.first { $0.key == "morning" })
    #expect(try task(ws, "x").line == .line(morning.id))
  }

  @Test func duplicateLeafNamesStayDistinctTagsReferencedByID() throws {
    let ws = run(
      snapshot([SourceTask(externalId: "x", name: "Tidy", tagExternalIds: ["t-energy-low"])]))
    let energyLow = try #require(ws.tags.first { $0.refs.first?.externalId == "t-energy-low" })
    let timeLow = try #require(ws.tags.first { $0.refs.first?.externalId == "t-time-low" })
    #expect(energyLow.id != timeLow.id)
    #expect(try task(ws, "x").tagIDs == [energyLow.id])
  }

  @Test func taskTagMapsLineAndProjectAndParentResolveToIDs() throws {
    let ws = run(
      snapshot(
        [
          SourceTask(externalId: "g", name: "Warm-up", projectExternalId: "p"),
          SourceTask(
            externalId: "c", name: "Scales", projectExternalId: "p", parentExternalId: "g",
            tagExternalIds: ["t-violin"]),
        ],
        projects: [
          SourceProject(externalId: "p", name: "Technique", folderPath: ["Music", "Strings"])
        ]))
    let project = try #require(ws.projects.first)
    let child = try task(ws, "c")
    #expect(child.projectID == project.id)
    #expect(child.parentTaskID == (try task(ws, "g")).id)
    #expect(child.line == .line(try #require(ws.lines.first).id))
    #expect(project.line == .lifeOps)
  }

  /// U-5: a project's own due date and a task's repeat flag reach the workspace.
  @Test func aProjectsDueDateAndATasksRepeatFlagAreCarried() throws {
    let due = now.addingTimeInterval(86_400 * 10)
    let ws = run(
      snapshot(
        [
          SourceTask(externalId: "live", name: "Scales", repeats: true),
          SourceTask(externalId: "once", name: "Hall"),
        ],
        projects: [
          SourceProject(externalId: "p", name: "Exam", dueAt: due),
          SourceProject(externalId: "q", name: "Undated"),
        ]))
    #expect(ws.projects.map(\.dueAt) == [due, nil])
    #expect(try task(ws, "live").repeats)
    #expect(try !task(ws, "once").repeats)
  }

  @Test func occurrenceFromRepeatOf() throws {
    let ws = run(
      snapshot([
        SourceTask(externalId: "live", name: "Pull-ups", status: .available),
        SourceTask(
          externalId: "live.3", name: "Pull-ups", status: .completed, completedAt: now,
          repeatOfExternalId: "live"),
      ]))
    #expect(try task(ws, "live.3").occurrenceOf == (try task(ws, "live")).id)
    #expect(try task(ws, "live").occurrenceOf == nil)
  }

  @Test func occurrenceFromIDPatternWhenRepeatOfIsMissing() throws {
    let ws = run(
      snapshot([
        SourceTask(externalId: "live", name: "Pull-ups"),
        SourceTask(externalId: "live.4", name: "Pull-ups", status: .completed, completedAt: now),
      ]))
    #expect(try task(ws, "live.4").occurrenceOf == (try task(ws, "live")).id)
  }

  @Test func dottedIDWithoutALiveTaskIsAOneOff() throws {
    let ws = run(
      snapshot([SourceTask(externalId: "v1.2", name: "Read", status: .completed, completedAt: now)])
    )
    #expect(try task(ws, "v1.2").occurrenceOf == nil)
  }

  @Test func clonedGroupChildrenAreOccurrencesUnderTheClonedGroup() throws {
    let ws = run(
      snapshot([
        SourceTask(externalId: "g", name: "Routine"),
        SourceTask(externalId: "c", name: "Step", parentExternalId: "g"),
        SourceTask(externalId: "g.2", name: "Routine", status: .completed, completedAt: now),
        SourceTask(
          externalId: "c.2", name: "Step", parentExternalId: "g.2", status: .completed,
          completedAt: now),
      ]))
    let clone = try task(ws, "c.2")
    #expect(clone.occurrenceOf == (try task(ws, "c")).id)
    #expect(clone.parentTaskID == (try task(ws, "g.2")).id)
  }

  @Test func reimportWithTheSameIdentityMapKeepsEveryID() {
    let source = snapshot(
      [SourceTask(externalId: "x", name: "A", projectExternalId: "p")],
      projects: [SourceProject(externalId: "p", name: "P")])
    var identities = IdentityMap()
    let first = run(source, identities: &identities)
    let second = run(source, identities: &identities)
    #expect(first.tasks.map(\.id) == second.tasks.map(\.id))
    #expect(first.projects.map(\.id) == second.projects.map(\.id))
    #expect(first.lines.map(\.id) == second.lines.map(\.id))
    #expect(first.artifacts.map(\.id) == second.artifacts.map(\.id))
    #expect(first.notes.map(\.id) == second.notes.map(\.id))
    #expect(first.tags.map(\.id) == second.tags.map(\.id))
  }

  @Test func artifactsResolveLinesAndNotesAndUnknownLineKeysAreReported() throws {
    let ws = run(snapshot([]))
    let partita = try #require(ws.artifacts.first { $0.key == "a26-02" })
    #expect(partita.lineIDs == [try #require(ws.lines.first).id])
    #expect(partita.noteID == ws.notes.first?.id)
    #expect(ws.issues.contains(.unknownLineKey("cello", in: "a26-09")))
  }

  @Test func refsCarryProviderAndLastSeen() throws {
    let ws = run(snapshot([SourceTask(externalId: "x", name: "A")]))
    #expect(
      try task(ws, "x").refs == [ExternalRef(provider: .omnifocus, externalId: "x", lastSeen: now)])
    #expect(
      ws.lines.first?.refs == [
        ExternalRef(provider: .obsidian, externalId: "violin", lastSeen: now)
      ])
    #expect(ws.timeZone.identifier == "Europe/Moscow")
  }

  // MARK: Default times (S4-3a; owner, 2026-10-28)

  let readTimes = DefaultTimeSettings(
    due: TimeOfDay(hour: 17, minute: 0), defer: TimeOfDay(hour: 6, minute: 0),
    planned: TimeOfDay(hour: 9, minute: 0))
  let storedTimes = DefaultTimeSettings(
    due: TimeOfDay(hour: 18, minute: 0), defer: TimeOfDay(hour: 0, minute: 0),
    planned: TimeOfDay(hour: 8, minute: 30))

  @Test func readDefaultTimesReplaceTheStoredOnes() {
    let ws = run(
      snapshot([], defaultTimes: readTimes),
      stored: Workspace(timeZone: .gmt, defaultTimeSettings: storedTimes))
    #expect(ws.defaultTimeSettings == readTimes)
    #expect(!ws.issues.contains(.defaultTimesNotRead))
  }

  @Test func unreadDefaultTimesKeepTheStoredOnesAndSaySo() {
    let ws = run(
      snapshot([], defaultTimes: nil),
      stored: Workspace(timeZone: .gmt, defaultTimeSettings: storedTimes))
    #expect(ws.defaultTimeSettings == storedTimes)
    #expect(ws.issues.filter { $0 == .defaultTimesNotRead }.count == 1)
  }

  @Test func unreadDefaultTimesWithNoneStoredLeaveOnlyMidnightDateOnly() throws {
    let ws = run(snapshot([], defaultTimes: nil), stored: Workspace(timeZone: .gmt))
    #expect(ws.defaultTimeSettings == DefaultTimeSettings())
    #expect(ws.issues.contains(.defaultTimesNotRead))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = ws.timeZone
    let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 1)))
    #expect(ws.defaultTimes.isDateOnly(day, kind: .due))
    #expect(!ws.defaultTimes.isDateOnly(day.addingTimeInterval(17 * 3600), kind: .due))
  }

  @Test func aMissingPlannedTimeAloneIsTakenAsItIs() {
    let read = DefaultTimeSettings(due: readTimes.due, defer: readTimes.defer)
    let ws = run(
      snapshot([], defaultTimes: read),
      stored: Workspace(timeZone: .gmt, defaultTimeSettings: storedTimes))
    #expect(ws.defaultTimeSettings == read)
    #expect(ws.defaultTimeSettings.planned == nil)
    #expect(!ws.issues.contains(.defaultTimesNotRead))
  }

  @Test func defaultTimesAreReadInTheWorkspaceZone() throws {
    let ws = run(snapshot([], defaultTimes: readTimes))
    #expect(ws.defaultTimes.timeZone == ws.timeZone)
    #expect(ws.defaultTimes.timeZone.identifier == "Europe/Moscow")
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = ws.timeZone
    let five = try #require(
      calendar.date(from: DateComponents(year: 2026, month: 10, day: 1, hour: 17)))
    #expect(ws.defaultTimes.isDateOnly(five, kind: .due))
  }

  /// S4-4c-3: the window start is kept like the default times, so a snapshot that cannot say
  /// it never turns "no completions since" back into "no activity yet".
  @Test func theImporterTakesTheWindowStartAndKeepsTheStoredOneWhenTheSourceHasNone() {
    let since = Date(timeIntervalSince1970: 1_780_000_000)
    let read = run(snapshot([], completedSince: since))
    #expect(read.completedSince == since)
    #expect(run(snapshot([]), stored: read).completedSince == since)
    #expect(run(snapshot([])).completedSince == nil)
  }
}
