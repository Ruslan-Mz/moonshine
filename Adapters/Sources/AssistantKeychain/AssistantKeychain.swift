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

/// The four Keychain calls, so tests never reach the Keychain.
struct KeychainCalls: Sendable {
  let copyMatching: @Sendable ([String: Any]) -> (OSStatus, Data?)
  let update: @Sendable ([String: Any], [String: Any]) -> OSStatus
  let add: @Sendable ([String: Any]) -> OSStatus
  let delete: @Sendable ([String: Any]) -> OSStatus
}

/// The assistant's key in the login keychain (LT3 plan § 3.7; plan LT3c § 2): a generic password,
/// service `MoonShine assistant`, account the provider id. No `kSecAttrSynchronizable` key, which
/// means no synchronizable item is added or returned (`SecItem.h`), and no data-protection keychain:
/// the owner makes the item in Keychain Access. Each call has its own dictionary.
///
/// An item `save` adds takes the system's default access, which trusts the program that adds it
/// (`SecAccess.h`, `SecAccessCreate`); a program signed differently, as an ad hoc rebuild is, is
/// asked again. An item the owner made trusts Keychain Access, and `save` keeps its list.
public struct AssistantKeychain: Sendable {
  public static let service = "MoonShine assistant"

  let account: String
  let calls: KeychainCalls

  init(account: String, calls: KeychainCalls) {
    self.account = account
    self.calls = calls
  }

  /// The real Keychain; only a program's `main` builds it, never a test.
  public static func live(provider: String) -> AssistantKeychain {
    AssistantKeychain(
      account: provider,
      calls: KeychainCalls(
        copyMatching: { query in
          var result: CFTypeRef?
          let status = SecItemCopyMatching(query as CFDictionary, &result)
          return (status, result as? Data)
        },
        update: { query, attributes in
          SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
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

  public func read() -> KeyRead {
    var query = item
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    let (status, data) = calls.copyMatching(query)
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

  /// Updates the item; adds it only when none is found, so an item made by hand keeps its access
  /// list and is never duplicated. Nil when stored. An empty key is refused as `notText`, what
  /// `read` would call it, and nothing is written; removing the key is `delete`.
  public func save(_ key: AssistantKey) -> KeychainFailure? {
    guard !key.value.isEmpty else { return .notText }
    let data = Data(key.value.utf8)
    let updated = calls.update(item, [kSecValueData as String: data])
    switch updated {
    case errSecSuccess: return nil
    case errSecItemNotFound:
      var attributes = item
      attributes[kSecValueData as String] = data
      let added = calls.add(attributes)
      return added == errSecSuccess ? nil : Self.failure(added)
    default: return Self.failure(updated)
    }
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
