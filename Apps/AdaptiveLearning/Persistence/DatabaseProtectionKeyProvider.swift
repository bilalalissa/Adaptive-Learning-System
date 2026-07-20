import Foundation
import Security

protocol DatabaseProtectionKeyProviding {
  func loadOrCreateKey() throws -> Data
}

enum DatabaseProtectionKeyError: Error, Equatable {
  case invalidStoredKey
  case randomGenerationFailed(OSStatus)
}

struct KeychainDatabaseProtectionKeyProvider: DatabaseProtectionKeyProviding {
  static let account = "learning-database-record-key-v1"

  private let keychain: KeychainStore

  init(keychain: KeychainStore = KeychainStore()) {
    self.keychain = keychain
  }

  func loadOrCreateKey() throws -> Data {
    if let storedKey = try keychain.data(for: Self.account) {
      guard storedKey.count == 32 else {
        throw DatabaseProtectionKeyError.invalidStoredKey
      }
      return storedKey
    }

    let keyLength = 32
    var key = Data(count: keyLength)
    let status = key.withUnsafeMutableBytes { bytes in
      SecRandomCopyBytes(kSecRandomDefault, keyLength, bytes.baseAddress!)
    }
    guard status == errSecSuccess else {
      throw DatabaseProtectionKeyError.randomGenerationFailed(status)
    }

    try keychain.set(key, for: Self.account)
    return key
  }
}

struct StaticDatabaseProtectionKeyProvider: DatabaseProtectionKeyProviding {
  let key: Data

  func loadOrCreateKey() throws -> Data {
    key
  }
}
