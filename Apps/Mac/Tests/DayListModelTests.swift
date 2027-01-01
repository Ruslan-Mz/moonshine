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

  func loaded() async throws -> (AppModel, AddTimeModel) {
    let model = AppModel(environment: try .demo(snapshot: trackedSnapshot, store: store))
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
  }
}
