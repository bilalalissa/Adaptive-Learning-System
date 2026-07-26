import Foundation
import Security

protocol DatabaseProtectionKeyProviding {
  func loadOrCreateKey(hasExistingStore: Bool) throws -> Data
}

enum DatabaseProtectionKeyError: Error, Equatable {
  case invalidStoredKey
  case missingKeyForExistingStore
  case randomGenerationFailed(OSStatus)
}

struct KeychainDatabaseProtectionKeyProvider: DatabaseProtectionKeyProviding {
  static let account = "learning-database-record-key-v1"
  static let legacyService = "AdaptiveLearningSystem"

  private let keychain: KeychainStore
  private let legacyKeychain: KeychainStore

  init(
    keychain: KeychainStore = KeychainStore(),
    legacyKeychain: KeychainStore = KeychainStore(service: Self.legacyService)
  ) {
    self.keychain = keychain
    self.legacyKeychain = legacyKeychain
  }

  func loadOrCreateKey(hasExistingStore: Bool = false) throws -> Data {
    if let storedKey = try keychain.data(for: Self.account)
      ?? legacyKeychain.data(for: Self.account)
    {
      guard storedKey.count == 32 else {
        throw DatabaseProtectionKeyError.invalidStoredKey
      }
      return storedKey
    }

    // Never replace the key behind an existing encrypted store. A temporarily
    // unavailable Keychain access group must fail closed instead of making the
    // preserved records appear corrupt under a newly generated key.
    guard !hasExistingStore else {
      throw DatabaseProtectionKeyError.missingKeyForExistingStore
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

  func loadOrCreateKey(hasExistingStore _: Bool = false) throws -> Data {
    key
  }
}
