import Foundation
import MoonShineCore
import Observation

/// The add-time window's state (`design/screens/add-time.md`; LT2c-2): the draft, in memory only
/// and one per source, the checks Core makes of it, and what ⌘↩ and ⌘Z did. Every rule is Core's
/// (`AddTimeDraft`); this keeps the draft, reads the clock, and runs the command.
@MainActor @Observable
final class AddTimeModel {
  /// What the footer says about the list, beside the rows' own reasons.
  enum Footer: Equatable {
    /// Nothing stored; `minutesOnly` when every refused row lacks only its minutes.
    case refused(count: Int, minutesOnly: Bool)
    case tooManyEntries
    case notStored
    /// An earlier ⌘↩ stored this list's ids with other values: ⌘↩ waits for "Undo the earlier
    /// list" (owner, 2026-12-22).
    case earlierListStored
    case earlierNotUndone
  }

  /// What Time says after a confirmation or an undo.
  enum Notice: Equatable {
    case stored(entries: Int, minutes: Int, day: LocalDay)
    case undoFailed
  }

  @ObservationIgnored private weak var feed: SourceFeed?
  var isPresented = false
  private(set) var draft: AddTimeDraft?
  private(set) var mapping: TimeLogMappingState = .absent
  private(set) var footer: Footer?
  private(set) var notice: Notice?
  /// Counts notices, so the view's 8-second timer clears only its own.
  private(set) var noticeCount = 0
  private(set) var isStoring = false
  /// The Time window's undo manager, taken when the sheet opens, never the sheet's own.
  @ObservationIgnored private var undoManager: UndoManager?
  /// The command an earlier ⌘↩ stored with other values.
  @ObservationIgnored private var earlier: CommandID?

  init(feed: SourceFeed) {
    self.feed = feed
  }

  // MARK: Reads

  var overview: Overview? {
    if case .loaded(let overview) = feed?.state { overview } else { nil }
  }

  var zone: TimeZone { overview?.workspace.timeZone ?? .current }
  var now: Date { feed?.clock.wall() ?? Date() }

  /// What the draft is checked against now: the workspace's lines and zone, the stored rows, and
  /// whether the chosen day's rows all read.
  var context: AddTimeContext? {
    guard let overview, let feed, let draft else { return nil }
    let unread = feed.unreadTimeDays.count { $0 == nil || $0 == draft.day }
    let state: AddTimeDay.ReadState =
      unread > 0
      ? .partly(unread: unread) : feed.loggedTimeUnreadable ? .unreadable : .read
    let entries = overview.logged.entries
    return AddTimeContext(
      zone: zone, lines: overview.workspace.lines,
      activities: ActivityLines(
        mapping: mapping, lines: overview.workspace.lines, typed: feed.timeRows,
        phone: entries.filter { $0.source == .atimelogger }),
      stored: AddTimeDay(day: draft.day, zone: zone, entries: entries, readState: state))
  }

  /// Every row checked at this moment: each edit and each opening checks the whole draft again,
  /// the line choice included (room for LT2c-3).
  var check: AddTimeCheck? {
    guard let draft, let context else { return nil }
    return draft.check(context, now: now)
  }

  var today: LocalDay? { LocalDay(containing: now, timeZone: zone) }

  /// The day steps back to the first day the app reads and on to today, never past it.
  func canStep(by delta: Int) -> Bool {
    guard let day = draft?.day.adding(days: delta), let today, let overview else { return false }
    let first = LoggedTime.readDays(workspace: overview.workspace, now: now)?.lowerBound
    return day <= today && day >= (first ?? today)
  }

  // MARK: The sheet

  /// ⌘L and the toolbar button. A draft made for an earlier default day is dropped (04:00 rule).
  func open(undoManager: UndoManager?) {
    guard overview != nil, let day = AddTimeDraft.defaultDay(now: now, zone: zone) else { return }
    self.undoManager = undoManager
    if draft == nil || draft?.isStale(now: now, zone: zone) == true {
      draft = AddTimeDraft(day: day)
      earlier = nil
      footer = nil
    }
    isPresented = true
    guard let reader = feed?.environment?.timeLogMapping else { return }
    Task { [weak self] in
      let read = await reader()
      self?.mapping = read
    }
  }

  /// Esc and Cancel: the draft stays in memory.
  func close() { isPresented = false }

  func edit(_ id: AddTimeRowID, _ change: (inout AddTimeRow) -> Void) {
    draft?.update(id, change)
    if case .refused = footer { footer = nil }
    if footer == .notStored || footer == .tooManyEntries { footer = nil }
  }

  @discardableResult
  func insertRow(after id: AddTimeRowID?) -> AddTimeRowID? { draft?.insertRow(after: id) }

  /// ⌘⌫. Deleting the last row drops the draft and starts an empty one.
  func removeRow(_ id: AddTimeRowID) {
    draft?.removeRow(id)
    if draft?.rows.isEmpty == true, let day = draft?.day {
      draft = AddTimeDraft(day: day)
      earlier = nil
      footer = nil
    }
  }

  /// ⌘[ ⌘]: the whole list moves to the other day.
  func step(by delta: Int) {
    guard canStep(by: delta), let day = draft?.day.adding(days: delta) else { return }
    draft?.day = day
  }

  // MARK: Confirm and undo

  /// ⌘↩: the whole list as one command, or nothing (`add-time.md` § Confirm, undo, refusals).
  func confirm() async {
    guard !isStoring, var draft, let check, let bus = feed?.environment?.bus else { return }
    guard earlier == nil else {
      footer = .earlierListStored
      return
    }
    let refused = check.rows.compactMap(\.refusal)
    guard refused.isEmpty else {
      footer = .refused(
        count: refused.count, minutesOnly: refused.allSatisfy { $0 == .noTime })
      return
    }
    switch check.listProblem {
    case .nothingToStore: return
    case .tooManyRows:
      footer = .tooManyEntries
      return
    case .notAccepted:
      footer = .notStored
      return
    case nil: break
    }
    guard let command = check.command else { return }
    isStoring = true
    defer { isStoring = false }
    switch AddTimeStoreResult(await Self.result { try await bus.run(command) }) {
    case .stored:
      let minutes = command.entries.reduce(0) { $0 + $1.value.minutes }
      registerUndo(command.id)
      self.draft = nil
      footer = nil
      isPresented = false
      show(.stored(entries: command.entries.count, minutes: minutes, day: draft.day))
      await feed?.timeChanged()
    case .earlierListStored:
      earlier = command.id
      footer = .earlierListStored
    case .earlierListUndone:
      // Undone before: the same list is stored again under new ids (LT2b).
      draft.renewIDs()
      self.draft = draft
      isStoring = false
      await confirm()
    case .notStored:
      footer = .notStored
    }
  }

  /// "Undo the earlier list": then ⌘↩ stores this one under new ids.
  func undoEarlier() async {
    guard let id = earlier, let bus = feed?.environment?.bus else { return }
    switch AddTimeUndoResult(await Self.result { try await bus.undo(id) }) {
    case .undone:
      earlier = nil
      draft?.renewIDs()
      footer = nil
      await feed?.timeChanged()
    case .notUndone:
      footer = .earlierNotUndone
    }
  }

  /// Edit ▸ Undo Add Time, on the Time window. No Redo: storing the list again takes new ids.
  private func registerUndo(_ id: CommandID) {
    guard let undoManager else { return }
    undoManager.registerUndo(withTarget: self) { model in
      Task { await model.undo(id) }
    }
    undoManager.setActionName(String(localized: "Add Time"))
  }

  func undo(_ id: CommandID) async {
    guard let bus = feed?.environment?.bus else { return }
    switch AddTimeUndoResult(await Self.result { try await bus.undo(id) }) {
    case .undone:
      notice = nil
      await feed?.timeChanged()
    case .notUndone:
      show(.undoFailed)
    }
  }

  private func show(_ new: Notice) {
    notice = new
    noticeCount += 1
  }

  /// Clears the notice the view's timer was started for, and no later one.
  func clearNotice(_ count: Int) {
    if count == noticeCount { notice = nil }
  }

  private static func result(_ run: () async throws -> CommandOutcome) async -> Result<
    CommandOutcome, any Error
  > {
    do { return .success(try await run()) } catch { return .failure(error) }
  }
}
