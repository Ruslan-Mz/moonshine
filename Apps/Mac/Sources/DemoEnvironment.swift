import Foundation
import MoonShineCore
import MoonShineFixtures
import OmniFocusAdapter
import SQLiteStore

/// Demo mode: the invented snapshot and `DemoVault`, imported into an in-memory store at a
/// frozen clock, Thu 1 Oct 2026 16:20 in the dataset's time zone (`docs/specs/phase-1-see.md`).
/// Views read the store, never the providers.
enum DemoEnvironment {
  static let now = DemoCalendar.now
  /// Stands still at `now`, so the Demo always reads as just imported.
  static let clock = ImportClock.frozen(at: now)

  /// The invented calendars of `design/demo-data.md`; never EventKit (ADR-0012).
  static func calendarProvider() -> any CalendarProvider { DemoCalendar() }
  /// Birthdays off, Holidays shown and not busy (`design/demo-data.md` § Draft-3).
  static let calendarVisibility = DemoCalendar.visibility

  /// The snapshot copied into the app bundle from `fixtures/`.
  static var bundledSnapshot: URL? {
    Bundle.main.url(forResource: "omnifocus.snapshot", withExtension: "json")
  }
}

/// Demo's signals: OmniFocus in the background, nothing else, so Demo imports at launch and
/// on ⌘R only.
struct DemoSignals: ChangeSignalSource {
  func signals() -> AsyncStream<ChangeSignal> {
    AsyncStream { continuation in
      continuation.yield(.omniFocus(.background))
      continuation.finish()
    }
  }
}

/// What the app reads and refreshes through, built once (ADR-0011). The app's import path is
/// the only writer of the app's store; the model re-reads it when an import commits.
struct AppEnvironment {
  let store: any Store
  let coordinator: RefreshCoordinator
  let source: any ChangeSignalSource
  /// Live only: OmniFocus' state now, read on ⌘R as a resync of the held state.
  let omniFocusReading: (@Sendable () -> OmniFocusState)?
  /// Live only: closes the store at quit.
  let close: (@Sendable () -> Void)?
  /// The import path's clock, so "updated …" counts from the same origin.
  let clock: ImportClock
  /// Where the meta tag groups came from (Settings, the status bar).
  let mapping: MappingState
  /// Live only: the hours workbook's mapping file, for Line detail's Sources (U-4).
  let workbookMapping: WorkbookMappingReader?
  /// aTimeLogger's mapping file, for Line detail's Sources (U-9); nil in Demo, which has none.
  let timeLogMapping: TimeLogMappingReader?
  /// Live only: the store's copies and the export's file (BK).
  let copying: StoreCopying?

  static func demo(
    snapshot: URL, store: (any Store)? = nil, source: any ChangeSignalSource = DemoSignals()
  ) throws -> AppEnvironment {
    make(
      tasks: SnapshotFileTaskProvider(url: snapshot), notes: DemoVault(),
      store: try store ?? SQLiteStore(timeZone: DemoVault.calendar.timeZone),
      importer: Importer(metaTagGroups: DemoMapping.metaTagGroups),
      vaultTimeZone: { DemoVault.calendar.timeZone }, workbook: DemoWorkbook(),
      workbookMapping: WorkbookMappingReader {
        DemoWorkbook.mapping.map { .success($0) } ?? .failure(.mappingInvalid)
      },
      timeLog: nil, timeLogMapping: nil,
      mapping: .demo(groups: DemoMapping.metaTagGroups), clock: DemoEnvironment.clock,
      source: source)
  }

  /// `importer`, `vaultTimeZone`, `workbook`, `workbookMapping`, `timeLog`, `timeLogMapping` and
  /// `mapping` have no default: every environment names its meta tag groups, the zone its vault
  /// is first read in, its hours workbook and mapping file (Demo's are invented, X5; X4b, U-4),
  /// and its aTimeLogger exports and mapping file (Demo has none; AT, U-9).
  static func make(
    tasks: any TaskProvider, notes: any NoteProvider, store: any Store, importer: Importer,
    vaultTimeZone: @escaping @Sendable () -> TimeZone, workbook: (any TimeSource)?,
    workbookMapping: WorkbookMappingReader?, timeLog: (any TimeLogSource)?,
    timeLogMapping: TimeLogMappingReader?, mapping: MappingState, clock: ImportClock,
    source: any ChangeSignalSource,
    omniFocusReading: (@Sendable () -> OmniFocusState)? = nil,
    close: (@Sendable () -> Void)? = nil, copying: StoreCopying? = nil
  ) -> AppEnvironment {
    let service = ImportService(
      tasks: tasks, notes: notes, store: store, importer: importer,
      vaultTimeZone: vaultTimeZone, workbook: workbook, timeLog: timeLog, clock: clock)
    return AppEnvironment(
      store: store,
      coordinator: RefreshCoordinator(
        service: service, timerInterval: RefreshCoordinator.minimumTimerInterval),
      source: source, omniFocusReading: omniFocusReading, close: close, clock: clock,
      mapping: mapping, workbookMapping: workbookMapping, timeLogMapping: timeLogMapping,
      copying: copying)
  }
}

/// Reads aTimeLogger's mapping file off the main actor (U-9), as `WorkbookMappingReader`: the
/// import's own reader, so Line detail lists the activities the import maps.
struct TimeLogMappingReader: Sendable {
  let read: @Sendable () -> Result<TimeLogMapping, TimeLogUnavailable>

  @concurrent func callAsFunction() async -> Result<TimeLogMapping, TimeLogUnavailable> {
    read()
  }
}

/// Reads the hours workbook's mapping file off the main actor (U-4): the import's own reader,
/// so Line detail lists the rules the import applies.
struct WorkbookMappingReader: Sendable {
  let read: @Sendable () -> Result<WorkbookMapping, WorkbookUnavailable>

  @concurrent func callAsFunction() async -> Result<WorkbookMapping, WorkbookUnavailable> {
    read()
  }
}
