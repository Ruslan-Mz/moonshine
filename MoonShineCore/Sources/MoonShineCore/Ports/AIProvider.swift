import Foundation

/// A language model behind a provider (ADR-0005; spec LT3). Core builds the request and reads the
/// reply; an adapter only sends it. Nothing here names a vendor or a model: the model id is the
/// adapter's, set outside Core.
public protocol AIProvider: Sendable {
  /// One call; never retried. Every failure is a kind, never the provider's text.
  func send(_ request: AIRequest) async -> Result<AIReply, AIFailure>
}

/// What the call is for: Settings sets a model and an effort per feature.
public enum AIFeature: String, Hashable, Sendable {
  case logByText
}

/// How long the model may think before it answers.
public enum AIEffort: String, Hashable, Sendable {
  case low, medium, high
}

/// One request: the instructions, the data, and the JSON schema the reply must follow.
public struct AIRequest: Hashable, Sendable, Redacted {
  public static let maxOutputTokensLimit = 32_000

  public let feature: AIFeature
  /// Instructions only, never the owner's data.
  public let system: String
  /// The data, as one JSON object.
  public let user: String
  /// The reply's JSON schema.
  public let schema: String
  public let effort: AIEffort
  public let maxOutputTokens: Int

  /// Nil when `maxOutputTokens` is outside 1…`maxOutputTokensLimit`.
  public init?(
    feature: AIFeature, system: String, user: String, schema: String, effort: AIEffort,
    maxOutputTokens: Int
  ) {
    guard (1...Self.maxOutputTokensLimit).contains(maxOutputTokens) else { return nil }
    self.feature = feature
    self.system = system
    self.user = user
    self.schema = schema
    self.effort = effort
    self.maxOutputTokens = maxOutputTokens
  }
}

/// The reply's text, for `TextExtraction.decode`, and what the call used.
public struct AIReply: Hashable, Sendable, Redacted {
  public let text: Data
  public let inputTokens: Int
  public let outputTokens: Int

  public init(text: Data, inputTokens: Int, outputTokens: Int) {
    self.text = text
    self.inputTokens = inputTokens
    self.outputTokens = outputTokens
  }
}

/// Why no reply was read: a kind the window shows, never provider text, a status body or a key
/// (plan revision 2 § 3.5). The first group is found before any call is made.
public enum AIFailure: String, Error, Hashable, Sendable {
  // Before the call.
  case noConsent
  /// The aTimeLogger mapping exists and does not read: the reading would block on it.
  case mappingUnreadable
  case linesUnreadable
  /// The list of lines left out of the model does not read: nothing is sent (fails closed).
  case leftOutUnreadable
  /// A line left out is no longer in the budget note: Settings asks to choose again.
  case leftOutStale
  case noKey
  /// The key's store exists and could not be read, or reading it was denied.
  case keyUnreadable
  /// No model id for the feature.
  case notConfigured
  case endpointRefused
  // The call.
  case offline
  case timeout
  /// A TLS or certificate failure.
  case insecure
  /// A redirect, never followed.
  case redirected
  case unauthorized
  case modelNotFound
  case rateLimited
  case overloaded
  /// A request the provider refuses (400, 413, any other 4xx).
  case rejected
  case serverError
  /// The model declined.
  case refused
  /// The reply hit the output limit.
  case cutOff
  /// No reply text, a body too large, or no reply the adapter knows.
  case noReply
  /// Any other network error, status or stop reason.
  case other

  /// True for the kinds found before any call is made.
  public var isBeforeCall: Bool {
    switch self {
    case .noConsent, .mappingUnreadable, .linesUnreadable, .leftOutUnreadable, .leftOutStale,
      .noKey, .keyUnreadable, .notConfigured, .endpointRefused:
      true
    default: false
    }
  }
}
