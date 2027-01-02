import Foundation

/// A task manager (OmniFocus today). Read-only until the Act phase.
public protocol TaskProvider: Sendable {
  /// All items, or only those modified since the given date (incremental refresh).
  func snapshot(modifiedSince: Date?) async throws -> TaskSourceSnapshot
}

/// A notes vault (Obsidian today): lines, artifacts and horizon notes. Read-only until the Write
/// phase (ADR-0015).
public protocol NoteProvider: Sendable {
  /// One read, with periods in `timeZone`. It never throws: a vault that cannot be read at all
  /// is `VaultSnapshot.notRead` with a vault-wide problem, and the task import goes on
  /// (`docs/specs/phase-1-see.md`, S4).
  func vault(timeZone: TimeZone) async -> VaultSnapshot
}

/// The local store. The UI and services read only from here.
public protocol Store: Sendable {
  /// The identity map and the store version it was read at.
  func identityMap() async throws -> VersionedIdentityMap
  /// Applies a full import through `StoredWorkspace.merging(_:at:)` and saves the identities.
  /// Optimistic concurrency: throws `IdentityConflict` unless the store is still at
  /// `expectedVersion` (the version `identityMap()` returned); every commit bumps the version.
  /// `run` is finished and recorded inside the same write; a rejected commit records nothing.
  /// Only the measurement CLI passes nil.
  func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) async throws
  /// Records `run` as failed with `kind`, in a write of its own: no version bump, nothing else
  /// changed. A committed run is recorded only by `commit`.
  func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) async throws
  /// The newest import that committed; nil before the first.
  func lastCommittedImport() async throws -> ImportRun?
  /// The newest import recorded, committed or failed; nil before the first.
  func lastImportAttempt() async throws -> ImportRun?
  /// What services read: everything not removed from its provider.
  func workspace() async throws -> Workspace
  /// Everything kept, including history its providers no longer return.
  func stored() async throws -> StoredWorkspace

  /// Live time entries whose stored day is in `days`, by day, then `recordedAt`, then the order
  /// their change listed them. A row that does not read back through `TimeEntry.validated` is
  /// in `problems`, never thrown and never left out (spec LT2a).
  func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry>
  /// Live day boundaries, by the same rules through `DayBoundary.validated`.
  func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary>
  /// One command's time rows in one transaction: removals first, then inserts. Throws
  /// `TimeChangeRefused` and writes nothing when any part is refused. Neither bumps nor checks
  /// the import's version.
  func apply(_ change: TimeChange, at now: Date) async throws

  /// One command (ADR-0013): its time rows and its row of the activity log in one transaction.
  /// An id already stored writes nothing: `alreadyDone` for the same rows with the same values,
  /// `alreadyUndone` for a command undone since. Throws `CommandRefused` and writes nothing, no log
  /// row either, when any part is refused.
  func run(_ command: CommandRun, at now: Date) async throws -> CommandOutcome
  /// Removes exactly the rows the command inserted and marks it undone, in one transaction.
  /// Refused as a whole when one of them is no longer live.
  func undo(_ id: CommandID, at now: Date) async throws -> CommandOutcome
  /// The activity log, the last command run first (the order written, whatever the clock said);
  /// `limit` is held to 1…200. A row that does not read keeps its place.
  func commands(limit: Int) async throws -> [CommandLogItem]
}

/// The local store's captures (ADR-0013; spec LT3, plan revision 2 § 3.6), beside `Store`: the
/// stores that keep them conform to both. A capture is hard-deleted, never soft-removed and never
/// in the `changes` log. `Store.run` deletes the capture its command names, in its transaction.
public protocol CaptureStore: Sendable {
  /// Stores `capture` and deletes `replaced` in one transaction, so one text is one capture. The
  /// same id with the same text writes nothing; the same id with another text throws
  /// `CaptureRefused.otherText` and writes nothing.
  func saveCapture(_ capture: Capture, replacing replaced: CaptureID?) async throws
  /// Marks a capture `interpreted` at `now` and keeps `reply` beside its text; an id no longer
  /// stored writes nothing and is no error.
  func markInterpreted(_ id: CaptureID, at now: Date, reply: KeptReply) async throws
  /// The newest captures, at most `limit` held to 1…`OpenCaptures.maxListed`, and the count of all.
  func openCaptures(limit: Int) async throws -> OpenCaptures
  /// The owner's Discard. An id no longer stored writes nothing.
  func deleteCapture(_ id: CaptureID) async throws
  /// Deletes every `interpreted` capture read before `date`; a `new` one is never purged. Returns
  /// how many it deleted.
  func purgeCaptures(interpretedBefore date: Date) async throws -> Int
}

/// The chosen rows of `Every day` (U-19b), beside `Store` as `CaptureStore` is: the store's own data,
/// in every backup copy, each write in `changes`, which holds ids only.
public protocol EveryDayStore: Sendable {
  /// Every row, switched off too, by order, then id. One that does not read back is counted, never
  /// thrown.
  func everyDayRows() async throws -> EveryDayRows
  /// Writes this row and no other; the same row again writes nothing.
  func saveEveryDayRow(_ row: EveryDayRow, at now: Date) async throws
}

// MARK: - Time rows (spec LT2a)

/// A value with the id its writer gave it: the caller owns the ids, so an undo can name exactly
/// the rows it inserted.
public struct Identified<Value: Hashable & Sendable>: Hashable, Sendable {
  public let id: EntityID<Value>
  public let value: Value

  public init(_ value: Value, id: EntityID<Value> = .generate()) {
    self.id = id
    self.value = value
  }
}

/// A live time row: its id, its value and the `now` of the change that wrote it, to the
/// millisecond (as the store keeps every instant).
public struct StoredRow<Value: Hashable & Sendable>: Hashable, Sendable {
  public let id: EntityID<Value>
  public let value: Value
  public let recordedAt: Date

  public init(id: EntityID<Value>, value: Value, recordedAt: Date) {
    self.id = id
    self.value = value
    self.recordedAt = recordedAt
  }
}

/// Why a stored time row does not read back: a kind, never a value (CLAUDE.md rule 5).
public enum TimeRowProblem: Error, Hashable, Sendable {
  case entry(TimeEntryProblem)
  case boundary(DayBoundaryProblem)
  /// A column with an unknown text, the wrong type or a value no Swift value has; its name only.
  case unreadable(column: String)
}

/// A live row that does not read back. It stays stored and blocks its source key, so it is
/// named by id: a change can remove it.
public struct UnreadableRow<Value>: Hashable, Sendable {
  public let id: EntityID<Value>
  /// Nil when the day itself does not read.
  public let day: LocalDay?
  public let problem: TimeRowProblem

  public init(id: EntityID<Value>, day: LocalDay?, problem: TimeRowProblem) {
    self.id = id
    self.day = day
    self.problem = problem
  }
}

public struct TimeRows<Value: Hashable & Sendable>: Hashable, Sendable {
  public let rows: [StoredRow<Value>]
  public let problems: [UnreadableRow<Value>]

  public init(rows: [StoredRow<Value>], problems: [UnreadableRow<Value>] = []) {
    self.rows = rows
    self.problems = problems
  }
}

/// The time rows one command writes. A removal hides a row and keeps it (ADR-0002). Its id is
/// never inserted again: only a restore, an undo's, brings the same row back (owner, 2026-11-29;
/// U-19a). Applied as removals, then restores, then inserts.
public struct TimeChange: Hashable, Sendable {
  public var removedEntries: [TimeEntryID]
  public var removedBoundaries: [DayBoundaryID]
  /// Removed entries brought back, with their ids and values (U-19a).
  public var restoredEntries: [TimeEntryID]
  /// Removed boundaries brought back the same way (U-19b).
  public var restoredBoundaries: [DayBoundaryID]
  public var insertedEntries: [Identified<TimeEntry>]
  public var insertedBoundaries: [Identified<DayBoundary>]

  public init(
    removedEntries: [TimeEntryID] = [], removedBoundaries: [DayBoundaryID] = [],
    restoredEntries: [TimeEntryID] = [], restoredBoundaries: [DayBoundaryID] = [],
    insertedEntries: [Identified<TimeEntry>] = [],
    insertedBoundaries: [Identified<DayBoundary>] = []
  ) {
    self.removedEntries = removedEntries
    self.removedBoundaries = removedBoundaries
    self.restoredEntries = restoredEntries
    self.restoredBoundaries = restoredBoundaries
    self.insertedEntries = insertedEntries
    self.insertedBoundaries = insertedBoundaries
  }

  public var isEmpty: Bool {
    removedEntries.isEmpty && removedBoundaries.isEmpty && restoredEntries.isEmpty
      && restoredBoundaries.isEmpty && insertedEntries.isEmpty && insertedBoundaries.isEmpty
  }

  /// What the change refuses on its own, before the stored rows are looked at: a derived entry,
  /// an id removed twice, an id inserted twice, a source key inserted twice.
  public var conflict: TimeChangeRefused? {
    func repeats<Element: Hashable>(_ elements: [Element]) -> Bool {
      Set(elements).count != elements.count
    }
    if insertedEntries.contains(where: { $0.value.source.side == .derived }) {
      return .derivedEntry
    }
    if repeats(removedEntries) || repeats(removedBoundaries) || repeats(restoredEntries)
      || repeats(restoredBoundaries)
      || !Set(removedEntries).isDisjoint(with: restoredEntries)
      || !Set(removedBoundaries).isDisjoint(with: restoredBoundaries)
    {
      return .notStored
    }
    if repeats(insertedEntries.map(\.id)) || repeats(insertedBoundaries.map(\.id)) {
      return .idTaken
    }
    let keys = insertedEntries.compactMap(\.value.sourceKey)
    let boundaryKeys = insertedBoundaries.compactMap(\.value.sourceKey)
    if repeats(keys) || repeats(boundaryKeys) { return .sourceKeyTaken }
    return nil
  }
}

/// Why a whole `TimeChange` was refused: a kind, never an id or a value.
public enum TimeChangeRefused: String, Error, Hashable, Sendable {
  /// A removal names no live row, or names one twice.
  case notStored
  /// An insert reuses a stored id (a removed row's too), or one id twice.
  case idTaken
  /// An insert's source key is a live row's (after the change's removals), or another insert's.
  case sourceKeyTaken
  /// A derived entry is computed when read, never stored (spec, `omnifocusEstimate`).
  case derivedEntry
}

public struct VersionedIdentityMap: Sendable {
  public var map: IdentityMap
  /// 0 for an empty store; +1 on every commit.
  public let version: Int

  public init(map: IdentityMap, version: Int) {
    self.map = map
    self.version = version
  }
}

/// A commit built from an identity map another commit has since replaced. Its ids may
/// disagree with the stored ones, so it is rejected instead of merged.
public struct IdentityConflict: Error, Equatable, Sendable {
  public let expectedVersion: Int
  public let actualVersion: Int

  public init(expectedVersion: Int, actualVersion: Int) {
    self.expectedVersion = expectedVersion
    self.actualVersion = actualVersion
  }
}

// MARK: - Task-manager records, keyed by the provider's own ids

public struct TaskSourceSnapshot: Sendable {
  public let provider: ProviderID
  public let generatedAt: Date
  public let timeZone: TimeZone
  /// OmniFocus' default times; nil when the provider could not read them, which is not the
  /// same as a setting that is absent (`docs/discovery/snapshot-contract.md` § Default times).
  /// No default: every caller says it.
  public let defaultTimes: DefaultTimeSettings?
  /// nil = a complete snapshot; otherwise only tasks changed since this date. Only a
  /// complete snapshot may be merged as a full import (its absences soft-delete).
  public let modifiedSince: Date?
  public let tags: [SourceTag]
  public let projects: [SourceProject]
  public let tasks: [SourceTask]
  /// How long reading it held the source, as the provider measured it; nil = not measured.
  public let heldFor: Duration?
  /// The start of the window the completed tasks come from: the start of that day in
  /// `timeZone`. nil = not known, read as no window.
  public let completedSince: Date?

  public init(
    provider: ProviderID, generatedAt: Date, timeZone: TimeZone,
    defaultTimes: DefaultTimeSettings?, modifiedSince: Date? = nil, tags: [SourceTag],
    projects: [SourceProject], tasks: [SourceTask], heldFor: Duration? = nil,
    completedSince: Date? = nil
  ) {
    self.provider = provider
    self.generatedAt = generatedAt
    self.timeZone = timeZone
    self.defaultTimes = defaultTimes
    self.modifiedSince = modifiedSince
    self.tags = tags
    self.projects = projects
    self.tasks = tasks
    self.heldFor = heldFor
    self.completedSince = completedSince
  }
}

public struct SourceTag: Sendable {
  public let externalId: String
  public let name: String
  public let parentExternalId: String?

  public init(externalId: String, name: String, parentExternalId: String? = nil) {
    self.externalId = externalId
    self.name = name
    self.parentExternalId = parentExternalId
  }
}

public struct SourceProject: Sendable {
  public let externalId: String
  public let name: String
  public let status: ProjectStatus
  public let tagExternalIds: [String]
  /// Folder names from the top level down; the first one drives folder mapping.
  public let folderPath: [String]
  /// The project's own due date (U-5).
  public let dueAt: Date?

  public init(
    externalId: String, name: String, status: ProjectStatus = .active,
    tagExternalIds: [String] = [], folderPath: [String] = [], dueAt: Date? = nil
  ) {
    self.externalId = externalId
    self.name = name
    self.status = status
    self.tagExternalIds = tagExternalIds
    self.folderPath = folderPath
    self.dueAt = dueAt
  }
}

public struct SourceTask: Sendable {
  public let externalId: String
  public let name: String
  public let projectExternalId: String?
  public let parentExternalId: String?
  public let tagExternalIds: [String]
  public let status: TaskItemStatus
  public let flagged: Bool
  public let plannedAt: Date?
  public let deferUntil: Date?
  public let dueAt: Date?
  /// Computed by the provider from parents and project; nil = the own date.
  public let effectivePlannedAt: Date?
  public let effectiveDeferUntil: Date?
  public let effectiveDueAt: Date?
  public let estimateMinutes: Int?
  public let completedAt: Date?
  public let modifiedAt: Date?
  public let repeatOfExternalId: String?
  /// The task has a repetition rule (U-5).
  public let repeats: Bool

  public init(
    externalId: String, name: String, projectExternalId: String? = nil,
    parentExternalId: String? = nil, tagExternalIds: [String] = [],
    status: TaskItemStatus = .available, flagged: Bool = false, plannedAt: Date? = nil,
    deferUntil: Date? = nil, dueAt: Date? = nil, effectivePlannedAt: Date? = nil,
    effectiveDeferUntil: Date? = nil, effectiveDueAt: Date? = nil, estimateMinutes: Int? = nil,
    completedAt: Date? = nil, modifiedAt: Date? = nil, repeatOfExternalId: String? = nil,
    repeats: Bool = false
  ) {
    self.externalId = externalId
    self.name = name
    self.projectExternalId = projectExternalId
    self.parentExternalId = parentExternalId
    self.tagExternalIds = tagExternalIds
    self.status = status
    self.flagged = flagged
    self.plannedAt = plannedAt
    self.deferUntil = deferUntil
    self.dueAt = dueAt
    self.effectivePlannedAt = effectivePlannedAt ?? plannedAt
    self.effectiveDeferUntil = effectiveDeferUntil ?? deferUntil
    self.effectiveDueAt = effectiveDueAt ?? dueAt
    self.estimateMinutes = estimateMinutes
    self.completedAt = completedAt
    self.modifiedAt = modifiedAt
    self.repeatOfExternalId = repeatOfExternalId
    self.repeats = repeats
  }
}

// MARK: - Vault records

public struct VaultSnapshot: Equatable, Sendable {
  public let lines: VaultLines
  public let artifacts: [SourceArtifact]
  public let notes: [SourceNote]
  public let issues: [ImportIssue]
  /// What this read did not see. No default: every caller says it.
  public let unread: VaultUnread
  /// False only for `notRead`: then every stored line, note and artifact is kept.
  public let isRead: Bool
  /// The budget note's path when the read found exactly one marked note that parsed; nil when
  /// it found none, a rejected one or several (U-4). No default: every reader says it.
  public let budgetNote: String?
  /// The budget note's `active_lines` (R1). `.kept` unless the one budget note was read, so
  /// the default is the side that changes nothing; the vault reader always says it.
  public let activeLines: ActiveLinesRead
  /// The budget note's `sleep_h_day` (BH). No default: a reader that forgot it would record
  /// "as slept" on the first record and keep it.
  public let sleep: SleepRead

  public init(
    lines: VaultLines, artifacts: [SourceArtifact], notes: [SourceNote],
    issues: [ImportIssue] = [], unread: VaultUnread, budgetNote: String?,
    activeLines: ActiveLinesRead = .kept, sleep: SleepRead
  ) {
    self.init(
      lines: lines, artifacts: artifacts, notes: notes, issues: issues, unread: unread,
      isRead: true, budgetNote: budgetNote, activeLines: activeLines, sleep: sleep)
  }

  private init(
    lines: VaultLines, artifacts: [SourceArtifact], notes: [SourceNote], issues: [ImportIssue],
    unread: VaultUnread, isRead: Bool, budgetNote: String?, activeLines: ActiveLinesRead,
    sleep: SleepRead
  ) {
    self.lines = lines
    self.artifacts = artifacts
    self.notes = notes
    self.issues = issues
    self.unread = unread
    self.isRead = isRead
    self.budgetNote = budgetNote
    self.activeLines = activeLines
    self.sleep = sleep
  }

  /// The vault was not read at all. The only way to say so, and it fixes the rest: lines
  /// unavailable, no notes, no artifacts. "Nothing was read" can never come with lines.
  public static func notRead(issues: [ImportIssue] = []) -> VaultSnapshot {
    VaultSnapshot(
      lines: .unavailable, artifacts: [], notes: [], issues: issues, unread: .nothing,
      isRead: false, budgetNote: nil, activeLines: .kept, sleep: .kept)
  }
}

/// What a read says about the budget note's `sleep_h_day` (BH).
public enum SleepRead: Hashable, Sendable, Redacted {
  /// Not seen (no budget note read) or invalid: the last recorded sleep stays.
  case kept
  /// The budget note was read and has no `sleep_h_day`: as slept.
  case none
  /// Hours a night, above 0 and at most 24.
  case hours(Double)
}

/// What a read says about the budget note's `active_lines` (R1).
public enum ActiveLinesRead: Equatable, Sendable {
  /// Not seen (no budget note read) or invalid: the stored rule stays.
  case kept
  /// The budget note was read and has no `active_lines`: no rule.
  case none
  case rule(ActiveLines)
}

/// What a read of the vault saw and could not use. "Could not read" is not "is gone": a
/// stored note or artifact that these name is kept as it was (`Importer.makeWorkspace`).
public struct VaultUnread: Equatable, Sendable {
  /// Vault-relative paths of notes and folders that exist and were not read: rejected,
  /// unreadable, skipped by the walk, or skipped for an invalid or missing value. A folder
  /// covers everything below it.
  public let paths: Set<String>
  /// Paths of notes whose `artifacts:` list was not read in full. Such a note exists, so it
  /// is kept like one in `paths` even when nothing else names it.
  public let artifactLists: Set<String>
  /// Paths of the notes the read saw and did not recognise: another type, no frontmatter.
  public let notRecognised: Set<String>

  public static let nothing = VaultUnread(paths: [], artifactLists: [], notRecognised: [])

  public init(paths: Set<String>, artifactLists: Set<String>, notRecognised: Set<String>) {
    self.paths = paths
    self.artifactLists = artifactLists
    self.notRecognised = notRecognised
  }

  /// Whether `path` is in `paths`, or lies under a folder that is.
  public func covers(_ path: String) -> Bool {
    if paths.contains(path) { return true }
    var folder = Substring(path)
    while let slash = folder.lastIndex(of: "/") {
      folder = folder[..<slash]
      if paths.contains(String(folder)) { return true }
    }
    return false
  }
}

/// What the vault said about its lines. "Could not read the lines" is not "there are no lines":
/// only a clean read may soft-delete a stored line (`Importer.makeWorkspace`).
public enum VaultLines: Equatable, Sendable {
  /// The budget note is missing, rejected or ambiguous (more than one marked note), or its
  /// `lines:` is missing, not a list or an empty list.
  case unavailable
  /// `complete` is false when any `lines:` item was skipped.
  case read([SourceLine], complete: Bool)

  /// The lines that were read; none when unavailable.
  public var read: [SourceLine] {
    if case .read(let lines, _) = self { lines } else { [] }
  }

  /// A clean read: the budget note was found, `lines:` parsed and no item skipped.
  public var isComplete: Bool {
    if case .read(_, complete: true) = self { true } else { false }
  }
}

public struct SourceLine: Equatable, Sendable {
  public let key: LineKey
  public let name: String
  public let emoji: String?
  public let block: String
  public let state: LineState
  public let budgetHoursPerWeek: Double?
  public let parentLink: String?
  public let taskRules: LineTaskRules
  public let foundation: Bool
  public let floorHoursPerDay: Double?
  public let language: String?
  /// Why the line exists (HZ-1), checked by the reader.
  public let essence: String?

  public init(
    key: LineKey, name: String, emoji: String? = nil, block: String, state: LineState,
    budgetHoursPerWeek: Double? = nil, parentLink: String? = nil,
    tags: [String] = [], folders: [String] = [], projects: [String] = [],
    foundation: Bool = false, floorHoursPerDay: Double? = nil, language: String? = nil,
    essence: String? = nil
  ) {
    self.key = key
    self.name = name
    self.emoji = emoji
    self.block = block
    self.state = state
    self.budgetHoursPerWeek = budgetHoursPerWeek
    self.parentLink = parentLink
    self.taskRules = LineTaskRules(tags: tags, folders: folders, projects: projects)
    self.foundation = foundation
    self.floorHoursPerDay = floorHoursPerDay
    self.language = language
    self.essence = essence
  }
}

public struct SourceArtifact: Equatable, Sendable {
  public let key: String
  /// The period of the note that holds the item, as text (`2026`, `2026-Q4`). An artifact
  /// carried into a later period keeps its `key`; each appearance is identified by both.
  public let periodKey: String
  public let title: String
  public let lineKeys: [LineKey]
  public let status: ArtifactStatus
  public let priority: Bool
  public let notePath: String
  /// `done`, `carried_to` and `serves` (R1), checked by the reader; `carriedTo` is a later
  /// period's key of the note's scale, `serves` a year artifact's id.
  public let done: LocalDay?
  public let carriedTo: String?
  public let serves: String?

  public init(
    key: String, periodKey: String, title: String, lineKeys: [LineKey], status: ArtifactStatus,
    priority: Bool = false, notePath: String, done: LocalDay? = nil, carriedTo: String? = nil,
    serves: String? = nil
  ) {
    self.key = key
    self.periodKey = periodKey
    self.title = title
    self.lineKeys = lineKeys
    self.status = status
    self.priority = priority
    self.notePath = notePath
    self.done = done
    self.carriedTo = carriedTo
    self.serves = serves
  }
}

public struct SourceNote: Equatable, Sendable {
  public let path: String
  public let title: String
  public let type: String?
  public let scale: Scale?
  public let period: Horizon?
  public let parentLink: String?
  public let lineKey: LineKey?
  public let status: String?
  /// `essence`, `targetYears` and `focusArtifacts` as `NoteRef` holds them (HZ-1), checked by
  /// the reader.
  public let essence: String?
  public let targetYears: [Int]
  public let focusArtifacts: [String]

  public init(
    path: String, title: String, type: String? = nil, scale: Scale? = nil,
    period: Horizon? = nil, parentLink: String? = nil, lineKey: LineKey? = nil,
    status: String? = nil, essence: String? = nil, targetYears: [Int] = [],
    focusArtifacts: [String] = []
  ) {
    self.path = path
    self.title = title
    self.type = type
    self.scale = scale
    self.period = period
    self.parentLink = parentLink
    self.lineKey = lineKey
    self.status = status
    self.essence = essence
    self.targetYears = targetYears
    self.focusArtifacts = focusArtifacts
  }
}
