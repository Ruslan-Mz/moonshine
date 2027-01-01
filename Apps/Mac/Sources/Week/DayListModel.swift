import Foundation
import MoonShineCore
import Observation

/// The day's list in the add-time window (⌘E, U-19a; `design/screens/add-time.md` § The day's
/// list): the day's entries, one opened for a change, and what the last change or delete did. Every rule is
/// Core's (`DayList`, `DayListEdit`); this keeps the state, reads the clock and runs the command.
@MainActor @Observable
final class DayListModel {
  /// What the footer says after an action.
  enum Notice: Equatable {
    case changed(name: String, span: DateInterval?, minutes: Int)
    /// `name` nil for code's own night: the view names its subject.
    case deleted(name: String?, subject: TimeSubject, minutes: Int)
    case notStored
    case undoFailed
  }

  @ObservationIgnored private weak var feed: SourceFeed?
  @ObservationIgnored private weak var window: AddTimeModel?
  private(set) var day: LocalDay
  private(set) var selected: Int?
  private(set) var edit: DayListEdit?
  private(set) var notice: Notice?
  private(set) var isStoring = false
  /// ↩ found the opened row refused: its reason shows until the row changes.
  private(set) var refusalShown = false

  init(feed: SourceFeed, window: AddTimeModel, day: LocalDay) {
    self.feed = feed
    self.window = window
    self.day = day
    selected = Self.lastTyped(items)
  }

  // MARK: Reads

  var items: [DayListItem] { feed.map { DayList.items($0.timeRows, day: day) } ?? [] }

  var selectedItem: DayListItem? {
    let items = items
    return selected.flatMap { items.indices.contains($0) ? items[$0] : nil }
  }

  /// The day's read state, as the band says it: a day that did not read never looks whole (F2).
  var readState: AddTimeDay.ReadState {
    guard let feed else { return .unreadable }
    return AddTimeModel.readState(
      unread: feed.unreadTimeDays, failed: feed.timeReadFailed, day: day)
  }

  var tracked: Int { items.reduce(0) { $0 + $1.minutes } }

  private var context: DayListEdit.Context? {
    guard let window, let built = window.context, let feed else { return nil }
    return DayListEdit.Context(
      zone: built.zone, lines: built.lines, activities: built.activities, stored: feed.timeRows)
  }

  var check: DayListEdit.Check? {
    guard let edit, let context, let window else { return nil }
    return edit.check(context, now: window.now)
  }

  /// The last typed entry, where the list opens (§ 1.6).
  static func lastTyped(_ items: [DayListItem]) -> Int? {
    items.lastIndex { $0.from == .typed } ?? (items.isEmpty ? nil : items.count - 1)
  }

  // MARK: Moving

  /// ⌘[ ⌘]: the list's day, within the days the window reaches; the rows keep theirs.
  func canStep(by delta: Int) -> Bool {
    guard let window, let next = day.adding(days: delta), let today = window.today else {
      return false
    }
    let first = window.overview.flatMap {
      LoggedTime.readDays(workspace: $0.workspace, now: window.now)?.lowerBound
    }
    return next <= today && next >= (first ?? today)
  }

  func step(by delta: Int) {
    guard edit == nil, canStep(by: delta), let next = day.adding(days: delta) else { return }
    day = next
    selected = Self.lastTyped(items)
    notice = nil
  }

  /// ↑↓, while nothing is open.
  func move(by delta: Int) {
    guard edit == nil, !items.isEmpty else { return }
    let index = (selected ?? (delta > 0 ? -1 : items.count)) + delta
    selected = min(max(index, 0), items.count - 1)
  }

  func select(_ index: Int) {
    guard edit == nil, items.indices.contains(index) else { return }
    selected = index
  }

  // MARK: Changing

  /// ↩ on a typed entry with its name: its row becomes fields. Code's own night, the phone's and
  /// the workbook's don't open.
  func open() {
    guard edit == nil, let item = selectedItem, item.use == .changeable else { return }
    edit = DayListEdit(item: item)
    refusalShown = false
    notice = nil
  }

  func update(_ change: (inout DayListEdit) -> Void) {
    guard var edit else { return }
    change(&edit)
    self.edit = edit
    refusalShown = false
  }

  /// Esc: the entry stays as it was.
  func leave() {
    edit = nil
    refusalShown = false
  }

  /// ↩ in an open row: the change, stored at once as one command.
  func store() async {
    guard !isStoring, let edit, let check else { return }
    guard check.refusal == nil, let command = check.command else {
      refusalShown = true
      return
    }
    let name = edit.activity.trimmingCharacters(in: .whitespacesAndNewlines)
    let done = Notice.changed(name: name, span: check.span, minutes: check.minutes ?? 0)
    if await run(command, done: done, action: String(localized: "Change Entry")) {
      self.edit = nil
    }
  }

  /// ⌘⌫ on a chosen entry: deleted at once; ⌘Z brings it back.
  func delete() async {
    guard !isStoring, edit == nil, let item = selectedItem, let command = DayListEdit.delete(item)
    else { return }
    _ = await run(
      command,
      done: .deleted(name: item.first.activity, subject: item.first.subject, minutes: item.minutes),
      action: String(localized: "Delete Entry"))
  }

  /// One command at once, with its undo on Time's manager (F5); every answer has its words.
  private func run(_ command: LogEntries, done: Notice, action: String) async -> Bool {
    guard let bus = feed?.environment?.bus else { return false }
    isStoring = true
    defer { isStoring = false }
    let result: Result<CommandOutcome, any Error>
    do { result = .success(try await bus.run(command)) } catch { result = .failure(error) }
    switch result {
    case .success(.done), .success(.alreadyDone):
      registerUndo(command.id, action)
      notice = done
      await feed?.timeChanged()
      let items = items
      selected = selected.map { min($0, max(items.count - 1, 0)) }
      if items.isEmpty { selected = nil }
      return true
    case .success(.undone), .success(.alreadyUndone), .failure:
      notice = .notStored
      await feed?.timeChanged()
      return false
    }
  }

  /// The manager holds its target unowned: the target is the window, which outlives the list, and
  /// the action keeps the list, so Edit ▸ Undo still works after Done closed it.
  private func registerUndo(_ id: CommandID, _ action: String) {
    guard let window, let manager = window.timeUndoManager else { return }
    manager.registerUndo(withTarget: window) { _ in
      Task { await self.undo(id) }
    }
    manager.setActionName(action)
  }

  func undo(_ id: CommandID) async {
    guard let bus = feed?.environment?.bus else { return }
    let result: Result<CommandOutcome, any Error>
    do { result = .success(try await bus.undo(id)) } catch { result = .failure(error) }
    switch AddTimeUndoResult(result) {
    case .undone:
      notice = nil
      await feed?.timeChanged()
    case .notUndone:
      notice = .undoFailed
      await feed?.timeChanged()
    }
  }

  /// ⌘Z with no field open: the last command, on Time's manager, as Edit ▸ Undo on Time does.
  func undoLast() {
    guard edit == nil else { return }
    window?.timeUndoManager?.undo()
  }
}
