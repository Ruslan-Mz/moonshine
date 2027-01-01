import Foundation
import MoonShineCore
import Observation

/// The day's list in the add-time window (⌘E, U-19a; `design/screens/add-time.md` § The day's
/// list): the day's entries, one opened for a change, and what the last change or delete did.
/// Every rule is Core's (`DayList`, `DayListEdit`); this keeps the state, reads the clock and
/// runs the command.
@MainActor @Observable
final class DayListModel {
  /// What the footer says after an action. It holds a typed name and times: never printed.
  enum Notice: Equatable, Redacted {
    case changed(name: String, span: DateInterval?, minutes: Int)
    /// `name` nil for code's own night: the view names its subject.
    case deleted(name: String?, subject: TimeSubject, minutes: Int)
    case notStored
    case undoFailed
  }

  @ObservationIgnored private weak var feed: SourceFeed?
  @ObservationIgnored private weak var window: AddTimeModel?
  private(set) var day: LocalDay
  /// The chosen entry by its first row's id, never by its place: a change re-sorts the list, and
  /// a re-read may add an earlier entry (PR #145 round 1).
  private(set) var chosen: TimeEntryID?
  private(set) var edit: DayListEdit?
  private(set) var notice: Notice?
  private(set) var isStoring = false
  /// ↩ found the opened row refused: its reason shows until the row changes.
  private(set) var refusalShown = false

  init(feed: SourceFeed, window: AddTimeModel, day: LocalDay) {
    self.feed = feed
    self.window = window
    self.day = day
    chosen = Self.lastTyped(items).map { items[$0].rows[0].id }
  }

  // MARK: Reads

  private struct ReadKey: Equatable {
    let revision: Int
    let day: LocalDay
  }

  /// Built again only when the feed's rows or the day change, never per keystroke (PR #145 round
  /// 1, as `AddTimeModel.context`).
  @ObservationIgnored private var built: (key: ReadKey, items: [DayListItem], tracked: Int)?

  private func read() -> (items: [DayListItem], tracked: Int) {
    // Through the observed properties, so a view that shows them follows their changes.
    guard let feed else { return ([], 0) }
    let rows = feed.timeRows
    let key = ReadKey(revision: feed.revision, day: day)
    if let built, built.key == key { return (built.items, built.tracked) }
    let read = (items: DayList.items(rows, day: day), tracked: Self.tracked(rows, day: day))
    built = (key, read.items, read.tracked)
    return read
  }

  var items: [DayListItem] { read().items }

  /// The chosen entry's place in the list, nil when it is not there.
  var selected: Int? {
    guard let chosen else { return nil }
    return items.firstIndex { $0.rows.contains { $0.id == chosen } }
  }

  var selectedItem: DayListItem? { selected.map { items[$0] } }

  /// The day's read state, as the band says it: a day that did not read never looks whole (F2).
  var readState: AddTimeDay.ReadState {
    guard let feed else { return .unreadable }
    return AddTimeModel.readState(
      unread: feed.unreadTimeDays, failed: feed.timeReadFailed, day: day)
  }

  /// Time's Tracked for the day, not the items' sum: a pair counts its part.
  var tracked: Int { read().tracked }

  /// The day's tracked minutes, the figure Time's Tracked row shows for it (`TimeWeek`): the day's
  /// own rows through the hours ledger, so a pair counts only its part of the day, and typed
  /// minutes count over the workbook's on one line, never beside them; no estimate. Saturates
  /// (PR #145 round 1). Here, not in Core: only the app and tests use what `Derived/` declares
  /// (P-GQ).
  nonisolated static func tracked(_ rows: [StoredRow<TimeEntry>], day: LocalDay) -> Int {
    let ledger = HoursLedger(entries: rows.map(\.value).filter { $0.day == day })
    return ledger.cells.values.reduce(0) { sum, cell in
      let (total, overflow) = sum.addingReportingOverflow(cell.shown ?? 0)
      return overflow ? .max : total
    }
  }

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
    choose(Self.lastTyped(items))
    notice = nil
  }

  /// ↑↓, while nothing is open.
  func move(by delta: Int) {
    let items = items
    guard edit == nil, !items.isEmpty else { return }
    let index = (selected ?? (delta > 0 ? -1 : items.count)) + delta
    choose(min(max(index, 0), items.count - 1))
  }

  func select(_ index: Int) {
    guard edit == nil, items.indices.contains(index) else { return }
    choose(index)
  }

  private func choose(_ index: Int?) {
    let items = items
    chosen = index.flatMap { items.indices.contains($0) ? items[$0].rows[0].id : nil }
  }

  /// An open entry that a re-read took away is left, and the footer says nothing was stored, so
  /// the list never waits on fields it no longer draws (PR #145 round 1). Not while a change is
  /// being stored: an import's read may bring its new rows before the command's own read does,
  /// and the change did go through (the architect, PR #145 round 1's fix diff).
  func settle() {
    guard !isStoring, let edit else { return }
    let ids = edit.item.rows.map(\.id)
    guard !items.contains(where: { $0.rows.map(\.id) == ids }) else { return }
    self.edit = nil
    refusalShown = false
    notice = .notStored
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
    let action = String(localized: "Change Entry")
    // The changed entry stays chosen, wherever it now stands; its undo chooses the old one.
    let old = edit.item.rows[0].id
    if await run(command, done: done, action: action, then: edit.entryID, undone: old) {
      self.edit = nil
    } else {
      // A store that failed may have found the entry gone: leave it then.
      settle()
    }
  }

  /// ⌘⌫ on a chosen entry: deleted at once; ⌘Z brings it back. The entry after it is chosen, or
  /// the one before at the end.
  func delete() async {
    guard !isStoring, edit == nil, let item = selectedItem, let index = selected,
      let command = DayListEdit.delete(item)
    else { return }
    let items = items
    let next = items.indices.contains(index + 1) ? index + 1 : index - 1
    let neighbour = items.indices.contains(next) ? items[next].rows[0].id : nil
    _ = await run(
      command,
      done: .deleted(name: item.first.activity, subject: item.first.subject, minutes: item.minutes),
      action: String(localized: "Delete Entry"), then: neighbour, undone: item.rows[0].id)
  }

  /// One command at once, with its undo on Time's manager (F5); every answer has its words.
  /// `then` is chosen once it is stored, `undone` once its undo went through.
  private func run(
    _ command: LogEntries, done: Notice, action: String, then: TimeEntryID?,
    undone: TimeEntryID
  ) async -> Bool {
    guard let bus = feed?.environment?.bus else { return false }
    isStoring = true
    defer { isStoring = false }
    let result: Result<CommandOutcome, any Error>
    do { result = .success(try await bus.run(command)) } catch { result = .failure(error) }
    switch result {
    case .success(.done), .success(.alreadyDone):
      registerUndo(command.id, action, choosing: undone)
      notice = done
      chosen = then
      await feed?.timeChanged()
      return true
    case .success(.undone), .success(.alreadyUndone), .failure:
      notice = .notStored
      await feed?.timeChanged()
      return false
    }
  }

  /// The manager holds its target unowned: the target is the window, which outlives the list, and
  /// the action keeps the list, so Edit ▸ Undo still works after Done closed it.
  private func registerUndo(_ id: CommandID, _ action: String, choosing: TimeEntryID) {
    guard let window, let manager = window.timeUndoManager else { return }
    manager.registerUndo(withTarget: window) { _ in
      Task { await self.undo(id, choosing: choosing) }
    }
    manager.setActionName(action)
  }

  /// An undo's answer, in the list while it shows, else on Time (PR #145 round 1).
  func undo(_ id: CommandID, choosing: TimeEntryID? = nil) async {
    guard let bus = feed?.environment?.bus else { return }
    let result: Result<CommandOutcome, any Error>
    do { result = .success(try await bus.undo(id)) } catch { result = .failure(error) }
    switch AddTimeUndoResult(result) {
    case .undone:
      notice = nil
      if let choosing { chosen = choosing }
      await feed?.timeChanged()
    case .notUndone:
      if window?.list === self {
        notice = .undoFailed
      } else {
        window?.showListUndoFailed()
      }
      await feed?.timeChanged()
    }
  }

  /// ⌘Z with no field open: the last command, on Time's manager, as Edit ▸ Undo on Time does.
  func undoLast() {
    guard edit == nil else { return }
    window?.timeUndoManager?.undo()
  }
}
