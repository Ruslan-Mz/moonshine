import Foundation
import MoonShineCore
import Synchronization
import Testing

@testable import AIAdapter

/// The Claude provider against a `URLProtocol` stub (plan LT3b § 3.6): no test reaches a network or
/// a real key. Every key, text and model id here is invented.
@Suite(.serialized) struct ClaudeProviderTests {
  static let host = "api.anthropic.com"
  static let key = "sk-invented-0123456789"
  static let model = "model-for-tests"
  static let schema = #"{"type":"object","properties":{"items":{"type":"array"}}}"#

  static func request(schema: String = schema) -> AIRequest {
    AIRequest(
      feature: .logByText, system: "Read the text.", user: #"{"text":"an invented evening"}"#,
      schema: schema, effort: .low, maxOutputTokens: 2_000)!
  }

  /// The live configuration with the stub added, and limits only a hang reaches. These are a
  /// ceiling for a broken run, not a time the tests assert: 5 and 10 s failed a stubbed request
  /// on a loaded CI runner (PR #145), so they are 60 and 120 s.
  static func stubbed() -> URLSessionConfiguration {
    let configuration = liveConfiguration()
    configuration.protocolClasses = [StubProtocol.self]
    configuration.timeoutIntervalForRequest = 60
    configuration.timeoutIntervalForResource = 120
    return configuration
  }

  static func provider(target: URL = ClaudeProvider.endpoint) -> ClaudeProvider {
    ClaudeProvider(key: key, model: model, configuration: stubbed, target: target)
  }

  func send(_ answer: StubAnswer, schema: String = schema) async -> Result<AIReply, AIFailure> {
    StubProtocol.reset([Self.host: answer])
    return await Self.provider().send(Self.request(schema: schema))
  }

  static func envelope(
    type: Any = "message", content: Any? = [["type": "text", "text": "{\"items\":[]}"]],
    stop: Any? = "end_turn", input: Any = 120, output: Any = 30
  ) -> Data {
    var object: [String: Any] = [
      "type": type, "usage": ["input_tokens": input, "output_tokens": output],
    ]
    if let content { object["content"] = content }
    if let stop { object["stop_reason"] = stop }
    return try! JSONSerialization.data(withJSONObject: object)
  }

  /// Sends with a provider whose session reports when it is invalidated, and waits for that, up to
  /// 10 s after the send returned: a session never invalidated is what a broken run waits out. No
  /// time is asserted; the wait is printed.
  func sendAndAwaitInvalidation(_ answer: StubAnswer) async -> (Result<AIReply, AIFailure>, Bool) {
    StubProtocol.reset([Self.host: answer])
    let invalidated = Mutex(false)
    let provider = ClaudeProvider(
      key: Self.key, model: Self.model, configuration: Self.stubbed,
      onInvalidated: { invalidated.withLock { $0 = true } })
    let result = await provider.send(Self.request())
    let start = ContinuousClock.now
    while ContinuousClock.now - start < .seconds(10) {
      if invalidated.withLock({ $0 }) {
        print("session invalidated \(ContinuousClock.now - start) after send returned")
        return (result, true)
      }
      try? await Task.sleep(for: .milliseconds(20))
    }
    return (result, false)
  }

  // MARK: The request

  @Test func theRequestCarriesExactlyItsHeadersAndBody() async throws {
    let result = await send(.response(status: 200, body: Self.envelope()))
    #expect((try? result.get()) != nil)
    let (started, bodies) = StubProtocol.state.withLock { ($0.started, $0.bodies) }
    let request = try #require(started.first)
    #expect(started.count == 1)
    #expect(request.httpMethod == "POST")
    #expect(request.url == ClaudeProvider.endpoint)
    #expect(request.value(forHTTPHeaderField: "x-api-key") == Self.key)
    #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
    #expect(request.value(forHTTPHeaderField: "content-type") == "application/json")
    #expect(request.value(forHTTPHeaderField: "accept") == "application/json")
    #expect(request.value(forHTTPHeaderField: "user-agent") == "MoonShine")
    #expect(request.value(forHTTPHeaderField: "accept-language") == "en")
    #expect(request.value(forHTTPHeaderField: "anthropic-beta") == nil)
    // The whole set: no other header, and the key in exactly one. URLSession may add the body's
    // length on the way to the stub.
    let headers = request.allHTTPHeaderFields ?? [:]
    let names = Set(headers.keys.map { $0.lowercased() })
    let ours: Set<String> = [
      "x-api-key", "anthropic-version", "content-type", "accept", "user-agent", "accept-language",
    ]
    #expect(names.subtracting(ours).isSubset(of: ["content-length"]))
    #expect(headers.values.filter { $0.contains(Self.key) }.count == 1)

    let sent = try #require(bodies.first)
    let parsed = try JSONSerialization.jsonObject(with: sent)
    let body = try #require(parsed as? [String: Any])
    #expect(Set(body.keys) == ["model", "max_tokens", "system", "messages", "output_config"])
    #expect(body["model"] as? String == Self.model)
    #expect(body["max_tokens"] as? Int == 2_000)
    #expect(body["system"] as? String == "Read the text.")
    let messages = try #require(body["messages"] as? [[String: Any]])
    #expect(messages.count == 1)
    #expect(messages.first?["role"] as? String == "user")
    #expect(messages.first?["content"] as? String == #"{"text":"an invented evening"}"#)
    #expect(messages.first.map { Set($0.keys) } == ["role", "content"])
    let config = try #require(body["output_config"] as? [String: Any])
    #expect(Set(config.keys) == ["effort", "format"])
    #expect(config["effort"] as? String == "low")
    let format = try #require(config["format"] as? [String: Any])
    #expect(format["type"] as? String == "json_schema")
    let schema = try #require(format["schema"] as? [String: Any])
    #expect(schema["type"] as? String == "object")
  }

  /// The schema goes as its own bytes: a round trip through JSONSerialization would reorder its
  /// `properties`, and the reply's fields follow that order.
  @Test func theSchemaIsSentAsWritten() async throws {
    let schema =
      #"{"type":"object","properties":{"zeta":{"type":"string"},"alpha":{"type":"integer"}},"#
      + #""required":["zeta","alpha"]}"#
    let result = await send(.response(status: 200, body: Self.envelope()), schema: schema)
    #expect((try? result.get()) != nil)
    let sent = try #require(StubProtocol.state.withLock { $0.bodies.first })
    let text = String(decoding: sent, as: UTF8.self)
    #expect(text.contains(schema))
  }

  @Test(arguments: ["[1,2]", "not json", "\"text\""])
  func aSchemeThatIsNotAnObjectIsOursAndSendsNothing(schema: String) async {
    let result = await send(.response(status: 200, body: Self.envelope()), schema: schema)
    #expect(result == .failure(.other))
    #expect(StubProtocol.state.withLock { $0.started.isEmpty })
  }

  // MARK: The reply

  @Test func aWholeReplyGivesItsTextAndTokens() async {
    let content: [[String: Any]] = [
      ["type": "thinking", "thinking": ""], ["type": "text", "text": "{\"items\":[1]}"],
    ]
    let result = await send(.response(status: 200, body: Self.envelope(content: content)))
    let expected = AIReply(text: Data("{\"items\":[1]}".utf8), inputTokens: 120, outputTokens: 30)
    #expect(result == .success(expected))
  }

  @Test(arguments: [
    (301, AIFailure.redirected), (307, .redirected), (401, .unauthorized), (403, .unauthorized),
    (402, .billing), (404, .modelNotFound), (429, .rateLimited), (529, .overloaded),
    (400, .rejected), (409, .rejected), (413, .rejected), (418, .rejected), (500, .serverError),
    (503, .serverError), (504, .timeout), (204, .other), (299, .other), (600, .other),
  ])
  func eachStatusHasItsKind(status: Int, kind: AIFailure) async {
    let result = await send(.response(status: status, body: Data("{\"error\":\"x\"}".utf8)))
    #expect(result == .failure(kind))
  }

  @Test func aFailedStatusEndsTheSessionWithoutReadingItsBody() async {
    let (result, invalidated) = await sendAndAwaitInvalidation(
      .partial(status: 500, body: Data("{".utf8)))
    #expect(result == .failure(.serverError))
    #expect(invalidated)
  }

  @Test func aWholeReplyEndsTheSession() async {
    let (result, invalidated) = await sendAndAwaitInvalidation(
      .response(status: 200, body: Self.envelope()))
    #expect((try? result.get()) != nil)
    #expect(invalidated)
  }

  @Test func aTransportErrorEndsTheSession() async {
    let (result, invalidated) = await sendAndAwaitInvalidation(.error(.timedOut))
    #expect(result == .failure(.timeout))
    #expect(invalidated)
  }

  @Test(arguments: [
    ("refusal", AIFailure.refused), ("max_tokens", .cutOff),
    ("model_context_window_exceeded", .cutOff), ("schema_enforcement_failed", .noReply),
    ("tool_use", .other), ("pause_turn", .other), ("stop_sequence", .other),
    ("a_new_reason", .other),
  ])
  func eachStopReasonHasItsKind(stop: String, kind: AIFailure) async {
    let result = await send(.response(status: 200, body: Self.envelope(stop: stop)))
    #expect(result == .failure(kind))
  }

  @Test func tokenCountsAtTheirBoundsAreAccepted() async {
    let low = await send(.response(status: 200, body: Self.envelope(input: 0, output: 0)))
    let none = AIReply(text: Data("{\"items\":[]}".utf8), inputTokens: 0, outputTokens: 0)
    #expect(low == .success(none))
    let high = await send(
      .response(status: 200, body: Self.envelope(input: 10_000_000, output: 10_000_000)))
    #expect((try? high.get())?.inputTokens == 10_000_000)
  }

  @Test func anEnvelopeOutsideItsShapeIsNoReply() async {
    let bodies: [Data] = [
      Data("not json".utf8),
      Data("[]".utf8),
      Self.envelope(type: "error"),
      Self.envelope(content: nil),
      Self.envelope(content: "text"),
      Self.envelope(content: [["type": "thinking", "thinking": ""]]),
      Self.envelope(content: [["type": "text"]]),
      Self.envelope(stop: nil),
      Self.envelope(stop: 3),
      Self.envelope(input: -1),
      Self.envelope(output: 10_000_001),
      Self.envelope(input: 1.5),
      Self.envelope(output: true),
      Self.envelope(input: "3"),
    ]
    for body in bodies {
      let result = await send(.response(status: 200, body: body))
      #expect(result == .failure(.noReply))
    }
  }

  @Test func aBodyPastTwoMebibytesIsNoReplyAndEndsTheSession() async {
    let (result, invalidated) = await sendAndAwaitInvalidation(
      .partial(status: 200, body: Data(count: 2 * 1024 * 1024 + 1)))
    #expect(result == .failure(.noReply))
    #expect(invalidated)
  }

  @Test(arguments: [
    (URLError.Code.notConnectedToInternet, AIFailure.offline), (.cannotFindHost, .offline),
    (.timedOut, .timeout), (.serverCertificateUntrusted, .insecure),
    (.secureConnectionFailed, .insecure), (.badURL, .other), (.cancelled, .other),
  ])
  func eachTransportErrorHasItsKind(code: URLError.Code, kind: AIFailure) async {
    let result = await send(.error(code))
    #expect(result == .failure(kind))
  }

  // MARK: Redirects

  @Test func aRedirectResponseIsRedirected() async {
    let result = await send(.response(status: 307, body: Data()))
    #expect(result == .failure(.redirected))
  }

  @Test func aRedirectIsNeverFollowed() async {
    let elsewhere = URL(string: "https://elsewhere.example/v1/messages")!
    StubProtocol.reset([
      Self.host: .redirect(to: elsewhere, status: 307),
      "elsewhere.example": .response(status: 200, body: Self.envelope()),
    ])
    let result = await Self.provider().send(Self.request())
    #expect(result == .failure(.redirected))
    let hosts = StubProtocol.state.withLock { $0.started.compactMap { $0.url?.host() } }
    #expect(hosts == [Self.host])
  }

  @Test func theDelegateRefusesEveryRedirect() async {
    let refuser = RedirectRefuser()
    let session = URLSession(configuration: .ephemeral)
    defer { session.invalidateAndCancel() }
    let task = session.dataTask(with: ClaudeProvider.endpoint)
    let response = StubProtocol.response(ClaudeProvider.endpoint, 307)
    let next = await refuser.urlSession(
      session, task: task, willPerformHTTPRedirection: response,
      newRequest: URLRequest(url: URL(string: "https://elsewhere.example/")!))
    #expect(next == nil)
  }

  // MARK: Endpoint, setup, printing, configuration, prices

  @Test func theEndpointPassesTheRuleAsThisCloudHost() {
    #expect(AIEndpoint.check(ClaudeProvider.endpoint) == .cloud(host: Self.host))
  }

  @Test func aRefusedEndpointSendsNothing() async {
    StubProtocol.reset([:])
    let provider = Self.provider(target: URL(string: "http://api.example.com/v1/messages")!)
    let result = await provider.send(Self.request())
    #expect(result == .failure(.endpointRefused))
    #expect(StubProtocol.state.withLock { $0.started.isEmpty })
  }

  @Test(arguments: [
    "", " sk-a", "sk a", "sk-a\n", "sk-a\r", "ключ", String(repeating: "k", count: 513),
  ])
  func aKeyOfTheWrongShapeIsRefused(key: String) {
    #expect(ClaudeProvider.make(key: key, model: Self.model).map { _ in 0 } == .failure(.key))
  }

  @Test(arguments: [
    "", "Model-Upper", "model x", "model/x", "model_x", String(repeating: "m", count: 65),
  ])
  func aModelOfTheWrongShapeIsRefused(model: String) {
    #expect(ClaudeProvider.make(key: Self.key, model: model).map { _ in 0 } == .failure(.model))
  }

  /// The model check alone, which the eval runs before any key is read (plan LT3c § 4).
  @Test func theModelCheckStandsAlone() {
    #expect(ClaudeProvider.isValidModel("claude-opus-5-5"))
    #expect(ClaudeProvider.isValidModel(String(repeating: "m", count: 64)))
    for model in ["", "Model-Upper", "model x", "model/x", String(repeating: "m", count: 65)] {
      #expect(!ClaudeProvider.isValidModel(model))
    }
  }

  @Test func goodShapesMakeAProvider() {
    let made = ClaudeProvider.make(key: String(repeating: "k", count: 512), model: "a-1.5")
    #expect((try? made.get()) != nil)
    let longest = ClaudeProvider.make(key: "k", model: String(repeating: "m", count: 64))
    #expect((try? longest.get()) != nil)
    #expect(ClaudeProvider.make(key: "", model: "").map { _ in 0 } == .failure(.key))
  }

  @Test func noPrintedFormHoldsTheKey() throws {
    let provider = try ClaudeProvider.make(key: Self.key, model: Self.model).get()
    var dumped = ""
    dump(provider, to: &dumped)
    for printed in [String(describing: provider), String(reflecting: provider), dumped] {
      #expect(!printed.contains("invented"))
      #expect(!printed.contains(Self.model))
    }
  }

  @Test func theLiveConfigurationKeepsNothingAndWaitsForNothing() {
    let configuration = liveConfiguration()
    #expect(configuration.urlCache == nil)
    #expect(configuration.httpCookieStorage == nil)
    #expect(configuration.httpShouldSetCookies == false)
    #expect(configuration.waitsForConnectivity == false)
    #expect(configuration.timeoutIntervalForRequest == 120)
    #expect(configuration.timeoutIntervalForResource == 180)
    #expect(configuration.tlsMinimumSupportedProtocolVersion == .TLSv12)
  }

  @Test func pricesAreKnownForTheListedModelsOnly() {
    #expect(ClaudePrices.perMillion(model: "claude-opus-5-5")?.input == 4)
    #expect(ClaudePrices.perMillion(model: "claude-opus-5-5")?.output == 20)
    #expect(ClaudePrices.perMillion(model: "claude-opus-5-6")?.output == 20)
    #expect(ClaudePrices.perMillion(model: "claude-sonnet-5-6")?.input == 2)
    #expect(ClaudePrices.perMillion(model: "claude-sonnet-5-6")?.output == 10)
    #expect(ClaudePrices.perMillion(model: "claude-haiku-5-5")?.input == Decimal(string: "0.10"))
    #expect(ClaudePrices.perMillion(model: "claude-haiku-5-5")?.output == Decimal(string: "0.50"))
    #expect(ClaudePrices.perMillion(model: "model-for-tests") == nil)
  }
}
