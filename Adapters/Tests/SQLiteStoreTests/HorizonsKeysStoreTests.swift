import Foundation
import GRDB
import MoonShineCore
import MoonShineFixtures
import Testing

@testable import SQLiteStore

/// HZ-1's four values in both stores: `essence` on a line and a note, a corridor's target years
/// and a quarter note's focus ids. Invented phrases and keys.
@Suite struct HorizonsKeysStoreTests {
  let first = Date(timeIntervalSince1970: 1_790_000_000)
  let second = Date(timeIntervalSince1970: 1_790_604_800)
  static let reason = "Rain or shine, the long way round."
  static let horizon = "A bench under the walnut, and time to sit on it."

  /// Serves its snapshots in turn, the last one again once they run out.
  actor Snapshots: NoteProvider {
    private var queue: [VaultSnapshot]
    init(_ snapshots: [VaultSnapshot]) { queue = snapshots }
    func vault(timeZone: TimeZone) async -> VaultSnapshot {
      queue.count > 1 ? queue.removeFirst() : queue[0]
    }
  }

  static let walks = SourceLine(
    key: "walks", name: "Walks", block: "Outside", state: .active, essence: reason)
  static let corridor = SourceNote(
    path: "Far.md", title: "Far", type: "horizon_corridor", status: "draft", essence: horizon,
    targetYears: [2040, 2055])
  static let quarter = SourceNote(
    path: "Q.md", title: "Q", type: "quarter_focus", essence: "Short and bright.",
    focusArtifacts: ["y-two", "y-one"])

  static func snapshot(
    lines: VaultLines = .read([walks], complete: true), notes: [SourceNote] = [corridor, quarter],
    unread: VaultUnread = .nothing
  ) -> VaultSnapshot {
    VaultSnapshot(
      lines: lines, artifacts: [], notes: notes, unread: unread, budgetNote: nil, sleep: .none)
  }

  /// Two imports, the second of `then`; the workspace each left.
  func imports(
    _ kind: StoreKind, then: VaultSnapshot
  ) async throws -> (Workspace, Workspace) {
    let store = try kind.make()
    let source = try fixtureSnapshot()
    let vault = Snapshots([Self.snapshot(), then])
    func service(at now: Date) -> ImportService {
      ImportService(
        tasks: FixedTaskProvider(source: source), notes: vault, store: store,
        importer: Importer(metaTagGroups: DemoMapping.metaTagGroups),
        // The tasks' zone, so each import reads the vault once.
        vaultTimeZone: { source.timeZone }, workbook: nil, clock: .frozen(at: now))
    }
    try await service(at: first).run(ImportRequest(trigger: .manual))
    let after = try await store.workspace()
    try await service(at: second).run(ImportRequest(trigger: .manual))
    return (after, try await store.workspace())
  }

  func expectTheValues(_ workspace: Workspace, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(
      workspace.lines.first { $0.key == "walks" }?.essence == Self.reason,
      sourceLocation: sourceLocation)
    let far = workspace.notes.first { $0.path == "Far.md" }
    #expect(far?.essence == Self.horizon, sourceLocation: sourceLocation)
    #expect(far?.targetYears == [2040, 2055], sourceLocation: sourceLocation)
    let quarter = workspace.notes.first { $0.path == "Q.md" }
    #expect(quarter?.essence == "Short and bright.", sourceLocation: sourceLocation)
    #expect(quarter?.focusArtifacts == ["y-two", "y-one"], sourceLocation: sourceLocation)
  }

  @Test(arguments: StoreKind.allCases)
  func theFourValuesReadBackExactly(kind: StoreKind) async throws {
    let store = try kind.make()
    let line = Line(
      id: .generate(), refs: [], key: "walks", name: "Walks", emoji: nil, block: "Outside",
      state: .active, budgetHoursPerWeek: nil, parentLink: nil, taskRules: LineTaskRules(),
      essence: Self.reason)
    let note = NoteRef(
      id: .generate(), refs: [], path: "Far.md", title: "Far", type: "horizon_corridor",
      scale: nil, period: nil, parentLink: nil, lineKey: nil, status: nil,
      essence: Self.horizon, targetYears: [2040, 2055], focusArtifacts: ["y-two", "y-one"])
    let workspace = Workspace(timeZone: .gmt, lines: [line], notes: [note])
    try await store.commit(
      workspace, identities: IdentityMap(), expectedVersion: 0, at: first, run: nil)
    expectSame(try await store.workspace(), workspace)
  }

  /// The importer passes every value on each import: a second one keeps them.
  @Test(arguments: StoreKind.allCases)
  func thePhrasesYearsAndIdsSurviveASecondImport(kind: StoreKind) async throws {
    let (once, twice) = try await imports(kind, then: Self.snapshot())
    expectTheValues(once)
    expectTheValues(twice)
  }

  /// A note skipped for another value is carried as stored, its phrase and years with it.
  @Test(arguments: StoreKind.allCases)
  func aNoteSkippedForAnotherValueKeepsItsPhraseAndYears(kind: StoreKind) async throws {
    let skipped = Self.snapshot(
      notes: [Self.quarter],
      unread: VaultUnread(paths: ["Far.md"], artifactLists: [], notRecognised: []))
    let (_, after) = try await imports(kind, then: skipped)
    expectTheValues(after)
  }

  /// A line the read did not see, in a read that skipped an item, keeps its stored phrase.
  @Test(arguments: StoreKind.allCases)
  func aLineInAnIncompleteReadKeepsItsPhrase(kind: StoreKind) async throws {
    let (_, after) = try await imports(kind, then: Self.snapshot(lines: .read([], complete: false)))
    expectTheValues(after)
  }

  // MARK: SQLite rows

  func lineRecord(essence: String? = nil) -> LineRecord {
    LineRecord(
      Line(
        id: LineID(uuid: UUID()), refs: [], key: "walks", name: "Walks", emoji: nil,
        block: "Outside", state: .active, budgetHoursPerWeek: nil, parentLink: nil,
        taskRules: LineTaskRules(), essence: essence), ordinal: 0, removedAt: nil)
  }

  func noteRecord(
    essence: String? = nil, targetYears: [Int] = [], focus: [String] = []
  ) -> NoteRecord {
    NoteRecord(
      NoteRef(
        id: NoteID(uuid: UUID()), refs: [], path: "Far.md", title: "Far",
        type: "horizon_corridor", scale: nil, period: nil, parentLink: nil, lineKey: nil,
        status: nil, essence: essence, targetYears: targetYears, focusArtifacts: focus),
      ordinal: 0, removedAt: nil)
  }

  /// A row written before HZ-1 has no phrase, no years and no ids, and needs no migration.
  @Test func rowsStoredBeforeTheKeysReadWithoutThem() throws {
    var line = lineRecord(essence: Self.reason)
    line.attrs = try JSONDecoder().decode(
      LineRecord.Attrs.self,
      from: Data(#"{"parentLink":null,"tags":[],"folders":[],"projects":[]}"#.utf8))
    #expect(try line.entity(refs: []).essence == nil)
    var note = noteRecord(essence: Self.horizon, targetYears: [2040], focus: ["y-one"])
    note.attrs = try JSONDecoder().decode(NoteRecord.Attrs.self, from: Data("{}".utf8))
    let read = try note.entity(refs: [])
    #expect(read.essence == nil && read.targetYears.isEmpty && read.focusArtifacts.isEmpty)
    // A line or note without the values keeps the row it had.
    #expect(lineRecord().attrs.essence == nil)
    let empty = noteRecord()
    #expect(empty.attrs.essence == nil && empty.attrs.targetYears == nil)
    #expect(empty.attrs.focus == nil)
  }

  /// The store refuses on read only what no Unicode version can change: 121 characters load.
  @Test func aPhraseOfOneHundredTwentyOneCharactersInARowLoads() throws {
    var line = lineRecord()
    let long = String(repeating: "w", count: 121)
    line.attrs.essence = long
    #expect(try line.entity(refs: []).essence == long)
    var note = noteRecord()
    note.attrs.essence = long
    #expect(try note.entity(refs: []).essence == long)
  }

  /// A value this store never writes is refused, naming only its column.
  @Test func aValueTheStoreNeverWritesIsRefusedOnRead() throws {
    for bad in ["", String(repeating: "w", count: 1025), "a\u{2028}b", "a\u{85}b", "a\u{0}b"] {
      var line = lineRecord()
      line.attrs.essence = bad
      #expect(throws: SQLiteStoreError.unknownValue(column: "line.attrs.essence")) {
        try line.entity(refs: [])
      }
      var note = noteRecord()
      note.attrs.essence = bad
      #expect(throws: SQLiteStoreError.unknownValue(column: "note.attrs.essence")) {
        try note.entity(refs: [])
      }
    }
    for years in [[1899], [2200], [2050, 2040], [2040, 2040]] {
      var note = noteRecord()
      note.attrs.targetYears = years
      #expect(throws: SQLiteStoreError.unknownValue(column: "note.attrs.targetYears")) {
        try note.entity(refs: [])
      }
    }
    for focus in [
      ["Not An Id"], ["y-one", "y-one"], ["a\u{332}"], [String(repeating: "a", count: 65)],
    ] {
      var note = noteRecord()
      note.attrs.focus = focus
      #expect(throws: SQLiteStoreError.unknownValue(column: "note.attrs.focus")) {
        try note.entity(refs: [])
      }
    }
  }

  /// What the read would refuse is never written: a phrase `Essence.isStorable` refuses, a year
  /// out of range, an id that is no id. Years are sorted, each once; ids each once, in order.
  @Test func aValueTheReadWouldRefuseIsNeverWritten() throws {
    // The store writes what it reads back: a stored phrase a system update counts as over 120
    // characters, carried for a note the import skipped, is written again (round 1).
    let long = String(repeating: "w", count: 121)
    #expect(lineRecord(essence: long).attrs.essence == long)
    #expect(lineRecord(essence: "a\u{2029}b").attrs.essence == nil)
    #expect(lineRecord(essence: String(repeating: "w", count: 1025)).attrs.essence == nil)
    #expect(lineRecord(essence: Self.reason).attrs.essence == Self.reason)
    let note = noteRecord(
      essence: "", targetYears: [2055, 1800, 2040, 2055, 2300],
      focus: ["y-two", "Bad Id", "y-one", "y-two"])
    #expect(note.attrs.essence == nil)
    #expect(note.attrs.targetYears == [2040, 2055])
    #expect(note.attrs.focus == ["y-two", "y-one"])
    #expect(try note.entity(refs: []).targetYears == [2040, 2055])
  }
}
