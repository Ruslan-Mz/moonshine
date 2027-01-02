import AssistantKeychain
import ExcelAdapter
import Foundation
import MoonShineCore
import ObsidianAdapter
import OmniFocusAdapter
import SQLiteStore
import TimeLogAdapter

#if os(macOS)

  /// Measures the live OmniFocus import (phase 1, S3a-1) and checks the vault (S3b-2). Prints
  /// counts and timings only, never titles, ids, paths or note names (except `vault --paths`,
  /// below, and `workbook-import`, which prints line keys: both for the owner's own terminal
  /// only, refused when the output is a pipe or a file). Run from the repository root
  /// (OmniFocus running for the first three):
  ///
  ///     swift run -c release --package-path Adapters moonshine-import full [runs]
  ///     swift run -c release --package-path Adapters moonshine-import incremental <minutes>
  ///     swift run -c release --package-path Adapters moonshine-import probe
  ///     swift run -c release --package-path Adapters moonshine-import vault <folder>
  ///     swift run -c release --package-path Adapters moonshine-import vault --paths <folder>
  ///     swift run -c release --package-path Adapters moonshine-import timings
  ///
  /// `timings` reads the app's own store, `MoonShine.sqlite` in the data folder, read-only:
  /// per trigger, how long from the signal to the landing, and the 5 s target (ADR-0011).
  /// It writes nothing and creates no folder.
  ///
  /// `vault` only reads the vault folder and writes nothing: no store, no files. `--paths` also
  /// prints each problem's kind, vault-relative path and line: owner only, in the owner's own
  /// terminal. An agent never runs it, and its output never goes into a log, commit or PR.
  ///
  /// `full` imports into its own store, `moonshine-import.sqlite` in the data folder
  /// (`~/Library/Application Support/MoonShine/`, created if missing); never the app's
  /// `MoonShine.sqlite` next to it. It reads `mapping.yaml` there first (an invalid file stops it),
  /// then OmniFocus, and only after that first read succeeds does it recreate its store, so a
  /// failed read removes nothing; run 1's "import" phase includes that. One run unless `runs` is
  /// given. The vault is not read here (`VaultSnapshot.notRead`), so every task maps to Life ops.
  @main
  struct MoonShineImport {
    /// 300 s for the measurement only (a full read may exceed the adapter's 30 s default).
    static let bridge = OmniFocusBridge(
      script: URL(filePath: "bridge/snapshot.js"), timeout: .seconds(300))
    static let clock = ContinuousClock()
    static let runs = 3

    static func main() async {
      let arguments = Array(CommandLine.arguments.dropFirst())
      do {
        switch (arguments.first, arguments.dropFirst().first) {
        case ("full", let second):
          guard let count = second == nil ? 1 : second.flatMap({ Int($0) }), count > 0 else {
            usage()
          }
          try await full(runs: count, base: try applicationSupport(), bridge: bridge)
        case ("incremental", let minutes?):
          guard let minutes = Int(minutes), minutes > 0 else { usage() }
          try await incremental(minutes: minutes)
        case ("probe", nil): try await probe()
        case ("vault", "--paths") where arguments.count == 3:
          // Checked before anything is read: paths go only to the owner's own terminal.
          if let refusal = pathsRefusal(output: STDOUT_FILENO) {
            // To standard error: standard output is the pipe or file being refused.
            FileHandle.standardError.write(Data((refusal + "\n").utf8))
            exit(2)
          }
          try vault(at: arguments[2], paths: true)
        case ("vault", let folder?) where arguments.count == 2: try vault(at: folder, paths: false)
        case ("timings", nil): try timings(base: try applicationSupport())
        case ("workbook-sheets", let file?) where arguments.count == 2:
          // Checked before anything is read, as for `vault --paths` (owner, 2026-11-29).
          if let refusal = workbookRefusal(output: STDOUT_FILENO) {
            FileHandle.standardError.write(Data((refusal + "\n").utf8))
            exit(2)
          }
          try workbookSheets(at: file)
        case ("workbook", _) where arguments.count == 4:
          if let refusal = rowsRefusal(output: STDOUT_FILENO) {
            FileHandle.standardError.write(Data((refusal + "\n").utf8))
            exit(2)
          }
          try workbookRows(file: arguments[1], mapping: arguments[2], vault: arguments[3])
        case ("workbook-import", let file?) where arguments.count == 4:
          // Checked before anything is read, as for `vault --paths` (owner, 2026-12-05).
          if let refusal = importRefusal(output: STDOUT_FILENO) {
            FileHandle.standardError.write(Data((refusal + "\n").utf8))
            exit(2)
          }
          guard let months = typedMonths(Array(arguments[2...])) else { usage() }
          let folder = DataFolder.url(base: try applicationSupport())
          let source = ExcelTimeSource(
            file: URL(filePath: file), mappingFile: DataFolder.workbookMappingFile(in: folder),
            readMapping: { WorkbookMappingFile.forImport(file: $0) })
          for line in try await workbookImport(source: source, months: months, dataFolder: folder) {
            print(line)
          }
        case ("timelog", let exports?) where (3...4).contains(arguments.count):
          // Checked before anything is read, as for `vault --paths`.
          if let refusal = timeLogRefusal(output: STDOUT_FILENO) {
            FileHandle.standardError.write(Data((refusal + "\n").utf8))
            exit(2)
          }
          guard let first = typedDay(arguments[2]),
            let last = arguments.count == 4 ? typedDay(arguments[3]) : first, first <= last
          else { usage() }
          let folder = DataFolder.url(base: try applicationSupport())
          let source = TimeLogFolder(
            folder: URL(filePath: exports, directoryHint: .isDirectory),
            mappingFile: DataFolder.timeLogMappingFile(in: folder),
            readMapping: { TimeLogMappingFile.forImport(file: $0) })
          for line in try await timeLog(source: source, days: first...last, dataFolder: folder) {
            print(line)
          }
        case ("eval-dictation", _):
          // Paid calls: the command checks the terminal and asks for `yes` before the key is read.
          // Both stop an accident, not a process set on getting round them (a pseudo-terminal
          // passes both); the Keychain's dialog for an item that trusts no program is what holds.
          exit(
            await EvalDictation.run(
              arguments: Array(arguments.dropFirst()),
              set: FileManager.default.contents(atPath: EvalDictation.setPath),
              ownSet: EvalDictation.isOwnSet(
                atPath: EvalDictation.setPath, repository: EvalDictation.repository),
              readKey: { AssistantKeychain.live(provider: "claude").read() },
              makeProvider: EvalDictation.liveProvider, startTimer: EvalDictation.liveTimer,
              io: EvalDictation.liveIO()))
        default: usage()
        }
      } catch {
        print("error: \(describe(error))")
        exit(1)
      }
    }

    static func usage() -> Never {
      print(
        """
        usage: moonshine-import full [runs] | incremental <minutes> | probe
                             | vault [--paths] <folder> | timings | workbook-sheets <file>
                             | workbook <file> <mapping> <vault>
                             | workbook-import <file> <YYYY-MM> <YYYY-MM>
                             | timelog <folder> <YYYY-MM-DD> [<YYYY-MM-DD>]
                             | eval-dictation --provider claude --model <id> [--effort <e>]
                               [--runs <n>] [--run] [--details]
          vault <folder>  reads the vault and prints counts only; writes nothing (no store, no files)
          vault --paths <folder>  also prints each problem's kind, vault-relative path and line;
                          for the owner's own terminal only: never run by an agent, never pasted
                          into a log, commit or PR
          timings         reads the app's store read-only and prints counts and seconds only
          workbook-sheets <file>  reads the workbook's sheet list and month grids and prints counts
                          and an error kind only; for the owner's own terminal only, like
                          vault --paths
          workbook <file> <mapping> <vault>  reads the workbook's rows through the mapping file
                          and the vault's lines and prints counts and kinds only; writes nothing;
                          for the owner's own terminal only, like vault --paths
          workbook-import <file> <month> <month>  imports the workbook twice into a copy of the
                          app's store, through excel-mapping.yaml in the data folder, and prints
                          the two months' totals by line key; the app's store is never written;
                          for the owner's own terminal only, like vault --paths
          timelog <folder> <day> [<last day>]  reads aTimeLogger's exports through
                          atimelogger-mapping.yaml in the data folder and prints counts and the
                          first day's minutes, then imports them twice into a copy of the app's
                          store and prints both imports' counts and the days' minutes read back;
                          the app's store is never written; for the owner's own terminal only,
                          like vault --paths
          eval-dictation  runs fixtures/eval/dictations.json, from the repository root, against
                          one model and prints counts, kinds, case ids, seconds and dollars only;
                          without --run it prints the estimate and sends nothing; --run needs the
                          owner's own terminal and a typed yes, then reads the key from the
                          login keychain (service "MoonShine assistant", account "claude") and
                          makes paid calls;
                          --details also prints each failed case's expected and read rows
                          (kinds, days, times, keys, blocks): the invented set's only, refused
                          for any other set
        """)
      exit(2)
    }

    // MARK: Modes

    /// The data folder's base; only this entry point and the app's name it.
    static func applicationSupport() throws -> URL {
      try FileManager.default.url(
        for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
    }

    static func full(runs: Int, base: URL, bridge: OmniFocusBridge) async throws {
      // Only `full` creates the folder: `vault` writes nothing.
      let storePath = try Self.storePath(base: base)
      let mapping = try MappingFile.read(
        file: DataFolder.mappingFile(in: DataFolder.url(base: base)))
      let groups: Set<String> = if case .groups(let groups) = mapping { groups } else { [] }
      var opened: SQLiteStore?
      var workspace: Workspace?
      let names = ["bridge", "decode+validate", "import", "commit", "total", "OmniFocus held"]
      var phases: [[Duration]] = []
      var last: SnapshotDocument?
      for run in 1...runs {
        var marks = [clock.now]
        let output = try await bridge.run(.full)
        marks.append(clock.now)
        let document = try SnapshotDocument.decode(output.json)
        let source = try SnapshotMapper.map(document)
        // Only a full snapshot replaces the store: a delta would stand for everything.
        if let since = source.modifiedSince { throw PartialSnapshotError(modifiedSince: since) }
        marks.append(clock.now)
        let store: SQLiteStore
        if let opened {
          store = opened
        } else {
          // Only now that OmniFocus was read in full and validated: a failed read leaves the
          // old store as it was.
          try removeStore(at: storePath)
          store = try SQLiteStore(path: storePath)
          opened = store
        }
        var identities = try await store.identityMap()
        let imported = Importer(metaTagGroups: groups).makeWorkspace(
          tasks: source, vault: .notRead(), stored: try await store.workspace(),
          approvedLineRemovals: [], identities: &identities.map, now: Date())
        workspace = imported
        marks.append(clock.now)
        // The measurement records its own phases; it adds no row to `imports`.
        try await store.commit(
          imported, identities: identities.map, expectedVersion: identities.version, at: Date(),
          run: nil)
        marks.append(clock.now)
        let steps = zip(marks.dropFirst(), marks).map { $0 - $1 }
        phases.append(steps + [marks[marks.count - 1] - marks[0], output.omniFocusTime])
        print("run \(run)\(run == 1 ? " (empty store)" : ""): " + line(phases[run - 1], names))
        last = document
      }
      if runs > 1 { print("median: " + line(median(phases), names)) }
      if let last { report(last) }
      if let workspace {
        print(
          mappingLine(
            mapping, found: workspace.groupsFound(groups),
            metaTags: workspace.tags.filter(\.isMeta).count))
      }
    }

    static func incremental(minutes: Int) async throws {
      let since = Date().addingTimeInterval(-Double(minutes) * 60)
      let names = ["bridge", "decode+validate", "total", "OmniFocus held"]
      var phases: [[Duration]] = []
      var delta: TaskSourceSnapshot?
      for run in 1...runs {
        let start = clock.now
        let output = try await bridge.run(.incremental(since: since))
        let fetched = clock.now
        delta = try SnapshotMapper.map(try SnapshotDocument.decode(output.json))
        phases.append([
          fetched - start, clock.now - fetched, clock.now - start, output.omniFocusTime,
        ])
        print("run \(run): " + line(phases[run - 1], names))
      }
      print("median: " + line(median(phases), names))
      if let delta {
        print(
          "delta since \(minutes) min: projects \(delta.projects.count) · tasks \(byStatus(delta.tasks.map(\.status.rawValue)))"
        )
      }
    }

    static func probe() async throws {
      let names = ["probe", "OmniFocus held"]
      var phases: [[Duration]] = []
      var probe: ChangeProbe?
      for run in 1...runs {
        let start = clock.now
        let measured = try await bridge.probe()
        probe = measured.value
        phases.append([clock.now - start, measured.omniFocusTime])
        print("run \(run): " + line(phases[run - 1], names))
      }
      print("median: " + line(median(phases), names))
      if let probe {
        let latest = probe.latestModified.flatMap { try? Date.ISO8601FormatStyle().parse($0) }
        let age = latest.map { "\(Int(Date().timeIntervalSince($0) / 60)) min ago" } ?? "n/a"
        print("probe: tasks \(probe.taskCount) · latest change \(age)")
      }
    }

    /// Why `vault --paths` refuses to run, or nil when `output` is a terminal. A pipe or a file
    /// (an agent's tool call, a redirect into a log) is refused.
    static func pathsRefusal(output: Int32) -> String? {
      guard isatty(output) == 0 else { return nil }
      return "vault --paths prints note paths and is for the owner's own terminal only; "
        + "it refuses to run when its output is a pipe or a file. Nothing was read."
    }

    /// Reads the vault and prints its counts; with `paths` (owner only) each problem's kind,
    /// path and line too. Writes nothing: no store, no files.
    static func vault(at folder: String, paths: Bool) throws {
      let start = clock.now
      // The local zone: the tool prints counts only, and no count depends on it.
      let read = try ObsidianVault(
        root: URL(filePath: folder, directoryHint: .isDirectory), timeZone: .current
      ).read()
      let elapsed = clock.now - start
      for line in read.report { print(line) }
      print(line([elapsed], ["time"]))
      guard paths else { return }
      print("problems (owner only; do not paste):")
      for location in read.problemLocations { print("  " + location) }
    }

    /// Why `workbook-sheets` refuses to run, or nil when `output` is a terminal: its counts are
    /// of the owner's own workbook, so they go to his terminal only (owner, 2026-11-29).
    static func workbookRefusal(output: Int32) -> String? {
      guard isatty(output) == 0 else { return nil }
      return "workbook-sheets prints counts of the owner's workbook and is for the owner's own "
        + "terminal only; it refuses to run when its output is a pipe or a file. Nothing was read."
    }

    /// Reads the workbook's sheet list, then its month grids, and prints their counts. The sheet
    /// list is printed first, from its own read, so an error in the grid leaves it on screen.
    /// Writes nothing.
    static func workbookSheets(at file: String) throws {
      let url = URL(filePath: file)
      print(workbookLine(try WorkbookReader.sheetList(file: url)))
      print(gridLine(try WorkbookReader.grid(file: url)))
    }

    /// Counts only: never a sheet name, a month or a path; the file's size as a power of ten.
    static func workbookLine(_ read: WorkbookSheetList) -> String {
      "workbook: month sheets \(read.months.count) · near-month sheets \(read.nearMonthSheets)"
        + " · other sheets \(read.otherSheets) · archive entries \(read.entries)"
        + " · file ~10^\(String(max(read.fileBytes, 1)).count - 1) bytes"
    }

    /// Counts only: never a month, a label, a day or a value. The cell counts are over rows whose
    /// label starts with a space, the contract's item rule, kept on purpose after X3's row kinds
    /// (owner, 2026-11-30): `workbook` prints the counts by row kind.
    static func gridLine(_ grid: WorkbookGrid) -> String {
      var layouts: [SheetLayout: Int] = [:]
      var problems: [SheetProblem: Int] = [:]
      var items: [GridRow] = []
      for sheet in grid.sheets {
        switch sheet.read {
        case .success(let read):
          layouts[read.layout, default: 0] += 1
          items += read.rows.filter(\.isIndented)
        case .failure(let problem): problems[problem, default: 0] += 1
        }
      }
      let kinds = SheetProblem.allCases.compactMap { kind in
        problems[kind].map { "\(kind.rawValue) \($0)" }
      }
      let cells = items.flatMap(\.days.values)
      let count = { (kind: DayCell) in cells.filter { $0 == kind }.count }
      let sum = { (count: KeyPath<GridRow, Int>) in items.reduce(0) { $0 + $1[keyPath: count] } }
      return
        "grid: layout A \(layouts[.calendarDays] ?? 0) · layout B \(layouts[.weeksWithTotals] ?? 0)"
        + " · not read \(problems.values.reduce(0, +))"
        + (kinds.isEmpty ? "" : " (\(kinds.joined(separator: ", ")))")
        + " · other relationships \(grid.knownOtherRelationships) known,"
        + " \(grid.unknownRelationships) unknown · item rows \(items.count):"
        + " derived cells \(sum(\.derivedCells)) · resolved followers \(sum(\.resolvedFollowers))"
        + " · fallbacks \(sum(\.fallbacks)) · not whole numbers \(count(.notWholeNumber))"
        + " · no cached value \(count(.noCachedValue)) · other values \(count(.otherValue))"
    }

    /// Why `workbook` refuses to run, or nil when `output` is a terminal: its counts are of the
    /// owner's own workbook, mapping and vault, so they go to his terminal only.
    static func rowsRefusal(output: Int32) -> String? {
      guard isatty(output) == 0 else { return nil }
      return "workbook prints counts of the owner's workbook and is for the owner's own terminal "
        + "only; it refuses to run when its output is a pipe or a file. Nothing was read."
    }

    /// Reads the mapping file, the vault's lines and the workbook's rows (X3), and prints their
    /// counts. Each line key gets a fresh id: no count depends on the ids. A workbook that is not
    /// read throws the reader's own kind. Writes nothing.
    static func workbookRows(file: String, mapping: String, vault: String) throws {
      let rules = try WorkbookMappingFile.read(file: URL(filePath: mapping))
      let read = try ObsidianVault(
        root: URL(filePath: vault, directoryHint: .isDirectory), timeZone: .current
      ).read()
      let grid = Result { () throws(WorkbookReadError) in
        try WorkbookReader.grid(file: URL(filePath: file))
      }
      if case .failure(let error) = grid { throw error }
      let lines = Dictionary(
        read.lines.read.map { ($0.key, LineID(uuid: UUID())) },
        uniquingKeysWith: { first, _ in first })
      let imported = WorkbookRows.read(ExcelTimeSource.snapshot(grid), mapping: rules, lines: lines)
      for line in rowsLines(imported, lines: read.lines, linesSkipped: read.linesSkipped) {
        print(line)
      }
    }

    /// Counts and kinds only: never a label, a month, a day, a key or a value.
    static func rowsLines(_ imported: WorkbookImport, lines: VaultLines, linesSkipped: Int)
      -> [String]
    {
      let vault =
        switch lines {
        case .unavailable: "vault lines: unavailable"
        case .read(let read, complete: true): "vault lines: complete \(read.count)"
        case .read(let read, complete: false):
          "vault lines: incomplete \(read.count) (skipped \(linesSkipped))"
        }
      let months: [WorkbookMonthImport]
      let unmappedLabels: Int
      switch imported {
      case .notRead(let kind):
        return [vault, "months: the workbook was not read (\(kind.rawValue))"]
      case .read(let read, let labels):
        months = read
        unmappedLabels = labels
      }
      var read: [WorkbookMonthRows] = []
      var notRead: [WorkbookSheetUnread: Int] = [:]
      var noVersion = 0
      for month in months {
        switch month.outcome {
        case .read(let rows): read.append(rows)
        case .notRead(let kind): notRead[kind, default: 0] += 1
        case .noMappingVersion: noVersion += 1
        }
      }
      let entries = read.flatMap(\.entries)
      let count = { (kind: (TimeSubject) -> Bool) in entries.count { kind($0.subject) } }
      let sum = { (value: (WorkbookMonthRows) -> Int) in read.reduce(0) { $0 + value($1) } }
      let ignored = { (kind: WorkbookIgnoredRow) in sum { $0.ignored[kind, default: 0] } }
      let notReadKinds = WorkbookSheetUnread.allCases.compactMap { kind in
        notRead[kind].map { "\(kind.rawValue) \($0)" }
      }
      let problemKinds = WorkbookRowProblem.allCases.compactMap { kind -> String? in
        let total = sum { $0.problems[kind, default: 0] }
        return total == 0 ? nil : "\(kind.rawValue) \(total)"
      }
      let problems = sum { $0.problems.values.reduce(0, +) }
      let unknown = read.contains { $0.problems[.unknownLine] != nil } && !lines.isComplete
      return [
        vault,
        "months: read \(read.count) · clean \(months.count(where: \.isClean))"
          + " · not read \(notRead.values.reduce(0, +))"
          + (notReadKinds.isEmpty ? "" : " (\(notReadKinds.joined(separator: ", ")))")
          + " · no mapping version \(noVersion)",
        "entries: lines \(count { if case .line = $0 { true } else { false } })"
          + " · life ops \(count { if case .lifeOps = $0 { true } else { false } })"
          + " · unmapped \(count { $0 == .unmapped }) · unmapped labels \(unmappedLabels)"
          + " · derived cells in item rows \(sum(\.derivedCellsInItemRows))",
        "headers: sections \(sum(\.sectionHeaders)) · groups \(sum(\.groupHeaders))"
          + " · ignored rows: indicators \(ignored(.indicator)) · totals \(ignored(.totals))"
          + " · context \(ignored(.context)) · unlabelled \(ignored(.unlabelled))"
          + " · by mapping \(ignored(.mapping))",
        "problems: \(problems)"
          + (problemKinds.isEmpty ? "" : " (\(problemKinds.joined(separator: ", ")))")
          + (unknown ? " · unknownLine not conclusive: the vault's lines are not complete" : ""),
      ]
    }

    // MARK: workbook-import (X4)

    /// Two months the owner typed, strict `YYYY-MM`, not the same one twice; nil otherwise.
    static func typedMonths(_ arguments: [String]) -> [CalendarMonth]? {
      let months = arguments.compactMap { text -> CalendarMonth? in
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        // ASCII digits only: `Int` would take a sign (PR #88 round 1).
        guard parts.count == 2, parts[0].count == 4, parts[1].count == 2,
          parts.allSatisfy({ $0.allSatisfy { ("0"..."9").contains($0) } }),
          let year = Int(parts[0]), let month = Int(parts[1])
        else { return nil }
        return CalendarMonth(year: year, month: month)
      }
      guard arguments.count == 2, months.count == 2, months[0] != months[1] else { return nil }
      return months
    }

    /// Why `workbook-import` refuses to run, or nil when `output` is a terminal: it prints line
    /// keys and sums of the owner's hours, for his own terminal only (owner, 2026-12-05).
    static func importRefusal(output: Int32) -> String? {
      guard isatty(output) == 0 else { return nil }
      return "workbook-import prints the owner's line keys and hours and is for his own terminal "
        + "only; it refuses to run when its output is a pipe or a file. Nothing was read."
    }

    /// X4's live check: the workbook imported twice into a copy of the app's store, made in a
    /// folder inside the data folder (so a copy left by a Ctrl-C stays where the data is) and
    /// removed at the end and on any error. The second import runs on a fresh step, so it reads
    /// the file again. The totals are read back from the copy, never taken from the read.
    static func workbookImport(
      source: any TimeSource, months: [CalendarMonth], dataFolder: URL,
      afterCopy: () throws -> Void = {}
    ) async throws -> [String] {
      let app = DataFolder.appStorePath(in: dataFolder)
      guard FileManager.default.fileExists(atPath: app) else { throw NoAppStore() }
      let scratch = try scratchFolder("workbook-import", in: dataFolder)
      defer { try? FileManager.default.removeItem(at: scratch) }
      let path = scratch.appending(path: DataFolder.appStore).path(percentEncoded: false)
      try SQLiteStore.copy(readOnlyFrom: app, to: path)
      try afterCopy()
      let copy = try SQLiteStore(path: path)
      defer { try? copy.close() }
      let lines = WorkbookStoreChange.lines(try await copy.workspace().lines)
      let started = ContinuousClock.now
      let first = await WorkbookStep.run(
        source, store: copy, lines: lines, recorded: nil, now: { Date() })
      let seconds = ContinuousClock.now - started
      guard let first, case .stored(let counts) = first.status, let imported = first.imported
      else { return [statusLine(first?.status)] }
      let changesBefore = try await copy.changeCount()
      let second = await WorkbookStep.run(
        source, store: copy, lines: lines, recorded: nil, now: { Date() })
      let changesAfter = try await copy.changeCount()
      var output = [
        "workbook: read · " + countsLine(counts),
        String(
          format: "step: %.2f s",
          Double(seconds.components.seconds)
            + Double(seconds.components.attoseconds) / 1e18),
      ]
      let keys = Dictionary(
        lines.map { ($0.value, $0.key) }, uniquingKeysWith: { first, _ in first })
      for (index, month) in months.enumerated() {
        output.append("month \(index + 1): " + outcome(month, imported, counts))
        let days = month.days.first!...month.days.last!
        let entries = try await copy.timeEntries(in: days).rows.map(\.value)
          .filter { $0.source == .excel }
        var byLine: [String: Int] = [:]
        var lifeOps = 0
        var unmapped = 0
        for entry in entries {
          switch entry.subject {
          case .line(let id):
            byLine[keys[id]?.rawValue ?? "(not in the budget note)", default: 0] += entry.minutes
          case .lifeOps: lifeOps += entry.minutes
          case .unmapped: unmapped += entry.minutes
          }
        }
        output += byLine.sorted { $0.key < $1.key }.map { "  line \($0.key): \($0.value) min" }
        output.append("  life ops: \(lifeOps) min · unmapped: \(unmapped) min")
      }
      let again: String
      if let second, case .stored(let counts) = second.status {
        again =
          "inserted \(counts.inserted) · replaced \(counts.replaced) · removed \(counts.removed)"
      } else {
        again = statusLine(second?.status)
      }
      output.append("second import: \(again) · changes rows +\(changesAfter - changesBefore)")
      return output
    }

    /// A new folder inside the data folder, so a copy of the store left by a Ctrl-C stays there.
    static func scratchFolder(_ name: String, in dataFolder: URL) throws -> URL {
      let scratch = dataFolder.appending(
        path: "\(name)-\(UUID().uuidString)", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: false)
      return scratch
    }

    // MARK: timelog (AT)

    /// Why `timelog` refuses to run, or nil when `output` is a terminal: its counts and minutes are
    /// of the owner's own days.
    static func timeLogRefusal(output: Int32) -> String? {
      guard isatty(output) == 0 else { return nil }
      return "timelog prints counts and minutes of the owner's days and is for his own terminal "
        + "only; it refuses to run when its output is a pipe or a file. Nothing was read."
    }

    /// A day the owner typed, strict `YYYY-MM-DD`.
    static func typedDay(_ text: String) -> LocalDay? {
      let parts = text.split(separator: "-", omittingEmptySubsequences: false)
      guard parts.map(\.utf8.count) == [4, 2, 2],
        parts.allSatisfy({ $0.utf8.allSatisfy { (0x30...0x39).contains($0) } }),
        let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
      else { return nil }
      return LocalDay(year: year, month: month, day: day)
    }

    /// AT's live check: the exports through the mapping file and the budget note's lines, which
    /// come from a copy of the app's store, removed at the end and on any error. AT-b imports them
    /// twice into that copy (spec AT's acceptance: a second import changes nothing) and reads the
    /// days back from it, so By the clock can be compared with aTimeLogger's own total. The app's
    /// store is never written.
    static func timeLog(source: any TimeLogSource, days: ClosedRange<LocalDay>, dataFolder: URL)
      async throws -> [String]
    {
      let app = DataFolder.appStorePath(in: dataFolder)
      guard FileManager.default.fileExists(atPath: app) else { throw NoAppStore() }
      let scratch = try scratchFolder("timelog", in: dataFolder)
      defer { try? FileManager.default.removeItem(at: scratch) }
      let path = scratch.appending(path: DataFolder.appStore).path(percentEncoded: false)
      try SQLiteStore.copy(readOnlyFrom: app, to: path)
      let copy = try SQLiteStore(path: path)
      defer { try? copy.close() }
      let lines = WorkbookStoreChange.lines(try await copy.workspace().lines)
      var output: [String]
      switch await source.read() {
      case .unavailable(let kind): return ["exports: not read (\(kind.rawValue))"]
      case .read(let mapping, let snapshot):
        let read = TimeLogRows.read(snapshot, mapping: mapping, lines: lines)
        output = timeLogLines(read, snapshot: snapshot, day: days.lowerBound)
      }
      let first = await TimeLogStep.run(
        source, store: copy, lines: lines, recorded: nil, now: { Date() })
      let between = try await copy.changeCount()
      let second = await TimeLogStep.run(
        source, store: copy, lines: lines, recorded: nil, now: { Date() })
      let after = try await copy.changeCount()
      output.append("import 1: \(timeLogStatusLine(first?.status))")
      output.append(
        "import 2: \(timeLogStatusLine(second?.status)) · changes written \(after - between)")
      let stored = try await copy.timeEntries(in: days).rows.map(\.value)
      output.append(storedLine(stored.filter { $0.source == .atimelogger }))
      return output
    }

    /// Kinds and counts only.
    static func timeLogStatusLine(_ status: TimeLogStatus?) -> String {
      switch status {
      case nil: "nothing read"
      case .unavailable(let kind): "not read (\(kind.rawValue))"
      case .notStored: "not stored"
      case .stored(let counts):
        "inserted \(counts.inserted) · replaced \(counts.replaced) · removed \(counts.removed)"
          + " · unchanged \(counts.unchanged) · days left alone \(counts.leftAlone)"
          + " · days kept while an export is not read \(counts.keptWhileNotRead)"
          + " · night pieces not used \(counts.nightPiecesNotUsed)"
          + " · days with problems \(counts.problemDays) · with a line not in the note"
          + " \(counts.unknownLineDays)"
      }
    }

    /// The stored aTimeLogger entries of `days`, read back from the copy: tracked, by the clock
    /// (each day's intervals, an overlap once) and in parallel, in minutes.
    static func storedLine(_ entries: [TimeEntry]) -> String {
      var union = 0
      for (_, day) in Dictionary(grouping: entries, by: \.day) {
        var reached = Date.distantPast
        for clock in day.compactMap(\.clock).sorted(by: { $0.start < $1.start }) {
          let start = max(clock.start, reached)
          if clock.end > start { union += Int(clock.end.timeIntervalSince(start) / 60) }
          reached = max(reached, clock.end)
        }
      }
      let tracked = entries.reduce(0) { $0 + $1.minutes }
      return "stored: entries \(entries.count)"
        + " · tracked \(tracked) min · by the clock \(union) min"
        + " · in parallel \(tracked - union) min"
    }

    /// Counts, kinds and the typed day's minutes only: never an activity, a line or a file name.
    static func timeLogLines(_ read: TimeLogImport, snapshot: TimeLogSnapshot, day: LocalDay)
      -> [String]
    {
      func kinds<Kind: CaseIterable & Hashable & RawRepresentable>(_ counts: [Kind: Int]) -> String
      where Kind.RawValue == String {
        let named = Kind.allCases.compactMap { kind in
          counts[kind].map { "\(kind.rawValue) \($0)" }
        }
        return "\(counts.values.reduce(0, +))"
          + (named.isEmpty ? "" : " (\(named.joined(separator: ", ")))")
      }
      let days = read.days.values
      let entries = days.flatMap(\.entries)
      var output = [
        "exports: read \(snapshot.exports.count) · not read \(kinds(snapshot.unread))"
          + " · older not read \(snapshot.olderNotRead)"
          + " · records in the newest \(snapshot.exports.first?.records.count ?? 0)",
        "days: \(days.count) · with night pieces only \(days.count { !$0.isCovered })"
          + " · with problems \(days.count { !$0.problems.isEmpty })"
          + " · night pieces not used \(days.reduce(0) { $0 + $1.nightPiecesNotUsed })"
          + " · records before the cutover \(read.beforeCutover)",
        "entries: \(entries.count) · not mapped \(entries.count { $0.subject == .unmapped })"
          + " · activities not mapped"
          + " \(Set(entries.filter { $0.subject == .unmapped }.map { $0.sourceKey?.item }).count)",
        "problems: \(kinds(days.map(\.problems).reduce(into: [:]) { $0.merge($1, uniquingKeysWith: +) }))"
          + " · notes: \(kinds(days.map(\.notes).reduce(into: [:]) { $0.merge($1, uniquingKeysWith: +) }))",
      ]
      guard let typed = read.days[day] else { return output + ["day: not in the exports"] }
      let minutes = { (entries: [TimeEntry]) in entries.reduce(0) { $0 + $1.minutes } }
      // By the clock: the union of the day's intervals, each overlap once.
      var union = 0
      var reached = Date.distantPast
      for clock in typed.entries.compactMap(\.clock).sorted(by: { $0.start < $1.start }) {
        let start = max(clock.start, reached)
        if clock.end > start { union += Int(clock.end.timeIntervalSince(start) / 60) }
        reached = max(reached, clock.end)
      }
      let tracked = minutes(typed.entries)
      output.append(
        "day: entries \(typed.entries.count) · tracked \(tracked) min"
          + " · by the clock \(union) min · in parallel \(tracked - union) min"
          + " · not mapped \(minutes(typed.entries.filter { $0.subject == .unmapped })) min"
          + " · problems \(kinds(typed.problems))")
      return output
    }

    static func countsLine(_ counts: WorkbookStoreCounts) -> String {
      "inserted \(counts.inserted) · replaced \(counts.replaced) · removed \(counts.removed)"
        + " · unchanged \(counts.unchanged) · months left alone \(counts.leftAlone.count)"
    }

    /// A kind only.
    static func statusLine(_ status: WorkbookStatus?) -> String {
      switch status {
      case nil: "workbook: nothing read"
      case .stored: "workbook: read"
      case .notStored: "workbook: not stored (the store refused the change)"
      case .unavailable(.notChosen): "workbook: not chosen"
      case .unavailable(.mappingMissing):
        "workbook: no \(DataFolder.workbookMapping) in the data folder"
      case .unavailable(.mappingInvalid): "workbook: \(DataFolder.workbookMapping) cannot be used"
      case .unavailable(.workbook(let kind)): "workbook: not read (\(kind.rawValue))"
      }
    }

    /// The typed month's outcome, as a kind and counts.
    static func outcome(
      _ month: CalendarMonth, _ imported: WorkbookImport, _ counts: WorkbookStoreCounts
    ) -> String {
      guard case .read(let months, _) = imported,
        let read = months.first(where: { $0.month == month })
      else { return "absent from the workbook" }
      if counts.leftAlone.contains(month) { return "left alone: a stored row does not read" }
      switch read.outcome {
      case .notRead(let kind): return "not read (\(kind.rawValue))"
      case .noMappingVersion: return "no mapping version"
      case .read(let rows):
        let derived =
          "derived cells in item rows \(rows.derivedCellsInItemRows)"
          + " · after the workbook's end \(rows.afterEnd)"
        let problems = rows.problems.values.reduce(0, +)
        return problems == 0
          ? "clean · \(derived)" : "not clean · problems \(problems) · \(derived)"
      }
    }

    /// The target's runs start at PR #49's merge, 2026-11-08 13:41:14 +02:00 (`a79c52c`): rows
    /// before it hold resign-actives the launch-order bug faked (owner, 2026-11-09; ADR-0011).
    static let targetSince = Date(timeIntervalSince1970: 1_794_138_074)

    struct NoAppStore: Error {}

    static func timings(base: URL) throws {
      for line in try timingsLines(base: base) { print(line) }
    }

    /// The report from the app's store under `base`; the tool's own store is never read.
    static func timingsLines(base: URL) throws -> [String] {
      let path = DataFolder.appStorePath(in: DataFolder.url(base: base))
      guard FileManager.default.fileExists(atPath: path) else { throw NoAppStore() }
      return Timings.lines(try SQLiteStore.importRuns(readOnlyAt: path), targetSince: targetSince)
    }

    /// `full`'s store under `base`, the folder created first: the tool's own, never the app's.
    static func storePath(base: URL) throws -> String {
      DataFolder.measurementStorePath(in: try DataFolder.create(base: base))
    }

    /// Removes the tool's own store file and its `-wal` / `-shm`, nothing else. Only a missing
    /// file is fine: a store that cannot be removed would be measured as empty.
    static func removeStore(at storePath: String) throws {
      for suffix in ["", "-wal", "-shm"] {
        do {
          try FileManager.default.removeItem(atPath: storePath + suffix)
        } catch let error as NSError
          where error.domain == NSCocoaErrorDomain && error.code == NSFileNoSuchFileError
        {
          continue
        }
      }
    }

    // MARK: Report (counts only)

    static func report(_ document: SnapshotDocument) {
      print(
        "counts: folders \(document.folders.count) · tags \(document.tags.count) · projects \(document.projects.count) · tasks \(byStatus(document.tasks.map(\.status)))"
      )
      // The ids the link opener would refuse (S4-5): expected 0 and 0.
      let refusedTasks = document.tasks.filter { !OmniFocusLink.isOpenableID($0.id) }.count
      let refusedProjects = document.projects.filter { !OmniFocusLink.isOpenableID($0.id) }.count
      print("ids the link opener refuses: tasks \(refusedTasks) · projects \(refusedProjects)")
      let times = document.defaultTimes
      print(
        "default times: "
          + (times == nil
            ? "not readable" : "due, defer\(times?.planned == nil ? "" : ", planned") set"))
      // Time of day as written in each date's own offset (SnapshotTime), never converted.
      for (name, date, fallback) in [
        ("planned", \SnapshotDocument.Task.plannedDate, times?.planned),
        ("due", \SnapshotDocument.Task.dueDate, times?.due),
      ] {
        let dated = document.tasks.filter { $0[keyPath: date] != nil }
        let clock = dated.compactMap { $0[keyPath: date].flatMap(SnapshotTime.localTimeOfDay) }
        // Counts only: the times themselves are the owner's data.
        let atDefault = fallback.map { fallback in clock.filter { $0 == fallback }.count }
        print(
          "\(name): \(dated.count) with an own date · "
            + (atDefault.map { "\($0) at the default time · \(clock.count - $0) at other times" }
              ?? "no default time setting")
            + " · \(Set(clock).count) distinct times")
        // Split: remaining vs completed, repeating vs one-off, at the default vs another time.
        for completed in [false, true] {
          let cells = [true, false].map { repeating in
            let tasks = dated.filter {
              ($0.status == "completed") == completed
                && ($0.repetition != nil || $0.repeatOf != nil) == repeating
            }
            let atDefault = tasks.filter {
              fallback != nil && $0[keyPath: date].flatMap(SnapshotTime.localTimeOfDay) == fallback
            }.count
            return "\(repeating ? "repeating" : "one-off") \(tasks.count) "
              + "(default \(atDefault), other \(tasks.count - atDefault))"
          }
          print(
            "  \(name), \(completed ? "completed" : "remaining"): " + cells.joined(separator: " · ")
          )
        }
      }
      let repeatingWithDue = document.tasks.filter {
        $0.status != "completed" && $0.repetition != nil && $0.dueDate != nil
      }.count
      print("remaining repeating tasks with an own due date: \(repeatingWithDue)")
      let inherited = document.tasks.filter { $0.dueDate == nil && $0.effectiveDueDate != nil }
        .count
      let overridden = document.tasks.filter {
        $0.dueDate != nil && $0.effectiveDueDate.map(instant) != $0.dueDate.map(instant)
      }.count
      print(
        "effective due: \(inherited) inherited · \(overridden) with an own due date that differs from the effective one"
      )
    }

    // MARK: Helpers

    /// Counts only: never a group's name.
    static func mappingLine(_ read: MappingFile.Read, found: Int, metaTags: Int) -> String {
      switch read {
      case .missing: "mapping: missing (no group is meta)"
      case .groups(let groups):
        "mapping: \(found) of \(groups.count) groups found · meta tags \(metaTags)"
      }
    }

    /// Error kind and JSON path only: never a value, a payload slice or osascript's stderr.
    static func describe(_ error: any Error) -> String {
      switch error {
      case BridgeError.notRunning: return "OmniFocus is not running"
      case BridgeError.timedOut(let after): return "bridge timed out after \(after)"
      case BridgeError.malformedOutput: return "bridge output is not JSON"
      case BridgeError.failed(let status, let osaError):
        return "bridge failed: exit \(status)" + (osaError.map { ", OSA error \($0)" } ?? "")
      case SnapshotError.unsupportedSchema(let version): return "unsupported schema \(version)"
      case SnapshotError.invalid(let violations):
        return "\(violations.count) contract violations: "
          + violations.prefix(5).map(\.description).joined(separator: "; ")
      case SnapshotError.badValue(let path): return "bad value at \(path)"
      case SnapshotError.undecodable(let path): return "JSON does not decode at \(path)"
      case is PartialSnapshotError: return "the bridge returned changes only, not a full snapshot"
      case MappingFileError.unreadable:
        return "mapping.yaml is not a regular file or cannot be read"
      case MappingFileError.invalid(let kind, let key):
        return "mapping.yaml: \(kind.rawValue) at \(key.rawValue)"
      case is NoAppStore: return "no app store in the data folder"
      case SQLiteStoreError.missingTable(let table): return "the app store has no \(table) table"
      case SQLiteStoreError.unknownValue(let column):
        return "the app store holds an unknown value in \(column)"
      case SQLiteStoreError.outOfRange(let column):
        return "the app store holds a value out of range in \(column)"
      case SQLiteStoreError.cannotOpenReadOnly:
        return "the app store cannot be opened read-only; open MoonShine once, then quit it"
      case VaultReadError.rootUnreadable: return "the vault folder cannot be read"
      case VaultReadError.tooManyNotes(let limit):
        return "the vault has more than \(limit) notes; nothing was read"
      case let error as WorkbookReadError: return "workbook: \(error.rawValue)"
      case let error as WorkbookMappingFileError: return mappingDescription(error)
      default: return "\(type(of: error))"
      }
    }

    /// A kind and a fixed key only, never a label from the file.
    static func mappingDescription(_ error: WorkbookMappingFileError) -> String {
      switch error {
      case .missing: "workbook mapping: no file"
      case .unreadable: "workbook mapping: not a regular file, or it cannot be read"
      case .tooLarge: "workbook mapping: too large"
      case .invalid(let kind, let key): "workbook mapping: \(kind.rawValue) at \(key.rawValue)"
      case .refused(let problem): "workbook mapping: \(problem.rawValue)"
      }
    }

    static func instant(_ string: String) -> Date? { try? Date.ISO8601FormatStyle().parse(string) }

    static func byStatus(_ statuses: [String]) -> String {
      let counts = Dictionary(grouping: statuses, by: { $0 }).mapValues(\.count)
      return "\(statuses.count) ("
        + counts.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        + ")"
    }

    static func median(_ runs: [[Duration]]) -> [Duration] {
      precondition(!runs.isEmpty, "median of no runs")
      return runs[0].indices.map { index in runs.map { $0[index] }.sorted()[runs.count / 2] }
    }

    static func line(_ durations: [Duration], _ names: [String]) -> String {
      zip(names, durations).map { name, duration in
        let seconds =
          Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
        return "\(name) \(String(format: "%.2f", seconds)) s"
      }.joined(separator: " · ")
    }
  }

#else

  /// The measurement tool drives OmniFocus on the Mac; other platforms only get an entry point.
  @main
  struct MoonShineImport {
    static func main() {
      print("moonshine-import runs on macOS only")
    }
  }

#endif
