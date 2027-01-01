import Foundation

/// Turns provider snapshots into a `Workspace`: assigns MoonShine ids, resolves references,
/// maps lines and marks repeat occurrences. Pure; the store persists the result.
public struct Importer: Sendable {
  /// Top-level tag groups whose children are task attributes, not lines (snapshot-contract).
  /// They are the owner's labels, so they come from the mapping file in the data folder (Demo
  /// has its own invented set); no default, so every caller names them.
  public let metaTagGroups: Set<String>

  public init(metaTagGroups: Set<String>) {
    self.metaTagGroups = metaTagGroups
  }

  /// `stored` is what the store holds now, in stored order. Its lines stand in for the lines
  /// the vault could not read (`VaultLines`), and its notes and artifacts for those the read
  /// saw and could not use (`VaultUnread`), so an unclean read never drops anything. No
  /// default: leaving it out would drop every stored line, note and artifact.
  /// `approvedLineRemovals` is the set the owner approved for removal (S4-4e); no default,
  /// so every caller says whether it carries one.
  public func makeWorkspace(
    tasks source: TaskSourceSnapshot, vault: VaultSnapshot, stored: Workspace,
    approvedLineRemovals: Set<LineKey>, identities: inout IdentityMap, now: Date
  ) -> Workspace {
    func ref(_ provider: ProviderID, _ externalId: String) -> ExternalRef {
      ExternalRef(provider: provider, externalId: externalId, lastSeen: now)
    }
    func taskRef(_ externalId: String) -> ExternalRef { ref(source.provider, externalId) }
    var issues = vault.issues

    // Vault: notes, lines, artifacts.
    let readNotes = vault.notes.map { note in
      NoteRef(
        id: identities.id(for: ref(.obsidian, note.path), now: now),
        refs: [ref(.obsidian, note.path)], path: note.path, title: note.title, type: note.type,
        scale: note.scale, period: note.period, parentLink: note.parentLink,
        lineKey: note.lineKey, status: note.status, essence: note.essence,
        targetYears: note.targetYears, focusArtifacts: note.focusArtifacts)
    }
    // A stored note leaves only when its file is gone. One the read saw and could not use
    // stays as it was: unread (the reader has reported why) or no longer recognised (reported
    // here, since only the store knows it was a note).
    let readNoteIDs = Set(readNotes.map(\.id))
    var carriedNotes: [NoteRef] = []
    for note in stored.notes where !readNoteIDs.contains(note.id) {
      // An incomplete artifact list also says the file exists.
      if !vault.isRead || vault.unread.covers(note.path)
        || vault.unread.artifactLists.contains(note.path)
      {
        carriedNotes.append(note)
      } else if vault.unread.notRecognised.contains(note.path) {
        carriedNotes.append(note)
        issues.append(
          .vault(path: note.path, line: nil, problem: VaultProblem(.noteNotRecognised)))
      }
    }
    let notes =
      carriedNotes.isEmpty ? readNotes : (readNotes + carriedNotes).sorted { $0.path < $1.path }
    let read = vault.lines.read.map { line in
      Line(
        id: identities.id(for: ref(.obsidian, line.key.rawValue), now: now),
        refs: [ref(.obsidian, line.key.rawValue)], key: line.key, name: line.name,
        emoji: line.emoji, block: line.block, state: line.state,
        budgetHoursPerWeek: line.budgetHoursPerWeek, parentLink: line.parentLink,
        taskRules: line.taskRules, foundation: line.foundation,
        floorHoursPerDay: line.floorHoursPerDay, language: line.language, essence: line.essence)
    }
    // Only a clean read may drop a line, and it takes the order from the note. Otherwise every
    // stored line keeps its position (updated when read, as it was when not, so it still maps
    // tasks and the merge never soft-deletes it); lines new to the store follow in note order.
    // A held removal (S4-4e) builds the lines the same way, minus the leaving lines it does not
    // hold, which go as on a clean read.
    let readByID = Dictionary(read.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let storedLines = stored.lines
    let storedIDs = Set(storedLines.map(\.id))
    let held = Self.heldLineRemovals(vault: vault, stored: stored)
    let holds = !held.isEmpty && Set(held) != approvedLineRemovals
    let readKeys = Set(vault.lines.read.map(\.key))
    var lines =
      vault.lines.isComplete && !holds
      ? read
      : storedLines.map { readByID[$0.id] ?? $0 } + read.filter { !storedIDs.contains($0.id) }
    if holds {
      let heldKeys = Set(held)
      lines = lines.filter { readKeys.contains($0.key) || heldKeys.contains($0.key) }
      issues.append(.lineRemovalHeld(held))
    } else if !vault.lines.isComplete {
      // An unclean read decides nothing about a hold: it stands, without the lines read again.
      let carried = stored.lineRemovalHeldKeys.filter { !readKeys.contains($0) }
      if !carried.isEmpty { issues.append(.lineRemovalHeld(carried)) }
    }
    let lineByKey = Dictionary(
      lines.map { ($0.key, $0.id) }, uniquingKeysWith: { first, _ in first })
    let noteByPath = Dictionary(
      notes.map { ($0.path, $0.id) }, uniquingKeysWith: { first, _ in first })
    let readArtifacts = vault.artifacts.map { artifact in
      for key in artifact.lineKeys where lineByKey[key] == nil {
        issues.append(.unknownLineKey(key, in: artifact.key))
      }
      // One identity per appearance: an artifact carried into a later period keeps its key.
      let appearance = ref(.obsidian, "\(artifact.key)@\(artifact.periodKey)")
      return Artifact(
        id: identities.id(for: appearance, now: now), refs: [appearance], key: artifact.key,
        title: artifact.title, lineIDs: artifact.lineKeys.compactMap { lineByKey[$0] },
        status: artifact.status, priority: artifact.priority,
        noteID: noteByPath[artifact.notePath], done: artifact.done,
        carriedTo: artifact.carriedTo, serves: artifact.serves)
    }
    let artifacts = Self.artifacts(
      read: readArtifacts, stored: stored, notes: notes, carriedNotes: carriedNotes, vault: vault)

    // Tags: meta = a group from `metaTagGroups` or any tag under one.
    let sourceTags = Dictionary(
      source.tags.map { ($0.externalId, $0) }, uniquingKeysWith: { first, _ in first })
    func isMeta(_ tag: SourceTag) -> Bool {
      var current: SourceTag? = tag
      while let tag = current {
        if tag.parentExternalId == nil && metaTagGroups.contains(tag.name) { return true }
        current = tag.parentExternalId.flatMap { sourceTags[$0] }
      }
      return false
    }
    let tags = source.tags.map { tag in
      Tag(
        id: identities.id(for: taskRef(tag.externalId), now: now),
        refs: [taskRef(tag.externalId)], name: tag.name,
        parentID: tag.parentExternalId.map { identities.id(for: taskRef($0), now: now) },
        isMeta: isMeta(tag))
    }
    func lineTagNames(_ externalIds: [String]) -> [String] {
      externalIds.compactMap { sourceTags[$0] }.filter { !isMeta($0) }.map(\.name)
    }

    // Projects and tasks.
    let mapper = LineMapper(lines: lines)
    issues += mapper.issues
    var contexts: [String: ProjectContext] = [:]
    let projects = source.projects.map { project in
      let context = ProjectContext(
        name: project.name, tagNames: lineTagNames(project.tagExternalIds),
        topLevelFolder: project.folderPath.first)
      contexts[project.externalId] = context
      return Project(
        id: identities.id(for: taskRef(project.externalId), now: now),
        refs: [taskRef(project.externalId)], title: project.name, status: project.status,
        tagIDs: project.tagExternalIds.map { identities.id(for: taskRef($0), now: now) },
        line: mapper.assign(project: context), dueAt: project.dueAt)
    }
    let taskIds = Set(source.tasks.map(\.externalId))
    let tasks = source.tasks.map { task in
      let liveExternalId = task.repeatOfExternalId ?? Self.liveId(of: task.externalId, in: taskIds)
      return TaskItem(
        id: identities.id(for: taskRef(task.externalId), now: now),
        refs: [taskRef(task.externalId)], title: task.name,
        projectID: task.projectExternalId.map { identities.id(for: taskRef($0), now: now) },
        parentTaskID: task.parentExternalId.map { identities.id(for: taskRef($0), now: now) },
        tagIDs: task.tagExternalIds.map { identities.id(for: taskRef($0), now: now) },
        status: task.status, flagged: task.flagged, plannedAt: task.plannedAt,
        deferUntil: task.deferUntil, dueAt: task.dueAt,
        effectivePlannedAt: task.effectivePlannedAt, effectiveDeferUntil: task.effectiveDeferUntil,
        effectiveDueAt: task.effectiveDueAt, estimateMinutes: task.estimateMinutes,
        completedAt: task.completedAt, modifiedAt: task.modifiedAt,
        occurrenceOf: liveExternalId.map { identities.id(for: taskRef($0), now: now) },
        line: mapper.assign(
          taskTags: lineTagNames(task.tagExternalIds),
          project: task.projectExternalId.flatMap { contexts[$0] }),
        repeats: task.repeats)
    }

    // Absent default times mean the provider could not read them (snapshot-contract.md § Default
    // times): the stored ones stay, as stored lines do, and the issue says why (owner,
    // 2026-10-28). A missing `planned` alone is an older OmniFocus and is taken as it is.
    if source.defaultTimes == nil { issues.append(.defaultTimesNotRead) }
    return Workspace(
      timeZone: source.timeZone,
      defaultTimeSettings: source.defaultTimes ?? stored.defaultTimeSettings, lines: lines,
      artifacts: artifacts, notes: notes, projects: projects, tasks: tasks, tags: tags,
      issues: issues, completedSince: source.completedSince ?? stored.completedSince,
      // Only a read that found exactly one marked note says which it is (U-4); a moved marker
      // re-points it, and any other read keeps what was stored.
      budgetNoteID: vault.budgetNote.map { noteByPath[$0] } ?? stored.budgetNoteID,
      activeLines: Self.activeLines(vault.activeLines, stored: stored.activeLines),
      planRead: Self.planRead(vault: vault, lines: lines))
  }

  /// The record of the plan (BH) takes only a clean read of the budget note, and the lines as
  /// this import stores them: under a held removal, the held lines as stored, in stored order
  /// (owner, 2026-12-25, `bh-decisions.md` 1).
  static func planRead(vault: VaultSnapshot, lines: [Line]) -> PlanRead? {
    guard vault.isRead, vault.budgetNote != nil, vault.lines.isComplete else { return nil }
    return PlanRead(
      lines: lines.map {
        LinePlan(
          lineID: $0.id, state: $0.state, budgetHoursPerWeek: $0.budgetHoursPerWeek,
          floorHoursPerDay: $0.floorHoursPerDay)
      }, sleep: vault.sleep)
  }

  /// The budget note read without `active_lines` clears the rule; one not read, or an invalid
  /// value, keeps the stored rule (R1).
  static func activeLines(_ read: ActiveLinesRead, stored: ActiveLines?) -> ActiveLines? {
    switch read {
    case .kept: stored
    case .none: nil
    case .rule(let rule): rule
    }
  }

  /// The artifacts read, plus the stored ones the read could not see: those of a carried note
  /// and those of a note whose `artifacts:` list was not read in full. A carried appearance
  /// stays whatever is read elsewhere; only the same appearance read again replaces it. A note
  /// with anything carried, or with an incomplete list, keeps its stored positions (updated in
  /// place, new items last); every other note takes the order of the read. With anything
  /// carried, the notes' artifacts follow each other in note path order.
  private static func artifacts(
    read: [Artifact], stored: Workspace, notes: [NoteRef], carriedNotes: [NoteRef],
    vault: VaultSnapshot
  ) -> [Artifact] {
    let readByID = Dictionary(read.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let noteByID = Dictionary(notes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let carriedNoteIDs = Set(carriedNotes.map(\.id))
    func keepsUnread(_ noteID: NoteID?) -> Bool {
      guard let note = noteID.flatMap({ noteByID[$0] }) else { return false }
      return carriedNoteIDs.contains(note.id) || vault.unread.artifactLists.contains(note.path)
    }
    let carried = stored.artifacts.filter { old in
      readByID[old.id] == nil && (!vault.isRead || keepsUnread(old.noteID))
    }
    guard !carried.isEmpty, !read.isEmpty else { return read + carried }
    let carriedIDs = Set(carried.map(\.id))
    var noteIDs: [NoteID?] = []
    for noteID in (read + carried).map(\.noteID) where !noteIDs.contains(noteID) {
      noteIDs.append(noteID)
    }
    func path(_ noteID: NoteID?) -> String? { noteID.flatMap { noteByID[$0]?.path } }
    return noteIDs.sorted { path($0) ?? "" < path($1) ?? "" }.flatMap { noteID -> [Artifact] in
      let mine = read.filter { $0.noteID == noteID }
      guard keepsUnread(noteID) else { return mine }
      let kept = stored.artifacts.filter { $0.noteID == noteID }
      let keptIDs = Set(kept.map(\.id))
      return kept.compactMap { old in
        readByID[old.id].flatMap { $0.noteID == noteID ? $0 : nil }
          ?? (carriedIDs.contains(old.id) ? old : nil)
      } + mine.filter { !keptIDs.contains($0.id) }
    }
  }

  /// More lines than this leaving the budget note in one clean read wait for the owner.
  public static let massLineRemovalLimit = 3

  /// The stored lines whose removal this read holds, in stored order (S4-4e): only a clean
  /// read removes lines, so only a clean read holds. More than the limit leaving are held; a
  /// set held before stays held, as far as it is still leaving, until approved or back.
  public static func heldLineRemovals(vault: VaultSnapshot, stored: Workspace) -> [LineKey] {
    guard vault.lines.isComplete else { return [] }
    let readKeys = Set(vault.lines.read.map(\.key))
    let leaving = stored.lines.map(\.key).filter { !readKeys.contains($0) }
    guard leaving.count <= massLineRemovalLimit else { return leaving }
    let heldBefore = Set(stored.lineRemovalHeldKeys)
    return leaving.filter { heldBefore.contains($0) }
  }

  /// OmniFocus names a completed occurrence `<liveId>.<n>`; only trusted when the live task exists.
  static func liveId(of externalId: String, in known: Set<String>) -> String? {
    guard let dot = externalId.lastIndex(of: "."),
      externalId[externalId.index(after: dot)...].allSatisfy(\.isNumber),
      dot < externalId.index(before: externalId.endIndex)
    else { return nil }
    let live = String(externalId[..<dot])
    return known.contains(live) ? live : nil
  }
}

/// The provider returned changes only; merging them as a full import would soft-delete
/// everything outside the delta.
public struct PartialSnapshotError: Error, Equatable, Sendable {
  public let modifiedSince: Date

  public init(modifiedSince: Date) { self.modifiedSince = modifiedSince }
}

extension Workspace {
  /// How many of `groups` a top-level tag has the name of: "n of m groups found" (S4-4c-2).
  /// Counted from the names, not the stored meta flags, which the last import set under the
  /// mapping it read then; so a misspelt group finds none, and n never exceeds m.
  public func groupsFound(_ groups: Set<String>) -> Int {
    groups.intersection(tags.filter { $0.parentID == nil }.map(\.name)).count
  }
}

/// One pass over the hours' sources, the workbook's step and then aTimeLogger's (U-17).
public struct HoursPass: Equatable, Sendable {
  /// The start of the run that read them, an import's or the hours' own: a source chosen at or
  /// before it is the one read (U-8).
  public let startedAt: Date
  public let finishedAt: Date
  /// The same run committed the tasks and the vault.
  public let committed: Bool
  /// A step stored a change, so the stored time rows differ.
  public let changed: Bool

  public init(startedAt: Date, finishedAt: Date, committed: Bool, changed: Bool) {
    self.startedAt = startedAt
    self.finishedAt = finishedAt
    self.committed = committed
    self.changed = changed
  }
}

/// What the passes over the hours left, read in one call so a reader never pairs one pass's
/// status with another's time (U-17, PR #141 round 1).
public struct HoursState: Equatable, Sendable {
  public let workbook: WorkbookStatus?
  public let timeLog: TimeLogStatus?
  /// What the last step that stored a whole read of the exports said of the phone's days (TD).
  public let timeLogDays: TimeLogExportDays?
  public let read: HoursPass?
  /// The last pass that read a source or found it as stored (`ImportService.hoursUpdated`).
  public let updated: HoursPass?
  public let storeUnreadable: Bool
  /// Counts the passes in this process that stored a change. A reader that compares it with the
  /// count it last applied misses none, however many passes ran in between.
  public let changes: Int
}

/// What one step of the pass over the hours did (U-17).
public enum HoursStepOutcome: Equatable, Sendable {
  /// No source, or it could not be read or stored.
  case notRead
  /// Read and stored with no change, or found as stored: the stamps and lines were recorded.
  case current
  case changed
}

/// An hours run found no committed workspace: no lines to map the hours to (U-17).
public struct NothingCommitted: Error, Equatable, Sendable {
  public init() {}
}

/// Reads both providers, builds the workspace with the store's identities and commits it.
public actor ImportService {
  public let tasks: any TaskProvider
  public let notes: any NoteProvider
  public let store: any Store
  public let importer: Importer
  /// The import path's only clock; a signal's time is read from it too.
  public let clock: ImportClock
  private var current: Task<Workspace, any Error>?
  /// The queued follow-up, the request it records and whether it reads the hours alone (U-17),
  /// read when it starts.
  private var followUp: (task: Task<Workspace, any Error>, request: ImportRequest, hoursOnly: Bool)?
  /// Requests waiting on the queued follow-up run (observable by tests).
  private(set) var followUpRequests = 0
  /// The zone the vault is first read in, before the task snapshot says its own; no default:
  /// every caller says it (S4-4d).
  public let vaultTimeZone: @Sendable () -> TimeZone
  /// The held lines the owner approved for removal; memory only, lost on quit (S4-4e).
  public private(set) var approvedLineRemovals: Set<LineKey> = []
  /// An import read the approval and kept it, because its read of the budget note was not
  /// complete (S4-4d). Cleared with the approval and by a new one.
  public private(set) var approvalKeptByIncompleteRead = false
  /// The hours workbook (X4); nil where there is none (Demo). No default: every caller says it.
  public let workbook: (any TimeSource)?
  /// The last workbook step's outcome; memory only. Nil before the first, and with no workbook.
  public private(set) var workbookStatus: WorkbookStatus?
  /// What the last stored read saw: both stamps and the lines; memory only, so the first import
  /// after a launch reads the workbook.
  private var workbookKey: WorkbookKey?
  /// aTimeLogger's exports (spec AT); nil where there are none (Demo, and every test that does
  /// not name them). Live's environment names them, with no default (`AppEnvironment.make`).
  public let timeLog: (any TimeLogSource)?
  /// The last aTimeLogger step's outcome; memory only. Nil before the first, and with none.
  public private(set) var timeLogStatus: TimeLogStatus?
  /// What the last stored read saw, as `workbookKey`; memory only.
  private var timeLogKey: TimeLogKey?
  /// The exports' times and days from the last step that stored a whole read (TD); memory only,
  /// since the first import after a launch reads the exports. Any other step keeps it.
  public private(set) var timeLogDays: TimeLogExportDays?
  /// The last pass over the hours (U-17); memory only, as the steps' statuses. Nil before one.
  public private(set) var hoursPass: HoursPass?
  /// The last attempt at that pass could not read the stored lines: the store failed. A pass
  /// clears it.
  public private(set) var hoursStoreUnreadable = false
  /// The passes that stored a change (`HoursState.changes`).
  private var hoursChanges = 0
  /// The last pass in which a step read its source or found it as stored: `Hours updated …` and
  /// the copied week's date count from it, never from a pass whose sources were all refused or
  /// not chosen (PR #141 round 1, the owner's decisions). Nil before one.
  public private(set) var hoursUpdated: HoursPass?

  public var hoursState: HoursState {
    HoursState(
      workbook: workbookStatus, timeLog: timeLogStatus, timeLogDays: timeLogDays,
      read: hoursPass, updated: hoursUpdated, storeUnreadable: hoursStoreUnreadable,
      changes: hoursChanges)
  }

  public init(
    tasks: any TaskProvider, notes: any NoteProvider, store: any Store,
    importer: Importer, vaultTimeZone: @escaping @Sendable () -> TimeZone,
    workbook: (any TimeSource)?, timeLog: (any TimeLogSource)? = nil,
    clock: ImportClock = .system
  ) {
    self.tasks = tasks
    self.notes = notes
    self.store = store
    self.importer = importer
    self.vaultTimeZone = vaultTimeZone
    self.workbook = workbook
    self.timeLog = timeLog
    self.clock = clock
  }

  /// The aTimeLogger step (spec AT), after the workbook's, by the same rules: the stamps before
  /// the read, the key recorded only once the store took the change and forgotten by a step that
  /// did not store, and it never throws.
  @discardableResult
  public func importTimeLog(lines: [LineKey: LineID]) async -> HoursStepOutcome {
    guard let timeLog else { return .notRead }
    guard
      let step = await TimeLogStep.run(
        timeLog, store: store, lines: lines, recorded: timeLogKey, now: clock.wall)
    else { return .current }
    timeLogStatus = step.status
    timeLogKey = step.key
    guard case .stored(let counts) = step.status else { return .notRead }
    if let imported = step.imported, imported.isComplete { timeLogDays = imported.exports }
    return counts.inserted + counts.replaced + counts.removed > 0 ? .changed : .current
  }

  /// The workbook step (spec X4), after a task import committed, after one that did not, and
  /// alone (U-17); its own method (owner, 2026-12-05). The stamps are taken before the read: a
  /// save during the read leaves a newer stamp than the one recorded, so the next import reads
  /// again. The key is recorded only once the store took the change, and a step that did not
  /// store forgets it, so the next import reads again even when the file comes back as it was
  /// (PR #88 round 1). It never throws: the task import stands either way. Not single-flight on
  /// its own: its callers are the import's, which is single-flight, the hours alone included.
  @discardableResult
  public func importWorkbook(lines: [LineKey: LineID]) async -> HoursStepOutcome {
    guard let workbook else { return .notRead }
    guard
      let step = await WorkbookStep.run(
        workbook, store: store, lines: lines, recorded: workbookKey, now: clock.wall)
    else { return .current }
    workbookStatus = step.status
    workbookKey = step.key
    guard case .stored(let counts) = step.status else { return .notRead }
    return counts.inserted + counts.replaced + counts.removed > 0 ? .changed : .current
  }

  /// The pass over the hours: the workbook's step, then aTimeLogger's (U-17).
  private func readHours(lines: [LineKey: LineID], startedAt: Date, committed: Bool) async {
    let book = await importWorkbook(lines: lines)
    let log = await importTimeLog(lines: lines)
    let changed = book == .changed || log == .changed
    let read = HoursPass(
      startedAt: startedAt, finishedAt: clock.wall(), committed: committed, changed: changed)
    hoursPass = read
    hoursStoreUnreadable = false
    if changed { hoursChanges += 1 }
    if book != .notRead || log != .notRead { hoursUpdated = read }
  }

  /// The pass on the stored lines, after an import that did not commit and for an hours run
  /// (U-17). Nil with nothing committed: no lines to map to, so nothing is read. A store that
  /// cannot be read is recorded and rethrown.
  private func readStoredHours(startedAt: Date) async throws -> Workspace? {
    let stored: Workspace
    do {
      guard try await store.identityMap().version > 0 else { return nil }
      stored = try await store.workspace()
    } catch {
      hoursStoreUnreadable = true
      throw error
    }
    await readHours(
      lines: WorkbookStoreChange.lines(stored.lines), startedAt: startedAt, committed: false)
    return stored
  }

  /// Whether the store holds a committed workspace, so an hours run has lines to map to (U-17).
  public func holdsCommittedWorkspace() async throws -> Bool {
    try await store.identityMap().version > 0
  }

  /// Full import. An incremental merge is decided after the S3a-1 measurements (S3a-2).
  /// Single-flight: imports run one at a time (identity map → workspace → commit is not atomic
  /// otherwise); requests arriving during an import share at most one follow-up run, which
  /// starts when the current one ends, so the latest provider state is still read. The follow-up
  /// records the request that queued it, unless a resign-active request joins it: then it records
  /// that one, with its own signal time (ADR-0011, 2026-11-04). It reads the clock when it starts.
  /// A request without a signal time is signalled when it reaches the service.
  /// `hoursOnly` reads the hours alone, on the stored lines (U-17), on the same single flight: a
  /// follow-up is full when any request in it is, and returns the stored workspace.
  @discardableResult
  public func run(_ request: ImportRequest, hoursOnly: Bool = false) async throws -> Workspace {
    let request =
      request.signalledAt == nil
      ? ImportRequest(trigger: request.trigger, signalledAt: clock.monotonic()) : request
    let task: Task<Workspace, any Error>
    if let queued = followUp {
      task = queued.task
      followUpRequests += 1
      followUp?.request = queued.request.joined(by: request)
      followUp?.hoursOnly = queued.hoursOnly && hoursOnly
    } else if let current {
      task = Task { [current] in
        _ = await current.result
        let next = promoteFollowUp() ?? (request, hoursOnly)
        return try await importOnce(next.request, hoursOnly: next.hoursOnly)
      }
      followUp = (task, request, hoursOnly)
      followUpRequests = 1
    } else {
      task = Task { try await importOnce(request, hoursOnly: hoursOnly) }
      current = task
    }
    let result = await task.result
    if current == task { current = nil }
    return try result.get()
  }

  /// Approves removing exactly `keys`; the next commit that holds exactly them removes them.
  public func approveLineRemovals(_ keys: Set<LineKey>) {
    approvedLineRemovals = keys
    approvalKeptByIncompleteRead = false
  }

  /// Returns the request the follow-up records, and whether it reads the hours alone.
  private func promoteFollowUp() -> (request: ImportRequest, hoursOnly: Bool)? {
    let next = followUp.map { ($0.request, $0.hoursOnly) }
    current = followUp?.task
    followUp = nil
    followUpRequests = 0
    return next
  }

  private func importOnce(_ request: ImportRequest, hoursOnly: Bool) async throws -> Workspace {
    let now = clock.wall()
    // The hours alone (U-17): no snapshot, no vault, no commit and no `imports` row.
    if hoursOnly {
      guard let stored = try await readStoredHours(startedAt: now) else {
        throw NothingCommitted()
      }
      return stored
    }
    var run = PendingImportRun(
      request: request, startedAt: now, started: clock.monotonic(), clock: clock)
    let approved = approvedLineRemovals
    do {
      async let taskSnapshot = tasks.snapshot(modifiedSince: nil)
      let first = vaultTimeZone()
      async let vaultSnapshot = notes.vault(timeZone: first)
      let (source, firstRead) = try await (taskSnapshot, vaultSnapshot)
      if let since = source.modifiedSince { throw PartialSnapshotError(modifiedSince: since) }
      // Periods follow `Workspace.timeZone`, the snapshot's: a read in another zone is read again.
      let vault =
        source.timeZone.identifier == first.identifier
        ? firstRead : await notes.vault(timeZone: source.timeZone)
      run.providerHeld = source.heldFor
      var identities = try await store.identityMap()
      // Read after the identity map: a commit in between bumps the version and this one fails.
      let stored = try await store.workspace()
      let workspace = importer.makeWorkspace(
        tasks: source, vault: vault, stored: stored, approvedLineRemovals: approved,
        identities: &identities.map, now: now)
      try await store.commit(
        workspace, identities: identities.map, expectedVersion: identities.version, at: now,
        run: run)
      // An approval does not outlive its hold: a clean read removed the approved set, or the
      // hold ended or changed. Only an incomplete read carries the hold, and keeps it; one given
      // during this import is for the next.
      if vault.lines.isComplete, approvedLineRemovals == approved {
        approvedLineRemovals = []
        approvalKeptByIncompleteRead = false
      } else if !vault.lines.isComplete, !approved.isEmpty, approvedLineRemovals == approved {
        approvalKeptByIncompleteRead = true
      }
      await readHours(
        lines: WorkbookStoreChange.lines(workspace.lines), startedAt: now, committed: true)
      return workspace
    } catch {
      // A record that cannot be written is dropped: the import's own error wins.
      try? await store.recordFailure(
        run, (error as? any ImportFailureKind)?.importFailure ?? .other)
      // The hours are not OmniFocus' (U-17): they are read on the stored lines, after the row,
      // so its duration stays the import's own.
      _ = try? await readStoredHours(startedAt: now)
      throw error
    }
  }
}
