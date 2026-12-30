import Foundation
import MoonShineCore

/// What Settings → Assistant says about the provider, from its own pages (LT3d; the pages read on
/// 2026-12-30). The sentences are the app's; whoever changes what one says raises its version
/// here, and every consent given to the old one is off.
public enum ClaudeFacts {
  /// What the owner agrees to with a model id: the standard terms, or an id nobody checked.
  public enum Terms: String, Codable, Hashable, Sendable {
    case standard, unknown
  }

  /// A closed list: the only web addresses the app opens (ADR-0015, amendment of 2026-12-30).
  public enum Page: String, CaseIterable, Hashable, Sendable {
    /// "Kept there": 30 days; up to 2 years when flagged, the safety scores up to 7; the law.
    case retention
    /// "Training": not by default, for the commercial products.
    case training
    /// How to make a key, with their link to the console.
    case makeKey

    public var url: URL {
      switch self {
      case .retention:
        URL(
          string:
            "https://privacy.claude.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data"
        )!
      case .training:
        URL(
          string:
            "https://privacy.claude.com/en/articles/7996868-is-my-data-used-for-model-training")!
      case .makeKey: URL(string: "https://platform.claude.com/docs/en/get-api-key")!
      }
    }
  }

  public static let name = "Claude"
  /// The Keychain item's account.
  public static let account = "claude"
  /// The endpoint's host, a test holds the two together.
  public static let host = "api.anthropic.com"

  /// The ids Settings offers, the default first: those LT3c measured, without `claude-opus-5-6`.
  /// Since 2026-12-21 that one is a Covered Model, kept for at least 30 days and reviewed
  /// automatically (https://support.claude.com/en/articles/15425695), and it passed no more cases
  /// than `claude-opus-5-5` (owner, 2026-12-30).
  public static let models = [defaultModel, "claude-opus-5-5", "claude-haiku-5-5"]
  public static let defaultModel = "claude-sonnet-5-6"

  public static let keptThereVersion = 1
  public static let trainingVersion = 1
  /// The day the two pages were read; a new day alone changes no version.
  public static let pagesRead = DateComponents(year: 2026, month: 12, day: 30)

  /// Any id that is not offered is unknown: its terms were not checked.
  public static func terms(of model: String) -> Terms {
    models.contains(model) ? .standard : .unknown
  }
}
