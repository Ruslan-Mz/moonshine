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
    /// ⌘Q was held: this many rows are typed and not stored (LT4b-1; `lt4b-quit.md`).
    case quitHeld(Int)
  }

  /// What Time says after a confirmation or an undo.
  enum Notice: Equatable {
    case stored(entries: Int, minutes: Int, day: LocalDay)
    case undoFailed
    /// An undo of the day's list's change or delete that failed after the list was closed: Time
    /// says it (PR #145 round 1).
    case listUndoFailed
  }

  @ObservationIgnored private weak var feed: SourceFeed?
  var isPresented = false
  private(set) var draft: AddTimeDraft?
  private(set) var footer: Footer?
  private(set) var notice: Notice?
  /// Counts notices, so the view's 8-second timer clears only its own.
  private(set) var noticeCount = 0
  private(set) var isStoring = false
  /// The Time window's undo manager, taken when the sheet opens, never the sheet's own.
  @ObservationIgnored private var undoManager: UndoManager?
  /// The day's list (⌘E, U-19a), in place of the rows; nil while the rows show.
  private(set) var list: DayListModel?

  /// What the day's list registers its undo on: Time's, as ⌘↩ does (U-19a, F5).
  var timeUndoManager: UndoManager? { undoManager }

  /// ⌘E: the day's list on the rows' day, and back. The rows wait as they are.
  func toggleList() {
    if list != nil {
      list = nil
    } else if let feed, let day = draft?.day {
      list = DayListModel(feed: feed, window: self, day: day)
    }
  }
  /// The command an earlier ⌘↩ stored with other values.
  @ObservationIgnored private var earlier: CommandID?
  /// Rows a refused ⌘↩ found refused: they show their reason even with the keyboard, until fixed.
  private var loud: Set<AddTimeRowID> = []

  init(feed: SourceFeed) {
    self.feed = feed
  }

  // MARK: Reads

  var overview: Overview? {
    if case .loaded(let overview) = feed?.state { overview } else { nil }
  }

  var zone: TimeZone { overview?.workspace.timeZone ?? .current }
  var now: Date { feed?.clock.wall() ?? Date() }

  /// What the context was built from: it is built again only when one of these changes, never
  /// per keystroke (PR #119 round 1).
  private struct ContextKey: Equatable {
    let feed: Int
    let day: LocalDay
    let state: AddTimeDay.ReadState
  }

  @ObservationIgnored private var built: (key: ContextKey, context: AddTimeContext)?

  /// The feed's, read again when the window opens; absent before its first read and in Demo.
  var mapping: TimeLogMappingState { feed?.timeLogMapping.map(Self.mappingState) ?? .absent }

  /// What the draft is checked against now: the workspace's lines and zone, the stored rows, and
  /// whether the chosen day's rows all read.
  var context: AddTimeContext? {
    // Read through the observed properties, so a view that shows it follows their changes.
    guard let overview, let feed, let draft else { return nil }
    let rows = feed.timeRows
    let mapping = mapping
    let state = Self.readState(
      unread: feed.unreadTimeDays, failed: feed.timeReadFailed, day: draft.day)
    let key = ContextKey(feed: feed.revision, day: draft.day, state: state)
    if let built, built.key == key { return built.context }
    let entries = overview.logged.entries
    let context = AddTimeContext(
      zone: zone, lines: overview.workspace.lines,
      activities: ActivityLines(
        mapping: mapping, lines: overview.workspace.lines, typed: rows,
        phone: entries.filter { $0.source == .atimelogger }),
      stored: AddTimeDay(day: draft.day, zone: zone, entries: entries, readState: state))
    built = (key, context)
    return context
  }

  /// Rows of the chosen day (or of no known day) that did not read make it partly read; a read
  /// that threw makes it unreadable; a row of another day that did not read changes nothing.
  nonisolated static func readState(unread days: [LocalDay?], failed: Bool, day: LocalDay)
    -> AddTimeDay.ReadState
  {
    let unread = days.count { $0 == nil || $0 == day }
    if unread > 0 { return .partly(unread: unread) }
    return failed ? .unreadable : .read
  }

  /// Every row checked at this moment: each edit and each opening checks the whole draft again,
  /// the line choice included (room for LT2c-3).
  var check: AddTimeCheck? {
    guard let draft, let context else { return nil }
    return draft.check(context, now: now)
  }

  /// The reason a row shows now (owner, PR #119 round 1): none in the row that has the keyboard,
  /// at once in a row the owner has left, and in every row a refused ⌘↩ found refused, the
  /// focused one too, until it is fixed. Facts are not reasons: they always show.
  func shownRefusal(_ row: AddTimeCheck.Row, focused: AddTimeRowID?) -> AddTimeRefusal? {
    guard let refusal = row.refusal else { return nil }
    return row.id != focused || loud.contains(row.id) ? refusal : nil
  }

  /// A fixed row leaves the loud set, so a later reason in it waits for the owner to leave it.
  private func quieten() {
    guard !loud.isEmpty else { return }
    let refused = Set(check?.rows.filter { $0.refusal != nil }.map(\.id) ?? [])
    loud.formIntersection(refused)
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
  /// Open already, nothing changes: what is typed, the day's list and the notice stay (U-19a).
  func open(undoManager: UndoManager?) {
    guard !isPresented else { return }
    guard overview != nil, let day = AddTimeDraft.defaultDay(now: now, zone: zone) else { return }
    self.undoManager = undoManager
    if draft == nil || draft?.isStale(now: now, zone: zone) == true {
      draft = AddTimeDraft(day: day)
      earlier = nil
      footer = nil
      loud = []
    }
    isPresented = true
    list = nil
    // The stored notice lasts until the next action (`add-time.md` § States 3).
    notice = nil
    Task { [weak feed] in await feed?.readTimeLogMapping() }
  }

  /// No mapping file, or none chosen, is absent; a file that is there and does not read is
  /// invalid, so the sheet can say its lines come from typed history only.
  nonisolated static func mappingState(_ read: Result<TimeLogMapping, TimeLogUnavailable>)
    -> TimeLogMappingState
  {
    switch read {
    case .success(let mapping): .read(mapping)
    case .failure(.mappingMissing), .failure(.notChosen): .absent
    case .failure: .invalid
    }
  }

  /// Esc and Cancel: the draft stays in memory.
  func close() { isPresented = false }

  /// Rows typed and not stored, which quitting would lose. A closed window's draft of an earlier
  /// default day is none: the next opening drops it.
  var typedRows: [AddTimeRow] {
    guard let draft, isPresented || !draft.isStale(now: now, zone: zone) else { return [] }
    return draft.rows.filter { !$0.isEmpty }
  }

  /// ⌘Q was held: the window stands open on those rows and says so (`lt4b-quit.md`).
  func quitWasHeld() {
    footer = .quitHeld(typedRows.count)
    notice = nil
    isPresented = true
    // The rows and the footer that says so: the day's list hides both (U-19a, merged with
    // LT4b-1). An open, changed entry of the list is held the same way from U-19b-2.
    list = nil
  }

  func edit(_ id: AddTimeRowID, _ change: (inout AddTimeRow) -> Void) {
    draft?.update(id, change)
    if case .refused = footer { footer = nil }
    switch footer {
    case .notStored, .tooManyEntries, .quitHeld: footer = nil
    case .refused, .earlierListStored, .earlierNotUndone, nil: break
    }
    quieten()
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
    if case .quitHeld = footer { footer = nil }
    quieten()
  }

  /// ⌘[ ⌘]: the whole list moves to the other day.
  func step(by delta: Int) {
    guard canStep(by: delta), let day = draft?.day.adding(days: delta) else { return }
    draft?.day = day
    quieten()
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
      loud = Set(check.rows.filter { $0.refusal != nil }.map(\.id))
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
      loud = []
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
      // A store that failed may still have written: Time shows what it holds.
      await feed?.timeChanged()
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
      await feed?.timeChanged()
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

  /// The day's list's undo failed while no list shows it.
  func showListUndoFailed() { show(.listUndoFailed) }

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
