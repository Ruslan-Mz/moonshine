import Foundation
import MoonShineCore
import Security

/// The assistant's key as read from the Keychain: every printed form names its type only.
public struct AssistantKey: Hashable, Sendable, Redacted {
  public let value: String

  public init(_ value: String) {
    self.value = value
  }
}

/// Why the key could not be read or written: a kind, never a status number or a byte of the key.
public enum KeychainFailure: String, Error, Hashable, Sendable {
  /// The owner refused, cancelled, or no dialog could be shown.
  case denied
  /// The item holds no text.
  case notText
  case other
}

public enum KeyRead: Hashable, Sendable {
  case absent
  case found(AssistantKey)
  case failed(KeychainFailure)
}

/// What a look at the item says without reading the key.
public enum KeyLook: Hashable, Sendable {
  case absent
  /// There is an item, last written then: the day Settings shows, and what tells one saved key
  /// from the next.
  case saved(Date)
  case failed(KeychainFailure)
}

/// Which half of a save did not happen.
public enum KeySaveProblem: Hashable, Sendable {
  /// An empty key: nothing was touched.
  case empty
  /// The old item could not be deleted: it is still there, and nothing was added.
  case notRemoved(KeychainFailure)
  /// The old item is gone and the new one was not added: there is no key now.
  case notAdded(KeychainFailure)
}

/// Where the assistant's key is kept; a fake in tests.
public protocol AssistantKeyStore: Sendable {
  /// Whether there is a key, and since when. Never reads it, so macOS asks nothing.
  func look() -> KeyLook
  /// The key itself; macOS may ask the owner first.
  func read() -> KeyRead
  func save(_ key: AssistantKey) -> KeySaveProblem?
  func delete() -> KeychainFailure?
}

/// The four Keychain calls, so tests never reach the Keychain. The look and the read are two
/// calls, so a test sees which one ran.
struct KeychainCalls: Sendable {
  /// The item's modification date, from its attributes.
  let copyModified: @Sendable ([String: Any]) -> (OSStatus, Date?)
  let copyData: @Sendable ([String: Any]) -> (OSStatus, Data?)
  let add: @Sendable ([String: Any]) -> OSStatus
  let delete: @Sendable ([String: Any]) -> OSStatus
}

/// The assistant's key in the login keychain (LT3 plan § 3.7; plans LT3c and LT3d § 2): a generic
/// password, service `MoonShine assistant`, account the provider id. No `kSecAttrSynchronizable`
/// key, which means no synchronizable item is added or returned (`SecItem.h`), and no
/// data-protection keychain: that one gives access by entitlements this app does not have. Each
/// call has its own dictionary.
///
/// An item `save` adds takes the system's default access, which trusts the program that adds it
/// (`SecAccess.h`, `SecAccessCreate`); a program signed differently, as an ad hoc rebuild is, is
/// asked again.
public struct AssistantKeychain: AssistantKeyStore {
  public static let service = "MoonShine assistant"

  let account: String
  let calls: KeychainCalls

  init(account: String, calls: KeychainCalls) {
    self.account = account
    self.calls = calls
  }

  /// The real Keychain; only a program's entry point builds it, never a test.
  public static func live(provider: String) -> AssistantKeychain {
    AssistantKeychain(
      account: provider,
      calls: KeychainCalls(
        copyModified: { query in
          var result: CFTypeRef?
          let status = SecItemCopyMatching(query as CFDictionary, &result)
          let attributes = result as? [String: Any]
          return (status, attributes?[kSecAttrModificationDate as String] as? Date)
        },
        copyData: { query in
          var result: CFTypeRef?
          let status = SecItemCopyMatching(query as CFDictionary, &result)
          return (status, result as? Data)
        },
        add: { attributes in SecItemAdd(attributes as CFDictionary, nil) },
        delete: { query in SecItemDelete(query as CFDictionary) }))
  }

  /// The item's search query: its class, service and account.
  var item: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: Self.service,
      kSecAttrAccount as String: account,
    ]
  }

  /// The attributes only, never `kSecReturnData`: `SecItem.h` calls them the item's non-encrypted
  /// attributes. An item without its date is not "saved": it could not be told from the next one.
  public func look() -> KeyLook {
    var query = item
    query[kSecReturnAttributes as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    let (status, modified) = calls.copyModified(query)
    switch status {
    case errSecSuccess: return modified.map(KeyLook.saved) ?? .failed(.other)
    case errSecItemNotFound: return .absent
    default: return .failed(Self.failure(status))
    }
  }

  public func read() -> KeyRead {
    var query = item
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    let (status, data) = calls.copyData(query)
    switch status {
    case errSecSuccess:
      guard let data, !data.isEmpty, let text = String(data: data, encoding: .utf8) else {
        return .failed(.notText)
      }
      return .found(AssistantKey(text))
    case errSecItemNotFound: return .absent
    default: return .failed(Self.failure(status))
    }
  }

  /// Deletes the item, then adds a new one; never an update, which would keep the access list of
  /// an item another program made, and let that program read the new key (owner, 2026-12-29, PR
  /// #133 round 1). Nil when stored. The old key is not read first to put it back when the add
  /// does not succeed: that read would raise macOS's dialog.
  public func save(_ key: AssistantKey) -> KeySaveProblem? {
    guard !key.value.isEmpty else { return .empty }
    if let failure = delete() { return .notRemoved(failure) }
    var attributes = item
    attributes[kSecValueData as String] = Data(key.value.utf8)
    let added = calls.add(attributes)
    return added == errSecSuccess ? nil : .notAdded(Self.failure(added))
  }

  /// Nil when gone; no item counts as gone.
  public func delete() -> KeychainFailure? {
    let status = calls.delete(item)
    return status == errSecSuccess || status == errSecItemNotFound ? nil : Self.failure(status)
  }

  static func failure(_ status: OSStatus) -> KeychainFailure {
    switch status {
    case errSecAuthFailed, errSecUserCanceled, errSecInteractionNotAllowed: .denied
    default: .other
    }
  }
}
