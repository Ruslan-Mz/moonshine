import Foundation
import Security
import Synchronization
import Testing

@testable import AssistantKeychain

/// The key's reads and writes against fakes of the four Keychain calls (plan LT3c § 2): no test
/// reaches the Keychain. The key here is invented.
@Suite struct AssistantKeychainTests {
  static let key = "sk-invented-key-0001"

  /// A query's keys with its values as text: strings as they are, booleans as `true` or `false`,
  /// data as `data:` and its UTF-8.
  typealias Flat = [String: String]

  static func flat(_ dictionary: [String: Any]) -> Flat {
    dictionary.mapValues { value in
      switch value {
      case let data as Data: "data:" + String(decoding: data, as: UTF8.self)
      case let string as String: string
      case let bool as Bool: bool ? "true" : "false"
      default: "?"
      }
    }
  }

  /// Records every call's dictionaries and answers with the statuses given.
  final class Recorder: Sendable {
    struct Calls {
      var copied: [Flat] = []
      var updated: [(Flat, Flat)] = []
      var added: [Flat] = []
      var deleted: [Flat] = []
    }

    let calls = Mutex(Calls())
    let copyAnswer: (OSStatus, Data?)
    let updateAnswer: OSStatus
    let addAnswer: OSStatus
    let deleteAnswer: OSStatus

    init(
      copy: (OSStatus, Data?) = (errSecItemNotFound, nil), update: OSStatus = errSecSuccess,
      add: OSStatus = errSecSuccess, delete: OSStatus = errSecSuccess
    ) {
      copyAnswer = copy
      updateAnswer = update
      addAnswer = add
      deleteAnswer = delete
    }

    var keychain: AssistantKeychain {
      AssistantKeychain(
        account: "claude",
        calls: KeychainCalls(
          copyMatching: { query in
            let flat = AssistantKeychainTests.flat(query)
            self.calls.withLock { $0.copied.append(flat) }
            return self.copyAnswer
          },
          update: { query, attributes in
            let pair = (AssistantKeychainTests.flat(query), AssistantKeychainTests.flat(attributes))
            self.calls.withLock { $0.updated.append(pair) }
            return self.updateAnswer
          },
          add: { attributes in
            let flat = AssistantKeychainTests.flat(attributes)
            self.calls.withLock { $0.added.append(flat) }
            return self.addAnswer
          },
          delete: { query in
            let flat = AssistantKeychainTests.flat(query)
            self.calls.withLock { $0.deleted.append(flat) }
            return self.deleteAnswer
          }))
    }
  }

  /// The item's search query: class, service, account, and nothing else.
  static func expectBase(_ query: Flat, extra: Set<String> = []) {
    #expect(query[kSecClass as String] == kSecClassGenericPassword as String)
    #expect(query[kSecAttrService as String] == "MoonShine assistant")
    #expect(query[kSecAttrAccount as String] == "claude")
    let keys = Set(query.keys)
    let base: Set<String> = [
      kSecClass as String, kSecAttrService as String, kSecAttrAccount as String,
    ]
    #expect(keys == base.union(extra))
    #expect(query[kSecAttrSynchronizable as String] == nil)
  }

  // MARK: Read

  @Test func aFoundItemGivesItsKeyAndTheReadAsksForOneItemsData() throws {
    let recorder = Recorder(copy: (errSecSuccess, Data(Self.key.utf8)))
    #expect(recorder.keychain.read() == .found(AssistantKey(Self.key)))
    let query = try #require(recorder.calls.withLock { $0.copied.first })
    Self.expectBase(query, extra: [kSecReturnData as String, kSecMatchLimit as String])
    #expect(query[kSecReturnData as String] == "true")
    #expect(query[kSecMatchLimit as String] == kSecMatchLimitOne as String)
  }

  @Test func noItemIsAbsent() {
    #expect(Recorder(copy: (errSecItemNotFound, nil)).keychain.read() == .absent)
  }

  @Test(arguments: [errSecAuthFailed, errSecUserCanceled, errSecInteractionNotAllowed])
  func aRefusalIsDenied(status: OSStatus) {
    #expect(Recorder(copy: (status, nil)).keychain.read() == .failed(.denied))
  }

  @Test func anItemWithoutTextIsNotText() {
    #expect(Recorder(copy: (errSecSuccess, Data())).keychain.read() == .failed(.notText))
    #expect(Recorder(copy: (errSecSuccess, nil)).keychain.read() == .failed(.notText))
    #expect(
      Recorder(copy: (errSecSuccess, Data([0xFF, 0xFE]))).keychain.read() == .failed(.notText))
  }

  @Test func anyOtherStatusIsOther() {
    #expect(Recorder(copy: (errSecParam, nil)).keychain.read() == .failed(.other))
    #expect(Recorder(copy: (errSecDecode, nil)).keychain.read() == .failed(.other))
  }

  // MARK: Save and delete

  @Test func saveUpdatesTheItemThatExistsAndAddsNothing() throws {
    let recorder = Recorder(update: errSecSuccess)
    #expect(recorder.keychain.save(AssistantKey(Self.key)) == nil)
    let calls = recorder.calls.withLock { $0 }
    #expect(calls.added.isEmpty)
    let (query, attributes) = try #require(calls.updated.first)
    Self.expectBase(query)
    #expect(Set(attributes.keys) == [kSecValueData as String])
    #expect(attributes[kSecValueData as String] == "data:" + Self.key)
  }

  @Test func saveAddsOnlyWhenNoItemIsFound() throws {
    let recorder = Recorder(update: errSecItemNotFound, add: errSecSuccess)
    #expect(recorder.keychain.save(AssistantKey(Self.key)) == nil)
    let calls = recorder.calls.withLock { $0 }
    #expect(calls.updated.count == 1)
    let added = try #require(calls.added.first)
    Self.expectBase(added, extra: [kSecValueData as String])
    #expect(added[kSecValueData as String] == "data:" + Self.key)
  }

  /// An empty key is refused as `read` would report it, and the Keychain is not touched: saved, it
  /// would read back as `notText`, not as none (review round 1).
  @Test func anEmptyKeyIsRefusedAndNothingIsWritten() {
    let recorder = Recorder(update: errSecSuccess, add: errSecSuccess)
    #expect(recorder.keychain.save(AssistantKey("")) == .notText)
    let calls = recorder.calls.withLock { $0 }
    #expect(calls.updated.isEmpty && calls.added.isEmpty)
  }

  @Test func aFailedUpdateIsNotAnAdd() {
    let recorder = Recorder(update: errSecAuthFailed)
    #expect(recorder.keychain.save(AssistantKey(Self.key)) == .denied)
    #expect(recorder.calls.withLock { $0.added.isEmpty })
    let refused = Recorder(update: errSecItemNotFound, add: errSecParam)
    #expect(refused.keychain.save(AssistantKey(Self.key)) == .other)
  }

  @Test func deleteSearchesTheItemAndNoItemIsDone() throws {
    let recorder = Recorder(delete: errSecItemNotFound)
    #expect(recorder.keychain.delete() == nil)
    Self.expectBase(try #require(recorder.calls.withLock { $0.deleted.first }))
    #expect(Recorder(delete: errSecSuccess).keychain.delete() == nil)
    #expect(Recorder(delete: errSecUserCanceled).keychain.delete() == .denied)
  }

  // MARK: Printing

  @Test func noPrintedFormHoldsTheKey() {
    let key = AssistantKey(Self.key)
    let read = KeyRead.found(key)
    var dumped = ""
    dump(read, to: &dumped)
    for printed in [
      String(describing: key), String(reflecting: key), String(describing: read),
      String(reflecting: read), dumped,
    ] {
      #expect(!printed.contains("invented"))
    }
  }
}
