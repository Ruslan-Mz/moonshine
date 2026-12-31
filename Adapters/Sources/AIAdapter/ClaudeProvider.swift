import Foundation
import MoonShineCore

/// Why a provider could not be made: the key or the model id has the wrong shape. LT3d's Settings
/// refuses to save either with the same check.
public enum ClaudeSetupProblem: String, Error, Hashable, Sendable {
  case key
  case model
}

/// The Claude provider (ADR-0005; spec LT3b; plan LT3b § 3). One call per `send`, never retried;
/// every failure is a kind, never the provider's text, a status body, a `request-id` or the key.
///
/// The provider's facts as its pages said: the version header `2026-10-21`, `output_config` with
/// `effort` and a `json_schema` format, and the prices, read on 2026-12-24 for the LT3 plan (§ 2,
/// § 3.4); the statuses and stop reasons, `schema_enforcement_failed` among them, on its errors and
/// stop-reason pages on 2026-12-25 and again on 2026-12-26 (`docs/method/slices/P2-LT3b.md`). LT3c's
/// live call is the first check against the service itself.
public struct ClaudeProvider: AIProvider, Redacted {
  public static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

  /// A body past this is not read further (`noReply`).
  static let maxBodyBytes = 2 * 1024 * 1024
  /// Token counts outside 0…this are not a reply.
  static let maxTokens = 10_000_000

  let key: String
  let model: String
  let configuration: @Sendable () -> URLSessionConfiguration
  /// Always `endpoint`, except in tests of the endpoint rule.
  let target: URL
  /// Told when a call's session is invalidated; only tests set it.
  let onInvalidated: (@Sendable () -> Void)?

  init(
    key: String, model: String,
    configuration: @escaping @Sendable () -> URLSessionConfiguration = liveConfiguration,
    target: URL = ClaudeProvider.endpoint, onInvalidated: (@Sendable () -> Void)? = nil
  ) {
    self.key = key
    self.model = model
    self.configuration = configuration
    self.target = target
    self.onInvalidated = onInvalidated
  }

  /// The key: 1…512 bytes of printable ASCII, so nothing can break a header. The model id: 1…64 of
  /// `a-z`, `0-9`, `.` and `-`.
  public static func make(key: String, model: String) -> Result<ClaudeProvider, ClaudeSetupProblem>
  {
    guard isValidKey(key) else { return .failure(.key) }
    guard isValidModel(model) else { return .failure(.model) }
    return .success(ClaudeProvider(key: key, model: model))
  }

  /// The key's shape alone, so Settings can refuse a bad paste before the old key is deleted.
  public static func isValidKey(_ key: String) -> Bool {
    let bytes = Array(key.utf8)
    return (1...512).contains(bytes.count) && bytes.allSatisfy { (0x21...0x7E).contains($0) }
  }

  /// The model id's shape alone, so a caller can refuse a bad id before any key is read.
  public static func isValidModel(_ model: String) -> Bool {
    let bytes = Array(model.utf8)
    return (1...64).contains(bytes.count)
      && bytes.allSatisfy {
        (0x61...0x7A).contains($0) || (0x30...0x39).contains($0) || $0 == 0x2E || $0 == 0x2D
      }
  }

  public func send(_ request: AIRequest) async -> Result<AIReply, AIFailure> {
    guard case .cloud = AIEndpoint.check(target) else { return .failure(.endpointRefused) }
    guard let body = Self.body(request, model: model) else { return .failure(.other) }
    var urlRequest = URLRequest(url: target)
    urlRequest.httpMethod = "POST"
    urlRequest.httpBody = body
    for (name, value) in [
      ("x-api-key", key), ("anthropic-version", "2026-10-21"),
      ("content-type", "application/json"), ("accept", "application/json"),
      ("user-agent", "MoonShine"), ("accept-language", "en"),
    ] {
      urlRequest.setValue(value, forHTTPHeaderField: name)
    }

    let refuser = RedirectRefuser(onInvalidated: onInvalidated)
    let session = URLSession(configuration: configuration(), delegate: refuser, delegateQueue: nil)
    do {
      let (bytes, response) = try await session.bytes(for: urlRequest, delegate: refuser)
      // An early exit cancels the body's task, lets the stream see the cancel, then ends the session:
      // a stream never iterated holds its task at the response, so the session's cancel alone left
      // the task and the session alive (PR #132 round 1). After the cancel the stream throws at once
      // and reads nothing of the body.
      func end() async {
        bytes.task.cancel()
        var iterator = bytes.makeAsyncIterator()
        _ = try? await iterator.next()
        session.invalidateAndCancel()
      }
      guard let http = response as? HTTPURLResponse else {
        await end()
        return .failure(.other)
      }
      guard http.statusCode == 200 else {
        await end()
        return .failure(Self.kind(status: http.statusCode))
      }
      var data = Data()
      for try await byte in bytes {
        data.append(byte)
        if data.count > Self.maxBodyBytes {
          await end()
          return .failure(.noReply)
        }
      }
      session.finishTasksAndInvalidate()
      return Self.reply(data)
    } catch {
      session.invalidateAndCancel()
      return .failure(Self.kind(error))
    }
  }

  /// The body, exactly the plan's keys; nil when the schema is not a JSON object (our bug, not the
  /// provider refusing). The schema goes as its own bytes: a round trip through JSONSerialization
  /// would reorder its `properties`, and the reply's fields follow their order (PR #132 round 1).
  /// It takes the place of a one-time placeholder, which must stand exactly once.
  static func body(_ request: AIRequest, model: String) -> Data? {
    let schemaData = Data(request.schema.utf8)
    guard (try? JSONSerialization.jsonObject(with: schemaData)) is [String: Any] else { return nil }
    let placeholder = "schema-\(UUID().uuidString)"
    let object: [String: Any] = [
      "model": model,
      "max_tokens": request.maxOutputTokens,
      "system": request.system,
      "messages": [["role": "user", "content": request.user]],
      "output_config": [
        "effort": request.effort.rawValue,
        "format": ["type": "json_schema", "schema": placeholder],
      ],
    ]
    guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
    let quoted = Data("\"\(placeholder)\"".utf8)
    guard let range = data.firstRange(of: quoted),
      data[range.upperBound...].firstRange(of: quoted) == nil
    else { return nil }
    var body = data
    body.replaceSubrange(range, with: schemaData)
    return body
  }

  static func kind(status: Int) -> AIFailure {
    switch status {
    case 300...399: .redirected
    case 401, 403: .unauthorized
    case 402: .billing
    case 404: .modelNotFound
    case 429: .rateLimited
    case 529: .overloaded
    case 504: .timeout
    case 400...499: .rejected
    case 500...599: .serverError
    default: .other
    }
  }

  static func kind(_ error: Error) -> AIFailure {
    guard let error = error as? URLError else { return .other }
    switch error.code {
    case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost,
      .dnsLookupFailed, .internationalRoamingOff, .dataNotAllowed:
      return .offline
    case .timedOut:
      return .timeout
    case .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
      .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid, .clientCertificateRejected,
      .clientCertificateRequired, .appTransportSecurityRequiresSecureConnection:
      return .insecure
    default:
      return .other
    }
  }

  /// A 200's envelope, field by field; anything outside its shape is `noReply`.
  static func reply(_ data: Data) -> Result<AIReply, AIFailure> {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      object["type"] as? String == "message",
      let content = object["content"] as? [Any],
      let stop = object["stop_reason"] as? String,
      let usage = object["usage"] as? [String: Any],
      let input = count(usage["input_tokens"]),
      let output = count(usage["output_tokens"])
    else { return .failure(.noReply) }
    switch stop {
    case "end_turn":
      let text = content.lazy.compactMap { $0 as? [String: Any] }
        .first { $0["type"] as? String == "text" }
        .flatMap { $0["text"] as? String }
      guard let text else { return .failure(.noReply) }
      return .success(AIReply(text: Data(text.utf8), inputTokens: input, outputTokens: output))
    case "refusal": return .failure(.refused)
    case "max_tokens", "model_context_window_exceeded": return .failure(.cutOff)
    case "schema_enforcement_failed": return .failure(.noReply)
    default: return .failure(.other)
    }
  }

  /// A token count: an integer in 0…`maxTokens`, never a boolean, a fraction or a string.
  static func count(_ value: Any?) -> Int? {
    guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
      let int = value as? Int, (0...maxTokens).contains(int)
    else { return nil }
    return int
  }
}

/// Refuses every redirect, as the session's delegate and as each task's; tells tests when the
/// session ends.
final class RedirectRefuser: NSObject, URLSessionTaskDelegate, Sendable {
  let onInvalidated: (@Sendable () -> Void)?

  init(onInvalidated: (@Sendable () -> Void)? = nil) {
    self.onInvalidated = onInvalidated
  }

  func urlSession(_ session: URLSession, didBecomeInvalidWithError error: Error?) {
    onInvalidated?()
  }

  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
  ) async -> URLRequest? {
    nil
  }
}

/// The session's settings for a live call: nothing kept, nothing waited for, TLS 1.2 at least.
func liveConfiguration() -> URLSessionConfiguration {
  let configuration = URLSessionConfiguration.ephemeral
  configuration.urlCache = nil
  configuration.httpCookieStorage = nil
  configuration.httpShouldSetCookies = false
  configuration.waitsForConnectivity = false
  configuration.timeoutIntervalForRequest = 120
  configuration.timeoutIntervalForResource = 180
  configuration.tlsMinimumSupportedProtocolVersion = .TLSv12
  return configuration
}

/// What a model costs per million tokens, as the provider's page said on 2026-12-24
/// (`claude-sonnet-5-6` on 2026-12-27), for LT3c's estimate; nil for an id it does not know.
public enum ClaudePrices {
  public static func perMillion(model: String) -> (input: Decimal, output: Decimal)? {
    switch model {
    case "claude-opus-5-5", "claude-opus-5-6": (4, 20)
    case "claude-sonnet-5-6": (2, 10)
    case "claude-haiku-5-5": (Decimal(string: "0.10")!, Decimal(string: "0.50")!)
    default: nil
    }
  }
}
