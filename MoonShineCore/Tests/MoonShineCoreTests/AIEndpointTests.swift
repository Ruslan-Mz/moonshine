import Foundation
import Testing

@testable import MoonShineCore

/// The endpoint rule (plan LT3b § 4). Only invented hosts: no vendor's name in Core.
@Suite struct AIEndpointTests {
  func check(_ string: String) -> AIEndpointCheck {
    AIEndpoint.check(URL(string: string)!)
  }

  @Test func aCloudHostOverHTTPSIsLabelledWithItsHost() {
    #expect(check("https://api.example.com/v1/messages") == .cloud(host: "api.example.com"))
  }

  @Test func theSchemeIsComparedInAnyCase() {
    #expect(check("HTTPS://api.example.com/x") == .cloud(host: "api.example.com"))
    #expect(check("Http://localhost:8080/x") == .loopback(host: "localhost", port: 8080))
  }

  @Test func aCloudHostKeepsItsPortOutOfTheLabel() {
    #expect(check("https://api.example.com:8443/x") == .cloud(host: "api.example.com"))
  }

  @Test func theLoopbackLiteralsAreThisMacOverBothSchemes() {
    #expect(check("http://localhost/x") == .loopback(host: "localhost", port: nil))
    #expect(check("https://localhost:1234/x") == .loopback(host: "localhost", port: 1234))
    #expect(check("http://127.0.0.1:11434/x") == .loopback(host: "127.0.0.1", port: 11434))
    #expect(check("http://127.255.0.9/x") == .loopback(host: "127.255.0.9", port: nil))
    #expect(check("http://[::1]:8080/x") == .loopback(host: "::1", port: 8080))
  }

  @Test(arguments: [
    "LOCALHOST", "localhost.", "127.1", "2130706433", "0x7f.0.0.1", "127.0.0.01", "127.0.0.256",
    "[::ffff:127.0.0.1]", "[0:0:0:0:0:0:0:1]", "127.0.0.1.example.com", "128.0.0.1", "10.0.0.1",
    "126.255.255.255", "192.168.1.1",
  ])
  func otherSpellingsAreCloudHosts(host: String) {
    #expect(check("http://\(host)/x") == .refused(.plainHTTPToCloud))
    guard case .cloud = check("https://\(host)/x") else {
      Issue.record("not a cloud host over https")
      return
    }
  }

  @Test func plainHTTPToACloudHostIsRefused() {
    #expect(check("http://api.example.com/x") == .refused(.plainHTTPToCloud))
  }

  @Test func aSchemeOtherThanHTTPIsRefused() {
    #expect(check("ftp://api.example.com/x") == .refused(.notHTTP))
    #expect(check("file:///tmp/x") == .refused(.notHTTP))
    #expect(check("ws://localhost/x") == .refused(.notHTTP))
  }

  @Test func noHostIsRefused() {
    #expect(check("https:///x") == .refused(.noHost))
    #expect(check("https:x") == .refused(.noHost))
  }

  @Test func userInfoDoesNotNameTheHost() {
    #expect(check("https://a.example@b.example/x") == .cloud(host: "b.example"))
    #expect(check("http://localhost@b.example/x") == .refused(.plainHTTPToCloud))
  }

  @Test func anIDNHostIsLabelledInASCII() {
    guard let url = URL(string: "https://xn--pple-43d.example/x") else { return }
    guard case .cloud(let host) = AIEndpoint.check(url) else {
      Issue.record("not a cloud host")
      return
    }
    let ascii = host.unicodeScalars.allSatisfy { $0.isASCII }
    #expect(ascii)
    #expect(host == "xn--pple-43d.example")
  }
}
