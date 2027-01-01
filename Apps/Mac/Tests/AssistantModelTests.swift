import AssistantKeychain
import Foundation
import MoonShineCore
import MoonShineFixtures
import Synchronization
import Testing

@testable import AIAdapter
@testable import MoonShineMac

/// Settings → Assistant's state (LT3d-1): consent, key, model, the snapshot a Read takes and what
/// the tab counts. No test reaches the Keychain, the app's defaults or the network; every key and
/// model id typed here is invented.
@MainActor struct AssistantModelTests {
  nonisolated static let typed = "invented-model-1"
  nonisolated static let key = "sk-invented-key-0001"
  nonisolated static let noon = Date(timeIntervalSinceReferenceDate: 820_000_000)
  static let english = Locale(identifier: "en_GB")

  /// A key store in memory that records its calls; each save makes an item a minute newer.
  final class FakeKeys: AssistantKeyStore {
    struct State {
      var item: (date: Date, read: KeyRead)?
      var calls: [String] = []
      var lookFails = false
      var saveProblem: KeySaveProblem?
      var deleteFails = false
      /// Another program removes the item before it is read.
      var vanishes = false
      var saves = 0
      var onMain = false
    }

    let state = Mutex(State())
    /// Held by a test to keep a read waiting, as macOS's dialog does.
    let readGate = Mutex<DispatchSemaphore?>(nil)

    init(_ read: KeyRead? = nil) {
      state.withLock { $0.item = read.map { (AssistantModelTests.noon, $0) } }
    }

    var calls: [String] { state.withLock { $0.calls } }

    private func log(_ name: String) {
      let isMain = Thread.isMainThread
      state.withLock {
        $0.calls.append(name)
        $0.onMain = $0.onMain || isMain
      }
    }

    func look() -> KeyLook {
      log("look")
      return state.withLock { state in
        if state.lookFails { return .failed(.denied) }
        return state.item.map { .saved($0.date) } ?? .absent
      }
    }

    func read() -> KeyRead {
      log("read")
      readGate.withLock { $0 }?.wait()
      return state.withLock { state in
        if state.vanishes { state.item = nil }
        return state.item?.read ?? .absent
      }
    }

    func save(_ key: AssistantKey) -> KeySaveProblem? {
      log("save")
      return state.withLock { state in
        switch state.saveProblem {
        case nil:
          state.saves += 1
          state.item = (
            AssistantModelTests.noon + Double(state.saves) * 60, .found(key)
          )
        case .notAdded, .empty: state.item = nil
        case .notRemoved: break
        }
        return state.saveProblem
      }
    }

    func delete() -> KeychainFailure? {
      log("delete")
      return state.withLock { state in
        if state.deleteFails { return .denied }
        state.item = nil
        return nil
      }
    }
  }

  static func model(
    _ keys: FakeKeys = FakeKeys(), _ storage: RecordingStorage = RecordingStorage(),
    now: Date = noon + 3600
  ) -> AssistantModel {
    AssistantModel(settings: AssistantSettings(storage: storage), keys: keys, now: { now })
  }

  static func input(
    lines: LinesRead = .read([]), mappingUnreadable: Bool = false,
    leftOut: LeftOutRead = .absent, names: NamesThatGo? = nil
  ) -> AssistantInput {
    AssistantInput(
      lines: lines, categoryNames: [:], mappingUnreadable: mappingUnreadable, leftOut: leftOut,
      names: names)
  }

  static func stored(_ consent: AssistantConsent, in storage: RecordingStorage) {
    AssistantSettings(storage: storage).setConsent(consent)
  }

  // MARK: Consent

  @Test func aFreshInstallHasNoConsentAndTheDefaultModelAtLow() {
    let model = Self.model()
    #expect(!model.isConsentOn)
    #expect(model.consent == nil)
    #expect(model.model == "claude-sonnet-5-6")
    #expect(model.effort == .low)
  }

  @Test func theSwitchIsStoredWithItsDayAndReadBack() {
    let storage = RecordingStorage()
    let model = Self.model(storage)
    model.setConsent(true)
    #expect(model.isConsentOn)
    let again = Self.model(storage)
    #expect(again.isConsentOn)
    #expect(again.consent?.day == Self.noon + 3600)
    again.setConsent(false)
    #expect(!Self.model(storage).isConsentOn)
    #expect(Self.model(storage).consent?.isOn == false)
  }

  private static func model(_ storage: RecordingStorage) -> AssistantModel {
    model(FakeKeys(), storage)
  }

  /// A record that does not read, or of another type, is off.
  @Test func aDamagedRecordIsOff() {
    for value: Any in [Data("{}".utf8), Data([0xFF]), "on", true] {
      let storage = RecordingStorage()
      storage.set(value, forKey: "assistantConsent")
      #expect(!Self.model(storage).isConsentOn, "\(value)")
    }
  }

  /// Each part of the stored record, changed alone, turns a given consent off.
  @Test(arguments: ["host", "terms", "keptThere", "training"])
  func aRecordForAnythingElseIsOff(field: String) throws {
    let storage = RecordingStorage()
    Self.model(storage).setConsent(true)
    let data = try #require(storage.data(forKey: "assistantConsent"))
    var object = try #require(
      try JSONSerialization.jsonObject(with: data) as? [String: Any])
    switch field {
    case "host": object[field] = "invented.example"
    case "terms": object[field] = "unknown"
    default: object[field] = 0
    }
    storage.set(try JSONSerialization.data(withJSONObject: object), forKey: "assistantConsent")
    let model = Self.model(storage)
    #expect(model.consent != nil)
    #expect(!model.isConsentOn)
    // A fact that changed since is marked, alone, with the day he agreed; one press agrees again.
    let day = Self.noon + 3600
    #expect(model.changedSince(.keptThere) == (field == "keptThere" ? day : nil))
    #expect(model.changedSince(.training) == (field == "training" ? day : nil))
    model.setConsent(true)
    #expect(Self.model(storage).isConsentOn)
    #expect(model.changedSince(.keptThere) == nil && model.changedSince(.training) == nil)
  }

  /// Between the offered models the terms are the same, so the consent stays.
  @Test func anotherOfferedModelKeepsTheConsent() {
    let model = Self.model()
    model.setConsent(true)
    for id in ClaudeFacts.models.reversed() {
      #expect(model.commitModel(id) == id)
      #expect(model.isConsentOn, "\(id)")
    }
  }

  /// Other terms write it off, in both directions and between two typed ids, and going back does
  /// not turn it on: only a press does (owner, 2026-12-30).
  @Test(arguments: [
    ("claude-sonnet-5-6", typed), (typed, "claude-sonnet-5-6"), (typed, "invented-model-2"),
    ("claude-opus-5-5", "claude-opus-5-6"),
  ])
  func aModelWithOtherTermsTurnsTheConsentOff(from: String, to: String) {
    let storage = RecordingStorage()
    let model = Self.model(storage)
    _ = model.commitModel(from)
    model.setConsent(true)
    #expect(model.isConsentOn)
    _ = model.commitModel(to)
    #expect(!model.isConsentOn)
    _ = model.commitModel(from)
    #expect(!model.isConsentOn)
    #expect(!Self.model(storage).isConsentOn)
    model.setConsent(true)
    #expect(model.isConsentOn)
  }

  /// The switch shows off because the model in use is not the one agreed to (a later build stopped
  /// offering it) or does not read: picking an offered model is no press of it (PR #138 round 1).
  @Test(arguments: [typed, "Not An Id"])
  func aPickDoesNotTurnOnWhatShowedOff(stored: String) {
    let storage = RecordingStorage()
    Self.stored(
      AssistantConsent(isOn: true, day: Self.noon, model: ClaudeFacts.defaultModel), in: storage)
    storage.set(stored, forKey: "assistantModel.logByText")
    let model = Self.model(storage)
    #expect(!model.isConsentOn)
    _ = model.commitModel("claude-opus-5-5")
    #expect(!model.isConsentOn)
    #expect(!Self.model(storage).isConsentOn)
    model.setConsent(true)
    #expect(model.isConsentOn)
  }

  // MARK: The stored settings

  /// Nothing stored is the default; anything stored that is no model id is no model, whatever its
  /// type, and never the default.
  @Test func aStoredModelThatDoesNotReadIsNotConfigured() async {
    for value: Any in [
      "", "Model Upper", String(repeating: "m", count: 65), 5, Data("claude-sonnet-5-6".utf8),
    ] {
      let storage = RecordingStorage()
      storage.set(value, forKey: "assistantModel.logByText")
      let model = Self.model(storage)
      #expect(model.model == nil, "\(value)")
      model.setConsent(true)
      #expect(!model.isConsentOn)
      let made = await model.reading(isDemo: false).makeProvider()
      #expect(Self.failure(made) == .noConsent)
    }
  }

  @Test func anEffortNobodyKnowsIsLow() {
    for value: Any in ["max", "", 3, Data()] {
      let storage = RecordingStorage()
      storage.set(value, forKey: "assistantEffort.logByText")
      #expect(Self.model(storage).effort == .low, "\(value)")
    }
    let storage = RecordingStorage()
    Self.model(storage).setEffort(.high)
    #expect(Self.model(storage).effort == .high)
  }

  @Test func aTypedModelIsTrimmedAndABadOneGoesBack() {
    let storage = RecordingStorage()
    let model = Self.model(storage)
    #expect(model.commitModel(" \(Self.typed)\n") == Self.typed)
    #expect(Self.model(storage).model == Self.typed)
    #expect(model.commitModel("Not An Id") == Self.typed)
    #expect(model.modelRefused)
    #expect(model.model == Self.typed)
    // The field went back; leaving it commits the same id, and the reason stays.
    #expect(model.commitModel(Self.typed) == Self.typed)
    #expect(model.modelRefused)
    #expect(model.commitModel("claude-haiku-5-5") == "claude-haiku-5-5")
    #expect(!model.modelRefused)
  }

  /// Without a storage nothing is read or kept, as in a test host.
  @Test func withoutAStorageNothingIsKept() {
    let settings = AssistantSettings(storage: nil)
    settings.setModel(Self.typed)
    settings.setConsent(AssistantConsent(isOn: true, day: Self.noon, model: Self.typed))
    #expect(settings.model == ClaudeFacts.defaultModel)
    #expect(settings.consent == nil)
  }

  // MARK: The key

  @Test func openingLooksOnceAndNeverReads() async {
    let keys = FakeKeys(.found(AssistantKey(Self.key)))
    let model = Self.model(keys)
    #expect(model.key == nil)
    #expect(model.answer(Self.input()) == nil)
    await model.lookAtKey()
    #expect(model.key == .saved(Self.noon))
    #expect(keys.calls == ["look"])
    #expect(!keys.state.withLock { $0.onMain })
  }

  @Test func theKeysStates() async {
    let none = Self.model(FakeKeys())
    await none.lookAtKey()
    #expect(none.key == AssistantModel.KeyState.none)
    #expect(none.rowsNeedingALook(lines: .read([])).isEmpty)
    let silent = FakeKeys(.found(AssistantKey(Self.key)))
    silent.state.withLock { $0.lookFails = true }
    let model = Self.model(silent)
    await model.lookAtKey()
    #expect(model.key == .noAnswer)
    #expect(model.rowsNeedingALook(lines: .read([])) == [.assistantKey])
    silent.state.withLock { $0.lookFails = false }
    await model.tryKeyAgain()
    #expect(model.key == .saved(Self.noon))
  }

  /// After Save the key's text is nowhere but in the Keychain.
  @Test func aSavedKeyIsTrimmedAndStoredNowhereElse() async {
    let (keys, storage) = (FakeKeys(), RecordingStorage())
    let model = Self.model(keys, storage)
    model.setConsent(true)
    await model.saveKey("  \(Self.key)\n")
    #expect(model.key == .saved(Self.noon + 60))
    #expect(model.keyNotice == nil)
    #expect(!model.isKeyBusy)
    #expect(keys.calls == ["save", "look"])
    #expect(keys.state.withLock { $0.item?.read } == .found(AssistantKey(Self.key)))
    await model.record(.unauthorized, of: Self.used(model))
    #expect(!storage.printed.contains("invented-key"))
    var dumped = ""
    dump(KeyReading(keys), to: &dumped)
    #expect(!dumped.contains("invented-key"))
  }

  /// A paste that cannot be a key touches nothing, so the old key stays.
  @Test(arguments: ["", "   ", "sk invented", "ключ", String(repeating: "k", count: 513)])
  func aPasteThatIsNoKeyDeletesNothing(paste: String) async {
    let keys = FakeKeys(.found(AssistantKey(Self.key)))
    let model = Self.model(keys)
    await model.saveKey(paste)
    #expect(model.keyNotice == .notAKey)
    #expect(keys.calls.isEmpty)
  }

  @Test func whatTheKeychainRefusedIsSaid() async {
    let keys = FakeKeys(.found(AssistantKey(Self.key)))
    let model = Self.model(keys)
    keys.state.withLock { $0.saveProblem = .notRemoved(.denied) }
    await model.saveKey(Self.key)
    #expect(model.keyNotice == .notRemoved)
    #expect(model.key == .saved(Self.noon))
    keys.state.withLock { $0.deleteFails = true }
    await model.removeKey()
    #expect(model.keyNotice == .notRemoved)
    #expect(model.key == .saved(Self.noon))
    keys.state.withLock { $0.saveProblem = .notAdded(.other) }
    await model.saveKey(Self.key)
    #expect(model.keyNotice == .notAdded)
    #expect(model.key == AssistantModel.KeyState.none)
    model.clearKeyNotice()
    #expect(model.keyNotice == nil)
  }

  @Test func removeTakesTheItemAndItsTrouble() async {
    let (keys, storage) = (FakeKeys(.failed(.denied)), RecordingStorage())
    let model = Self.model(keys, storage)
    await model.tryKeyAgain()
    #expect(model.key == .unreadable)
    #expect(Self.model(keys, storage).key == nil)
    await model.removeKey()
    #expect(model.key == AssistantModel.KeyState.none)
    #expect(AssistantSettings(storage: storage).keyTrouble == nil)
  }

  /// Denied, no text, or a text that is no key (made by hand): one row, whose ways out are right
  /// for each.
  @Test func aKeyThatDoesNotReadCannotBeRead() async {
    for read in [KeyRead.failed(.denied), .failed(.notText), .found(AssistantKey("not a key"))] {
      let (keys, storage) = (FakeKeys(read), RecordingStorage())
      let model = Self.model(keys, storage)
      await model.tryKeyAgain()
      #expect(model.key == .unreadable)
      #expect(model.rowsNeedingALook(lines: .read([])) == [.assistantKey])
      // Kept over a relaunch, for the same item.
      let again = Self.model(keys, storage)
      await again.lookAtKey()
      #expect(again.key == .unreadable)
      keys.state.withLock { $0.item?.read = .found(AssistantKey(Self.key)) }
      await again.tryKeyAgain()
      #expect(again.key == .saved(Self.noon))
    }
  }

  /// A call that waits for macOS's dialog leaves the main actor free, turns the row's buttons off,
  /// and the next call waits its turn.
  @Test func aWaitingCallHoldsNothingAndTheNextWaits() async {
    let keys = FakeKeys(.found(AssistantKey(Self.key)))
    let gate = DispatchSemaphore(value: 0)
    keys.readGate.withLock { $0 = gate }
    let model = Self.model(keys)
    let trying = Task { await model.tryKeyAgain() }
    for _ in 0..<1_000 where !keys.calls.contains("read") {
      try? await Task.sleep(for: .milliseconds(5))
    }
    #expect(model.isKeyBusy)
    // A press while it waits does nothing; a look is queued behind it.
    await model.saveKey(Self.key)
    await model.removeKey()
    let looking = Task { await model.lookAtKey() }
    // Long enough for the look to reach the queue, and to run if the queue let it.
    for _ in 0..<20 { try? await Task.sleep(for: .milliseconds(5)) }
    #expect(keys.calls == ["look", "read"])
    gate.signal()
    await trying.value
    await looking.value
    #expect(keys.calls == ["look", "read", "look"])
    #expect(!model.isKeyBusy)
    #expect(!keys.state.withLock { $0.onMain })
  }

  /// Gone between the look and the read of `Try Again`: the row goes back to the field.
  @Test func aKeyThatDisappearsWhileItIsReadIsNone() async {
    let keys = FakeKeys(.found(AssistantKey(Self.key)))
    keys.state.withLock { $0.vanishes = true }
    let model = Self.model(keys)
    await model.tryKeyAgain()
    #expect(model.key == AssistantModel.KeyState.none)
    #expect(keys.calls == ["look", "read", "look"])
  }

  // MARK: A Read's snapshot

  static func failure(_ result: Result<any AIProvider, AIFailure>) -> AIFailure? {
    if case .failure(let failure) = result { failure } else { nil }
  }

  /// A reading that has made its provider.
  static func used(_ model: AssistantModel) async -> AssistantReading {
    let reading = model.reading(isDemo: false)
    _ = await reading.makeProvider()
    return reading
  }

  /// The provider has this reading's model, not the default, and the key that is stored.
  @Test func aReadingMakesTheProviderOfItsModel() async throws {
    let model = Self.model(FakeKeys(.found(AssistantKey(Self.key))))
    _ = model.commitModel("claude-haiku-5-5")
    model.setConsent(true)
    model.setEffort(.medium)
    let reading = model.reading(isDemo: false)
    #expect(reading.consent)
    #expect(reading.effort == .medium)
    #expect(reading.model == "claude-haiku-5-5")
    let provider = try #require(try await reading.makeProvider().get() as? ClaudeProvider)
    #expect(provider.model == "claude-haiku-5-5")
    #expect(provider.key == Self.key)
    #expect(reading.item == Self.noon)
  }

  /// What is missing is said before the Keychain is touched, and the key last.
  @Test func aReadingTouchesTheKeyLast() async {
    let keys = FakeKeys(.found(AssistantKey(Self.key)))
    let model = Self.model(keys)
    #expect(Self.failure(await model.reading(isDemo: false).makeProvider()) == .noConsent)
    model.setConsent(true)
    #expect(Self.failure(await model.reading(isDemo: true).makeProvider()) == .notConfigured)
    #expect(keys.calls.isEmpty)
    let none = Self.model(FakeKeys())
    none.setConsent(true)
    #expect(Self.failure(await none.reading(isDemo: false).makeProvider()) == .noKey)
    for read in [KeyRead.failed(.denied), .found(AssistantKey("not a key"))] {
      let model = Self.model(FakeKeys(read))
      model.setConsent(true)
      #expect(Self.failure(await model.reading(isDemo: false).makeProvider()) == .keyUnreadable)
    }
  }

  /// The model changed behind macOS's dialog to another of the same terms: the Read that was
  /// pressed goes to the model he had chosen then (critic finding 3).
  @Test func aChangeAfterThePressDoesNotReachThatReading() async {
    let model = Self.model(FakeKeys(.found(AssistantKey(Self.key))))
    model.setConsent(true)
    let pressed = model.reading(isDemo: false)
    _ = model.commitModel("claude-haiku-5-5")
    #expect(pressed.model == "claude-sonnet-5-6")
    #expect(
      (try? await pressed.makeProvider().get() as? ClaudeProvider)?.model == "claude-sonnet-5-6")
    let next = model.reading(isDemo: false)
    #expect(next.consent)
    #expect(next.model == "claude-haiku-5-5")
  }

  enum Withdrawal: CaseIterable { case off, offAndOn, otherTerms }

  /// The consent went off while macOS's dialog waited: that Read sends nothing, also when it is on
  /// again by then; the next press goes by the consent of its own time (owner, 2026-12-31).
  @Test(arguments: Withdrawal.allCases)
  func aConsentWithdrawnWhileTheKeyWaitsStopsThatReading(_ withdrawal: Withdrawal) async {
    let keys = FakeKeys(.found(AssistantKey(Self.key)))
    let gate = DispatchSemaphore(value: 0)
    keys.readGate.withLock { $0 = gate }
    let model = Self.model(keys)
    model.setConsent(true)
    let pressed = model.reading(isDemo: false)
    let making = Task { await pressed.makeProvider() }
    for _ in 0..<1_000 where !keys.calls.contains("read") {
      try? await Task.sleep(for: .milliseconds(5))
    }
    #expect(keys.calls == ["look", "read"])
    switch withdrawal {
    case .off: model.setConsent(false)
    case .offAndOn:
      model.setConsent(false)
      model.setConsent(true)
    case .otherTerms: _ = model.commitModel(Self.typed)
    }
    gate.signal()
    #expect(Self.failure(await making.value) == .noConsent)
    keys.readGate.withLock { $0 = nil }
    let next = await model.reading(isDemo: false).makeProvider()
    #expect(Self.failure(next) == (withdrawal == .offAndOn ? nil : .noConsent))
  }

  // MARK: The last troubles

  static func ready(_ storage: RecordingStorage = RecordingStorage()) async -> (
    AssistantModel, FakeKeys
  ) {
    let keys = FakeKeys(.found(AssistantKey(Self.key)))
    let model = Self.model(keys, storage)
    model.setConsent(true)
    await model.lookAtKey()
    return (model, keys)
  }

  @Test func aRefusedKeyIsSaidWithItsTimeUntilItIsReplacedOrAccepted() async {
    let storage = RecordingStorage()
    let (model, keys) = await Self.ready(storage)
    let reading = await Self.used(model)
    await model.record(.unauthorized, of: reading)
    #expect(model.key == .refused(Self.noon + 3600))
    #expect(model.answer(Self.input()) == .stopped([.keyRefused]))
    // Kept over a relaunch.
    let again = Self.model(keys, storage)
    await again.lookAtKey()
    #expect(again.key == .refused(Self.noon + 3600))
    await model.record(nil, of: reading)
    #expect(model.key == .saved(Self.noon))
    await model.record(.unauthorized, of: reading)
    await model.saveKey(Self.key)
    #expect(model.key == .saved(Self.noon + 60))
  }

  /// A key that reads is no key the host accepts: `Try Again` does not clear a refusal.
  @Test func readingARefusedKeyDoesNotClearTheRefusal() async {
    let (model, _) = await Self.ready()
    await model.record(.unauthorized, of: Self.used(model))
    await model.tryKeyAgain()
    #expect(model.key == .refused(Self.noon + 3600))
  }

  /// Refused, then he denies macOS's dialog, in a Read or in `Try Again`, then allows it: the key
  /// is still the one the host refused (PR #138 round 1).
  @Test func aKeyThatDoesNotReadKeepsItsRefusal() async {
    let (model, keys) = await Self.ready()
    await model.record(.unauthorized, of: Self.used(model))
    keys.state.withLock { $0.item?.read = .failed(.denied) }
    await model.record(.keyUnreadable, of: Self.used(model))
    #expect(model.key == .refused(Self.noon + 3600))
    await model.tryKeyAgain()
    #expect(model.key == .refused(Self.noon + 3600))
    keys.state.withLock { $0.item?.read = .found(AssistantKey(Self.key)) }
    await model.tryKeyAgain()
    #expect(model.key == .refused(Self.noon + 3600))
  }

  /// Removed or replaced outside the app while the tab is open: a Read that sees it says so.
  @Test func whatAReadSawInTheKeychainReachesTheTab() async {
    let (model, keys) = await Self.ready()
    keys.state.withLock { $0.item = (Self.noon + 600, .found(AssistantKey(Self.key))) }
    await model.record(nil, of: Self.used(model))
    #expect(model.key == .saved(Self.noon + 600))
    keys.state.withLock { $0.item = nil }
    await model.record(.noKey, of: Self.used(model))
    #expect(model.key == AssistantModel.KeyState.none)
  }

  /// The old key's refusal comes after the new key is saved: it says nothing of the new one, and
  /// it does not take the place of what is known of it (critic finding 4).
  @Test func aLateAnswerAboutTheOldKeyIsNotTheNewOnes() async {
    let storage = RecordingStorage()
    let (model, _) = await Self.ready(storage)
    let old = await Self.used(model)
    await model.saveKey(Self.key)
    await model.record(.unauthorized, of: old)
    #expect(model.key == .saved(Self.noon + 60))
    let new = await Self.used(model)
    await model.record(.unauthorized, of: new)
    await model.record(.keyUnreadable, of: old)
    await model.record(nil, of: old)
    #expect(model.key == .refused(Self.noon + 3600))
  }

  /// The model's trouble has its own place: a new key leaves it, a change of model clears it.
  @Test func aModelTheHostDoesNotOfferIsKeptApartFromTheKey() async {
    let (model, _) = await Self.ready()
    let reading = await Self.used(model)
    await model.record(.modelNotFound, of: reading)
    #expect(model.modelNotOffered)
    await model.record(.unauthorized, of: reading)
    #expect(model.answer(Self.input()) == .stopped([.keyRefused, .modelNotOffered]))
    #expect(model.rowsNeedingALook(lines: .read([])) == [.assistantKey, .assistantModel])
    await model.saveKey(Self.key)
    #expect(model.answer(Self.input()) == .stopped([.modelNotOffered]))
    _ = model.commitModel("claude-haiku-5-5")
    #expect(!model.modelNotOffered)
    // A late answer about the model used before changes nothing; an accepted one clears its own.
    await model.record(.modelNotFound, of: reading)
    #expect(!model.modelNotOffered)
    let now = await Self.used(model)
    await model.record(.modelNotFound, of: now)
    #expect(model.modelNotOffered)
    await model.record(nil, of: now)
    #expect(model.answer(Self.input()) == .ready)
  }

  @Test(arguments: [
    AIFailure.offline, .timeout, .billing, .rateLimited, .noConsent, .noKey, .refused, .cutOff,
  ])
  func anyOtherFailureLeavesTheTabAsItIs(failure: AIFailure) async {
    let (model, _) = await Self.ready()
    await model.record(failure, of: Self.used(model))
    #expect(model.answer(Self.input()) == .ready)
  }

  // MARK: The answer line and What goes

  @Test func theAnswerNamesWhatIsNotSetUpThenWhatStopsIt() async {
    let storage = RecordingStorage()
    let model = Self.model(FakeKeys(), storage)
    await model.lookAtKey()
    #expect(model.answer(Self.input()) == .toSetUp([.consent, .key]))
    // A stop is not told while something is not set up.
    #expect(
      model.answer(Self.input(lines: .unreadable, mappingUnreadable: true))
        == .toSetUp([.consent, .key]))
    model.setConsent(true)
    #expect(model.answer(Self.input()) == .toSetUp([.key]))
    await model.saveKey(Self.key)
    #expect(model.answer(Self.input()) == .ready)
    #expect(
      model.answer(Self.input(lines: .unreadable, mappingUnreadable: true))
        == .stopped([.mapping, .lines]))
    storage.set("Not An Id", forKey: "assistantModel.logByText")
    let damaged = Self.model(FakeKeys(), storage)
    await damaged.lookAtKey()
    #expect(damaged.answer(Self.input()) == .toSetUp([.consent, .key, .model]))
  }

  struct Payload: Decodable {
    struct Item: Decodable { let key: String }
    let lines: [Item]
    let categories: [Item]
    let names: [String]?
  }

  /// The numbers and the names shown are those of the request itself, decoded, after a change of a
  /// line and of the names' switch (`settings-assistant.md` § Acceptance).
  @Test func whatGoesIsCountedFromTheRequest() async throws {
    let lines = try await demoOverview().workspace.lines
    try #require(lines.count > 1)
    let many = (0..<230).map { "Invented name \($0)" }
    for (leftOut, names) in [
      (LeftOutRead.absent, nil), (.read([lines[0].key]), nil), (.absent, .names(many)),
      (.read([lines[0].key, lines[1].key]), .names(["Invented name"])), (.absent, .hoursNotRead),
    ] as [(LeftOutRead, NamesThatGo?)] {
      let input = AssistantInput(
        lines: .read(lines), categoryNames: TimeWeekScreen.categoryNames(Self.english),
        mappingUnreadable: false, leftOut: leftOut, names: names)
      let goes = try #require(input.goes)
      var known: [String] = []
      if case .names(let names) = names { known = names }
      let request = try LogByTextRequest.build(
        text: "An invented evening", lines: input.lines, leftOut: leftOut,
        categoryNames: input.categoryNames, names: known, effort: .low
      ).get().request
      let sent = try JSONDecoder().decode(Payload.self, from: Data(request.user.utf8))
      #expect(goes.lines == sent.lines.count)
      #expect(goes.lines == lines.count - leftOut.keys.count)
      #expect(goes.categories == sent.categories.count)
      #expect(goes.categories == LifeCategoryKey.defaults.count)
      #expect(goes.names == sent.names ?? [])
      #expect(goes.names.count == min(known.count, LogByTextRequest.maxNames))
    }
    #expect(Self.input(lines: .unreadable).goes == nil)
    #expect(Self.input(leftOut: .unreadable).goes == nil)
    #expect(Self.input(leftOut: .read(["gone"])).goes == nil)
  }

  // MARK: The app's model

  /// Demo: no look, no count, no provider, and the stored settings untouched.
  @Test func demoTouchesNeitherTheKeyNorTheSettings() async {
    let (keys, storage) = (FakeKeys(.failed(.denied)), RecordingStorage())
    let assistant = Self.model(keys, storage)
    assistant.setConsent(true)
    await assistant.tryKeyAgain()
    let (calls, writes) = (keys.calls, storage.writes)
    let model = AppModel(
      isTestHost: false, settings: NoSettings(names: .english), assistant: assistant,
      environments: { _ in nil })
    #expect(model.source == .demo)
    await model.lookAtAssistantKey()
    #expect(model.assistantRowsNeedingALook.isEmpty)
    #expect(Self.failure(await model.assistantReading().makeProvider()) == .notConfigured)
    #expect(keys.calls == calls)
    #expect(storage.writes == writes)
  }

  /// In Live the reading and the count are the assistant's own.
  @Test func liveUsesTheAssistantsKeyAndCountsItsRows() async {
    let assistant = Self.model(FakeKeys(.found(AssistantKey(Self.key))))
    assistant.setConsent(true)
    let model = AppModel(
      isTestHost: false, settings: CountingSettings("live"), assistant: assistant,
      environments: { _ in nil })
    await model.lookAtAssistantKey()
    #expect(assistant.key == .saved(Self.noon))
    #expect(model.assistantRowsNeedingALook.isEmpty)
    let reading = model.assistantReading()
    #expect(Self.failure(await reading.makeProvider()) == nil)
    await assistant.record(.unauthorized, of: reading)
    #expect(model.assistantRowsNeedingALook == [.assistantKey])
  }

  /// A test host never builds the assistant of the owner's settings and Keychain (rule 5).
  @Test func aTestHostNeverBuildsTheLiveAssistant() {
    var built = 0
    let live = {
      built += 1
      return Self.model()
    }
    #expect(AppModel.assistantModel(isTestHost: true, live: live) == nil)
    #expect(built == 0)
    #expect(AppModel.assistantModel(isTestHost: false, live: live) != nil)
    #expect(built == 1)
  }

  /// With no workspace shown the lines have not been read; without a store nobody was named.
  @Test func beforeAWorkspaceTheLinesHaveNotBeenRead() async {
    let model = AppModel(
      isTestHost: false, settings: CountingSettings("live"), environments: { _ in nil })
    #expect(model.assistantInput(Self.english).goes == nil)
    await model.lookAtAssistantKey()
    #expect(model.assistant.key == AssistantModel.KeyState.none)
  }

  @Test func theShownWorkspacesLinesAreRead() async throws {
    let model = AppModel(isTestHost: true)
    await model.load()
    guard case .loaded(let overview) = model.state else {
      Issue.record("Demo did not load")
      return
    }
    let goes = try #require(model.assistantInput(Self.english).goes)
    #expect(goes.lines == overview.workspace.lines.count)
  }

  /// Stored lines count as read whatever the last import said of the vault, and so does an empty
  /// budget note that was read; only a new store has none (LT3d decisions, author 2).
  @Test func onlyANewStoresLinesAreUnread() async throws {
    let lines = try await demoOverview().workspace.lines
    let unreadable = [ImportIssue.vaultWide(VaultProblem(.vaultUnreadable))]
    func isRead(_ workspace: Workspace) -> Bool {
      if case .read = AssistantInput.lines(of: workspace) { true } else { false }
    }
    #expect(isRead(Workspace(timeZone: .gmt, lines: lines, issues: unreadable)))
    #expect(!isRead(Workspace(timeZone: .gmt, issues: unreadable)))
    #expect(!isRead(Workspace(timeZone: .gmt)))
    #expect(
      isRead(
        Workspace(
          timeZone: .gmt, issues: unreadable, budgetNoteID: NoteID.generate(at: Self.noon))))
    if case .read = AssistantInput.lines(of: nil) { Issue.record("read with no workspace") }
  }
}
