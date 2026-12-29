import Foundation
import MoonShineFixtures
import Testing

@testable import MoonShineCore

/// Log by text's request and Read (spec LT3, plan revision 2 §§ 3.3–3.6, 4.2), against a fake
/// provider: no test here reaches a network or a key. Every text and name is invented.
@Suite struct LogByTextTests {
  typealias A = AddTimeWorld

  let world = A()
  let now = A.now
  static let text = "читал с 20:00 до 21:00"
  static let reply = Data(
    (#"{"items":[{"kind":"Activity","name":"читал","then":null,"part":null,"#
      + #""start":{"span":"с 20:00","value":"20:00"},"end":{"span":"до 21:00","value":""},"#
      + #""duration":null,"candidates":["ai"]}],"day":null}"#).utf8)

  func context(mapping: TimeLogMappingState = .absent, lines: LinesRead? = nil)
    -> TextReadingContext
  {
    TextReadingContext(
      zone: A.zone, lines: lines ?? .read(world.lines),
      activities: ActivityLines(mapping: mapping, lines: world.lines, typed: [], phone: []),
      categoryNames: [.sleep: "Сон"], stored: [])
  }

  func input(
    mapping: TimeLogMappingState = .absent, lines: LinesRead? = nil,
    leftOut: LeftOutRead = .absent, names: [String] = []
  ) -> LogByTextInput {
    LogByTextInput(
      context: context(mapping: mapping, lines: lines), leftOut: leftOut, names: names,
      effort: .low)
  }

  func build(_ input: LogByTextInput) -> Result<(request: AIRequest, sent: SentToModel), AIFailure>
  {
    LogByTextRequest.build(
      text: Self.text, lines: input.context.lines, leftOut: input.leftOut,
      categoryNames: input.context.categoryNames, names: input.names, effort: input.effort)
  }

  // MARK: The request

  @Test func theRequestSendsTheLinesCategoriesAndTextAndNothingElse() throws {
    let (request, sent) = try build(input()).get()
    let user = try #require(
      JSONSerialization.jsonObject(with: Data(request.user.utf8)) as? [String: Any])
    #expect(Set(user.keys) == ["lines", "categories", "text"])
    #expect(user["text"] as? String == Self.text)
    let lines = try #require(user["lines"] as? [[String: String]])
    #expect(lines.map { $0["key"] } == world.lines.map(\.key.rawValue))
    let categories = try #require(user["categories"] as? [[String: String]])
    #expect(categories.map { $0["key"] } == LifeCategoryKey.defaults.map(\.rawValue))
    #expect(categories.first { $0["key"] == "sleep" }?["name"] == "Сон")
    #expect(sent.lineKeys == A.sentAll.lineKeys)
    #expect(sent.categoryKeys == A.sentAll.categoryKeys)
    #expect(sent.names.isEmpty)
    #expect(request.schema == TextExtraction.schema)
    #expect(request.effort == .low)
    #expect(request.maxOutputTokens == LogByTextRequest.maxOutputTokens)
    #expect(!request.system.contains(Self.text))
  }

  /// The system text asks for candidates as a plain request, with no condition that holds them
  /// back, and says what the two boundary kinds are (the LT3c runs, 2026-12-27: with "only when no
  /// name in the text says the line" the model gave none where a phrase held the name; `bed` read
  /// as getting out of bed).
  @Test func theSystemTextAsksForCandidatesAndNamesTheBoundaries() {
    let system = LogByTextRequest.system
    #expect(system.contains("candidates: for every activity"))
    #expect(system.contains("the best first"))
    #expect(system.contains("none when nothing fits"))
    #expect(!system.contains("only when"))
    #expect(system.contains("wake (waking or getting up)"))
    #expect(system.contains("bed (going to sleep)"))
  }

  /// The bytes themselves: a line left out is named nowhere in what is sent (§ 3.3).
  @Test func aLineLeftOutIsNotInTheRequestBytes() throws {
    let (request, sent) = try build(input(leftOut: .read([world.italian.key]))).get()
    let bytes = request.system + request.user + request.schema
    #expect(!bytes.contains(world.italian.key.rawValue))
    #expect(!bytes.contains(world.italian.name))
    #expect(!sent.lineKeys.contains(world.italian.key.rawValue))
    #expect(sent.lineKeys.contains(world.ai.key.rawValue))
  }

  @Test func theLeftOutListFailsClosed() {
    #expect(throws: AIFailure.leftOutUnreadable) { try build(input(leftOut: .unreadable)).get() }
    #expect(throws: AIFailure.leftOutStale) {
      try build(input(leftOut: .read([world.ai.key, "gone"]))).get()
    }
    #expect(throws: AIFailure.linesUnreadable) { try build(input(lines: .unreadable)).get() }
  }

  @Test func namesAreSentInTheirOrderAndCutAtTheLimit() throws {
    let names = (0..<250).map { "name \($0)" }
    let (request, sent) = try build(input(names: names)).get()
    #expect(sent.names == Array(names.prefix(LogByTextRequest.maxNames)))
    // What is sent can always be kept: a name `KeptReply` refuses is never sent (PR #123 round 1).
    let tooLong = String(repeating: "n", count: TimeEntry.maxActivityScalars + 1)
    let (_, filtered) = try build(input(names: ["", "kept name", tooLong])).get()
    #expect(filtered.names == ["kept name"])
    let user = try #require(
      JSONSerialization.jsonObject(with: Data(request.user.utf8)) as? [String: Any])
    #expect(user["names"] as? [String] == sent.names)
  }

  @Test func theOutputLimitIsBounded() {
    func request(_ tokens: Int) -> AIRequest? {
      AIRequest(
        feature: .logByText, system: "s", user: "u", schema: "{}", effort: .low,
        maxOutputTokens: tokens)
    }
    #expect(request(0) == nil)
    #expect(request(-1) == nil)
    #expect(request(AIRequest.maxOutputTokensLimit + 1) == nil)
    #expect(request(1) != nil)
    #expect(request(AIRequest.maxOutputTokensLimit) != nil)
  }

  // MARK: The flow

  func flow(_ store: InMemoryStore) -> LogByTextFlow {
    let now = self.now
    return LogByTextFlow(store: store, now: { now })
  }

  func open(_ store: InMemoryStore) async -> [Capture] {
    await store.openCaptures(limit: 20).items.compactMap {
      if case .read(let capture) = $0 { capture } else { nil }
    }
  }

  @Test func aFailedCallKeepsTheCapture() async throws {
    let store = InMemoryStore()
    let provider = FakeProvider(.failure(.offline))
    let id = CaptureID.generate()
    let outcome = try await flow(store).read(
      Self.text, capture: id, replacing: nil, input: input(), consent: true,
      makeProvider: { .success(provider) })
    guard case .failed(.offline) = outcome else {
      Issue.record("not offline")
      return
    }
    #expect(await open(store).map(\.id) == [id])
    #expect(await open(store).map(\.state) == [.new])
    #expect(await provider.calls == 1)
    // Read again: the same capture, stored once.
    _ = try await flow(store).read(
      Self.text, capture: id, replacing: nil, input: input(), consent: true,
      makeProvider: { .success(provider) })
    #expect(await open(store).map(\.id) == [id])
  }

  @Test func nothingIsSentWithoutConsentOrWithInputsTheReadingWouldBlockOn() async throws {
    let store = InMemoryStore()
    let provider = FakeProvider(
      .success(AIReply(text: Self.reply, inputTokens: 1, outputTokens: 1)))
    let made = Counter()
    let cases: [(LogByTextInput, Bool, AIFailure)] = [
      (input(), false, .noConsent),
      (input(mapping: .invalid), true, .mappingUnreadable),
      (input(lines: .unreadable), true, .linesUnreadable),
      (input(leftOut: .unreadable), true, .leftOutUnreadable),
    ]
    for (input, consent, expected) in cases {
      let outcome = try await flow(store).read(
        Self.text, capture: .generate(), replacing: nil, input: input, consent: consent,
        makeProvider: {
          await made.add()
          return .success(provider)
        })
      guard case .failed(let failure) = outcome else {
        Issue.record("read")
        continue
      }
      #expect(failure == expected)
    }
    #expect(await made.count == 0)
    #expect(await provider.calls == 0)
    #expect(await open(store).count == cases.count)
  }

  /// The provider is made after the capture is stored, so a missing key loses no text.
  @Test func aProviderThatCannotBeMadeKeepsTheCapture() async throws {
    let store = InMemoryStore()
    let outcome = try await flow(store).read(
      Self.text, capture: .generate(), replacing: nil, input: input(), consent: true,
      makeProvider: { .failure(.keyUnreadable) })
    guard case .failed(.keyUnreadable) = outcome else {
      Issue.record("not keyUnreadable")
      return
    }
    #expect(await open(store).count == 1)
  }

  @Test func aReplyIsReadWithWhatWasSentAndMarksTheCapture() async throws {
    let store = InMemoryStore()
    let provider = FakeProvider(
      .success(AIReply(text: Self.reply, inputTokens: 1, outputTokens: 1)))
    let id = CaptureID.generate()
    let outcome = try await flow(store).read(
      Self.text, capture: id, replacing: nil, input: input(leftOut: .read([world.italian.key])),
      consent: true, makeProvider: { .success(provider) })
    guard case .read(let reading) = outcome else {
      Issue.record("not read")
      return
    }
    #expect(reading.capture == id)
    #expect(!reading.sent.lineKeys.contains(world.italian.key.rawValue))
    #expect(await open(store).map(\.state) == [.interpreted])
    // The reply is kept beside its text with what was sent, so it is never paid for twice.
    let kept = try #require(await open(store).first?.reply)
    #expect(kept.text == Self.reply)
    #expect(kept.sent == reading.sent)
    // "Activity" is read as "activity"; "" is no value.
    let check = reading.recheck(context(), now: now)
    #expect(check.rows.first?.subject == TimeSubject.line(world.ai.id))
    #expect(check.command?.capture == id)
    let request = try #require(await provider.requests.first)
    #expect(!request.user.contains(world.italian.key.rawValue))
  }

  @Test func aCorrectedTextReplacesItsCapture() async throws {
    let store = InMemoryStore()
    let provider = FakeProvider(.failure(.timeout))
    let first = CaptureID.generate()
    let second = CaptureID.generate()
    for (id, replacing) in [(first, nil), (second, first)] {
      _ = try await flow(store).read(
        Self.text + (replacing == nil ? "" : ", исправлено"), capture: id, replacing: replacing,
        input: input(), consent: true, makeProvider: { .success(provider) })
    }
    #expect(await open(store).map(\.id) == [second])
  }

  /// One Read is one call: a second while one runs sends nothing and stores nothing.
  @Test func aSecondReadWhileOneRunsDoesNothing() async throws {
    let store = InMemoryStore()
    let held = HeldProvider()
    let flow = flow(store)
    let input = input()
    let first = Task {
      try await flow.read(
        Self.text, capture: .generate(), replacing: nil, input: input, consent: true,
        makeProvider: { .success(held) })
    }
    await held.waitForCall()
    // The second read gets a provider that answers at once, so a missing
    // guard fails this test instead of waiting on the held call.
    let secondMade = Counter()
    let quick = FakeProvider(.failure(.other))
    let second = try await flow.read(
      "другой текст", capture: .generate(), replacing: nil, input: input, consent: true,
      makeProvider: {
        await secondMade.add()
        return .success(quick)
      })
    await held.release()
    _ = try await first.value
    guard case .busy = second else {
      Issue.record("not busy")
      return
    }
    #expect(await secondMade.count == 0)
    #expect(await quick.calls == 0)
    #expect(await held.calls == 1)
    #expect(await open(store).count == 1)
  }

  /// The one-call guard is cleared after every Read: one stopped before the call, one the store
  /// refused, one that called. The Read after each reaches the provider (PR #123 round 1).
  @Test func theOneCallGuardIsClearedAfterEveryRead() async throws {
    let store = InMemoryStore()
    let flow = flow(store)
    let provider = FakeProvider(.failure(.timeout))
    let id = CaptureID.generate()
    func read(_ text: String, _ id: CaptureID, consent: Bool = true) async throws
      -> LogByTextOutcome
    {
      try await flow.read(
        text, capture: id, replacing: nil, input: input(), consent: consent,
        makeProvider: { .success(provider) })
    }
    guard case .failed(.noConsent) = try await read(Self.text, id, consent: false) else {
      Issue.record("not stopped for consent")
      return
    }
    guard case .failed(.timeout) = try await read(Self.text, id) else {
      Issue.record("busy after a Read stopped before the call")
      return
    }
    await #expect(throws: CaptureRefused.otherText) { try await read("другой текст", id) }
    guard case .failed(.timeout) = try await read(Self.text, .generate()) else {
      Issue.record("busy after a Read the store refused")
      return
    }
    guard case .failed(.timeout) = try await read(Self.text, .generate()) else {
      Issue.record("busy after a Read that called")
      return
    }
    #expect(await provider.calls == 3)
  }

  /// A paid reply is never thrown away: a store that cannot keep it leaves the reading, and the
  /// capture stays unread (PR #123 round 1).
  @Test func aStoreErrorAfterTheCallKeepsTheReading() async throws {
    let store = MarkFailingStore()
    let provider = FakeProvider(
      .success(AIReply(text: Self.reply, inputTokens: 1, outputTokens: 1)))
    let id = CaptureID.generate()
    let outcome = try await LogByTextFlow(store: store, now: { A.now }).read(
      Self.text, capture: id, replacing: nil, input: input(), consent: true,
      makeProvider: { .success(provider) })
    guard case .read(let reading) = outcome else {
      Issue.record("the reading was thrown away")
      return
    }
    #expect(reading.capture == id)
    #expect(await store.inner.openCaptures(limit: 20).items.map(\.id) == [id])
  }

  /// A reply that cannot be kept (not UTF-8, or over the reply limit) is still read; its capture
  /// stays `new` (PR #123 round 1).
  @Test func anUnkeepableReplyIsReadAndLeavesTheCaptureUnread() async throws {
    let unkeepable = [
      Data([0xFF, 0xFE]), Data(repeating: 0x20, count: TextExtraction.maxReplyBytes + 1),
    ]
    for text in unkeepable {
      let store = InMemoryStore()
      let provider = FakeProvider(.success(AIReply(text: text, inputTokens: 1, outputTokens: 1)))
      let outcome = try await flow(store).read(
        Self.text, capture: .generate(), replacing: nil, input: input(), consent: true,
        makeProvider: { .success(provider) })
      guard case .read = outcome else {
        Issue.record("not read")
        continue
      }
      #expect(await open(store).map(\.state) == [.new])
      #expect(await open(store).first?.reply == nil)
    }
  }
}

/// A capture store whose `markInterpreted` fails, as a full disk would.
actor MarkFailingStore: CaptureStore {
  struct Failure: Error {}
  let inner = InMemoryStore()

  func saveCapture(_ capture: Capture, replacing replaced: CaptureID?) async throws {
    try await inner.saveCapture(capture, replacing: replaced)
  }
  func markInterpreted(_ id: CaptureID, at now: Date, reply: KeptReply) async throws {
    throw Failure()
  }
  func openCaptures(limit: Int) async throws -> OpenCaptures {
    await inner.openCaptures(limit: limit)
  }
  func deleteCapture(_ id: CaptureID) async throws { await inner.deleteCapture(id) }
  func purgeCaptures(interpretedBefore date: Date) async throws -> Int {
    await inner.purgeCaptures(interpretedBefore: date)
  }
}

actor FakeProvider: AIProvider {
  let result: Result<AIReply, AIFailure>
  private(set) var requests: [AIRequest] = []
  var calls: Int { requests.count }

  init(_ result: Result<AIReply, AIFailure>) { self.result = result }

  func send(_ request: AIRequest) async -> Result<AIReply, AIFailure> {
    requests.append(request)
    return result
  }
}

actor Counter {
  private(set) var count = 0
  func add() { count += 1 }
}

/// A provider whose call waits until the test releases it.
actor HeldProvider: AIProvider {
  private(set) var calls = 0
  private var called: CheckedContinuation<Void, Never>?
  private var gate: CheckedContinuation<Void, Never>?

  func send(_ request: AIRequest) async -> Result<AIReply, AIFailure> {
    calls += 1
    called?.resume()
    called = nil
    await withCheckedContinuation { gate = $0 }
    return .failure(.timeout)
  }

  func waitForCall() async {
    guard calls == 0 else { return }
    await withCheckedContinuation { called = $0 }
  }

  func release() {
    gate?.resume()
    gate = nil
  }
}
