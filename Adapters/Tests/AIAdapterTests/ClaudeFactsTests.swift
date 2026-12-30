import Foundation
import MoonShineCore
import Testing

@testable import AIAdapter

/// What Settings → Assistant says about the provider (LT3d): the offered ids, their terms, the
/// host and the closed list of pages.
@Suite struct ClaudeFactsTests {
  @Test func threeModelsAreOfferedTheDefaultFirst() {
    #expect(
      ClaudeFacts.models == ["claude-sonnet-5-6", "claude-opus-5-5", "claude-haiku-5-5"])
    #expect(ClaudeFacts.models.first == ClaudeFacts.defaultModel)
    for model in ClaudeFacts.models {
      #expect(ClaudeProvider.isValidModel(model), "\(model)")
      #expect(ClaudeFacts.terms(of: model) == .standard, "\(model)")
      #expect(ClaudePrices.perMillion(model: model) != nil, "\(model)")
    }
  }

  /// Opus 5.6 is a Covered Model, kept and reviewed under other terms: not offered, and typed it
  /// has the terms of any id MoonShine has not checked (owner, 2026-12-30).
  @Test(arguments: ["claude-opus-5-6", "invented-model-1", "claude-sonnet-5-6-invented", ""])
  func anyOtherIdHasUnknownTerms(model: String) {
    #expect(ClaudeFacts.terms(of: model) == .unknown)
  }

  /// The host the owner agrees to is the host the calls go to.
  @Test func theHostIsTheEndpoints() {
    #expect(AIEndpoint.check(ClaudeProvider.endpoint) == .cloud(host: ClaudeFacts.host))
    #expect(ClaudeFacts.host == "api.anthropic.com")
  }

  /// Each page is its own address, whole: two of them swapped would send him to the wrong fact.
  @Test func everyPageIsExactlyItsAddress() {
    let addresses: [ClaudeFacts.Page: String] = [
      .retention:
        "https://privacy.claude.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data",
      .training:
        "https://privacy.claude.com/en/articles/7996868-is-my-data-used-for-model-training",
      .makeKey: "https://platform.claude.com/docs/en/get-api-key",
    ]
    for page in ClaudeFacts.Page.allCases {
      #expect(page.url.absoluteString == addresses[page], "\(page)")
    }
  }

  @Test func theKeysShapeIsTheProvidersOwn() {
    #expect(ClaudeProvider.isValidKey("sk-invented-key-0001"))
    for bad in ["", "sk invented", "sk-invented\n", "ключ", String(repeating: "k", count: 513)] {
      #expect(!ClaudeProvider.isValidKey(bad))
    }
  }
}
