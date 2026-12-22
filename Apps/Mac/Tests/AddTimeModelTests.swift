import Foundation
import MoonShineCore
import MoonShineFixtures
import Synchronization
import Testing

@testable import MoonShineMac

/// The tracked fixture, read from the checkout (CLAUDE.md rule 5).
private let trackedSnapshot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")

/// The add-time window's model over Demo's invented data and an in-memory store (LT2c-2): what ⌘↩,
/// ⌘Z and "Undo the earlier list" do. Every rule of a row is Core's and tested there.
@MainActor @Suite(.serialized) struct AddTimeModelTests {
  let store = InMemoryStore(timeZone: DemoVault.calendar.timeZone)

  func loaded() async throws -> (AppModel, AddTimeModel) {
    let model = AppModel(environment: try .demo(snapshot: trackedSnapshot, store: store))
    await model.load()
    let addTime = try #require(model.addTime)
    return (model, addTime)
  }

  /// Typed rows stored now: every `manual` entry in the store.
  func typed() async -> [TimeEntry] {
    let days = LocalDay(year: 2000, month: 1, day: 1)!...LocalDay(year: 2100, month: 1, day: 1)!
    return await store.timeEntries(in: days).rows.map(\.value).filter { $0.source == .manual }
  }

  func type(_ addTime: AddTimeModel, _ activity: String, _ time: String) throws {
    let id = try #require(addTime.draft?.rows.last?.id)
    addTime.edit(id) {
      $0.activity = activity
      $0.line = .chosen(.lifeOps(.house))
      $0.time = time
    }
  }

  func waitFor(_ condition: () -> Bool) async {
    for _ in 0..<1_000 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
  }

  @Test func theSheetOpensOnTheDefaultDay() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    #expect(addTime.isPresented)
    #expect(addTime.draft?.day == AddTimeDraft.defaultDay(now: addTime.now, zone: addTime.zone))
    #expect(!addTime.canStep(by: 1))
    addTime.close()
    #expect(!addTime.isPresented)
    // Esc keeps the draft in memory.
    #expect(addTime.draft != nil)
  }

  @Test func aRefusedListStoresNothing() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "")
    await addTime.confirm()
    #expect(addTime.footer == .refused(count: 1, minutesOnly: true))
    #expect(addTime.isPresented)
    #expect(await typed().isEmpty)
  }

  @Test func aConfirmedListIsStoredOnceAndUndoneOnTheTimeWindow() async throws {
    let (model, addTime) = try await loaded()
    let undo = UndoManager()
    addTime.open(undoManager: undo)
    try type(addTime, "Dishes", "15")
    await addTime.confirm()
    #expect(!addTime.isPresented)
    #expect(addTime.draft == nil)
    #expect(addTime.notice == .stored(entries: 1, minutes: 15, day: try #require(addTime.today)))
    #expect(await typed().map(\.minutes) == [15])
    // Time shows the new minutes at once.
    await waitFor {
      model.addTime?.overview?.logged.entries.contains { $0.source == .manual } == true
    }
    #expect(undo.canUndo)
    #expect(!undo.canRedo)
    undo.undo()
    await waitFor { addTime.notice == nil }
    let left = await typed()
    #expect(left.isEmpty)
    #expect(!undo.canRedo)
  }

  /// Owner, 2026-12-22: after an earlier ⌘↩ stored this list's ids with other values, ⌘↩ is
  /// refused until "Undo the earlier list"; then exactly the corrected list is stored.
  @Test func anEarlierListIsUndoneBeforeTheCorrectedOneIsStored() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    let draft = try #require(addTime.draft)
    // An earlier ⌘↩ that stored and then reported a failure: the same command id, other rows.
    let context = try #require(addTime.context)
    let earlier = try #require(draft.check(context, now: addTime.now).command)
    let other = try LogEntries(
      id: earlier.id,
      entries: [
        Identified(
          try TimeEntry.validated(
            day: draft.day, clock: nil, minutes: 40, subject: .lifeOps(.house), source: .manual,
            activity: "Dishes"))
      ], boundaries: [])
    #expect(try await store.run(other.run, at: addTime.now) == .done)
    await addTime.confirm()
    #expect(addTime.footer == .earlierListStored)
    await addTime.confirm()
    #expect(addTime.footer == .earlierListStored)
    await addTime.undoEarlier()
    #expect(addTime.footer == nil)
    await addTime.confirm()
    #expect(addTime.footer == nil)
    #expect(await typed().map(\.minutes) == [15])
  }

  /// The LT2c plan's critic finding 1: an import's re-read that started before a command's read
  /// and ends after it never puts the older entries back on Time.
  @Test func anOlderReloadReadNeverReplacesACommandsNewerRead() async throws {
    let held = HeldReadsStore()
    let model = AppModel(environment: try .demo(snapshot: trackedSnapshot, store: held))
    await model.load()
    let addTime = try #require(model.addTime)
    held.holdNextRead()
    model.refresh()
    // The ⌘R import's re-read has read the store and waits: it holds no typed entry.
    await waitFor { held.isHolding }
    #expect(held.isHolding)
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    await addTime.confirm()
    #expect(addTime.draft == nil)
    #expect(addTime.overview?.logged.entries.contains { $0.source == .manual } == true)
    held.release()
    await waitFor { model.importOutcomes == 2 }
    #expect(model.importOutcomes == 2)
    #expect(addTime.overview?.logged.entries.contains { $0.source == .manual } == true)
    // The typed names come from the newer read too: the completion offers the stored one.
    addTime.open(undoManager: nil)
    #expect(addTime.context?.activities.completions(for: "Dish").map(\.name) == ["Dishes"])
  }

  @Test func deletingEveryRowStartsAnEmptyDraft() async throws {
    let (_, addTime) = try await loaded()
    addTime.open(undoManager: nil)
    try type(addTime, "Dishes", "15")
    let id = try #require(addTime.draft?.rows.first?.id)
    addTime.removeRow(id)
    #expect(addTime.draft?.rows.count == 1)
    #expect(addTime.draft?.rows.first?.isEmpty == true)
  }

  @Test func theWordsSayWhatTheRowLacks() {
    let locale = Locale(identifier: "en")
    #expect(
      AddTimeWords.footer(.refused(count: 1, minutesOnly: true), locale)
        == "Nothing stored — 1 row needs minutes.")
    #expect(
      AddTimeWords.footer(.refused(count: 2, minutesOnly: false), locale)
        == "Nothing stored — 2 rows need a fix.")
    #expect(AddTimeWords.clock(ClockTime(hour: 9, minute: 5)!) == "09:05")
    #expect(
      AddTimeLineText.choice("house", lines: [], locale) == .chosen(.lifeOps(.house)))
    #expect(AddTimeLineText.choice("", lines: [], locale) == .fromActivity)
    #expect(AddTimeLineText.choice("guitar", lines: [], locale) == .unknown("guitar"))
    #expect(AddTimeLineText.choice("Not mapped", lines: [], locale) == .chosen(.unmapped))
  }

  /// The Line field completes lines and Life ops categories, prefix before word, folded.
  @Test func theLineFieldCompletesLinesAndCategories() {
    let locale = Locale(identifier: "en")
    let line = Line(
      id: LineID(uuid: UUID()), refs: [], key: LineKey("l1"), name: "Cooking school", emoji: "🍳",
      block: "", state: .active, budgetHoursPerWeek: nil, parentLink: nil,
      taskRules: LineTaskRules())
    #expect(AddTimeLineText.matches("HOU", lines: [], locale) == [.lifeOps(.house)])
    #expect(
      AddTimeLineText.matches("cook", lines: [line], locale)
        == [.line(line.id), .lifeOps(.cooking)])
    #expect(AddTimeLineText.matches("school", lines: [line], locale) == [.line(line.id)])
    #expect(AddTimeLineText.matches(" ", lines: [line], locale).isEmpty)
    #expect(AddTimeLineText.matches("not", lines: [], locale).isEmpty)
    #expect(AddTimeLineText.matches("e", lines: [], locale).count <= 8)
  }
}

/// A store whose next entry read, once armed, reads the store and then waits for `release()`:
/// what it returns is what the store held before the wait.
final class HeldReadsStore: Store {
  let inner = InMemoryStore(timeZone: DemoVault.calendar.timeZone)
  private let gate = Mutex<(armed: Bool, held: CheckedContinuation<Void, Never>?)>((false, nil))

  func holdNextRead() { gate.withLock { $0.armed = true } }
  var isHolding: Bool { gate.withLock { $0.held != nil } }
  func release() { gate.withLock { $0.held.take() }?.resume() }

  func timeEntries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<TimeEntry> {
    let rows = await inner.timeEntries(in: days)
    let hold = gate.withLock { state in
      defer { state.armed = false }
      return state.armed
    }
    if hold {
      await withCheckedContinuation { continuation in gate.withLock { $0.held = continuation } }
    }
    return rows
  }

  func identityMap() async throws -> VersionedIdentityMap { try await inner.identityMap() }
  func commit(
    _ workspace: Workspace, identities: IdentityMap, expectedVersion: Int, at now: Date,
    run: PendingImportRun?
  ) async throws {
    try await inner.commit(
      workspace, identities: identities, expectedVersion: expectedVersion, at: now, run: run)
  }
  func lastCommittedImport() async throws -> ImportRun? { try await inner.lastCommittedImport() }
  func recordFailure(_ run: PendingImportRun, _ kind: ImportFailure) async throws {
    try await inner.recordFailure(run, kind)
  }
  func lastImportAttempt() async throws -> ImportRun? { try await inner.lastImportAttempt() }
  func workspace() async throws -> Workspace { try await inner.workspace() }
  func stored() async throws -> StoredWorkspace { try await inner.stored() }
  func dayBoundaries(in days: ClosedRange<LocalDay>) async throws -> TimeRows<DayBoundary> {
    try await inner.dayBoundaries(in: days)
  }
  func apply(_ change: TimeChange, at now: Date) async throws {
    try await inner.apply(change, at: now)
  }
  func run(_ command: CommandRun, at now: Date) async throws -> CommandOutcome {
    try await inner.run(command, at: now)
  }
  func undo(_ id: CommandID, at now: Date) async throws -> CommandOutcome {
    try await inner.undo(id, at: now)
  }
  func commands(limit: Int) async throws -> [CommandLogItem] {
    try await inner.commands(limit: limit)
  }
}
