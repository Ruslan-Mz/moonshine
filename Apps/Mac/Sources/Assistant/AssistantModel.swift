import AIAdapter
import AssistantKeychain
import Foundation
import MoonShineCore
import Observation
import Synchronization

/// Every call to the key's store, one at a time and off the main actor: macOS may hold a call
/// behind its dialog for as long as the owner takes (LT3d plan § 2).
final class KeyQueue: Sendable {
  private let store: any AssistantKeyStore
  private let queue = DispatchQueue(label: "dev.moonshine.assistant-key")

  init(_ store: any AssistantKeyStore) { self.store = store }

  func run<Value: Sendable>(
    _ work: @escaping @Sendable (any AssistantKeyStore) -> Value
  ) async -> Value {
    await withCheckedContinuation { continuation in
      queue.async { [store] in continuation.resume(returning: work(store)) }
    }
  }
}

/// No key and no way to keep one: every model but the app's own, tests' included.
struct NoKeyStore: AssistantKeyStore {
  func look() -> KeyLook { .absent }
  func read() -> KeyRead { .absent }
  func save(_ key: AssistantKey) -> KeySaveProblem? { .notAdded(.other) }
  func delete() -> KeychainFailure? { nil }
}

/// What a Read's request is built from besides the text (LT3d plan § 5). Settings counts from it
/// and LT4b's window sends it, so what the tab says and what goes are one value. The names and the
/// lines left out join with LT3d-2.
struct AssistantInput: Sendable {
  let lines: LinesRead
  let categoryNames: [LifeCategoryKey: String]
  /// aTimeLogger's mapping file is there and does not read: the Read refuses (`LogByTextFlow`).
  let mappingUnreadable: Bool

  /// Stored lines count as read, also when the last import could not read the vault: it keeps
  /// them. Only a workspace with no line, into which no budget note was ever read, is unread
  /// (architect, 2026-12-30, LT3d decisions).
  static func lines(of workspace: Workspace?) -> LinesRead {
    guard let workspace, !workspace.lines.isEmpty || workspace.budgetNoteID != nil else {
      return .unreadable
    }
    return .read(workspace.lines)
  }

  /// How many lines and categories the request would name, from the request itself; nil when it
  /// cannot be built. The text is a stand-in: it is sent whole and counts nothing.
  var goes: (lines: Int, categories: Int)? {
    let built = LogByTextRequest.build(
      text: "a", lines: lines, leftOut: .absent, categoryNames: categoryNames, names: [],
      effort: .low)
    guard case .success(let made) = built else { return nil }
    return (made.sent.lineKeys.count, made.sent.categoryKeys.count)
  }
}

/// How many times the consent went off, so that a Read sees it from off the main actor, also when
/// it is on again by then.
final class ConsentWithdrawals: Sendable {
  private let value = Mutex(0)

  var count: Int { value.withLock { $0 } }
  func add() { value.withLock { $0 += 1 } }
}

/// One Read's consent, model and effort, as they were when it was pressed: the provider is made
/// from these, so a change of the model behind macOS's dialog sends nothing under terms he did
/// not agree to (LT3d plan § 4). Only a consent that went off since then is seen, and stops it.
final class AssistantReading: Sendable {
  let consent: Bool
  let model: String?
  let effort: AIEffort
  private let isDemo: Bool
  private let keys: KeyQueue
  private let withdrawals: ConsentWithdrawals
  private let withdrawalsAtPress: Int
  private let seen = Mutex<KeyLook?>(nil)

  init(
    consent: Bool, model: String?, effort: AIEffort, isDemo: Bool, keys: KeyQueue,
    withdrawals: ConsentWithdrawals
  ) {
    self.consent = consent
    self.model = model
    self.effort = effort
    self.isDemo = isDemo
    self.keys = keys
    self.withdrawals = withdrawals
    withdrawalsAtPress = withdrawals.count
  }

  /// What the Keychain said when the key was read; nil before that.
  var look: KeyLook? { seen.withLock { $0 } }

  /// The Keychain item the key was read from, by its date.
  var item: Date? { look?.savedOn }

  /// `LogByTextFlow`'s factory. The key is touched last, and in Demo never. macOS's dialog may
  /// have waited, so the consent is checked once more after it, the last thing before sending
  /// (owner, 2026-12-31).
  func makeProvider() async -> Result<any AIProvider, AIFailure> {
    guard !isDemo else { return .failure(.notConfigured) }
    guard consent else { return .failure(.noConsent) }
    guard let model, ClaudeProvider.isValidModel(model) else { return .failure(.notConfigured) }
    let read = await keys.run { KeyReading($0) }
    seen.withLock { $0 = read.look }
    guard withdrawals.count == withdrawalsAtPress else { return .failure(.noConsent) }
    switch read.key {
    case .failure(let failure): return .failure(failure)
    case .success(let key):
      switch ClaudeProvider.make(key: key, model: model) {
      case .success(let provider): return .success(provider)
      case .failure(.key): return .failure(.keyUnreadable)
      case .failure(.model): return .failure(.notConfigured)
      }
    }
  }
}

/// The key and the item it came from, read in one turn of the queue, so no save comes between.
struct KeyReading: Sendable, Redacted {
  let look: KeyLook
  let key: Result<String, AIFailure>

  init(_ store: any AssistantKeyStore) {
    look = store.look()
    switch look {
    case .absent: key = .failure(.noKey)
    case .failed: key = .failure(.keyUnreadable)
    case .saved:
      switch store.read() {
      case .absent: key = .failure(.noKey)
      // One made by hand can be no key at all: the row's way out, replacing it, is the same.
      case .found(let found) where ClaudeProvider.isValidKey(found.value):
        key = .success(found.value)
      case .found, .failed: key = .failure(.keyUnreadable)
      }
    }
  }

  var item: Date? { look.savedOn }
}

extension KeyLook {
  fileprivate var savedOn: Date? { if case .saved(let day) = self { day } else { nil } }
}

/// Settings → Assistant's state (`design/screens/settings-assistant.md`): consent, key, model and
/// effort of the one provider, and what a Read made of them. Opening Settings only looks at the
/// key; it is read by `Try Again` and by a Read.
@MainActor @Observable
final class AssistantModel {
  enum KeyState: Hashable {
    case none
    case saved(Date)
    /// The host did not accept it, then.
    case refused(Date)
    case unreadable
    /// The Keychain did not say whether there is one.
    case noAnswer
  }

  /// What the last press on the key's row could not do.
  enum KeyNotice: Hashable {
    case notAKey, notRemoved, notAdded
  }

  enum Fact: Hashable { case keptThere, training }

  /// The first card's first line.
  enum Answer: Hashable {
    enum Need: Hashable { case consent, key, model }
    enum Stop: Hashable {
      case keyUnreadable, keyRefused, modelNotOffered, mapping, lines

      /// The next Read sends nothing. What the host said of the last one does not stop it.
      var stopsARead: Bool { self != .keyRefused && self != .modelNotOffered }
    }

    case toSetUp([Need])
    case stopped([Stop])
    case ready
  }

  private(set) var model: String?
  private(set) var effort: AIEffort
  private(set) var consent: AssistantConsent?
  private(set) var keyNotice: KeyNotice?
  /// A press on the key's row waits for the Keychain: its buttons are off.
  private(set) var isKeyBusy = false
  /// The id typed last is no model id, and the field went back.
  private(set) var modelRefused = false
  /// Nil until the first look has answered: no state flashes before it.
  private var look: KeyLook?
  private var keyTrouble: KeyTrouble?
  private var modelTrouble: ModelTrouble?
  @ObservationIgnored private let settings: AssistantSettings
  @ObservationIgnored private let keys: KeyQueue
  @ObservationIgnored private let withdrawals = ConsentWithdrawals()
  @ObservationIgnored private let now: @MainActor () -> Date
  /// The newest call's number: an older one that ends later changes nothing shown.
  @ObservationIgnored private var latestCall = 0

  /// Neither the storage nor the key store has a default: only `AppModel.production()` names the
  /// real ones, so no test reaches the owner's Keychain (CLAUDE.md rule 5).
  init(
    settings: AssistantSettings, keys: any AssistantKeyStore,
    now: @escaping @MainActor () -> Date = { Date() }
  ) {
    self.settings = settings
    self.keys = KeyQueue(keys)
    self.now = now
    model = settings.model
    effort = settings.effort
    consent = settings.consent
    keyTrouble = settings.keyTrouble
    modelTrouble = settings.modelTrouble
  }

  // MARK: The key

  var key: KeyState? {
    switch look {
    case nil: return nil
    case .absent: return KeyState.none
    case .failed: return .noAnswer
    case .saved(let day):
      guard let keyTrouble, keyTrouble.item == day else { return .saved(day) }
      return keyTrouble.kind == .refused ? .refused(keyTrouble.at) : .unreadable
    }
  }

  /// Opening Settings: the item's attributes only, so macOS asks nothing.
  func lookAtKey() async { await call { ($0.look(), ()) } }

  /// Save, a replacement too: a text that cannot be a key deletes nothing.
  func saveKey(_ pasted: String) async {
    guard !isKeyBusy else { return }
    let value = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
    guard ClaudeProvider.isValidKey(value) else {
      keyNotice = .notAKey
      return
    }
    let problem = await pressed { store in
      let problem = store.save(AssistantKey(value))
      return (store.look(), problem)
    }
    switch problem {
    case nil: setKeyTrouble(nil)
    case .notRemoved: keyNotice = .notRemoved
    case .empty, .notAdded:
      setKeyTrouble(nil)
      keyNotice = .notAdded
    }
  }

  func removeKey() async {
    guard !isKeyBusy else { return }
    let failure = await pressed { store in
      let failure = store.delete()
      return (store.look(), failure)
    }
    if failure == nil { setKeyTrouble(nil) } else { keyNotice = .notRemoved }
  }

  /// Reads the key, and macOS may ask. One that reads is no proof that the host accepts it, so
  /// only "can't be read" is cleared.
  func tryKeyAgain() async {
    guard !isKeyBusy else { return }
    let read = await pressed { store in
      let read = KeyReading(store)
      return (read.look, read)
    }
    guard let item = read.item else { return }
    switch read.key {
    case .success: if keyTrouble?.kind == .unreadable { setKeyTrouble(nil) }
    case .failure(.keyUnreadable):
      if !isRefused(item) { setKeyTrouble(KeyTrouble(kind: .unreadable, at: now(), item: item)) }
    // Gone between the look and the read.
    case .failure: await lookAtKey()
    }
  }

  func clearKeyNotice() { keyNotice = nil }

  private func pressed<Value: Sendable>(
    _ work: @escaping @Sendable (any AssistantKeyStore) -> (KeyLook, Value)
  ) async -> Value {
    keyNotice = nil
    isKeyBusy = true
    defer { isKeyBusy = false }
    return await call(work)
  }

  private func call<Value: Sendable>(
    _ work: @escaping @Sendable (any AssistantKeyStore) -> (KeyLook, Value)
  ) async -> Value {
    latestCall += 1
    let mine = latestCall
    let (look, value) = await keys.run(work)
    if mine == latestCall { self.look = look }
    return value
  }

  private func setKeyTrouble(_ value: KeyTrouble?) {
    keyTrouble = value
    settings.setKeyTrouble(value)
  }

  private func setModelTrouble(_ value: ModelTrouble?) {
    modelTrouble = value
    settings.setModelTrouble(value)
  }

  // MARK: Consent

  /// Only for the model in use, and only what the facts say now.
  var isConsentOn: Bool { model.map { consent?.holds(for: $0) == true } ?? false }

  /// The switch. Nothing is agreed to without a model.
  func setConsent(_ isOn: Bool) {
    guard let model, isOn != isConsentOn else { return }
    store(AssistantConsent(isOn: isOn, day: now(), model: model))
  }

  private func store(_ new: AssistantConsent) {
    if !new.isOn { withdrawals.add() }
    consent = new
    settings.setConsent(new)
  }

  /// The day he agreed, when what the fact says has changed since: a newer build turned it off.
  func changedSince(_ fact: Fact) -> Date? {
    guard let consent, let model, consent.isOn, consent.covers(model) else { return nil }
    let same =
      switch fact {
      case .keptThere: consent.keptThere == ClaudeFacts.keptThereVersion
      case .training: consent.training == ClaudeFacts.trainingVersion
      }
    return same ? nil : consent.day
  }

  // MARK: Model and effort

  /// The terms of the model in use; an id nobody checked, and no id at all, have no known ones.
  var terms: AssistantProvider.Terms { model.map(ClaudeFacts.terms) ?? .unknown }

  /// The model's trouble, while its model is the one in use.
  var modelNotOffered: Bool { modelTrouble != nil && modelTrouble?.model == model }

  /// Return, and leaving the field; gives back what the field then shows. An unchanged id changes
  /// nothing. A model whose terms the consent was not given for writes it off, in both directions,
  /// so only a press turns it on again (owner, 2026-12-30). So does a move away from such a model,
  /// or from none: the switch showed off, and a pick in the menu is no press of it.
  func commitModel(_ typed: String) -> String {
    let id = typed.trimmingCharacters(in: .whitespacesAndNewlines)
    guard id != (model ?? "") else { return id }
    guard ClaudeProvider.isValidModel(id) else {
      modelRefused = true
      return model ?? ""
    }
    modelRefused = false
    let covered = model.map { consent?.covers($0) == true } ?? false
    settings.setModel(id)
    model = id
    setModelTrouble(nil)
    if var off = consent, off.isOn, !covered || !off.covers(id) {
      off.isOn = false
      off.day = now()
      store(off)
    }
    return id
  }

  func clearModelRefusal() { modelRefused = false }

  func setEffort(_ value: AIEffort) {
    effort = value
    settings.setEffort(value)
  }

  // MARK: A Read

  /// Taken at the press; see `AssistantReading`.
  func reading(isDemo: Bool) -> AssistantReading {
    AssistantReading(
      consent: isConsentOn, model: model, effort: effort, isDemo: isDemo, keys: keys,
      withdrawals: withdrawals)
  }

  /// What a Read came to, nil when it was answered (LT4b). An answer about a key or a model no
  /// longer in use changes nothing. When the Read saw another item than the tab shows, or none,
  /// the tab looks again.
  func record(_ failure: AIFailure?, of reading: AssistantReading) async {
    switch failure {
    case nil:
      if let item = reading.item, keyTrouble?.item == item { setKeyTrouble(nil) }
      if modelTrouble?.model == reading.model { setModelTrouble(nil) }
    case .unauthorized: setKeyTrouble(.refused, reading.item)
    case .keyUnreadable: setKeyTrouble(.unreadable, reading.item)
    case .modelNotFound:
      if let id = reading.model, id == model { setModelTrouble(ModelTrouble(model: id, at: now())) }
    default: break
    }
    if let seen = reading.look, seen != look { await lookAtKey() }
  }

  private func setKeyTrouble(_ kind: KeyTrouble.Kind, _ item: Date?) {
    guard let item, keyTrouble.map({ $0.item <= item }) ?? true else { return }
    if kind == .unreadable, isRefused(item) { return }
    setKeyTrouble(KeyTrouble(kind: kind, at: now(), item: item))
  }

  /// The host did not accept the key of this item. "Can't be read" never takes that place: it
  /// would go with the next `Try Again`, and the refusal with it.
  private func isRefused(_ item: Date) -> Bool {
    keyTrouble?.kind == .refused && keyTrouble?.item == item
  }

  // MARK: What the tab says

  /// The tab's rows with a `●`: its title counts them. Not set up yet is no `●`.
  var rowsNeedingALook: [SettingsRow] {
    var rows: [SettingsRow] = []
    switch key {
    case .refused, .unreadable, .noAnswer: rows.append(.assistantKey)
    case nil, .some(.none), .saved: break
    }
    if modelNotOffered { rows.append(.assistantModel) }
    return rows
  }

  /// The Read's own conditions, and what the host said of the last one, in the order the owner meets them; nil until the key was looked at.
  func answer(_ input: AssistantInput) -> Answer? {
    guard let key else { return nil }
    var needs: [Answer.Need] = []
    if !isConsentOn { needs.append(.consent) }
    if key == KeyState.none { needs.append(.key) }
    if model == nil { needs.append(.model) }
    guard needs.isEmpty else { return .toSetUp(needs) }
    var stops: [Answer.Stop] = []
    switch key {
    case .unreadable, .noAnswer: stops.append(.keyUnreadable)
    case .refused: stops.append(.keyRefused)
    case KeyState.none, .saved: break
    }
    if modelNotOffered { stops.append(.modelNotOffered) }
    if input.mappingUnreadable { stops.append(.mapping) }
    if case .unreadable = input.lines { stops.append(.lines) }
    return stops.isEmpty ? .ready : .stopped(stops)
  }
}
