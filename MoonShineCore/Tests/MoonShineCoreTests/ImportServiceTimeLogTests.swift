import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// The aTimeLogger step of `ImportService` (spec AT): it reads when a stamp or the lines changed,
/// records what it read only after the store took it, and clears the days before a cutover that
/// moved later. Invented data; Riga's zone.
@Suite struct ImportServiceTimeLogTests {
  static let riga = TimeZone(identifier: "Europe/Riga")!
  static let violin = LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!)
  static let lines: [LineKey: LineID] = ["violin": violin]
  static let now = Date(timeIntervalSince1970: 1_950_000_000)

  static func day(_ month: Int, _ day: Int) -> LocalDay {
    LocalDay(year: 2031, month: month, day: day)!
  }

  static func mapping(from: LocalDay) -> TimeLogMapping {
    try! TimeLogMapping.validated(
      from: from, timeZone: riga, rules: [TimeLogRule(activity: "Scales", target: .line("violin"))])
  }

  static func scales(_ day: LocalDay, minutes: Int = 30) -> TimeLogRecord {
    TimeLogRecord(
      activity: "Scales", duration: minutes, from: WallMinute(day: day, hour: 9, minute: 0)!,
      to: WallMinute(day: day, hour: 9, minute: minutes)!)
  }

  static func stamps(_ n: Int64) -> TimeLogStamps {
    TimeLogStamps(
      exports: [FileStamp(modifiedNanoseconds: n, size: 100, inode: 7)],
      mapping: FileStamp(modifiedNanoseconds: 1, size: 10, inode: 8))
  }

  func service(_ source: FakeTimeLog, store: any Store) -> ImportService {
    ImportService(
      tasks: GatedTaskProvider(open: true), notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: []), vaultTimeZone: { TestWorld.timeZone },
      workbook: nil, timeLog: source, clock: .frozen(at: Self.now))
  }

  func stored(_ store: any Store) async throws -> [TimeEntry] {
    try await store.timeEntries(in: Self.day(1, 1)...Self.day(12, 31)).rows.map(\.value)
  }

  @Test func itReadsOnceWhileNothingChanges() async throws {
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)),
        snapshot: TimeLogSnapshot(exports: [[Self.scales(Self.day(3, 4))]])))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    await service.importTimeLog(lines: Self.lines)
    #expect(await source.reads == 1)
    #expect(try await stored(store).map(\.minutes) == [30])
    var counts = TimeLogStoreCounts()
    counts.inserted = 1
    counts.exports = 1
    #expect(await service.timeLogStatus == .stored(counts))
  }

  /// Plan test 9's rule in Core: a second read of the same export stores nothing new.
  @Test func aSecondReadOfTheSameExportChangesNothing() async throws {
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)),
        snapshot: TimeLogSnapshot(exports: [[Self.scales(Self.day(3, 4))]])))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    await source.set(stamps: Self.stamps(2))
    await service.importTimeLog(lines: Self.lines)
    #expect(await source.reads == 2)
    var counts = TimeLogStoreCounts()
    counts.unchanged = 1
    counts.exports = 1
    #expect(await service.timeLogStatus == .stored(counts))
  }

  /// Plan test 13 through the step: a trial in January, then `from` moved to February.
  @Test func fromMovedLaterClearsTheDaysBeforeIt() async throws {
    let export = [Self.scales(Self.day(1, 20)), Self.scales(Self.day(3, 4))]
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(1, 1)), snapshot: TimeLogSnapshot(exports: [export])))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    #expect(try await stored(store).count == 2)
    await source.set(stamps: Self.stamps(2))
    await source.set(
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)), snapshot: TimeLogSnapshot(exports: [export])))
    await service.importTimeLog(lines: Self.lines)
    #expect(try await stored(store).map(\.day) == [Self.day(3, 4)])
  }

  @Test func anUnreadExportIsCountedAndClearsNothing() async throws {
    let export = [Self.scales(Self.day(1, 20))]
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(1, 1)), snapshot: TimeLogSnapshot(exports: [export])))
    let store = InMemoryStore()
    let service = service(source, store: store)
    await service.importTimeLog(lines: Self.lines)
    await source.set(stamps: Self.stamps(2))
    await source.set(
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)),
        snapshot: TimeLogSnapshot(exports: [], unread: [.notDownloaded: 1])))
    await service.importTimeLog(lines: Self.lines)
    #expect(try await stored(store).count == 1)
    var counts = TimeLogStoreCounts()
    counts.notRead = 1
    #expect(await service.timeLogStatus == .stored(counts))
  }

  @Test func anUnavailableFolderForgetsTheKeySoTheSameExportIsReadAgain() async throws {
    let input = TimeLogInput.read(
      mapping: Self.mapping(from: Self.day(2, 1)),
      snapshot: TimeLogSnapshot(exports: [[Self.scales(Self.day(3, 4))]]))
    let source = FakeTimeLog(stamps: Self.stamps(1), input: input)
    let service = service(source, store: InMemoryStore())
    await service.importTimeLog(lines: Self.lines)
    await source.set(input: .unavailable(.folderMissing))
    await source.set(stamps: nil)
    await service.importTimeLog(lines: Self.lines)
    #expect(await service.timeLogStatus == .unavailable(.folderMissing))
    await source.set(stamps: Self.stamps(1))
    await source.set(input: input)
    await service.importTimeLog(lines: Self.lines)
    #expect(await source.reads == 3)
  }

  @Test func theStepRunsAfterTheTaskImport() async throws {
    let store = InMemoryStore()
    let source = FakeTimeLog(
      stamps: Self.stamps(1),
      input: .read(
        mapping: Self.mapping(from: Self.day(2, 1)),
        snapshot: TimeLogSnapshot(exports: [[Self.scales(Self.day(3, 4))]])))
    try await service(source, store: store).run(ImportRequest(trigger: .manual))
    #expect(await source.reads == 1)
  }
}

actor FakeTimeLog: TimeLogSource {
  private var currentStamps: TimeLogStamps?
  private var input: TimeLogInput
  private(set) var reads = 0

  init(stamps: TimeLogStamps?, input: TimeLogInput) {
    currentStamps = stamps
    self.input = input
  }

  func set(stamps: TimeLogStamps?) { currentStamps = stamps }
  func set(input: TimeLogInput) { self.input = input }

  func stamps() -> TimeLogStamps? { currentStamps }

  func read() -> TimeLogInput {
    reads += 1
    return input
  }
}
