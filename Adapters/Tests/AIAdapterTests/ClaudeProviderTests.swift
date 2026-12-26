import Foundation
import MoonShineCore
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

  /// The live configuration with the stub added, and short limits so a hang fails fast. These are
  /// a ceiling for a broken run, not a time the tests assert.
  static func stubbed() -> URLSessionConfiguration {
    let configuration = liveConfiguration()
    configuration.protocolClasses = [StubProtocol.self]
    configuration.timeoutIntervalForRequest = 5
    configuration.timeoutIntervalForResource = 10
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

  /// Waits for the stub to see a stop, bounded only by what a broken run would wait for.
  func stoppedSoon() async -> Bool {
    for _ in 0..<100 {
      if StubProtocol.state.withLock({ $0.stopped }) > 0 { return true }
      try? await Task.sleep(for: .milliseconds(20))
    }
    return false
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

  @Test func aFailedStatusEndsTheLoadWithoutReadingItsBody() async {
    let result = await send(.partial(status: 500, body: Data("{".utf8)))
    #expect(result == .failure(.serverError))
    #expect(await stoppedSoon())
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

  @Test func aBodyPastTwoMebibytesIsNoReplyAndEndsTheLoad() async {
    let result = await send(.partial(status: 200, body: Data(count: 2 * 1024 * 1024 + 1)))
    #expect(result == .failure(.noReply))
    #expect(await stoppedSoon())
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

  @Test func goodShapesMakeAProvider() {
    let made = ClaudeProvider.make(key: String(repeating: "k", count: 512), model: "a-1.5")
    #expect((try? made.get()) != nil)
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
    #expect(ClaudePrices.perMillion(model: "claude-haiku-5-5")?.input == Decimal(string: "0.10"))
    #expect(ClaudePrices.perMillion(model: "claude-haiku-5-5")?.output == Decimal(string: "0.50"))
    #expect(ClaudePrices.perMillion(model: "model-for-tests") == nil)
  }
}
