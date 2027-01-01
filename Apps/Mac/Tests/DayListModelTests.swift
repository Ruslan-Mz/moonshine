import Foundation
import MoonShineCore
import MoonShineFixtures
import OmniFocusAdapter
import Testing

@testable import MoonShineMac

/// The tracked fixture, read from the checkout (CLAUDE.md rule 5).
private let trackedSnapshot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")

/// The day's list of the add-time window (⌘E, U-19a) over Demo's invented data and a scripted
/// store: what ↩ and ⌘⌫ store, what Edit ▸ Undo brings back, and what a store that fails leaves.
/// Every rule of an item and of a change is Core's (`DayListTests`). Invented names only.
@MainActor @Suite(.serialized) struct DayListModelTests {
  let store = ScriptedStore()

  func loaded(_ store: ScriptedStore? = nil) async throws -> (AppModel, AddTimeModel) {
    let model = AppModel(
      environment: try .demo(snapshot: trackedSnapshot, store: store ?? self.store))
    await model.load()
    return (model, try #require(model.addTime))
  }

  /// Typed rows stored now, with their ids.
  func typedRows() async -> [StoredRow<TimeEntry>] {
    let days = LocalDay(year: 2000, month: 1, day: 1)!...LocalDay(year: 2100, month: 1, day: 1)!
    return await store.inner.timeEntries(in: days).rows.filter { $0.value.source == .manual }
  }

  /// Time's typed minutes, as the window shows them.
  func shownMinutes(_ addTime: AddTimeModel) -> [Int] {
    addTime.overview?.logged.entries.filter { $0.source == .manual }.map(\.minutes) ?? []
  }

  /// Demo's default day, the one the window opens on.
  var demoDay: LocalDay {
    get throws {
      try #require(
        AddTimeDraft.defaultDay(now: DemoEnvironment.now, zone: DemoVault.calendar.timeZone))
    }
  }

  /// One typed entry of Demo's day, and `more`, in the store before the load. None is stored by
  /// ⌘↩, so the list's action is the only one on the undo manager: one test's steps can share a
  /// run loop pass, where the manager groups what is registered, and in the app they are separate
  /// key presses.
  func seeded(_ more: [TimeEntry] = []) async throws -> (AppModel, AddTimeModel) {
    let typed = try TimeEntry.validated(
      day: try demoDay, clock: nil, minutes: 15, subject: .lifeOps(.house), source: .manual,
      activity: "Repotting")
    for entry in [typed] + more {
      try await store.inner.apply(
        TimeChange(insertedEntries: [Identified(entry)]), at: DemoEnvironment.now)
    }
    return try await loaded()
  }

  /// A typed entry from `h:m` to `h2:m2`, starting on `day` in Demo's zone (the end may be the
  /// next day's midnight).
  func typed(
    _ name: String, _ h: Int, _ m: Int, _ h2: Int, _ m2: Int, day: LocalDay,
    endDay: LocalDay? = nil, subject: TimeSubject = .lifeOps(.hygiene)
  ) throws -> TimeEntry {
    let zone = DemoVault.calendar.timeZone
    func at(_ day: LocalDay, _ h: Int, _ m: Int) throws -> Date {
      try #require(
        DemoVault.calendar.date(
          from: DateComponents(year: day.year, month: day.month, day: day.day, hour: h, minute: m)))
    }
    let start = try at(day, h, m)
    let end = try at(endDay ?? day, h2, m2)
    return try TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: end, timeZone: zone),
      minutes: Int(end.timeIntervalSince(start) / 60), subject: subject, source: .manual,
      activity: name)
  }

  /// The list opened on the window's day.
  func listed(_ addTime: AddTimeModel, _ undo: UndoManager?) throws -> DayListModel {
    addTime.open(undoManager: undo)
    addTime.toggleList()
    return try #require(addTime.list)
  }

  /// Waits up to ten seconds, and records an issue when the condition never holds.
  func waitFor(
    _ condition: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation
  ) async {
    for _ in 0..<1_000 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
    if !condition() { Issue.record("waited ten seconds in vain", sourceLocation: sourceLocation) }
  }

  /// An entry ⌘↩ just stored is in the list at once, and the list opens at it.
  @Test func theListOpensOnTheDaysLastTypedEntry() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    let id = try #require(addTime.draft?.rows.last?.id)
    addTime.edit(id) {
      $0.activity = "Repotting"
      $0.line = .chosen(.lifeOps(.house))
      $0.time = "15"
    }
    await addTime.confirm()
    let list = try listed(addTime, nil)
    let item = try #require(list.selectedItem)
    #expect(item.from == .typed)
    #expect(item.use == .changeable)
    #expect(item.first.activity == "Repotting")
    #expect(list.day == addTime.draft?.day)
    #expect(list.tracked == list.items.reduce(0) { $0 + $1.minutes })
    #expect(list.readState == .read)
    // ⌘E again, or Done, closes it; opening the window again starts without it.
    addTime.toggleList()
    #expect(addTime.list == nil)
    addTime.toggleList()
    #expect(addTime.list != nil)
    addTime.close()
    addTime.open(undoManager: nil)
    #expect(addTime.list == nil)
  }

  /// ⌘⌫ deletes at once as one command; Edit ▸ Undo brings back the same row, after Done too.
  @Test func aDeleteIsOneCommandThatUndoBringsBack() async throws {
    let (_, addTime) = try await seeded()
    let undo = UndoManager()
    let list = try listed(addTime, undo)
    let before = await typedRows()
    await list.delete()
    #expect(await typedRows().isEmpty)
    #expect(shownMinutes(addTime).isEmpty)
    #expect(list.notice == .deleted(name: "Repotting", subject: .lifeOps(.house), minutes: 15))
    #expect(!list.items.contains { $0.from == .typed })
    #expect(undo.undoActionName == String(localized: "Delete Entry"))
    addTime.toggleList()
    #expect(addTime.list == nil)
    undo.undo()
    await waitFor { shownMinutes(addTime) == [15] }
    #expect(await typedRows().map(\.id) == before.map(\.id))
  }

  /// ↩ in an open row replaces the entry with one marked edited; undo brings the old one back.
  @Test func aChangeReplacesTheEntryAndUndoBringsTheOldOne() async throws {
    let (_, addTime) = try await seeded()
    let undo = UndoManager()
    let list = try listed(addTime, undo)
    let before = await typedRows()
    list.open()
    #expect(list.edit?.time == "15")
    #expect(list.edit?.activity == "Repotting")
    list.update { $0.time = "40" }
    await list.store()
    #expect(list.edit == nil)
    let after = await typedRows()
    #expect(after.map(\.value.minutes) == [40])
    #expect(after.map(\.value.edited) == [true])
    #expect(after.map(\.value.activity) == ["Repotting"])
    #expect(Set(after.map(\.id)).isDisjoint(with: before.map(\.id)))
    #expect(shownMinutes(addTime) == [40])
    #expect(list.notice == .changed(name: "Repotting", span: nil, minutes: 40))
    #expect(undo.undoActionName == String(localized: "Change Entry"))
    undo.undo()
    await waitFor { shownMinutes(addTime) == [15] }
    #expect(await typedRows().map(\.id) == before.map(\.id))
    #expect(list.notice == nil)
  }

  /// A refused row stores nothing and shows its reason until it changes; Esc leaves it.
  @Test func aRefusedChangeStoresNothingAndSaysWhy() async throws {
    let (_, addTime) = try await seeded()
    let list = try listed(addTime, nil)
    list.open()
    list.update { $0.time = "soon" }
    #expect(!list.refusalShown)
    await list.store()
    #expect(list.refusalShown)
    #expect(list.check?.refusal == .unreadable)
    #expect(list.edit != nil)
    #expect(await typedRows().map(\.value.minutes) == [15])
    list.update { $0.time = "20" }
    #expect(!list.refusalShown)
    list.leave()
    #expect(list.edit == nil)
    #expect(await typedRows().map(\.value.minutes) == [15])
  }

  /// A store or an undo that fails says nothing changed, and Time shows what the store holds.
  @Test func aStoreOrAnUndoThatFailsSaysSo() async throws {
    let (_, addTime) = try await seeded()
    let undo = UndoManager()
    let list = try listed(addTime, undo)
    store.failRun(.beforeWriting)
    await list.delete()
    #expect(list.notice == .notStored)
    #expect(!list.isStoring)
    #expect(await typedRows().map(\.value.minutes) == [15])
    #expect(undo.undoActionName != String(localized: "Delete Entry"))
    store.failRun(nil)
    await list.delete()
    #expect(await typedRows().isEmpty)
    store.failUndo(true)
    undo.undo()
    await waitFor { list.notice == .undoFailed }
    #expect(await typedRows().isEmpty)
  }

  /// ⌘[ ⌘] step the list's day; the rows keep theirs, and an open row keeps the list still.
  @Test func theListStepsItsOwnDay() async throws {
    let (_, addTime) = try await seeded()
    let list = try listed(addTime, nil)
    let day = list.day
    let earlier = try #require(day.adding(days: -1))
    #expect(!list.canStep(by: 1))
    #expect(list.canStep(by: -1))
    list.step(by: -1)
    #expect(list.day == earlier)
    #expect(addTime.draft?.day == day)
    #expect(!list.items.contains { $0.from == .typed })
    list.step(by: 1)
    #expect(list.day == day)
    #expect(list.selectedItem?.from == .typed)
    list.open()
    list.step(by: -1)
    #expect(list.day == day)
  }

  /// ↑↓ stay within the list; a phone entry neither opens nor deletes.
  @Test func aPhoneEntryIsReadOnly() async throws {
    let day = try demoDay
    let zone = DemoVault.calendar.timeZone
    let start = try #require(
      DemoVault.calendar.date(bySettingHour: 9, minute: 5, second: 0, of: DemoEnvironment.now))
    // The phone's activity is in its source key, never in `activity`.
    let phone = try TimeEntry.validated(
      day: day, clock: ClockSpan(start: start, end: start + 25 * 60, timeZone: zone),
      minutes: 25, subject: .lifeOps(.house), source: .atimelogger,
      sourceKey: SourceKey.atimelogger(
        day: day, start: SourceKey.Start(hour: 9, minute: 5), activity: "Sweeping"))
    let (_, addTime) = try await seeded([phone])
    let list = try listed(addTime, nil)
    #expect(list.items.count >= 2)
    let count = list.items.count
    list.move(by: -count)
    #expect(list.selected == 0)
    list.move(by: count + 1)
    #expect(list.selected == count - 1)
    let index = try #require(list.items.firstIndex { $0.from == .phone })
    list.select(index)
    #expect(list.selectedItem?.use == .readOnly)
    list.open()
    #expect(list.edit == nil)
    await list.delete()
    #expect(list.notice == nil)
    #expect(list.items.contains { $0.from == .phone })
    // Its name is the one it has on the phone, not its line's (PR #145 round 1).
    let item = try #require(list.selectedItem)
    #expect(DayListWords.name(item, subject: "House") == "Sweeping")
  }

  /// The footer's tracked time is Time's for the day: a pair across midnight adds only its part
  /// of the day, though its entry shows its whole length (PR #145 round 1). On Errands, which
  /// Demo's workbook has no minutes for, so no native minutes replace the workbook's.
  @Test func aPairCountsOnlyItsPartOfTheDayInTheFooter() async throws {
    let day = try demoDay
    let before = try #require(day.previous)
    let (_, plain) = try await loaded(ScriptedStore())
    let without = try listed(plain, nil).tracked
    let evening = try typed(
      "Errand", 23, 30, 0, 0, day: before, endDay: day, subject: .lifeOps(.errands))
    let night = try typed("Errand", 0, 0, 0, 30, day: day, subject: .lifeOps(.errands))
    for entry in [evening, night] {
      try await store.inner.apply(
        TimeChange(insertedEntries: [Identified(entry)]), at: DemoEnvironment.now)
    }
    let (_, addTime) = try await loaded()
    let list = try listed(addTime, nil)
    let pair = try #require(list.items.first { $0.rows.count == 2 })
    #expect(pair.minutes == 60)
    #expect(list.tracked - without == 30)
  }

  /// The footer's figure is Time's Tracked for the day: only the day's own rows, so a pair counts
  /// its part of each day, through the hours ledger, so typed minutes count over the workbook's
  /// on one line, never beside them (PR #145 round 1; moved from Core for P-GQ).
  @Test func theDaysTrackedTimeIsItsOwnRowsNativeOverTheWorkbook() throws {
    let day = try demoDay
    let before = try #require(day.previous)
    let earlier = try #require(before.previous)
    func row(_ entry: TimeEntry) -> StoredRow<TimeEntry> {
      StoredRow(id: .generate(), value: entry, recordedAt: DemoEnvironment.now)
    }
    let line = TimeSubject.lifeOps(.errands)
    let evening = row(try typed("Errand", 23, 20, 0, 0, day: before, endDay: day, subject: line))
    let night = row(try typed("Errand", 0, 0, 0, 10, day: day, subject: line))
    let untimed = row(
      try TimeEntry.validated(
        day: day, clock: nil, minutes: 30, subject: line, source: .manual, activity: "Errand"))
    let book = row(
      try TimeEntry.validated(
        day: day, clock: nil, minutes: 90, subject: line, source: .excel,
        sourceKey: SourceKey.workbook(day: day, section: nil, group: "Group", item: "Item")))
    let rows = [evening, night, untimed, book]
    #expect(DayListModel.tracked(rows, day: before) == 40)
    #expect(DayListModel.tracked(rows, day: day) == 40)
    #expect(DayListModel.tracked([book], day: day) == 90)
    #expect(DayListModel.tracked(rows, day: earlier) == 0)
  }

  /// The chosen entry is kept by its id: after a change that moves it, it is still the one
  /// chosen, and ⌘⌫ deletes it, not the one now in its old place (PR #145 round 1).
  @Test func theChosenEntryStaysChosenWhenTheListIsResorted() async throws {
    let day = try demoDay
    let (_, addTime) = try await seeded([
      try typed("Aaa", 9, 0, 9, 20, day: day), try typed("Bbb", 10, 0, 10, 20, day: day),
      try typed("Ccc", 11, 0, 11, 20, day: day),
    ])
    let list = try listed(addTime, nil)
    list.select(try #require(list.items.firstIndex { $0.first.activity == "Aaa" }))
    list.open()
    list.update { $0.time = "1200 1230" }
    await list.store()
    #expect(list.edit == nil)
    #expect(list.selectedItem?.first.activity == "Aaa")
    #expect(list.selectedItem?.minutes == 30)
    await list.delete()
    #expect(await typedRows().compactMap(\.value.activity).sorted() == ["Bbb", "Ccc", "Repotting"])
  }

  /// An open entry that a re-read took away is left, and the footer says nothing was stored
  /// (PR #145 round 1).
  @Test func anOpenEntryTakenAwayIsLeft() async throws {
    let (model, addTime) = try await seeded([try typed("Bbb", 10, 0, 10, 20, day: try demoDay)])
    let list = try listed(addTime, nil)
    list.select(try #require(list.items.firstIndex { $0.first.activity == "Repotting" }))
    list.open()
    let rows = try #require(list.edit?.item.rows.map(\.id))
    try await store.inner.apply(TimeChange(removedEntries: rows), at: DemoEnvironment.now)
    model.refresh()
    await waitFor { !list.items.contains { $0.rows.map(\.id) == rows } }
    list.settle()
    #expect(list.edit == nil)
    #expect(list.notice == .notStored)
    // With its entry still there, an open entry stays open.
    list.select(try #require(list.items.firstIndex { $0.first.activity == "Bbb" }))
    list.open()
    #expect(list.edit != nil)
    list.settle()
    #expect(list.edit != nil)
  }

  /// While a change is being stored, an import's read that brings its new rows first does not
  /// leave the entry as not stored: the change went through (the architect, PR #145 round 1).
  @Test func aChangeBeingStoredIsNotLeftByAnEarlierRead() async throws {
    let (model, addTime) = try await seeded()
    let list = try listed(addTime, nil)
    list.open()
    let old = try #require(list.edit?.item.rows.map(\.id))
    list.update { $0.time = "20" }
    // The command's own read of the rows waits; an import's read comes in before it.
    store.holdNextRead()
    let storing = Task { await list.store() }
    await waitFor { store.isHolding }
    model.refresh()
    await waitFor { model.importOutcomes == 2 && !list.items.contains { $0.rows.map(\.id) == old } }
    #expect(list.isStoring)
    list.settle()
    #expect(list.edit != nil)
    store.release()
    await storing.value
    #expect(list.edit == nil)
    #expect(list.notice == .changed(name: "Repotting", span: nil, minutes: 20))
    #expect(await typedRows().map(\.value.minutes) == [20])
  }

  /// An undo that fails after Done closed the list says so on Time (PR #145 round 1).
  @Test func anUndoThatFailsAfterDoneSaysSoOnTime() async throws {
    let (_, addTime) = try await seeded()
    let undo = UndoManager()
    let list = try listed(addTime, undo)
    await list.delete()
    addTime.toggleList()
    store.failUndo(true)
    undo.undo()
    await waitFor { addTime.notice == .listUndoFailed }
    #expect(addTime.notice == .listUndoFailed)
    #expect(list.notice != .undoFailed)
  }

  /// A day that did not read never looks whole in the list: a read that threw is unreadable, and
  /// the day's rows that did not read make it partly read, which the rule puts first (PR #145
  /// round 1).
  @Test func theListSaysWhenTheDayDidNotRead() async throws {
    let (model, addTime) = try await seeded()
    let list = try listed(addTime, nil)
    #expect(list.readState == .read)
    store.failReads(true)
    model.refresh()
    await waitFor { model.importOutcomes == 2 }
    #expect(list.readState == .unreadable)
    store.failReads(false)
    store.addProblems([
      UnreadableRow(
        id: TimeEntryID(uuid: UUID()), day: try demoDay, problem: .unreadable(column: "minutes"))
    ])
    model.refresh()
    await waitFor { model.importOutcomes == 3 }
    #expect(list.readState == .partly(unread: 1))
  }

  /// A quit held over typed rows while the day's list shows goes back to the rows, where the
  /// footer says why it was held (U-19a merged with LT4b-1).
  @Test func aHeldQuitShowsTheRowsNotTheList() async throws {
    let (_, addTime) = try await seeded()
    addTime.open(undoManager: nil)
    let id = try #require(addTime.draft?.rows.last?.id)
    addTime.edit(id) {
      $0.activity = "Mending"
      $0.line = .chosen(.lifeOps(.house))
      $0.time = "25"
    }
    addTime.toggleList()
    #expect(addTime.list != nil)
    #expect(addTime.typedRows.count == 1)
    addTime.quitWasHeld()
    #expect(addTime.list == nil)
    #expect(addTime.isPresented)
    #expect(addTime.footer == .quitHeld(1))
  }

  /// The facts name the days from where the entry now starts, not the list's day.
  @Test func theFactsNameTheDayTheEntryStartsOn() throws {
    let zone = DemoVault.calendar.timeZone
    let day = try demoDay
    let before = try #require(day.previous)
    let start = try #require(
      DemoVault.calendar.date(
        from: DateComponents(year: before.year, month: before.month, day: before.day, hour: 23)))
    let span = DateInterval(start: start, duration: 3600)
    #expect(DayListWords.factDay(span, list: day, zone: zone) == before)
    #expect(DayListWords.factDay(nil, list: day, zone: zone) == day)
  }
}
