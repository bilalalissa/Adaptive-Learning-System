import Foundation
import Security

enum KeychainStoreError: Error, Equatable {
  case unexpectedStatus(OSStatus)
}

struct KeychainStore {
  let service: String

  init(service: String = Bundle.main.bundleIdentifier ?? "AdaptiveLearningSystem") {
    self.service = service
  }

  func data(for key: String) throws -> Data? {
    var query = baseQuery(for: key)
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    query[kSecReturnData as String] = true

    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    switch status {
    case errSecSuccess:
      return result as? Data
    case errSecItemNotFound:
      return nil
    default:
      throw KeychainStoreError.unexpectedStatus(status)
    }
  }

  func set(_ data: Data, for key: String) throws {
    let query = baseQuery(for: key)
    let updates = [kSecValueData as String: data]
    let updateStatus = SecItemUpdate(query as CFDictionary, updates as CFDictionary)

    if updateStatus == errSecSuccess {
      return
    }
    guard updateStatus == errSecItemNotFound else {
      throw KeychainStoreError.unexpectedStatus(updateStatus)
    }

    var newItem = query
    newItem[kSecValueData as String] = data
    newItem[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    newItem[kSecAttrSynchronizable as String] = false

    let addStatus = SecItemAdd(newItem as CFDictionary, nil)
    guard addStatus == errSecSuccess else {
      throw KeychainStoreError.unexpectedStatus(addStatus)
    }
  }

  func delete(_ key: String) throws {
    let status = SecItemDelete(baseQuery(for: key) as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw KeychainStoreError.unexpectedStatus(status)
    }
  }

  private func baseQuery(for key: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: key,
      kSecAttrSynchronizable as String: false,
    ]
  }
}
