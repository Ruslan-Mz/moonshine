import Foundation
import MoonShineCore
import ObsidianAdapter
import SQLiteStore
import Testing
import TimeLogAdapter

@testable import moonshine_import

#if os(macOS)

  /// `timelog` (AT-a): the owner's live check of his exports, in his own terminal only. Counts,
  /// kinds and one day's minutes; the app's store is only copied. Everything here is invented.
  @Suite struct TimeLogCheckTests {
    static let violin = Line(
      id: LineID(uuid: UUID(uuidString: "00000000-0000-7000-8000-000000000001")!), refs: [],
      key: "violin", name: "Violin", emoji: nil, block: "Creative", state: .active,
      budgetHoursPerWeek: 3, parentLink: nil, taskRules: LineTaskRules())
    static let fixtures = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../../fixtures/timelog").standardized

    let folder: URL
    let exports: URL
    let store: SQLiteStore

    init() async throws {
      let base = FileManager.default.temporaryDirectory.appending(
        path: "timelog-check-\(UUID().uuidString)", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
      folder = try DataFolder.create(base: base)
      exports = base.appending(path: "exports", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(at: exports, withIntermediateDirectories: true)
      try FileManager.default.copyItem(
        at: Self.fixtures.appending(path: "export.csv"), to: exports.appending(path: "export.csv"))
      try FileManager.default.copyItem(
        at: Self.fixtures.appending(path: "mapping.yaml"),
        to: DataFolder.timeLogMappingFile(in: folder))
      // Held open, as the running app holds it: the copy opens it read-only.
      store = try SQLiteStore(path: DataFolder.appStorePath(in: folder))
      try await store.commit(
        Workspace(timeZone: .gmt, lines: [Self.violin]), identities: IdentityMap(),
        expectedVersion: 0, at: Date(timeIntervalSince1970: 1_950_000_000), run: nil)
    }

    func run(_ day: LocalDay, through last: LocalDay? = nil) async throws -> [String] {
      try await MoonShineImport.timeLog(
        source: TimeLogFolder(
          folder: exports, mappingFile: DataFolder.timeLogMappingFile(in: folder),
          readMapping: { TimeLogMappingFile.forImport(file: $0) }),
        days: day...(last ?? day), dataFolder: folder)
    }

    /// The read's first day line.
    func dayLine(_ lines: [String]) -> String? { lines.first { $0.hasPrefix("day:") } }

    @Test func theFixtureInCounts() async throws {
      let lines = try await run(LocalDay(year: 2031, month: 3, day: 4)!)
      let none =
        " · days left alone 0 · days kept while an export is not read 0"
        + " · night pieces not used 0 · days with problems 0 · with a line not in the note 0"
      #expect(
        lines == [
          "exports: read 1 · not read 0 · older not read 0 · records in the newest 5",
          "days: 2 · with night pieces only 0 · with problems 0 · night pieces not used 0"
            + " · records before the cutover 1",
          "entries: 5 · not mapped 1 · activities not mapped 1",
          "problems: 0 · notes: 0",
          "day: entries 3 · tracked 90 min · by the clock 90 min · in parallel 0 min"
            + " · not mapped 20 min · problems 0",
          "import 1: inserted 5 · replaced 0 · removed 0 · unchanged 0" + none,
          "import 2: inserted 0 · replaced 0 · removed 0 · unchanged 5" + none
            + " · changes written 0",
          "stored: entries 3 · tracked 90 min · by the clock 90 min · in parallel 0 min",
        ])
      let other = try await run(LocalDay(year: 2031, month: 3, day: 9)!)
      #expect(dayLine(other) == "day: not in the exports")
    }

    /// Spec AT's acceptance for a week: the days read back from the copy, all of them.
    @Test func aWeekIsReadBackFromTheCopy() async throws {
      let lines = try await run(
        LocalDay(year: 2031, month: 3, day: 2)!, through: LocalDay(year: 2031, month: 3, day: 8)!)
      #expect(lines.last?.hasPrefix("stored: entries 5 ·") == true)
    }

    /// Tram 08:00–08:40 with Scales 08:10–08:20 inside it, then Nap 08:30–09:00 over its end: 80
    /// minutes, 60 by the clock.
    @Test func aDayWithAnOverlap() async throws {
      let day = "мар. 6, 2031, 08"
      let rows = [
        "Nap,0:30,\"\(day):30 AM\",\"мар. 6, 2031, 09:00 AM\",,",
        "Scales,0:10,\"\(day):10 AM\",\"\(day):20 AM\",,",
        "Tram + walk,0:40,\"\(day):00 AM\",\"\(day):40 AM\",,",
      ]
      let header = "Activity type,Duration,From,To,Комментарий,Tags"
      try Data(([header] + rows).joined(separator: "\n").utf8)
        .write(to: exports.appending(path: "second.csv"))
      let lines = try await run(LocalDay(year: 2031, month: 3, day: 6)!)
      #expect(
        dayLine(lines)
          == "day: entries 3 · tracked 80 min · by the clock 60 min · in parallel 20 min"
          + " · not mapped 0 min · problems 0")
      #expect(
        lines.last
          == "stored: entries 3 · tracked 80 min · by the clock 60 min · in parallel 20 min")
    }

    /// Rule 5: no activity, line, note or file name, whatever went wrong.
    @Test func noNameIsPrinted() async throws {
      try Data("name,value\n".utf8).write(to: exports.appending(path: "Sketchbook.csv"))
      try await store.commit(
        Workspace(timeZone: .gmt, lines: []), identities: IdentityMap(), expectedVersion: 1,
        at: Date(timeIntervalSince1970: 1_950_000_100), run: nil)
      let text = try await run(LocalDay(year: 2031, month: 3, day: 5)!).joined(separator: "\n")
      #expect(text.contains("not read 1 (notAnExport 1)"))
      #expect(text.contains("unknownLine 1"))
      for name in ["Scales", "Nap", "Tram", "Sketch", "violin", "invented", "csv", "2031"] {
        #expect(!text.contains(name), "\(name)")
      }
    }

    @Test func theAppsStoreIsNeverWrittenAndNoCopyIsLeft() async throws {
      let path = DataFolder.appStorePath(in: folder)
      let data = { ["", "-wal"].map { FileManager.default.contents(atPath: path + $0) } }
      let names = {
        try FileManager.default.contentsOfDirectory(
          atPath: self.folder.path(percentEncoded: false)
        ).sorted()
      }
      let (before, files) = (data(), try names())
      _ = try await run(LocalDay(year: 2031, month: 3, day: 4)!)
      #expect(data() == before)
      #expect(try names() == files)
    }

    @Test func withoutTheMappingFileItSaysSo() async throws {
      try FileManager.default.removeItem(at: DataFolder.timeLogMappingFile(in: folder))
      let lines = try await run(LocalDay(year: 2031, month: 3, day: 4)!)
      #expect(lines == ["exports: not read (mappingMissing)"])
    }

    @Test func theDayIsTypedInFull() {
      #expect(MoonShineImport.typedDay("2031-03-04") == LocalDay(year: 2031, month: 3, day: 4))
      for text in ["2031-3-4", "2031-02-30", "2031-+3-04", "2031-03", "2031-03-04-05", ""] {
        #expect(MoonShineImport.typedDay(text) == nil, "\(text)")
      }
    }

    @Test func aPipeIsRefusedBeforeAnythingIsRead() {
      let pipe = Pipe()
      #expect(
        MoonShineImport.timeLogRefusal(output: pipe.fileHandleForWriting.fileDescriptor)?
          .hasSuffix("Nothing was read.") == true)
    }
  }

#endif
