import Foundation
import MoonShineCore
import SQLiteStore
import Testing

@testable import moonshine_import

#if os(macOS)

  /// `workbook-import` (X4): the owner's live check on a copy of the app's store, in his own
  /// terminal only. Totals are read back from the copy; a second import on a fresh step reads
  /// the file again and changes nothing; the copy never outlives the run. Everything here is
  /// invented, under a temporary base.
  @Suite struct WorkbookImportCheckTests {
    static let june = CalendarMonth(year: 2031, month: 6)!
    static let august = CalendarMonth(year: 2031, month: 8)!
    static let violin = Line(
      id: LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!), refs: [],
      key: "violin", name: "Violin", emoji: nil, block: "Creative", state: .active,
      budgetHoursPerWeek: 3, parentLink: nil, taskRules: LineTaskRules())

    static let mapping = try! WorkbookMapping.validated(
      markers: WorkbookMarkers(context: "📝", totals: "TOTAL", indicators: ["SIGNALS"]),
      versions: [
        WorkbookMappingVersion(
          from: CalendarMonth(year: 2031, month: 1)!,
          groups: [
            WorkbookGroupRule(group: "🎻 Music", target: .line("violin")),
            WorkbookGroupRule(group: "🧹 Chores", target: .lifeOps("house")),
          ], items: [])
      ])

    static func june(_ extra: [WorkbookRow] = []) -> WorkbookSnapshot {
      .read([
        WorkbookMonth(
          month: june,
          read: .success(
            [
              WorkbookRow(number: 1, label: "🎻 Music", days: [:]),
              WorkbookRow(
                number: 2, label: "  Scales", days: [1: .minutes(30), 2: .minutes(20)],
                derivedCells: 1),
              WorkbookRow(number: 3, label: "🧹 Chores", days: [:]),
              WorkbookRow(number: 4, label: "  Dishes", days: [1: .minutes(15)]),
            ] + extra))
      ])
    }

    let base: URL
    let folder: URL
    let store: SQLiteStore

    init() async throws {
      base = FileManager.default.temporaryDirectory.appending(
        path: "workbook-import-\(UUID().uuidString)", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
      folder = try DataFolder.create(base: base)
      // Held open, as the running app holds it: the copy opens it read-only.
      store = try SQLiteStore(path: DataFolder.appStorePath(in: folder))
      try await store.commit(
        Workspace(timeZone: .gmt, lines: [Self.violin]), identities: IdentityMap(),
        expectedVersion: 0, at: Date(timeIntervalSince1970: 1_950_000_000), run: nil)
    }

    func run(_ snapshot: WorkbookSnapshot, afterCopy: () throws -> Void = {}) async throws
      -> [String]
    {
      try await MoonShineImport.workbookImport(
        source: Fixed(snapshot: snapshot), months: [Self.june, Self.august], dataFolder: folder,
        afterCopy: afterCopy)
    }

    func dataFiles() throws -> [String] {
      try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
        .sorted()
    }

    @Test func theTotalsComeFromTheCopyAndASecondImportChangesNothing() async throws {
      let lines = try await run(Self.june())
      #expect(
        lines.filter { !$0.hasPrefix("step: ") } == [
          "workbook: read · inserted 3 · replaced 0 · removed 0 · unchanged 0 · months left alone 0",
          "month 1: clean · derived cells in item rows 1 · after the workbook's end 0",
          "  line violin: 50 min",
          "  life ops: 15 min · unmapped: 0 min",
          "month 2: absent from the workbook",
          "  life ops: 0 min · unmapped: 0 min",
          "second import: inserted 0 · replaced 0 · removed 0 · changes rows +0",
        ])
      #expect(lines.contains { $0.hasPrefix("step: ") && $0.hasSuffix(" s") })
    }

    @Test func theAppsStoreIsNeverWrittenAndNoCopyIsLeft() async throws {
      let path = DataFolder.appStorePath(in: folder)
      let data = { ["", "-wal"].map { FileManager.default.contents(atPath: path + $0) } }
      let before = data()
      let files = try dataFiles()
      _ = try await run(Self.june())
      #expect(data() == before)
      #expect(try dataFiles() == files)
      #expect(
        try await store.timeEntries(
          in: LocalDay(year: 2031, month: 1, day: 1)!...LocalDay(year: 2031, month: 12, day: 31)!
        ).rows.isEmpty)
    }

    @Test func anErrorAfterTheCopyLeavesNoCopy() async throws {
      struct Injected: Error {}
      let files = try dataFiles()
      await #expect(throws: Injected.self) {
        _ = try await run(Self.june(), afterCopy: { throw Injected() })
      }
      #expect(try dataFiles() == files)
    }

    @Test func aMonthThatIsNotCleanNamesItsProblemsAndTheTotalsAreTheStoredOnes() async throws {
      let lines = try await run(
        Self.june([WorkbookRow(number: 5, label: "  Etudes", days: [3: .notWholeNumber])]))
      #expect(
        lines.contains(
          "month 1: not clean · problems 1 · derived cells in item rows 1"
            + " · after the workbook's end 0"))
      #expect(lines.contains("  line violin: 50 min"))
    }

    /// PR #88 round 1: a row stored before and kept by a month that is not clean is in the
    /// totals, which only a read back from the copy can give; the read alone gives 50.
    @Test func theTotalsHoldARowTheReadNoLongerHas() async throws {
      let day = LocalDay(year: 2031, month: 6, day: 3)!
      let kept = try TimeEntry.validated(
        day: day, clock: nil, minutes: 7, subject: .line(Self.violin.id), source: .excel,
        sourceKey: SourceKey.workbook(day: day, section: nil, group: "🎻 Music", item: "Scales"))
      try await store.apply(
        TimeChange(insertedEntries: [Identified(kept)]),
        at: Date(timeIntervalSince1970: 1_950_000_000))
      let lines = try await run(
        Self.june([WorkbookRow(number: 5, label: "  Etudes", days: [3: .notWholeNumber])]))
      #expect(lines.contains("  line violin: 57 min"))
    }

    @Test func everyOutcomeHasItsWords() {
      var counts = WorkbookStoreCounts()
      let read = { (outcome: WorkbookMonthImport.Outcome) in
        WorkbookImport.read(
          months: [WorkbookMonthImport(month: Self.june, outcome: outcome)], unmappedLabels: 0)
      }
      #expect(
        MoonShineImport.outcome(Self.june, read(.notRead(.layoutNotFound)), counts)
          == "not read (layoutNotFound)")
      #expect(
        MoonShineImport.outcome(Self.june, read(.noMappingVersion), counts)
          == "no mapping version")
      #expect(
        MoonShineImport.outcome(Self.august, read(.noMappingVersion), counts)
          == "absent from the workbook")
      counts.leftAlone = [Self.june]
      #expect(
        MoonShineImport.outcome(Self.june, read(.noMappingVersion), counts)
          == "left alone: a stored row does not read")
    }

    @Test func aWorkbookNotReadIsOneLine() async throws {
      let lines = try await run(.notRead(.workbookInvalid))
      #expect(lines == ["workbook: not read (workbookInvalid)"])
    }

    @Test func noAppStoreThrows() async throws {
      let empty = try DataFolder.create(
        base: FileManager.default.temporaryDirectory.appending(path: "empty-\(UUID().uuidString)"))
      await #expect(throws: (any Error).self) {
        _ = try await MoonShineImport.workbookImport(
          source: Fixed(snapshot: Self.june()), months: [Self.june, Self.august],
          dataFolder: empty)
      }
    }

    @Test func twoMonthsThatParseAndDifferOrNothing() {
      #expect(
        MoonShineImport.typedMonths(["2031-06", "2031-08"]) == [Self.june, Self.august])
      #expect(MoonShineImport.typedMonths(["2031-06", "2031-06"]) == nil)
      #expect(MoonShineImport.typedMonths(["2031-6", "2031-08"]) == nil)
      #expect(MoonShineImport.typedMonths(["2031-06"]) == nil)
      #expect(MoonShineImport.typedMonths(["2031-06", "2031-13"]) == nil)
      // PR #88 round 1: `Int` takes a sign; a month is digits only.
      #expect(MoonShineImport.typedMonths(["2031-+6", "2031-08"]) == nil)
      #expect(MoonShineImport.typedMonths(["+203-06", "2031-08"]) == nil)
      #expect(MoonShineImport.typedMonths(["2031-06", "2031--8"]) == nil)
    }

    @Test func aPipeIsRefusedBeforeAnythingIsRead() {
      let pipe = Pipe()
      #expect(
        MoonShineImport.importRefusal(output: pipe.fileHandleForWriting.fileDescriptor)?
          .hasSuffix("Nothing was read.") == true)
    }
  }

  /// A workbook with fixed stamps, read as `snapshot` under the test mapping.
  private struct Fixed: TimeSource {
    let snapshot: WorkbookSnapshot

    func stamps() async -> WorkbookStamps {
      let stamp = FileStamp(modifiedNanoseconds: 1, size: 1, inode: 1)
      return WorkbookStamps(workbook: stamp, mapping: stamp)
    }

    func read() async -> WorkbookInput {
      .read(mapping: WorkbookImportCheckTests.mapping, snapshot: snapshot)
    }
  }

#endif
