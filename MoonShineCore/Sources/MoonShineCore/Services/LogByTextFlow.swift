import Foundation

/// What a Read reads besides the text.
public struct LogByTextInput: Sendable, Redacted {
  public let context: TextReadingContext
  public let leftOut: LeftOutRead
  /// The owner's activity names the model may choose from; empty until the names switch (LT3d).
  public let names: [String]
  public let effort: AIEffort

  public init(
    context: TextReadingContext, leftOut: LeftOutRead, names: [String], effort: AIEffort
  ) {
    self.context = context
    self.leftOut = leftOut
    self.names = names
    self.effort = effort
  }
}

public enum LogByTextOutcome: Sendable, Redacted {
  case read(TextReading)
  case failed(AIFailure)
  /// A call is already running: nothing was stored and nothing was sent.
  case busy
}

/// Log by text's Read (spec LT3, plan revision 2 § 4.2): the capture is stored first, then consent
/// and every input the reading needs are checked, then the provider is made, and only then is one
/// call sent. One call at a time: a second Read while one runs does nothing, so one Read is one
/// call the owner pays for.
public actor LogByTextFlow {
  private let store: any CaptureStore
  private let now: @Sendable () -> Date
  private var calling = false

  public init(store: any CaptureStore, now: @escaping @Sendable () -> Date) {
    self.store = store
    self.now = now
  }

  /// Throws `CaptureProblem` for a text the capture refuses, and the store's errors before the
  /// call; every other failure is an outcome. After a reply nothing is thrown. `replacing` names the capture of the text the owner corrected.
  public func read(
    _ text: String, capture id: CaptureID, replacing: CaptureID?, input: LogByTextInput,
    consent: Bool, makeProvider: @Sendable () async -> Result<any AIProvider, AIFailure>
  ) async throws -> LogByTextOutcome {
    guard !calling else { return .busy }
    calling = true
    defer { calling = false }
    let capture = try Capture.new(id: id, text: text, at: now())
    try await store.saveCapture(capture, replacing: replacing == id ? nil : replacing)
    guard consent else { return .failed(.noConsent) }
    guard !input.context.activities.mappingUnreadable else { return .failed(.mappingUnreadable) }
    let built = LogByTextRequest.build(
      text: text, lines: input.context.lines, leftOut: input.leftOut,
      categoryNames: input.context.categoryNames, names: input.names, effort: input.effort)
    let request: AIRequest
    let sent: SentToModel
    switch built {
    case .failure(let failure): return .failed(failure)
    case .success(let built): (request, sent) = built
    }
    let provider: any AIProvider
    switch await makeProvider() {
    case .failure(let failure): return .failed(failure)
    case .success(let made): provider = made
    }
    switch await provider.send(request) {
    case .failure(let failure): return .failed(failure)
    case .success(let reply):
      // The reply is kept beside its text, so one text is never paid for twice. One that cannot be
      // kept (not UTF-8, or too large to be read), or a store that fails to keep it, leaves the
      // capture unread; the paid reading is returned all the same (PR #123 round 1).
      if let kept = try? KeptReply.validated(text: reply.text, sent: sent) {
        try? await store.markInterpreted(id, at: now(), reply: kept)
      }
      return .read(
        TextReading(
          text: text, extraction: TextExtraction.decode(reply.text), sent: sent, capture: id))
    }
  }
}
