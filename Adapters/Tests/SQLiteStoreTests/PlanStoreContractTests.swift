import Foundation
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import SQLiteStore

/// The `PlanStore` contract (BH): `Store.commit` writes the record of the plan in its own
/// transaction, and both stores read it back the same. Invented lines and numbers.
@Suite struct PlanStoreContractTests {
  /// 2031-03-04 at 22:30 UTC: already 2031-03-05 in Tokyo.
  let now = Date(timeIntervalSince1970: 1_930_429_800)
  var nextDay: Date { now.addingTimeInterval(86_400) }
  /// The plan lists harp first; its id sorts after chess's, so a read by id cannot pass (round 1).
  let harp = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000012")!)
  let chess = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000011")!)

  func make(_ kind: StoreKind, timeZone: TimeZone = .gmt) throws -> any Store & PlanStore {
    switch kind {
    case .inMemory: InMemoryStore(timeZone: timeZone)
    case .sqlite: try SQLiteStore(timeZone: timeZone)
    }
  }

  func read(harpBudget: Double = 6, sleep: SleepRead = .hours(7.5)) -> PlanRead {
    PlanRead(
      lines: [
        LinePlan(
          lineID: harp, state: .active, budgetHoursPerWeek: harpBudget, floorHoursPerDay: 0.5),
        LinePlan(lineID: chess, state: .paused, budgetHoursPerWeek: nil, floorHoursPerDay: nil),
      ], sleep: sleep)
  }

  func content(_ read: PlanRead, sleep: Double? = 7.5) -> PlanContent {
    PlanContent(lines: read.lines, sleepHoursPerDay: sleep)
  }

  func commit(
    _ store: any Store, _ plan: PlanRead?, at date: Date, timeZone: TimeZone = .gmt
  ) async throws {
    let version = try await store.identityMap().version
    try await store.commit(
      Workspace(timeZone: timeZone, planRead: plan), identities: IdentityMap(),
      expectedVersion: version, at: date, run: nil)
  }

  // 23
  @Test(arguments: StoreKind.allCases)
  func aCommitWithAPlanReadWritesARecordAndOneWithoutWritesNone(kind: StoreKind) async throws {
    let store = try make(kind)
    try await commit(store, nil, at: now)
    #expect(try await store.storedPlans().records.isEmpty)
    #expect(try await store.storedPlans().newestDay == nil)

    try await commit(store, read(), at: now)
    let day = try #require(LocalDay(year: 2031, month: 3, day: 4))
    let stored = try await store.storedPlans()
    #expect(stored.records == [PlanRecord(day: day, content: content(read()))])
    #expect(stored.newestDay == day)
    #expect(stored.unreadable == 0)
    // Never stored with the workspace.
    #expect(try await store.workspace().planRead == nil)

    // The day is the workspace's: in Tokyo the same instant is already the next day.
    let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
    let other = try make(kind, timeZone: tokyo)
    try await commit(other, read(), at: now, timeZone: tokyo)
    #expect(try await other.storedPlans().records.map(\.day) == [day.adding(days: 1)])
  }

  // 24
  @Test(arguments: StoreKind.allCases)
  func aSecondCommitOnTheSameDayReplacesTheRecord(kind: StoreKind) async throws {
    let store = try make(kind)
    try await commit(store, read(), at: now)
    try await commit(store, read(harpBudget: 8), at: now.addingTimeInterval(60))
    let day = try #require(LocalDay(year: 2031, month: 3, day: 4))
    #expect(
      try await store.storedPlans().records == [
        PlanRecord(day: day, content: content(read(harpBudget: 8)))
      ])
    // The next day: the same read adds nothing, a change adds a record, and a change undone on
    // its day takes it away again.
    try await commit(store, read(harpBudget: 8), at: nextDay)
    #expect(try await store.storedPlans().records.count == 1)
    try await commit(store, read(harpBudget: 9, sleep: .kept), at: nextDay)
    let records = try await store.storedPlans().records
    #expect(records.map(\.day) == [day, day.adding(days: 1)])
    #expect(records.last?.content == content(read(harpBudget: 9), sleep: 7.5))
    try await commit(store, read(harpBudget: 8), at: nextDay.addingTimeInterval(60))
    #expect(try await store.storedPlans().records.map(\.day) == [day])
  }

  // 25 (the in-memory side; the SQLite side is in `PlanStoreSQLiteTests`)
  @Test(arguments: StoreKind.allCases)
  func aRefusedCommitWritesNoRecord(kind: StoreKind) async throws {
    let store = try make(kind)
    await #expect(throws: IdentityConflict.self) {
      try await store.commit(
        Workspace(timeZone: .gmt, planRead: read()), identities: IdentityMap(),
        expectedVersion: 7, at: now, run: nil)
    }
    #expect(try await store.storedPlans().records.isEmpty)
  }
}
