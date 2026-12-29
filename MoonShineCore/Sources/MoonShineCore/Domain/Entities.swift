import Foundation

/// The vault slug of a line (`violin`). Stable across renames of the display name.
public struct LineKey: RawRepresentable, Hashable, Sendable, ExpressibleByStringLiteral {
  public let rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }
  public init(_ rawValue: String) { self.rawValue = rawValue }
  public init(stringLiteral value: String) { self.rawValue = value }
}

public enum LineState: String, Hashable, Sendable {
  case active, maintenance, paused
}

/// How task-manager items map to a line (vault `lines[*].omnifocus`). Names, exact match.
public struct LineTaskRules: Hashable, Sendable {
  public let tags: [String]
  public let folders: [String]
  public let projects: [String]

  public init(tags: [String] = [], folders: [String] = [], projects: [String] = []) {
    self.tags = tags
    self.folders = folders
    self.projects = projects
  }
}

public struct Line: Hashable, Sendable, Identifiable {
  public let id: LineID
  public let refs: [ExternalRef]
  public let key: LineKey
  public let name: String
  public let emoji: String?
  public let block: String
  public let state: LineState
  /// From the vault budget only; nil = no weekly budget.
  public let budgetHoursPerWeek: Double?
  public let parentLink: String?
  public let taskRules: LineTaskRules
  /// Foundation tier (vault `foundation: true`): shown first, never "quiet".
  public let foundation: Bool
  /// Daily minimum (vault `floor_h_day`), on any line; `foundation` decides only the tier.
  public let floorHoursPerDay: Double?
  /// BCP-47 tag (vault `language`); stored only, a content-language hint later.
  public let language: String?
  /// Why the line exists, one phrase (vault `essence`, HZ-1); nil when the note has none.
  public let essence: String?

  public init(
    id: LineID, refs: [ExternalRef], key: LineKey, name: String, emoji: String?, block: String,
    state: LineState, budgetHoursPerWeek: Double?, parentLink: String?, taskRules: LineTaskRules,
    foundation: Bool = false, floorHoursPerDay: Double? = nil, language: String? = nil,
    essence: String? = nil
  ) {
    self.id = id
    self.refs = refs
    self.key = key
    self.name = name
    self.emoji = emoji
    self.block = block
    self.state = state
    self.budgetHoursPerWeek = budgetHoursPerWeek
    self.parentLink = parentLink
    self.taskRules = taskRules
    self.foundation = foundation
    self.floorHoursPerDay = floorHoursPerDay
    self.language = language
    self.essence = essence
  }
}

/// Every project and task belongs to exactly one line, or to Life ops — a fixed bucket
/// for household, admin, routines and the inbox. Life ops is not a line: no budget, never quiet.
public enum LineAssignment: Hashable, Sendable {
  case line(LineID)
  case lifeOps
}

public enum ArtifactStatus: String, Hashable, Sendable {
  case planned
  case inProgress = "in_progress"
  case done, dropped
}

public struct Artifact: Hashable, Sendable, Identifiable {
  public let id: ArtifactID
  public let refs: [ExternalRef]
  /// Vault id, e.g. `a26-01`.
  public let key: String
  public let title: String
  public let lineIDs: [LineID]
  public let status: ArtifactStatus
  public let priority: Bool
  public let noteID: NoteID?
  /// The day it was finished, as the note writes it (R1); nil when not written.
  public let done: LocalDay?
  /// The key of the later period it was carried to (`2026-Q4`, `2027`), as written (R1).
  public let carriedTo: String?
  /// The id of the year artifact this quarter artifact serves, as written (R1).
  public let serves: String?

  public init(
    id: ArtifactID, refs: [ExternalRef], key: String, title: String, lineIDs: [LineID],
    status: ArtifactStatus, priority: Bool, noteID: NoteID?, done: LocalDay? = nil,
    carriedTo: String? = nil, serves: String? = nil
  ) {
    self.id = id
    self.refs = refs
    self.key = key
    self.title = title
    self.lineIDs = lineIDs
    self.status = status
    self.priority = priority
    self.noteID = noteID
    self.done = done
    self.carriedTo = carriedTo
    self.serves = serves
  }
}

/// The budget note's `active_lines: {min, max}` (R1): how many lines the owner means to keep
/// in the Active tier. 1 ≤ min ≤ max ≤ 100.
public struct ActiveLines: Hashable, Sendable {
  public static let range = 1...100
  public let min: Int
  public let max: Int

  public init?(min: Int, max: Int) {
    guard Self.range.contains(min), Self.range.contains(max), min <= max else { return nil }
    self.min = min
    self.max = max
  }
}

public enum ProjectStatus: String, Hashable, Sendable {
  case active, onHold, done, dropped
}

public struct Project: Hashable, Sendable, Identifiable {
  public let id: ProjectID
  public let refs: [ExternalRef]
  public let title: String
  public let status: ProjectStatus
  public let tagIDs: [TagID]
  public let line: LineAssignment
  /// The project's own due date (U-5); projects have no effective date in the contract.
  public let dueAt: Date?

  public init(
    id: ProjectID, refs: [ExternalRef], title: String, status: ProjectStatus, tagIDs: [TagID],
    line: LineAssignment, dueAt: Date? = nil
  ) {
    self.id = id
    self.refs = refs
    self.title = title
    self.status = status
    self.tagIDs = tagIDs
    self.line = line
    self.dueAt = dueAt
  }
}

public enum TaskItemStatus: String, Hashable, Sendable {
  case available, blocked, completed, dropped
}

/// A task from a task manager. Named `TaskItem` so it never shadows Swift Concurrency's `Task`.
public struct TaskItem: Hashable, Sendable, Identifiable {
  public let id: TaskItemID
  public let refs: [ExternalRef]
  public let title: String
  public let projectID: ProjectID?
  public let parentTaskID: TaskItemID?
  public let tagIDs: [TagID]
  public let status: TaskItemStatus
  public let flagged: Bool
  /// The task's own dates, as set on the task itself.
  public let plannedAt: Date?
  public let deferUntil: Date?
  public let dueAt: Date?
  /// The dates the task manager computes from the task, its parents and its project.
  /// Placement and urgency use these: an inherited project due date is a real due date,
  /// the only reason a task may use the urgent colour.
  public let effectivePlannedAt: Date?
  public let effectiveDeferUntil: Date?
  public let effectiveDueAt: Date?
  public let estimateMinutes: Int?
  public let completedAt: Date?
  public let modifiedAt: Date?
  /// The live repeating task this completed occurrence came from; nil for one-off tasks.
  public let occurrenceOf: TaskItemID?
  public let line: LineAssignment
  /// The task has a repetition rule in the task manager (U-5): set on a live repeating task and
  /// on its occurrences, which carry the rule too.
  public let repeats: Bool

  public init(
    id: TaskItemID, refs: [ExternalRef], title: String, projectID: ProjectID?,
    parentTaskID: TaskItemID?, tagIDs: [TagID], status: TaskItemStatus, flagged: Bool,
    plannedAt: Date?, deferUntil: Date?, dueAt: Date?, effectivePlannedAt: Date?,
    effectiveDeferUntil: Date?, effectiveDueAt: Date?, estimateMinutes: Int?,
    completedAt: Date?, modifiedAt: Date?, occurrenceOf: TaskItemID?, line: LineAssignment,
    repeats: Bool = false
  ) {
    self.id = id
    self.refs = refs
    self.title = title
    self.projectID = projectID
    self.parentTaskID = parentTaskID
    self.tagIDs = tagIDs
    self.status = status
    self.flagged = flagged
    self.plannedAt = plannedAt
    self.deferUntil = deferUntil
    self.dueAt = dueAt
    self.effectivePlannedAt = effectivePlannedAt
    self.effectiveDeferUntil = effectiveDeferUntil
    self.effectiveDueAt = effectiveDueAt
    self.estimateMinutes = estimateMinutes
    self.completedAt = completedAt
    self.modifiedAt = modifiedAt
    self.occurrenceOf = occurrenceOf
    self.line = line
    self.repeats = repeats
  }

  /// Occurrences of repeating tasks count as rhythm (sessions); everything else as progress.
  public var isOccurrence: Bool { occurrenceOf != nil }
}

public struct Tag: Hashable, Sendable, Identifiable {
  public let id: TagID
  public let refs: [ExternalRef]
  public let name: String
  public let parentID: TagID?
  /// Meta tags (energy, context, time…) are task attributes and never map a line.
  public let isMeta: Bool

  public init(id: TagID, refs: [ExternalRef], name: String, parentID: TagID?, isMeta: Bool) {
    self.id = id
    self.refs = refs
    self.name = name
    self.parentID = parentID
    self.isMeta = isMeta
  }
}

extension Tag {
  /// Whether this tag's leaf name is `name`, both trimmed, case ignored: how a rule names a tag
  /// (`anchor`, the deadline tag).
  public func matchesLeafName(_ name: String) -> Bool {
    self.name.trimmingCharacters(in: .whitespacesAndNewlines)
      .caseInsensitiveCompare(name.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
  }
}

public struct NoteRef: Hashable, Sendable, Identifiable {
  public let id: NoteID
  public let refs: [ExternalRef]
  /// Vault-relative path.
  public let path: String
  public let title: String
  public let type: String?
  public let scale: Scale?
  public let period: Horizon?
  public let parentLink: String?
  public let lineKey: LineKey?
  public let status: String?
  /// What this horizon is about, one phrase (vault `essence`, HZ-1); nil when it has none.
  public let essence: String?
  /// A corridor's target years (`horizons`, or a `period` list), sorted, each once; empty on
  /// every other note.
  public let targetYears: [Int]
  /// A quarter note's `focus[].artifact` ids, in order, each once; empty on every other note.
  public let focusArtifacts: [String]

  /// The years a note may name (vault contract §2): the reader's dates and stored target years.
  public static let years: ClosedRange<Int> = 1900...2199

  public init(
    id: NoteID, refs: [ExternalRef], path: String, title: String, type: String?,
    scale: Scale?, period: Horizon?, parentLink: String?, lineKey: LineKey?, status: String?,
    essence: String? = nil, targetYears: [Int] = [], focusArtifacts: [String] = []
  ) {
    self.id = id
    self.refs = refs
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

  /// `archived`, `closed` and `superseded` are past; any other status, or none, is current
  /// (vault contract §2). Compared trimmed and without case.
  public var isCurrent: Bool {
    guard let status = status?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    else { return true }
    return !["archived", "closed", "superseded"].contains(status)
  }
}

/// Everything the store holds for phase 1. Services read only this.
public struct Workspace: Sendable {
  public var timeZone: TimeZone
  public var defaultTimeSettings: DefaultTimeSettings
  public var lines: [Line]
  public var artifacts: [Artifact]
  public var notes: [NoteRef]
  public var projects: [Project]
  public var tasks: [TaskItem]
  public var tags: [Tag]
  public var issues: [ImportIssue]
  /// The start of the task provider's completed-task window, as last read; nil = not known.
  public var completedSince: Date?
  /// The budget note (vault contract § 1), as the last read that found exactly one marked note
  /// named it (U-4); nil = not known yet.
  public var budgetNoteID: NoteID?
  /// The budget note's `active_lines` as the last read that saw it left it (R1); nil = none.
  public var activeLines: ActiveLines?
  /// What a clean read of the budget note gives the commit for the record of the plan (BH); nil
  /// for any other read. Never stored: what the store returns has none.
  public var planRead: PlanRead?

  public init(
    timeZone: TimeZone, defaultTimeSettings: DefaultTimeSettings = DefaultTimeSettings(),
    lines: [Line] = [], artifacts: [Artifact] = [], notes: [NoteRef] = [],
    projects: [Project] = [], tasks: [TaskItem] = [], tags: [Tag] = [], issues: [ImportIssue] = [],
    completedSince: Date? = nil, budgetNoteID: NoteID? = nil, activeLines: ActiveLines? = nil,
    planRead: PlanRead? = nil
  ) {
    self.planRead = planRead
    self.timeZone = timeZone
    self.completedSince = completedSince
    self.budgetNoteID = budgetNoteID
    self.activeLines = activeLines
    self.defaultTimeSettings = defaultTimeSettings
    self.lines = lines
    self.artifacts = artifacts
    self.notes = notes
    self.projects = projects
    self.tasks = tasks
    self.tags = tags
    self.issues = issues
  }

  /// The default times in the workspace's own zone, so the two can never disagree.
  public var defaultTimes: DefaultTimes { DefaultTimes(timeZone: timeZone, defaultTimeSettings) }

  /// The lines whose removal waits for the owner's approval, in the issue's order.
  public var heldLineRemoval: [Line] {
    lineRemovalHeldKeys.compactMap { key in lines.first { $0.key == key } }
  }

  var lineRemovalHeldKeys: [LineKey] {
    issues.lazy.compactMap { issue -> [LineKey]? in
      if case .lineRemovalHeld(let keys) = issue { keys } else { nil }
    }.first ?? []
  }
}

/// A calm, non-fatal problem found while importing; shown as a banner, never a crash.
public enum ImportIssue: Hashable, Sendable {
  /// The task snapshot came without OmniFocus' default times: the stored ones were kept, or,
  /// with none stored, only 00:00 counts as date only (owner, 2026-10-28).
  case defaultTimesNotRead
  case ruleClaimedTwice(rule: String, kept: LineKey, ignored: LineKey)
  case unknownLineKey(LineKey, in: String)
  /// `path` is vault-relative; `line` is the note's line number, when known.
  case vault(path: String, line: Int?, problem: VaultProblem)
  /// A problem of the whole vault that belongs to no note (`budgetNoteMissing`).
  case vaultWide(VaultProblem)
  /// A clean read no longer lists these lines, more than `Importer.massLineRemovalLimit` at
  /// once: they stay, in stored order, until the owner approves exactly this set (S4-4e).
  case lineRemovalHeld([LineKey])
}

/// What went wrong with one vault note. Never carries note content: `key` is a contract key
/// name set by the reader (`lines[3].budget_h_week`), never a value from the note.
public struct VaultProblem: Hashable, Sendable, CustomStringConvertible {
  public enum Kind: String, Hashable, Sendable, Codable {
    /// The note, or a folder of notes, could not be opened or read.
    case unreadable
    /// The frontmatter is not UTF-8 text.
    case notUTF8
    /// The frontmatter does not close within the reader's size limit.
    case frontmatterTooLarge
    /// The frontmatter is not valid YAML, or never closes.
    case malformedYAML
    /// Too many YAML nodes or too deep a nesting.
    case yamlTooComplex
    /// A YAML anchor (`&name`) together with an alias (`*name`). Yams expands aliases while
    /// parsing, so the reader rejects the pair before parsing; counted on its own to spot false
    /// positives.
    case yamlAnchor
    /// A YAML directive (`%YAML`, `%TAG`): a `%TAG` prefix is copied into every tag that uses
    /// it, so the reader rejects directives before parsing.
    case yamlDirective
    /// A symbolic link; the reader never follows one.
    case symlinkSkipped
    /// The resolved file lies outside the vault folder.
    case outsideVault
    /// No note has `moonshine: budget` (vault-wide), rejected notes searched too. A note that
    /// cannot be read or whose frontmatter cannot be extracted cannot be searched.
    case budgetNoteMissing
    /// More than one note has `moonshine: budget`, parsed or rejected; set on each of them,
    /// and none is the budget note.
    case budgetNoteDuplicate
    /// The one note with `moonshine: budget` was rejected; its other problem names the kind.
    case budgetNoteRejected
    /// A stored note's file is still in the vault but is no longer read as a note MoonShine
    /// knows (its type changed, or its frontmatter is gone). The stored note and its artifacts
    /// are kept until the file itself is gone.
    case noteNotRecognised
    /// A required key is missing: `lines` in the budget note, or a required key of a line
    /// item, which is then skipped.
    case missingKey
    /// A value has the wrong type, shape or range; its line item is skipped, so the stored
    /// line stays as it was. `lines` that is not a list, or an empty list, leaves the lines
    /// unavailable. On an artifact's `done`, `carried_to` or `serves` it skips the item too (R1);
    /// on `active_lines` the stored rule stays; on `focus.artifact` nothing is skipped.
    case invalidValue
    /// More than one line item has this `id`; every one of them is skipped.
    case duplicateLineId
    /// The same artifact `id` twice in one note, or in two notes whose periods overlap (a year
    /// and one of its quarters); every such item is skipped and each note keeps its stored
    /// artifacts. The same `id` in periods that do not overlap is a carry, not a problem.
    case duplicateArtifactId
    /// A year or quarter note for a period whose first note by path was read: only that first
    /// note's `artifacts:` are read, and this note keeps its stored artifacts.
    case duplicatePeriodNote
    /// A quarter item's `serves`, or a quarter note's `focus[].artifact`, names no artifact of
    /// the year note of the same year (R1). The item is read as usual; nothing is skipped.
    case unresolvedArtifactLink
    /// A line's `parent` matches more than one note read; the shortest path was taken
    /// (ADR-0014). The line is read as usual.
    case ambiguousLink
    /// An `essence` that breaks the phrase rule (`Essence.isValid`, vault contract §2.4): the
    /// line or note is read without it, and nothing is skipped (HZ-1).
    case essenceInvalid
    /// Vault-wide: no vault folder is chosen, so nothing was read.
    case vaultNotChosen
    /// Vault-wide: the chosen folder cannot be opened, is no longer an Obsidian vault, or its
    /// bookmark no longer resolves (S4-4d); nothing was read.
    case vaultUnreadable
    /// Vault-wide: the folder holds more notes than the reader's limit (S4-4d); nothing was read.
    case vaultTooLarge
  }

  public let kind: Kind
  public let key: String?

  public init(_ kind: Kind, key: String? = nil) {
    self.kind = kind
    self.key = key
  }

  public var description: String { key.map { "\(kind.rawValue) (\($0))" } ?? kind.rawValue }
}
