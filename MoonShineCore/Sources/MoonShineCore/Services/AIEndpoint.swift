import Foundation

/// Why an endpoint is refused before any call (spec, "The endpoint rule").
public enum AIEndpointRefusal: String, Hashable, Sendable {
  /// A scheme other than `https` or `http`.
  case notHTTP
  /// Plain `http` to a host that is not this Mac.
  case plainHTTPToCloud
  /// No host at all.
  case noHost
}

/// What the endpoint rule says about a URL: where a request would go, or why it may not.
public enum AIEndpointCheck: Hashable, Sendable {
  /// A host elsewhere, over HTTPS; labelled with the host as parsed.
  case cloud(host: String)
  /// A server on this Mac.
  case loopback(host: String, port: Int?)
  case refused(AIEndpointRefusal)
}

/// The endpoint rule (spec, "The endpoint rule"; plan LT3b § 4). The host is parsed on every call
/// and never resolved. Only the exact literals `localhost`, an IPv4 address `127.x.x.x` in plain
/// dotted decimal and `::1` are this Mac; every other spelling is a cloud host and needs HTTPS.
public enum AIEndpoint {
  public static func check(_ url: URL) -> AIEndpointCheck {
    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
      let scheme = components.scheme?.lowercased(), scheme == "https" || scheme == "http"
    else { return .refused(.notHTTP) }
    guard var host = components.encodedHost, !host.isEmpty else { return .refused(.noHost) }
    if host.hasPrefix("["), host.hasSuffix("]") { host = String(host.dropFirst().dropLast()) }
    guard !host.isEmpty else { return .refused(.noHost) }
    if isLoopback(host) { return .loopback(host: host, port: components.port) }
    guard scheme == "https" else { return .refused(.plainHTTPToCloud) }
    return .cloud(host: host)
  }

  /// Only the exact literals: `localhost`, `::1`, and four decimal octets 0–255 without leading
  /// zeros whose first is 127.
  static func isLoopback(_ host: String) -> Bool {
    if host == "localhost" || host == "::1" { return true }
    let octets = host.split(separator: ".", omittingEmptySubsequences: false)
    guard octets.count == 4, octets.first == "127" else { return false }
    return octets.allSatisfy { octet in
      guard (1...3).contains(octet.count), octet.allSatisfy({ ("0"..."9").contains($0) }),
        octet == "0" || octet.first != "0", let value = Int(octet)
      else { return false }
      return value <= 255
    }
  }
}
