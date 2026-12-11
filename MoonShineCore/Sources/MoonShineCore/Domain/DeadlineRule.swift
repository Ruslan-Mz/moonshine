import Foundation

/// Which due dates are deadlines, the only ones that may use the urgent colour
/// (`docs/specs/phase-1-see.md` § Deadline rule; `design/screens/settings.md` § Deadlines).
public struct DeadlineRule: Hashable, Sendable {
  /// The raw values are stored (`deadlineMode`): explicit, so a renamed case keeps reading them.
  public enum Mode: String, Hashable, Sendable {
    case allDueDates = "allDueDates"
    case dueDateAndTag = "dueDateAndTag"
  }

  /// The spec's default with English names: every due date is a deadline. For tests and
  /// the overview's default; the app builds its rule with the names of its language (U-5).
  public static let allDueDates = DeadlineRule(
    mode: .allDueDates, tag: "", fallback: TagNames.english.deadline)

  public let mode: Mode
  /// The tag as typed, trimmed; empty means the language's name, `fallback` (U-5). This is what
  /// is stored: a stored name stays as stored (owner, 2026-12-10).
  public let typed: String
  /// The language's name, which an empty `typed` stands for.
  public let fallback: String
  /// The name matched. Kept in both modes, so switching back to the tag keeps its name.
  public var tag: String { typed.isEmpty ? fallback : typed }

  /// `fallback` has no default, so every caller names its language's tag (U-5, finding 2).
  public init(mode: Mode, tag: String, fallback: String) {
    self.mode = mode
    typed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
    self.fallback = fallback.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Nil when every due date counts; otherwise the tasks that carry the tag themselves, on a
  /// parent task or on their project, matched by leaf name (`Tag.matchesLeafName`). The walk up
  /// the parents stops at a repeat or a missing parent, so a damaged store's chain ends.
  public func deadlineTasks(in workspace: Workspace) -> Set<TaskItemID>? {
    guard mode == .dueDateAndTag else { return nil }
    let tags = Set(workspace.tags.filter { $0.matchesLeafName(tag) }.map(\.id))
    guard !tags.isEmpty else { return [] }
    let tasks = Dictionary(
      workspace.tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let projects = Set(
      workspace.projects.filter { $0.tagIDs.contains(where: tags.contains) }.map(\.id))
    let carries = { (task: TaskItem) in
      task.tagIDs.contains(where: tags.contains)
        || task.projectID.map(projects.contains) == true
    }
    return Set(
      workspace.tasks.filter { task in
        var seen: Set<TaskItemID> = []
        var next: TaskItem? = task
        while let current = next, seen.insert(current.id).inserted {
          if carries(current) { return true }
          next = current.parentTaskID.flatMap { tasks[$0] }
        }
        return false
      }.map(\.id))
  }

  /// Whether a tag of the workspace has the rule's leaf name; the Settings caption says so
  /// when none has (owner, 2026-11-25). Always true for all due dates.
  public func tagFound(in workspace: Workspace) -> Bool {
    mode == .allDueDates || workspace.tags.contains { $0.matchesLeafName(tag) }
  }
}
