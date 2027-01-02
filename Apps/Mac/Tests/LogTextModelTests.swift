import Foundation
import MoonShineCore
import MoonShineFixtures
import OmniFocusAdapter
import Synchronization
import Testing

@testable import AIAdapter
@testable import AssistantKeychain
@testable import MoonShineMac

/// The tracked fixture, read from the checkout (CLAUDE.md rule 5).
private let trackedSnapshot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent().appendingPathComponent("fixtures/omnifocus.snapshot.json")

/// Log by text's model (LT4b-1) through the app's own wiring, over an in-memory store, a key store
/// in memory and a provider that answers from the test: no key, no Keychain, no network. Every
/// text, name and key is invented.
@MainActor @Suite(.serialized) struct LogTextModelTests {
  typealias Helpers = AssistantModelTests

  nonisolated static let sawing = "sawing from 13:00 to 14:00"
  nonisolated static let sanding = "sanding from 14:10 to 14:40"

  let store = ScriptedStore()
  let keys = Helpers.FakeKeys(.found(AssistantKey(Helpers.key)))
  let storage = RecordingStorage()
  /// The app models of a test: a text's model holds neither its source nor the app.
  final class Alive { var models: [AppModel] = [] }
  let alive = Alive()

  /// A provider that answers what the test says, and waits at a gate while one is set.
  final class Answers: AIProvider {
    struct State {
      var result: Result<Data, AIFailure> = .success(Data())
      var requests: [AIRequest] = []
      var holds = false
      var gate: CheckedContinuation<Void, Never>?
    }
    let state = Mutex(State())

    init(_ result: Result<Data, AIFailure>) { state.withLock { $0.result = result } }

    var calls: Int { state.withLock { $0.requests.count } }
    var isHeld: Bool { state.withLock { $0.gate != nil } }
    func say(_ result: Result<Data, AIFailure>) { state.withLock { $0.result = result } }
    func hold() { state.withLock { $0.holds = true } }
    func release() {
      state.withLock { state in
        state.holds = false
        return state.gate.take()
      }?.resume()
    }

    func send(_ request: AIRequest) async -> Result<AIReply, AIFailure> {
      let holds = state.withLock { state in
        state.requests.append(request)
        return state.holds
      }
      if holds { await withCheckedContinuation { gate in state.withLock { $0.gate = gate } } }
      return state.withLock { $0.result }.map { AIReply(text: $0, inputTokens: 1, outputTokens: 1) }
    }
  }

  /// A mapping file a test changes, and whose next read it can hold.
  final class Mapping: Sendable {
    let value: Mutex<Result<TimeLogMapping, TimeLogUnavailable>>
    let gate = Mutex<DispatchSemaphore?>(nil)

    init(_ line: LineKey?) { value = Mutex(Self.names("Etude", line)) }

    static func names(_ activity: String, _ line: LineKey?)
      -> Result<TimeLogMapping, TimeLogUnavailable>
    {
      guard let line else { return .failure(.mappingMissing) }
      let mapping = try? TimeLogMapping.validated(
        from: LocalDay(year: 2026, month: 1, day: 1)!, timeZone: DemoVault.calendar.timeZone,
        rules: [TimeLogRule(activity: activity, target: .line(line), also: [], background: false)])
      return mapping.map { .success($0) } ?? .failure(.mappingInvalid)
    }

    func set(_ new: Result<TimeLogMapping, TimeLogUnavailable>) { value.withLock { $0 = new } }
    var reader: TimeLogMappingReader {
      TimeLogMappingReader {
        self.gate.withLock { $0 }?.wait()
        return self.value.withLock { $0 }
      }
    }
  }

  /// One activity as the provider answers it, for a text `name from a to b`.
  nonisolated static func reply(_ name: String, _ from: String, _ to: String) -> Data {
    Data(
      (#"{"items":[{"kind":"activity","name":"\#(name)","then":null,"part":null,"#
        + #""start":{"span":"from \#(from)","value":"\#(from)"},"#
        + #""end":{"span":"to \#(to)","value":"\#(to)"},"#
        + #""duration":null,"candidates":[]}],"day":null}"#).utf8)
  }
  nonisolated static let sawn = reply("sawing", "13:00", "14:00")
  nonisolated static let sanded = reply("sanding", "14:10", "14:40")

  func loaded(
    _ answers: Answers, mapping: Mapping = Mapping(nil), clock: ImportClock = DemoEnvironment.clock,
    consent: Bool = true
  ) async throws -> (AppModel, LogTextModel) {
    let assistant = Helpers.model(keys, storage)
    if consent { assistant.setConsent(true) }
    let environment = AppEnvironment.make(
      tasks: SnapshotFileTaskProvider(url: trackedSnapshot), notes: DemoVault(), store: store,
      importer: Importer(metaTagGroups: DemoMapping.metaTagGroups),
      vaultTimeZone: { DemoVault.calendar.timeZone }, workbook: nil, workbookMapping: nil,
      timeLog: nil, timeLogMapping: mapping.reader,
      mapping: .groups(DemoMapping.metaTagGroups), clock: clock, source: DemoSignals())
    let demo = try AppEnvironment.demo(snapshot: trackedSnapshot)
    let model = AppModel(
      isTestHost: false, settings: CountingSettings("live"), assistant: assistant,
      environments: { $0 == .live ? environment : demo })
    alive.models.append(model)
    await model.load()
    let text = try #require(model.logText)
    text.provider = { _ in answers }
    await text.windowOpened(locale: Helpers.english)
    return (model, text)
  }

  func read(_ text: LogTextModel, _ words: String) async {
    text.write(words)
    text.read()
    await text.settled()
  }

  func captures() async -> [Capture] {
    await store.inner.openCaptures(limit: 20).items.compactMap {
      if case .read(let capture) = $0 { capture } else { nil }
    }
  }

  func dictated() async -> [TimeEntry] {
    let days = LocalDay(year: 2000, month: 1, day: 1)!...LocalDay(year: 2100, month: 1, day: 1)!
    return await store.inner.timeEntries(in: days).rows.map(\.value).filter {
      $0.source == .dictation
    }
  }

  func waitFor(
    _ condition: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation
  ) async {
    for _ in 0..<1_000 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
    if !condition() { Issue.record("waited ten seconds in vain", sourceLocation: sourceLocation) }
  }

  // MARK: Read

  @Test func onePressIsOneCallAndAReadTextIsNotReadAgain() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    #expect(text.readStop == .nothing)
    text.write(Self.sawing)
    #expect(text.readStop == nil)
    answers.hold()
    text.read()
    #expect(text.isReading)
    #expect(text.readStop == .reading)
    text.read()
    // The text is read-only while it is read.
    text.write("something else")
    #expect(text.current.text == Self.sawing)
    await waitFor { answers.isHeld }
    text.read()
    answers.release()
    await text.settled()
    #expect(answers.calls == 1)
    #expect(text.current.showsRows)
    #expect(text.check?.rows.map(\.activity) == ["sawing"])
    #expect(text.check?.command != nil)
    #expect(text.readStop == .alreadyRead)
    text.read()
    await text.settled()
    // The same text in the open field is not read again either.
    text.editText()
    #expect(text.readStop == .alreadyRead)
    text.read()
    await text.settled()
    #expect(answers.calls == 1)
  }

  @Test func aTextWithNothingVisibleOrTooLongIsNotRead() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    await read(text, " \n\t ")
    #expect(text.readStop == .nothing)
    await read(text, String(repeating: "a", count: 4_001))
    #expect(text.readStop == .tooLong(4_001))
    #expect(answers.calls == 0)
    #expect(await captures().isEmpty)
  }

  /// One mapping per press (author 1): the file changed after the import, so the name is now on a
  /// line left out. It stays here, and the reading's own lookup sees the new file too.
  @Test func theNamesThatGoComeFromTheMappingReadWhenTheWindowOpened() async throws {
    let answers = Answers(.success(Self.reply("Etude", "13:00", "14:00")))
    let mapping = Mapping("violin")
    let (model, text) = try await loaded(answers, mapping: mapping)
    model.assistant.setSendsNames(true)
    let lines = try #require(text.lines)
    model.assistant.leaveOut(["piano"], shown: Set(lines.map(\.key)))
    await read(text, "Etude from 13:00 to 14:00")
    let request = try #require(answers.state.withLock { $0.requests.last })
    #expect(request.user.components(separatedBy: "Etude").count == 3)

    text.windowClosed()
    await text.settled()
    mapping.set(Mapping.names("Etude", "piano"))
    await text.windowOpened(locale: Helpers.english)
    await read(text, "Etude from 15:00 to 16:00")
    let second = try #require(answers.state.withLock { $0.requests.last })
    #expect(answers.calls == 2)
    // Once: in the text, and no longer among the names.
    #expect(second.user.components(separatedBy: "Etude").count == 2)
    await read(text, "Etude from 13:00 to 14:00 again")
    let piano = try #require(lines.first { $0.key == "piano" })
    #expect(text.check?.rows.first?.subject == .line(piano.id))
  }

  /// A press while the window's mapping read is under way waits for it, and is one call.
  @Test func aPressWaitsForTheMapping() async throws {
    let answers = Answers(.success(Self.sawn))
    let mapping = Mapping("violin")
    let (_, text) = try await loaded(answers, mapping: mapping)
    let gate = DispatchSemaphore(value: 0)
    mapping.gate.withLock { $0 = gate }
    mapping.set(Mapping.names("sawing", "violin"))
    let opening = Task { await text.windowOpened(locale: Helpers.english) }
    await waitFor { text.isWaiting }
    text.write(Self.sawing)
    text.read()
    try await Task.sleep(for: .milliseconds(50))
    #expect(answers.calls == 0)
    #expect(await captures().isEmpty)
    mapping.gate.withLock { $0 = nil }
    gate.signal()
    await opening.value
    await text.settled()
    #expect(answers.calls == 1)
    let violin = try #require(text.lines?.first { $0.key == "violin" })
    #expect(text.check?.rows.first?.subject == .line(violin.id))
  }

  /// ⌘↩ waits for that read too, and then stores (PR #146 round 1).
  @Test func confirmWaitsForTheMapping() async throws {
    let mapping = Mapping("violin")
    let (_, text) = try await loaded(Answers(.success(Self.sawn)), mapping: mapping)
    await read(text, Self.sawing)
    let gate = DispatchSemaphore(value: 0)
    mapping.gate.withLock { $0 = gate }
    let opening = Task { await text.windowOpened(locale: Helpers.english) }
    await waitFor { text.isWaiting }
    let confirming = Task { await text.confirm(undoManager: nil) }
    await waitFor { text.isStoring }
    #expect(await dictated().isEmpty)
    mapping.gate.withLock { $0 = nil }
    gate.signal()
    #expect(await confirming.value)
    #expect(await dictated().map(\.activity) == ["sawing"])
    await opening.value
  }

  /// Read again after the mapping file was corrected reads the file again (PR #146 round 1).
  @Test func readAgainSeesACorrectedMapping() async throws {
    let answers = Answers(.success(Self.sawn))
    let mapping = Mapping("violin")
    mapping.set(.failure(.mappingInvalid))
    let (_, text) = try await loaded(answers, mapping: mapping)
    await read(text, Self.sawing)
    #expect(text.current.trouble == .assistant(.mappingUnreadable))
    #expect(answers.calls == 0)
    mapping.set(Mapping.names("sawing", "violin"))
    text.read()
    await text.settled()
    #expect(answers.calls == 1)
    let violin = try #require(text.lines?.first { $0.key == "violin" })
    #expect(text.check?.rows.first?.subject == .line(violin.id))
  }

  /// A mapping file read twice at once: each read waits at a gate of its own.
  final class TwoReads: Sendable {
    let gates = [DispatchSemaphore(value: 0), DispatchSemaphore(value: 0)]
    let started = Mutex(0)
    var reader: TimeLogMappingReader {
      TimeLogMappingReader {
        let turn = self.started.withLock { count in
          defer { count += 1 }
          return count
        }
        self.gates[turn].wait()
        return Mapping.names(turn == 0 ? "older" : "newer", "violin")
      }
    }
  }

  /// The newest read counts, whichever ends last, and every caller waits for it.
  @Test(arguments: [true, false])
  func theNewestReadOfTheMappingCounts(olderEndsLast: Bool) async throws {
    let (model, _) = try await loaded(Answers(.success(Self.sawn)))
    let reads = TwoReads()
    let feed = SourceFeed(
      environment: AppEnvironment.make(
        tasks: SnapshotFileTaskProvider(url: trackedSnapshot), notes: DemoVault(), store: store,
        importer: Importer(metaTagGroups: DemoMapping.metaTagGroups),
        vaultTimeZone: { DemoVault.calendar.timeZone }, workbook: nil, workbookMapping: nil,
        timeLog: nil, timeLogMapping: reads.reader,
        mapping: .groups(DemoMapping.metaTagGroups), clock: DemoEnvironment.clock,
        source: DemoSignals()),
      deadlineRule: model.deadlineRule, milestoneRule: model.milestoneRule)
    func name() -> String? {
      ["older", "newer"].first { feed.timeLogMapping == Mapping.names($0, "violin") }
    }
    var atReturn: [String?] = []
    let older = Task {
      await feed.readTimeLogMapping()
      atReturn.append(name())
    }
    await waitFor { reads.started.withLock { $0 } == 1 }
    let newer = Task {
      await feed.readTimeLogMapping()
      atReturn.append(name())
    }
    await waitFor { reads.started.withLock { $0 } == 2 }
    reads.gates[olderEndsLast ? 1 : 0].signal()
    try await Task.sleep(for: .milliseconds(50))
    #expect(name() == (olderEndsLast ? "newer" : nil))
    reads.gates[olderEndsLast ? 0 : 1].signal()
    await older.value
    await newer.value
    #expect(name() == "newer")
    #expect(atReturn == ["newer", "newer"])
  }

  /// Author 2, A: discarded while the mapping is waited for, nothing is stored and nothing sent.
  @Test func aTextDiscardedBeforeTheCallIsNotSent() async throws {
    let answers = Answers(.success(Self.sawn))
    let mapping = Mapping("violin")
    let (_, text) = try await loaded(answers, mapping: mapping)
    let gate = DispatchSemaphore(value: 0)
    mapping.gate.withLock { $0 = gate }
    let opening = Task { await text.windowOpened(locale: Helpers.english) }
    await waitFor { text.isWaiting }
    text.write(Self.sawing)
    text.read()
    text.discard()
    text.windowClosed()
    mapping.gate.withLock { $0 = nil }
    gate.signal()
    await opening.value
    await text.settled()
    #expect(answers.calls == 0)
    #expect(await captures().isEmpty)
  }

  /// Author 2, A: the same while macOS asks for the key.
  @Test func aTextDiscardedDuringTheKeysDialogIsNotSent() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    let gate = DispatchSemaphore(value: 0)
    keys.readGate.withLock { $0 = gate }
    text.write(Self.sawing)
    text.read()
    await waitFor { keys.calls.contains("read") }
    text.discard()
    text.windowClosed()
    gate.signal()
    await text.settled()
    #expect(answers.calls == 0)
    #expect(await captures().isEmpty)
    #expect(text.kept.isEmpty)
  }

  /// What goes was changed behind the key's dialog, and back again or not: nothing is sent, the
  /// text is kept, and the next press goes by the new choice (owner, PR #146 round 1).
  @Test(arguments: [true, false])
  func aChoiceChangedDuringTheKeysDialogSendsNothing(names: Bool) async throws {
    let answers = Answers(.success(Self.sawn))
    let (model, text) = try await loaded(answers)
    let gate = DispatchSemaphore(value: 0)
    keys.readGate.withLock { $0 = gate }
    text.write(Self.sawing)
    text.read()
    await waitFor { keys.calls.contains("read") }
    if names {
      model.assistant.setSendsNames(true)
      model.assistant.setSendsNames(false)
    } else {
      model.assistant.leaveOut(["piano"], shown: Set(try #require(text.lines).map(\.key)))
    }
    keys.readGate.withLock { $0 = nil }
    gate.signal()
    await text.settled()
    #expect(answers.calls == 0)
    #expect(text.current.trouble == .choicesChanged)
    #expect(await captures().map(\.text) == [Self.sawing])
    #expect(text.readStop == nil)
    text.read()
    await text.settled()
    #expect(answers.calls == 1)
    #expect(text.current.showsRows)
  }

  /// Author 2, B: discarded during the call and brought back, its rows are there: one call.
  @Test func aTextBroughtBackAfterItsAnswerCameIsRead() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    answers.hold()
    text.write(Self.sawing)
    text.read()
    await waitFor { answers.isHeld }
    text.discard()
    #expect(text.current.text.isEmpty)
    answers.release()
    await text.settled()
    #expect(!text.current.showsRows)
    text.undoDiscard()
    #expect(text.current.text == Self.sawing)
    #expect(text.current.showsRows)
    #expect(text.check?.command != nil)
    #expect(answers.calls == 1)
  }

  /// Discarded during the call and the window closed: the answer leaves nothing in the store.
  @Test func anAnswerToADeletedTextLeavesNothing() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    answers.hold()
    text.write(Self.sawing)
    text.read()
    await waitFor { answers.isHeld }
    text.discard()
    text.windowClosed()
    answers.release()
    await text.settled()
    #expect(await captures().isEmpty)
    #expect(text.kept.isEmpty)
  }

  /// The same while the text itself is being stored: the deletion runs first, the save lands after
  /// it, and the text goes all the same (PR #146 round 1).
  @Test func aTextDeletedWhileItIsStoredLeavesNothing() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    store.holdNextSave()
    text.write(Self.sawing)
    text.read()
    await waitFor { store.isHoldingSave }
    text.discard()
    text.windowClosed()
    await waitFor { !text.hasWrites }
    #expect(await captures().isEmpty)
    store.releaseSave()
    await text.settled()
    #expect(answers.calls == 0)
    #expect(await captures().isEmpty)
    #expect(text.kept.isEmpty)
  }

  /// A late answer deletes its own text only: another one discarded since can come back.
  @Test func aLateAnswerLeavesOtherDiscardedTexts() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    text.write(Self.sanding)
    text.windowClosed()
    await text.settled()
    answers.hold()
    text.write(Self.sawing)
    text.read()
    await waitFor { answers.isHeld }
    text.discard()
    text.windowClosed()
    await text.windowOpened(locale: Helpers.english)
    let other = try #require(text.kept.first { $0.text?.text == Self.sanding }?.id)
    text.discard(other)
    answers.release()
    await text.settled()
    #expect(await captures().map(\.text) == [Self.sanding])
    text.undoDiscard()
    #expect(text.kept.first { $0.id == other }?.isDiscarded == false)
  }

  /// Author 3: an answer that could not be used leaves Read on, live and from a kept text.
  @Test func anAnswerThatCannotBeUsedCanBeAskedForAgain() async throws {
    let answers = Answers(.success(Data("{}".utf8)))
    let (_, text) = try await loaded(answers)
    await read(text, Self.sawing)
    guard case .reply? = text.current.trouble else {
      Issue.record("no trouble with the reply")
      return
    }
    #expect(!text.current.showsRows)
    #expect(text.readStop == nil)
    text.windowClosed()
    await text.settled()
    let (_, again) = try await loaded(answers)
    let id = try #require(again.kept.first?.id)
    again.choose(id)
    guard case .reply? = again.current.trouble else {
      Issue.record("no trouble with the kept reply")
      return
    }
    #expect(again.readStop == nil)
    answers.say(.success(Self.sawn))
    again.read()
    await again.settled()
    #expect(answers.calls == 2)
    #expect(again.current.showsRows)
    #expect(again.current.trouble == nil)
    #expect(await captures().count == 1)
  }

  /// Author 5, A: only an answer or the provider's failure says something about key and model.
  @Test func aStoreThatThrowsSaysNothingAboutTheKey() async throws {
    let answers = Answers(.failure(.modelNotFound))
    let (model, text) = try await loaded(answers)
    await read(text, Self.sawing)
    #expect(text.current.trouble == .assistant(.modelNotFound))
    #expect(model.assistant.modelNotOffered)
    store.failSaves(true)
    await read(text, Self.sanding)
    #expect(text.current.trouble == .notKept)
    #expect(answers.calls == 1)
    #expect(model.assistant.modelNotOffered)
    store.failSaves(false)
    answers.say(.success(Self.sanded))
    text.read()
    await text.settled()
    #expect(text.current.showsRows)
    #expect(!model.assistant.modelNotOffered)
  }

  /// Author 5, B: the source changed during the Read; Live's key is refused, not Demo's.
  @Test func aReadIsRecordedOnTheSourceOfThePress() async throws {
    let answers = Answers(.failure(.unauthorized))
    let (model, text) = try await loaded(answers)
    let live = model.assistant
    answers.hold()
    text.write(Self.sawing)
    text.read()
    await waitFor { answers.isHeld }
    model.select(.demo)
    let demo = model.assistant
    #expect(demo !== live)
    answers.release()
    await text.settled()
    await live.lookAtKey()
    await demo.lookAtKey()
    guard case .refused? = live.key else {
      Issue.record("Live's key is not refused")
      return
    }
    guard case .saved? = demo.key else {
      Issue.record("Demo's key changed")
      return
    }
  }

  @Test func withoutConsentTheTextIsKeptAndNothingIsSent() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers, consent: false)
    await read(text, Self.sawing)
    #expect(text.current.trouble == .assistant(.noConsent))
    #expect(answers.calls == 0)
    #expect(!keys.calls.contains("read"))
    #expect(await captures().map(\.text) == [Self.sawing])
  }

  @Test func demosReadMakesNoProvider() async throws {
    let answers = Answers(.success(Self.sawn))
    let (model, _) = try await loaded(answers)
    model.select(.demo)
    await model.load()
    let text = try #require(model.logText)
    text.provider = { _ in answers }
    await text.windowOpened(locale: Helpers.english)
    await read(text, Self.sawing)
    #expect(text.current.trouble == .demo)
    #expect(answers.calls == 0)
    #expect(await captures().isEmpty)
  }

  // MARK: An edited text

  /// A Read of the edited text that fails keeps the earlier rows, here and in the store; the edit
  /// waits in memory (owner, PR #146 round 1). Confirming the rows deletes their capture.
  @Test func aFailedReadOfAnEditedTextKeepsTheEarlierRows() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    await read(text, Self.sawing)
    answers.say(.failure(.offline))
    text.editText()
    text.write(Self.sanding)
    #expect(text.readStop == nil)
    text.read()
    await text.settled()
    #expect(text.current.trouble == .assistant(.offline))
    #expect(!text.current.showsRows)
    #expect(text.current.text == Self.sanding)
    #expect(await captures().map(\.text) == [Self.sawing])
    #expect(await captures().map(\.state) == [.interpreted])
    #expect(text.keptTotal == 0)
    text.showRows()
    #expect(text.check?.rows.map(\.activity) == ["sawing"])
    #expect(await text.confirm(undoManager: nil))
    #expect(await dictated().map(\.activity) == ["sawing"])
    #expect(await captures().isEmpty)
  }

  /// The same after an answer that can't be used; the same edit can then be read again.
  @Test func anEditWhoseAnswerCannotBeUsedIsReadAgain() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    await read(text, Self.sawing)
    answers.say(.success(Data("{}".utf8)))
    text.editText()
    await read(text, Self.sanding)
    #expect(await captures().map(\.text) == [Self.sawing])
    answers.say(.success(Self.sanded))
    text.read()
    await text.settled()
    #expect(text.check?.rows.map(\.activity) == ["sanding"])
    #expect(await captures().map(\.text) == [Self.sanding])
    #expect(await captures().map(\.state) == [.interpreted])
  }

  /// At quitting after a Read that failed, too, the state he left is the one that is kept: the
  /// rows, the open field, or the first text typed again.
  @Test(arguments: ["rows", "field", "first"])
  func quittingAfterAFailedReadKeepsTheStateHeLeft(left: String) async throws {
    let answers = Answers(.success(Self.sawn))
    let (model, text) = try await loaded(answers)
    await read(text, Self.sawing)
    answers.say(.failure(.offline))
    text.editText()
    await read(text, Self.sanding)
    if left == "rows" { text.showRows() }
    if left == "first" { text.write(Self.sawing) }
    #expect(await model.settleBeforeQuit())
    let kept = await captures()
    #expect(kept.map(\.text) == [left == "field" ? Self.sanding : Self.sawing])
    #expect(kept.map(\.state) == [left == "field" ? .new : .interpreted])
  }

  /// Quitting during the Read of an edit stores the edit in the read text's place; the failure
  /// that comes after does not take it out again.
  @Test func anEditStoredAtQuittingStays() async throws {
    let answers = Answers(.success(Self.sawn))
    let (model, text) = try await loaded(answers)
    await read(text, Self.sawing)
    answers.hold()
    answers.say(.failure(.offline))
    text.editText()
    text.write(Self.sanding)
    text.read()
    await waitFor { answers.isHeld }
    #expect(await captures().count == 2)
    #expect(await model.settleBeforeQuit())
    #expect(await captures().map(\.text) == [Self.sanding])
    answers.release()
    await text.settled()
    #expect(await captures().map(\.text) == [Self.sanding])
  }

  @Test func aReadOfAnEditedTextLeavesOneCapture() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    await read(text, Self.sawing)
    answers.say(.success(Self.sanded))
    text.editText()
    await read(text, Self.sanding)
    #expect(text.check?.rows.map(\.activity) == ["sanding"])
    #expect(await captures().map(\.text) == [Self.sanding])
  }

  /// Owner 3: an edit waits out of sight, and is not read from there.
  @Test func anEditWaitsBehindTheRows() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    await read(text, Self.sawing)
    #expect(!text.waitingEdit)
    text.editText()
    text.write(Self.sanding)
    text.showRows()
    #expect(text.waitingEdit)
    #expect(text.readStop == .alreadyRead)
    text.editText()
    #expect(text.current.text == Self.sanding)
    #expect(!text.waitingEdit)
  }

  /// Owner 3: at quitting the state he left is the one that is kept, never both.
  @Test(arguments: [true, false])
  func quittingKeepsTheStateHeLeft(rows: Bool) async throws {
    let answers = Answers(.success(Self.sawn))
    let (model, text) = try await loaded(answers)
    await read(text, Self.sawing)
    text.editText()
    text.write(Self.sanding)
    if rows { text.showRows() }
    #expect(await model.settleBeforeQuit())
    let kept = await captures()
    #expect(kept.map(\.text) == [rows ? Self.sawing : Self.sanding])
    #expect(kept.map(\.state) == [rows ? .interpreted : .new])
  }

  // MARK: Confirm and undo

  @Test func aConfirmedTextIsStoredOnceAndComesBackWithUndo() async throws {
    let answers = Answers(.success(Self.sawn))
    let (model, text) = try await loaded(answers)
    await read(text, Self.sawing)
    let undo = UndoManager()
    #expect(await text.confirm(undoManager: undo))
    #expect(text.current.text.isEmpty)
    #expect(await captures().isEmpty)
    #expect(await dictated().map(\.minutes) == [60])
    guard case .stored(let stored)? = text.notice else {
      Issue.record("no notice")
      return
    }
    #expect(stored.entries == 1 && stored.minutes == 60 && stored.days.count == 1)
    #expect(model.addTime?.overview?.logged.entries.contains { $0.source == .dictation } == true)
    #expect(!(await text.confirm(undoManager: undo)))

    undo.undo()
    await waitFor { text.current.showsRows }
    #expect(text.current.text == Self.sawing)
    #expect(await dictated().isEmpty)
    // In memory only: the confirmed capture is gone (spec LT4b).
    #expect(await captures().isEmpty)
    #expect(await text.confirm(undoManager: undo))
    #expect(await dictated().map(\.minutes) == [60])
    #expect(answers.calls == 1)
  }

  /// After ⌘Z a new text stays in the window, and the old one waits in the list.
  @Test func anUndoneTextDoesNotReplaceANewOne() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    await read(text, Self.sawing)
    let undo = UndoManager()
    #expect(await text.confirm(undoManager: undo))
    text.write(Self.sanding)
    undo.undo()
    await waitFor { !text.kept.isEmpty }
    #expect(text.current.text == Self.sanding)
    let id = try #require(text.kept.first?.id)
    text.choose(id)
    #expect(text.current.text == Self.sawing)
    #expect(text.current.showsRows)
  }

  @Test func aRowToAnswerStoresNothing() async throws {
    let reply = Data(
      String(decoding: Self.sawn, as: UTF8.self)
        .replacingOccurrences(of: #""value":"14:00""#, with: #""value":"14:30""#).utf8)
    let (_, text) = try await loaded(Answers(.success(reply)))
    await read(text, Self.sawing)
    #expect(!(await text.confirm(undoManager: nil)))
    #expect(text.footer == .toAnswer(1))
    #expect(await dictated().isEmpty)
    let row = try #require(text.check?.rows.first)
    text.correct { $0.edit(row.id, time: "13:00-14:15") }
    #expect(text.footer == nil)
    #expect(await text.confirm(undoManager: nil))
    #expect(await dictated().map(\.minutes) == [75])
  }

  @Test func aStoreThatFailsKeepsTheRows() async throws {
    let (_, text) = try await loaded(Answers(.success(Self.sawn)))
    await read(text, Self.sawing)
    store.failRun(.afterWriting)
    #expect(!(await text.confirm(undoManager: nil)))
    #expect(text.footer == .notStored)
    #expect(text.current.showsRows)
    store.failRun(nil)
    let row = try #require(text.check?.rows.first)
    text.correct { $0.edit(row.id, time: "13:00-14:15") }
    #expect(!(await text.confirm(undoManager: nil)))
    #expect(text.footer == .earlierListStored)
    await text.undoEarlier()
    #expect(text.footer == nil)
    #expect(await text.confirm(undoManager: nil))
    #expect(await dictated().map(\.minutes) == [75])
  }

  /// An undo the store refuses brings nothing back: the text's hours are still stored.
  @Test func anUndoThatFailsBringsNoTextBack() async throws {
    let (_, text) = try await loaded(Answers(.success(Self.sawn)))
    await read(text, Self.sawing)
    let undo = UndoManager()
    #expect(await text.confirm(undoManager: undo))
    store.failUndo(true)
    undo.undo()
    await waitFor { text.notice == .undoFailed }
    #expect(text.current.text.isEmpty)
    #expect(text.kept.isEmpty)
    #expect(await dictated().count == 1)
  }

  @Test func anEarlierListNotUndoneIsSaid() async throws {
    let (_, text) = try await loaded(Answers(.success(Self.sawn)))
    await read(text, Self.sawing)
    store.failRun(.afterWriting)
    #expect(!(await text.confirm(undoManager: nil)))
    store.failRun(nil)
    let row = try #require(text.check?.rows.first)
    text.correct { $0.edit(row.id, time: "13:00-14:15") }
    #expect(!(await text.confirm(undoManager: nil)))
    store.failUndo(true)
    await text.undoEarlier()
    #expect(text.footer == .earlierNotUndone)
    #expect(!(await text.confirm(undoManager: nil)))
    #expect(text.footer == .earlierListStored)
    #expect(await dictated().map(\.minutes) == [60])
  }

  /// Confirm never waits for a day that cannot be read: it is named, and the rows are stored.
  @Test func aDayThatCannotBeReadIsNamedAndStored() async throws {
    let (model, text) = try await loaded(Answers(.success(Self.sawn)))
    await read(text, Self.sawing)
    #expect(text.check?.unchecked.isEmpty == true)
    store.failReads(true)
    model.refresh()
    await waitFor { model.loggedTimeUnreadable }
    #expect(text.check?.unchecked == text.check?.days)
    #expect(!text.isWaiting)
    #expect(await text.confirm(undoManager: nil))
    #expect(await dictated().count == 1)
  }

  @Test func theDayHeChoosesReplacesTheTexts() async throws {
    let (_, text) = try await loaded(Answers(.success(Self.sawn)))
    text.write(Self.sawing)
    let first = try #require(text.shownDay)
    text.step(by: 1)
    #expect(text.shownDay == first)
    text.step(by: -1)
    #expect(text.shownDay == first.previous)
    text.read()
    await text.settled()
    #expect(text.check?.rows.first?.day == first.previous)
    text.step(by: 1)
    #expect(text.check?.rows.first?.day == first)
  }

  // MARK: Kept texts

  @Test func closingKeepsAnUnreadTextAndNoBlankOne() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    text.write(" \n ")
    text.windowClosed()
    await text.settled()
    #expect(await captures().isEmpty)
    #expect(text.notice == nil)
    text.write(Self.sawing)
    text.windowClosed()
    await text.settled()
    #expect(await captures().map(\.text) == [Self.sawing])
    #expect(text.current.text.isEmpty)
    await text.windowOpened(locale: Helpers.english)
    #expect(text.keptState == .read)
    #expect(text.kept.count == 1)
    #expect(text.keptTotal == 1)
    #expect(answers.calls == 0)
  }

  /// A read text opens after a restart with its rows and no second call.
  @Test func aReadTextKeepsItsRowsAfterARestart() async throws {
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers)
    answers.hold()
    text.write(Self.sawing)
    text.read()
    await waitFor { answers.isHeld }
    // Closed during the Read: the answer is kept with its text.
    text.windowClosed()
    answers.release()
    await text.settled()
    let (_, again) = try await loaded(answers)
    let id = try #require(again.kept.first?.id)
    again.choose(id)
    #expect(again.current.showsRows)
    #expect(again.check?.command != nil)
    #expect(answers.calls == 1)
    #expect(await again.confirm(undoManager: nil))
    #expect(await captures().isEmpty)
  }

  @Test func aListThatCannotBeReadIsNotEmpty() async throws {
    let (_, text) = try await loaded(Answers(.success(Self.sawn)))
    store.failLists(true)
    await text.windowOpened(locale: Helpers.english)
    #expect(text.keptState == .failed)
    store.failLists(false)
    await text.windowOpened(locale: Helpers.english)
    #expect(text.keptState == .read)
  }

  /// Author 7: a read text past its seven days is neither listed nor counted, also in an app that
  /// has run all the time; one never read stays.
  @Test func aReadTextGoesAfterSevenDays() async throws {
    let clock = MovableClock(DemoEnvironment.now)
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers, clock: clock.clock)
    await read(text, Self.sawing)
    text.startNew(Self.sanding)
    text.windowClosed()
    await text.settled()
    await text.windowOpened(locale: Helpers.english)
    #expect(text.kept.count == 2)
    #expect(text.keptTotal == 2)
    text.windowClosed()
    clock.set(DemoEnvironment.now + 7 * 24 * 3_600 - 60)
    await text.windowOpened(locale: Helpers.english)
    #expect(text.keptTotal == 2)
    #expect(await captures().count == 2)
    text.windowClosed()
    clock.set(DemoEnvironment.now + 7 * 24 * 3_600 + 60)
    await text.windowOpened(locale: Helpers.english)
    #expect(text.keptTotal == 1)
    #expect(text.kept.count == 1)
    #expect(await captures().map(\.text) == [Self.sanding])
  }

  /// The seven days are the stored capture's: the read text under an edit goes, and the edit, whose
  /// Read failed, stays in memory and is offered once; an answer that could not be used goes with
  /// its text.
  @Test func theSevenDaysAreTheStoredCaptures() async throws {
    let clock = MovableClock(DemoEnvironment.now)
    let answers = Answers(.success(Self.sawn))
    let (_, text) = try await loaded(answers, clock: clock.clock)
    await read(text, Self.sawing)
    text.editText()
    answers.say(.failure(.offline))
    await read(text, Self.sanding)
    answers.say(.success(Data("{}".utf8)))
    text.startNew()
    await read(text, "sweeping from 15:00 to 15:30")
    text.windowClosed()
    await text.settled()
    #expect(await captures().count == 2)
    clock.set(DemoEnvironment.now + 8 * 24 * 3_600)
    await text.windowOpened(locale: Helpers.english)
    #expect(await captures().isEmpty)
    #expect(text.kept.count == 1)
    #expect(text.keptTotal == 1)
    let id = try #require(text.kept.first?.id)
    text.choose(id)
    #expect(text.current.text == Self.sanding)
  }

  /// What he wrote over an answer that could not be used is only in memory: the seven days of the
  /// text under it do not take it (PR #146 round 1).
  @Test(arguments: [true, false])
  func theSevenDaysLeaveWhatIsOnlyInMemory(isTooLong: Bool) async throws {
    let clock = MovableClock(DemoEnvironment.now)
    let (_, text) = try await loaded(
      Answers(.success(Data("{}".utf8))), clock: clock.clock)
    await read(text, Self.sawing)
    let longer = isTooLong ? String(repeating: "a", count: 4_001) : Self.sanding
    text.write(longer)
    if !isTooLong { store.failSaves(true) }
    text.windowClosed()
    await text.settled()
    clock.set(DemoEnvironment.now + 8 * 24 * 3_600)
    await text.windowOpened(locale: Helpers.english)
    #expect(text.kept.map(\.text?.text) == [longer])
    #expect(await captures().isEmpty)
  }

  /// The newest twenty are listed and all are counted; one that does not read is listed too, and
  /// can be discarded.
  @Test func textsBeyondTheListAreCounted() async throws {
    for index in 0..<23 {
      let at = DemoEnvironment.now.addingTimeInterval(Double(index - 60) * 60)
      try await store.inner.saveCapture(
        Capture.new(text: "sweeping \(index)", at: at), replacing: nil)
    }
    store.addUnreadableCapture(.generate())
    let (_, text) = try await loaded(Answers(.success(Self.sawn)))
    #expect(text.kept.count == 21)
    #expect(text.keptTotal == 24)
    #expect(text.kept.first?.text?.text == "sweeping 3")
    let last = try #require(text.kept.last)
    #expect(last.text == nil)
    text.choose(last.id)
    #expect(text.current.text.isEmpty)
    text.discard(last.id)
    #expect(text.keptTotal == 23)
  }

  @Test func discardDeletesWhenTheWindowCloses() async throws {
    let (_, text) = try await loaded(Answers(.success(Self.sawn)))
    await read(text, Self.sawing)
    text.discard()
    #expect(text.current.text.isEmpty)
    #expect(await captures().count == 1)
    text.undoDiscard()
    #expect(text.current.showsRows)
    text.discard()
    store.failDeletes(true)
    text.windowClosed()
    await text.settled()
    // A deletion that fails leaves the text, and it is offered again.
    await text.windowOpened(locale: Helpers.english)
    let id = try #require(text.kept.first?.id)
    #expect(text.kept.first?.isDiscarded == false)
    store.failDeletes(false)
    text.discard(id)
    text.windowClosed()
    await text.settled()
    #expect(await captures().isEmpty)
    await text.windowOpened(locale: Helpers.english)
    #expect(text.kept.isEmpty)
  }

  // MARK: Quitting

  @Test func quittingWithNothingToWriteIsAtOnce() async throws {
    let (model, text) = try await loaded(Answers(.success(Self.sawn)))
    #expect(!model.quitWaits)
    await read(text, Self.sawing)
    #expect(!model.quitWaits)
    text.startNew(Self.sanding)
    #expect(model.quitWaits)
    text.discard()
    #expect(model.quitWaits)
  }

  /// Both sources' texts are written, and a marked deletion runs (author 4, A).
  @Test func quittingWritesWhatWaits() async throws {
    let (model, text) = try await loaded(Answers(.success(Self.sawn)))
    await read(text, Self.sawing)
    text.discard()
    text.write(Self.sanding)
    model.select(.demo)
    #expect(model.quitWaits)
    #expect(await model.settleBeforeQuit())
    #expect(await captures().map(\.text) == [Self.sanding])
    #expect(!model.quitWaits)
  }

  /// Owner 4: a save that fails cancels the quit once and says why; the second press quits.
  @Test(arguments: [true, false])
  func aSaveThatFailsHoldsTheQuitOnce(never: Bool) async throws {
    let (model, text) = try await loaded(Answers(.success(Self.sawn)))
    text.write(Self.sanding)
    if never { store.neverSave(true) } else { store.failSaves(true) }
    model.selection = .today
    #expect(!(await model.settleBeforeQuit(within: .milliseconds(100))))
    #expect(model.selection == .time)
    #expect(text.notice == .notKept)
    #expect(text.current.text == Self.sanding)
    #expect(await model.settleBeforeQuit(within: .milliseconds(100)))
    // Another text is another loss: it is said again.
    text.write(Self.sanding + " and sweeping")
    #expect(!(await model.settleBeforeQuit(within: .milliseconds(100))))
  }

  /// Owner 6: a save that fails on closing keeps the text, says so, and quitting tries again.
  @Test func aSaveThatFailsOnClosingIsTriedAgainAtQuitting() async throws {
    let (model, text) = try await loaded(Answers(.success(Self.sawn)))
    store.failSaves(true)
    text.write(Self.sanding)
    text.windowClosed()
    await text.settled()
    #expect(text.notice == .notKept)
    #expect(model.quitWaits)
    store.failSaves(false)
    #expect(await model.settleBeforeQuit())
    #expect(await captures().map(\.text) == [Self.sanding])
  }

  /// A text over the limit cannot be stored: it stays in memory, and holds the first ⌘Q as every
  /// other one that is not kept (owner, PR #146 round 1).
  @Test func aTextTooLongToKeepStaysInMemory() async throws {
    let (model, text) = try await loaded(Answers(.success(Self.sawn)))
    let long = String(repeating: "a", count: 4_001)
    text.write(long)
    #expect(model.quitWaits)
    #expect(!(await model.settleBeforeQuit()))
    #expect(text.notice == .tooLong)
    #expect(await model.settleBeforeQuit())
    await text.windowOpened(locale: Helpers.english)
    text.windowClosed()
    await text.settled()
    #expect(text.notice == nil)
    await text.windowOpened(locale: Helpers.english)
    let id = try #require(text.kept.first?.id)
    text.choose(id)
    #expect(text.current.text == long)
  }

  /// Rows typed and not stored hold the first ⌘Q too, since the sheet no longer stops it
  /// (`lt4b-quit.md`): with the window open, and closed, when it opens on them.
  @Test(arguments: [true, false])
  func typedRowsHoldTheQuitOnce(isOpen: Bool) async throws {
    let (model, _) = try await loaded(Answers(.success(Self.sawn)))
    let addTime = try #require(model.addTime)
    model.selection = .today
    addTime.open(undoManager: nil)
    let row = try #require(addTime.draft?.rows.first)
    #expect(!model.quitWaits)
    addTime.edit(row.id) { $0.activity = "sawing" }
    if !isOpen { addTime.close() }
    #expect(model.quitWaits)
    #expect(!(await model.settleBeforeQuit()))
    #expect(addTime.footer == .quitHeld(1))
    #expect(addTime.isPresented)
    #expect(model.selection == .time)
    #expect(addTime.draft?.rows.first?.activity == "sawing")
    #expect(await model.settleBeforeQuit())
    // Something typed since is something new to lose.
    addTime.edit(row.id) { $0.time = "40" }
    #expect(addTime.footer == nil)
    #expect(!(await model.settleBeforeQuit()))
  }

  /// Something typed in Live while Demo is shown: a dialog asks, and nothing of Live's comes up
  /// (owner, PR #146 round 1). It asks each time.
  @Test(arguments: [true, false])
  func overDemoADialogAsks(row: Bool) async throws {
    let (model, text) = try await loaded(Answers(.success(Self.sawn)))
    let live = try #require(model.addTime)
    if row {
      live.open(undoManager: nil)
      let id = try #require(live.draft?.rows.first?.id)
      live.edit(id) { $0.activity = "sawing" }
      live.close()
    } else {
      store.failSaves(true)
      text.write(Self.sanding)
    }
    model.select(.demo)
    await model.load()
    model.selection = .today
    var (asked, quits) = (0, false)
    model.asksToQuit = {
      asked += 1
      return quits
    }
    for times in 1...2 {
      #expect(!(await model.settleBeforeQuit()))
      #expect(asked == times)
      #expect(model.source == .demo)
      #expect(model.selection == .today)
      #expect(!live.isPresented)
    }
    quits = true
    #expect(await model.settleBeforeQuit())
    #expect(asked == 3)
  }

  /// The dialog's wait is not the store's: after an answer that took longer than the limit, the
  /// edit in the open field is stored and the discarded text deleted (LT4b-2, the architect).
  @Test func aSlowAnswerLeavesTimeToWrite() async throws {
    let (model, text) = try await loaded(Answers(.success(Self.sawn)))
    await read(text, Self.sawing)
    text.startNew(Self.sanding)
    await text.saveForQuit(edits: false)
    #expect(Set(await captures().map(\.text)) == [Self.sawing, Self.sanding])
    let sawing = try #require(text.kept.first?.id)
    text.discard()
    text.choose(sawing)
    text.editText()
    text.write(Self.sawing + " And swept the floor.")
    let live = try #require(model.addTime)
    live.open(undoManager: nil)
    let id = try #require(live.draft?.rows.first?.id)
    live.edit(id) { $0.activity = "sawing" }
    live.close()
    model.select(.demo)
    await model.load()
    model.asksToQuit = {
      Thread.sleep(forTimeInterval: 2.2)
      return true
    }
    // The store takes a moment too, so the save can't land after a quit that did not wait.
    store.holdNextSave()
    let slow = Task {
      await waitFor { store.isHoldingSave }
      try? await Task.sleep(for: .milliseconds(100))
      store.releaseSave()
    }
    #expect(await model.settleBeforeQuit())
    #expect(await captures().map(\.text) == [Self.sawing + " And swept the floor."])
    await slow.value
    await text.settled()
  }

  /// With no window open a held quit opens one on what is not stored; over Demo the dialog has
  /// said it, and none opens.
  @Test func aHeldQuitWithNoWindowOpensOne() async throws {
    let (model, _) = try await loaded(Answers(.success(Self.sawn)))
    var opened = 0
    model.openMainWindow = { opened += 1 }
    model.comeForward(nil)
    #expect(opened == 1)
    model.select(.demo)
    model.comeForward(nil)
    #expect(opened == 1)
  }

  /// A held quit has changed nothing: a discarded text comes back with ⌘Z, and a read text whose
  /// edit was open is still the one in the store (PR #146 round 1).
  @Test func aHeldQuitDeletesAndReplacesNothing() async throws {
    let answers = Answers(.success(Self.sawn))
    let (model, text) = try await loaded(answers)
    await read(text, Self.sawing)
    text.editText()
    text.write(Self.sanding)
    text.startNew("sweeping from 15:00 to 15:30")
    text.windowClosed()
    await text.settled()
    await text.windowOpened(locale: Helpers.english)
    let swept = try #require(text.kept.first { $0.text?.text.hasPrefix("sweeping") == true }?.id)
    text.discard(swept)
    let addTime = try #require(model.addTime)
    addTime.open(undoManager: nil)
    let row = try #require(addTime.draft?.rows.first)
    addTime.edit(row.id) { $0.activity = "sawing" }

    #expect(!(await model.settleBeforeQuit()))
    #expect(await captures().count == 2)
    #expect(await captures().contains { $0.text == Self.sawing && $0.state == .interpreted })
    text.undoDiscard()
    #expect(text.kept.first { $0.id == swept }?.isDiscarded == false)
    text.discard(swept)
    let edited = try #require(text.kept.first { $0.text?.text == Self.sanding }?.id)
    text.choose(edited)
    text.showRows()
    #expect(await model.settleBeforeQuit())
    #expect(await captures().map(\.text) == [Self.sawing])
  }

  /// A row deleted after a held quit: the footer no longer counts it or promises anything.
  @Test func aRowDeletedAfterAHeldQuitClearsTheFooter() async throws {
    let (model, _) = try await loaded(Answers(.success(Self.sawn)))
    let addTime = try #require(model.addTime)
    addTime.open(undoManager: nil)
    let first = try #require(addTime.draft?.rows.first?.id)
    addTime.edit(first) { $0.activity = "sawing" }
    let second = try #require(addTime.insertRow(after: first))
    addTime.edit(second) { $0.activity = "sanding" }
    #expect(!(await model.settleBeforeQuit()))
    #expect(addTime.footer == .quitHeld(2))
    addTime.removeRow(second)
    #expect(addTime.footer == nil)
    #expect(!(await model.settleBeforeQuit()))
    #expect(addTime.footer == .quitHeld(1))
  }

  /// Rows the next opening would drop as yesterday's hold nothing, unless they are on screen.
  @Test func rowsOfAnEarlierDayHoldNoQuit() async throws {
    let clock = MovableClock(DemoEnvironment.now)
    let (model, _) = try await loaded(Answers(.success(Self.sawn)), clock: clock.clock)
    let addTime = try #require(model.addTime)
    addTime.open(undoManager: nil)
    let row = try #require(addTime.draft?.rows.first)
    addTime.edit(row.id) { $0.activity = "sawing" }
    clock.set(DemoEnvironment.now + 24 * 3_600)
    #expect(model.quitWaits)
    addTime.close()
    #expect(!model.quitWaits)
  }

  @Test func demoQuitsAtOnceWithRowsTyped() async throws {
    let (model, _) = try await loaded(Answers(.success(Self.sawn)))
    model.select(.demo)
    await model.load()
    let addTime = try #require(model.addTime)
    addTime.open(undoManager: nil)
    let row = try #require(addTime.draft?.rows.first)
    addTime.edit(row.id) { $0.activity = "sawing" }
    #expect(!model.quitWaits)
    #expect(await model.settleBeforeQuit())
  }
}
