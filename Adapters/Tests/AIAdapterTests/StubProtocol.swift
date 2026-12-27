import Foundation
import Synchronization

/// What the stub answers for one host.
enum StubAnswer: Sendable {
  /// A whole response: headers, body, finished.
  case response(status: Int, body: Data)
  /// A response and the start of a body, never finished: only a cancel ends the load.
  case partial(status: Int, body: Data)
  /// A transport error.
  case error(URLError.Code)
  /// A redirect reported to the session, then the redirect response itself, finished.
  case redirect(to: URL, status: Int)
}

/// A `URLProtocol` that stands in for the network (plan LT3b § 3.6). It answers from a table keyed
/// by host, records every request it is asked to start and every `stopLoading`, and fails any host
/// outside the table. No test reaches a network.
final class StubProtocol: URLProtocol {
  struct State {
    var answers: [String: StubAnswer] = [:]
    var started: [URLRequest] = []
    var bodies: [Data] = []
    var stopped = 0
    var unknownHosts: [String] = []
  }

  static let state = Mutex(State())

  static func reset(_ answers: [String: StubAnswer]) {
    state.withLock { $0 = State(answers: answers) }
  }

  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    let host = request.url?.host() ?? ""
    let body = Self.body(of: request)
    let answer = Self.state.withLock { state -> StubAnswer? in
      state.started.append(request)
      state.bodies.append(body)
      return state.answers[host]
    }
    guard let answer, let url = request.url else {
      Self.state.withLock { $0.unknownHosts.append(host) }
      client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
      return
    }
    switch answer {
    case .response(let status, let body):
      client?.urlProtocol(
        self, didReceive: Self.response(url, status), cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: body)
      client?.urlProtocolDidFinishLoading(self)
    case .partial(let status, let body):
      client?.urlProtocol(
        self, didReceive: Self.response(url, status), cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: body)
    case .error(let code):
      client?.urlProtocol(self, didFailWithError: URLError(code))
    case .redirect(let target, let status):
      let response = Self.response(url, status, location: target)
      client?.urlProtocol(
        self, wasRedirectedTo: URLRequest(url: target), redirectResponse: response)
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocolDidFinishLoading(self)
    }
  }

  override func stopLoading() {
    Self.state.withLock { $0.stopped += 1 }
  }

  static func response(_ url: URL, _ status: Int, location: URL? = nil) -> HTTPURLResponse {
    // A content type, as a real reply has: without one URLSession holds the response back to sniff
    // the body, and a load that never finishes would never show its status.
    var headers = ["Content-Type": "application/json"]
    if let location { headers["Location"] = location.absoluteString }
    return HTTPURLResponse(
      url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
  }

  /// The upload body: URLSession hands it over as a stream.
  static func body(of request: URLRequest) -> Data {
    if let body = request.httpBody { return body }
    guard let stream = request.httpBodyStream else { return Data() }
    stream.open()
    defer { stream.close() }
    var data = Data()
    var buffer = [UInt8](repeating: 0, count: 4096)
    while stream.hasBytesAvailable {
      let count = stream.read(&buffer, maxLength: buffer.count)
      guard count > 0 else { break }
      data.append(buffer, count: count)
    }
    return data
  }
}
