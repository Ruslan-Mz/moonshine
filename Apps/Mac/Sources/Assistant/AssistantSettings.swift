import AIAdapter
import Foundation
import MoonShineCore

/// The provider as the views say it, so that no view reads an adapter (ADR-0001).
enum AssistantProvider {
  typealias Terms = ClaudeFacts.Terms
  typealias Page = ClaudeFacts.Page

  static let name = ClaudeFacts.name
  static let host = ClaudeFacts.host
  static let models = ClaudeFacts.models
  static let pagesRead = ClaudeFacts.pagesRead
}

/// The owner's consent for one host: on or off since a day, and what it was given to (LT3d;
/// `design/screens/settings-assistant.md` § What the tab needs, 2). There is one record.
struct AssistantConsent: Codable, Hashable, Sendable {
  var isOn: Bool
  var day: Date
  let host: String
  let terms: ClaudeFacts.Terms
  /// The id itself when its terms are unknown, so another typed id needs its own yes.
  let model: String?
  let keptThere: Int
  let training: Int

  /// As the facts stand in this build, for `model`.
  init(isOn: Bool, day: Date, model: String) {
    self.isOn = isOn
    self.day = day
    host = ClaudeFacts.host
    terms = ClaudeFacts.terms(of: model)
    self.model = terms == .unknown ? model : nil
    keptThere = ClaudeFacts.keptThereVersion
    training = ClaudeFacts.trainingVersion
  }

  /// Given for this host and for the terms `model` has, whatever their version.
  func covers(_ model: String) -> Bool {
    host == ClaudeFacts.host && terms == ClaudeFacts.terms(of: model)
      && (terms == .standard || self.model == model)
  }

  /// "Kept there" still says what he agreed to.
  var isKeptThereCurrent: Bool { keptThere == ClaudeFacts.keptThereVersion }

  /// On, for this model, and for what the facts say now.
  func holds(for model: String) -> Bool {
    isOn && covers(model) && isKeptThereCurrent && training == ClaudeFacts.trainingVersion
  }
}

/// The last thing that was wrong with the key. It speaks of one item only: the one last written
/// at `item`, so a late answer about the old key says nothing of the new one.
struct KeyTrouble: Codable, Hashable, Sendable {
  enum Kind: String, Codable, Sendable {
    /// The host did not accept it.
    case refused
    case unreadable
  }

  let kind: Kind
  let at: Date
  let item: Date
}

/// The host did not offer this model; kept apart from the key's trouble, so neither erases the
/// other.
struct ModelTrouble: Codable, Hashable, Sendable {
  let model: String
  let at: Date
}

/// What Settings → Assistant stores (LT3d plan § 4), each value checked on read. Never the key,
/// which is in the Keychain only. Without a storage nothing is read or written: a test host's
/// defaults domain is the owner's app's (CLAUDE.md rule 5).
struct AssistantSettings {
  private let storage: (any SettingsStorage)?

  /// No default, so no caller reaches the app's defaults by leaving it out.
  init(storage: (any SettingsStorage)?) { self.storage = storage }

  private enum Key {
    static let model = "assistantModel.logByText"
    static let effort = "assistantEffort.logByText"
    static let consent = "assistantConsent"
    static let keyTrouble = "assistantKeyTrouble"
    static let modelTrouble = "assistantModelTrouble"
    static let leftOut = "assistantLinesLeftOut"
    static let names = "assistantActivityNames"
  }

  /// More lines than any budget note holds, and longer keys.
  static let (maxLeftOut, maxLineKey) = (1_000, 200)

  /// The keys of the lines left out. Nothing stored is none; anything stored that is no list of
  /// such keys, each once, is not "none": it does not read, and nothing is sent.
  var leftOut: LeftOutRead {
    guard let stored = storage?.object(forKey: Key.leftOut) else { return .absent }
    guard let keys = stored as? [String], keys.count <= Self.maxLeftOut,
      Set(keys).count == keys.count,
      keys.allSatisfy({ (1...Self.maxLineKey).contains($0.count) })
    else { return .unreadable }
    return .read(Set(keys.map { LineKey($0) }))
  }

  func setLeftOut(_ keys: Set<LineKey>) {
    storage?.set(keys.map(\.rawValue).sorted(), forKey: Key.leftOut)
  }

  /// Off unless stored as on: his activity names go only on his press.
  var sendsNames: Bool { storage?.object(forKey: Key.names) as? Bool ?? false }

  func setSendsNames(_ isOn: Bool) { storage?.set(isOn, forKey: Key.names) }

  /// The default while nothing is stored. Anything stored that is no model id, of any type, is no
  /// model: never the default, which would send to a model he did not choose. Read as stored, since
  /// `string(forKey:)` turns a number into text.
  var model: String? {
    guard let stored = storage?.object(forKey: Key.model) else { return ClaudeFacts.defaultModel }
    return (stored as? String).flatMap { ClaudeProvider.isValidModel($0) ? $0 : nil }
  }

  func setModel(_ value: String) { storage?.set(value, forKey: Key.model) }

  /// `low`, which LT3c measured, while nothing or nothing known is stored.
  var effort: AIEffort { storage?.string(forKey: Key.effort).flatMap(AIEffort.init) ?? .low }

  func setEffort(_ value: AIEffort) { storage?.set(value.rawValue, forKey: Key.effort) }

  /// Nil when never given, and when what is stored does not read: both are off.
  var consent: AssistantConsent? { decoded(Key.consent) }

  func setConsent(_ value: AssistantConsent) { store(value, Key.consent) }

  var keyTrouble: KeyTrouble? { decoded(Key.keyTrouble) }

  func setKeyTrouble(_ value: KeyTrouble?) { store(value, Key.keyTrouble) }

  var modelTrouble: ModelTrouble? { decoded(Key.modelTrouble) }

  func setModelTrouble(_ value: ModelTrouble?) { store(value, Key.modelTrouble) }

  private func decoded<Value: Decodable>(_ key: String) -> Value? {
    storage?.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
  }

  /// Nil removes the value.
  private func store<Value: Encodable>(_ value: Value?, _ key: String) {
    storage?.set(value.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
  }
}
