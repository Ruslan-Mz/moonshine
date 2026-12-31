import Foundation
import Security
import Synchronization
import Testing

@testable import AssistantKeychain

/// The key's look, read, save and delete against fakes of the four Keychain calls (plans LT3c and
/// LT3d § 2): no test reaches the Keychain. The key here is invented.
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
      var looked: [Flat] = []
      var copied: [Flat] = []
      var added: [Flat] = []
      var deleted: [Flat] = []
      /// Every call's name, in the order made.
      var order: [String] = []
    }

    let calls = Mutex(Calls())
    let lookAnswer: (OSStatus, Date?)
    let copyAnswer: (OSStatus, Data?)
    let addAnswer: OSStatus
    let deleteAnswer: OSStatus

    init(
      look: (OSStatus, Date?) = (errSecItemNotFound, nil),
      copy: (OSStatus, Data?) = (errSecItemNotFound, nil), add: OSStatus = errSecSuccess,
      delete: OSStatus = errSecSuccess
    ) {
      lookAnswer = look
      copyAnswer = copy
      addAnswer = add
      deleteAnswer = delete
    }

    var order: [String] { calls.withLock { $0.order } }

    var keychain: AssistantKeychain {
      AssistantKeychain(
        account: "claude",
        calls: KeychainCalls(
          copyModified: { query in
            let flat = AssistantKeychainTests.flat(query)
            self.calls.withLock {
              $0.looked.append(flat)
              $0.order.append("look")
            }
            return self.lookAnswer
          },
          copyData: { query in
            let flat = AssistantKeychainTests.flat(query)
            self.calls.withLock {
              $0.copied.append(flat)
              $0.order.append("read")
            }
            return self.copyAnswer
          },
          add: { attributes in
            let flat = AssistantKeychainTests.flat(attributes)
            self.calls.withLock {
              $0.added.append(flat)
              $0.order.append("add")
            }
            return self.addAnswer
          },
          delete: { query in
            let flat = AssistantKeychainTests.flat(query)
            self.calls.withLock {
              $0.deleted.append(flat)
              $0.order.append("delete")
            }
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

  // MARK: Look

  /// Opening Settings only looks: the attributes, never the data, so macOS asks nothing.
  @Test func theLookAsksForTheAttributesAndNeverForTheKey() throws {
    let day = Date(timeIntervalSinceReferenceDate: 820_000_000)
    let recorder = Recorder(look: (errSecSuccess, day))
    #expect(recorder.keychain.look() == .saved(day))
    #expect(recorder.order == ["look"])
    let query = try #require(recorder.calls.withLock { $0.looked.first })
    Self.expectBase(query, extra: [kSecReturnAttributes as String, kSecMatchLimit as String])
    #expect(query[kSecReturnAttributes as String] == "true")
    #expect(query[kSecMatchLimit as String] == kSecMatchLimitOne as String)
    #expect(query[kSecReturnData as String] == nil)
  }

  @Test func theLookSaysNoneOrThatItGotNoAnswer() {
    #expect(Recorder(look: (errSecItemNotFound, nil)).keychain.look() == .absent)
    #expect(Recorder(look: (errSecInteractionNotAllowed, nil)).keychain.look() == .failed(.denied))
    #expect(Recorder(look: (errSecParam, nil)).keychain.look() == .failed(.other))
    // An item whose date does not come cannot be told from another one: not "saved".
    #expect(Recorder(look: (errSecSuccess, nil)).keychain.look() == .failed(.other))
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

  /// Never an update: an item another program made would keep its access list, and that program
  /// would read the new key without a dialog (owner, 2026-12-29, PR #133 round 1).
  @Test(arguments: [errSecSuccess, errSecItemNotFound])
  func saveDeletesTheItemThenAddsItsOwn(deleted: OSStatus) throws {
    let recorder = Recorder(delete: deleted)
    #expect(recorder.keychain.save(AssistantKey(Self.key)) == nil)
    #expect(recorder.order == ["delete", "add"])
    let calls = recorder.calls.withLock { $0 }
    Self.expectBase(try #require(calls.deleted.first))
    let added = try #require(calls.added.first)
    // No access list and no access group: the system's default, which trusts the app that adds.
    Self.expectBase(added, extra: [kSecValueData as String])
    #expect(added[kSecValueData as String] == "data:" + Self.key)
  }

  /// An empty key is refused, and the Keychain is not touched: saved, it would read back as
  /// `notText`, not as none (LT3c, review round 1).
  @Test func anEmptyKeyIsRefusedAndNothingIsTouched() {
    let recorder = Recorder()
    #expect(recorder.keychain.save(AssistantKey("")) == .empty)
    #expect(recorder.order.isEmpty)
  }

  /// The old key is still there, and nothing was added beside it.
  @Test func anItemThatCannotBeDeletedStopsTheSave() {
    let recorder = Recorder(delete: errSecAuthFailed)
    #expect(recorder.keychain.save(AssistantKey(Self.key)) == .notRemoved(.denied))
    #expect(recorder.order == ["delete"])
  }

  @Test func aKeyThatIsNotAddedIsSaidSo() {
    let recorder = Recorder(add: errSecParam)
    #expect(recorder.keychain.save(AssistantKey(Self.key)) == .notAdded(.other))
    #expect(recorder.order == ["delete", "add"])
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
