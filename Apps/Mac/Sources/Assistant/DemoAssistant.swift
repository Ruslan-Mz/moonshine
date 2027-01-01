import AIAdapter
import AssistantKeychain
import Foundation
import MoonShineCore
import Synchronization

extension AssistantModel {
  /// Demo's invented state (`design/screens/settings-assistant.md` § Demo): consent on, a key
  /// saved, the default model at Low, on Demo's own clock. All of it is in memory and starts again
  /// with the app: no Keychain, no stored setting. Its Read makes no provider (`AssistantReading`).
  static func demo() -> AssistantModel {
    let since = DemoEnvironment.now - 14 * 24 * 3_600
    let settings = AssistantSettings(storage: MemorySettings())
    settings.setConsent(
      AssistantConsent(isOn: true, day: since, model: ClaudeFacts.defaultModel))
    return AssistantModel(
      settings: settings, keys: DemoKeyStore(savedOn: since), now: { DemoEnvironment.now })
  }
}

/// Settings that live as long as the object.
private final class MemorySettings: SettingsStorage {
  private var values: [String: Any] = [:]

  func string(forKey key: String) -> String? { values[key] as? String }
  func data(forKey key: String) -> Data? { values[key] as? Data }
  func object(forKey key: String) -> Any? { values[key] }
  func set(_ value: Any?, forKey key: String) { values[key] = value }
}

/// Demo's key: a date and nothing else. A key pasted in Demo is dropped, never kept.
private final class DemoKeyStore: AssistantKeyStore {
  private let saved: Mutex<Date?>

  init(savedOn date: Date) { saved = Mutex(date) }

  func look() -> KeyLook { saved.withLock { $0.map { .saved($0) } ?? .absent } }
  func read() -> KeyRead { .absent }
  func save(_ key: AssistantKey) -> KeySaveProblem? {
    saved.withLock { $0 = DemoEnvironment.now }
    return nil
  }
  func delete() -> KeychainFailure? {
    saved.withLock { $0 = nil }
    return nil
  }
}
