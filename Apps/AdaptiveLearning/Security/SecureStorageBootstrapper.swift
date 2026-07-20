import Foundation
import Security

protocol SecureStoragePreparing {
  func prepare() throws
}

struct SecureStorageBootstrapper: SecureStoragePreparing {
  static let protectionKeyAccount = "local-data-protection-root-v1"

  private let protectedDirectory: ProtectedDataDirectory
  private let keychain: KeychainStore

  init(
    protectedDirectory: ProtectedDataDirectory = ProtectedDataDirectory(),
    keychain: KeychainStore = KeychainStore()
  ) {
    self.protectedDirectory = protectedDirectory
    self.keychain = keychain
  }

  func prepare() throws {
    _ = try protectedDirectory.prepare()

    if let existingKey = try keychain.data(for: Self.protectionKeyAccount) {
      guard existingKey.count == 32 else {
        throw SecureStorageError.invalidProtectionKey
      }
      return
    }

    var key = Data(count: 32)
    let status = key.withUnsafeMutableBytes { bytes in
      SecRandomCopyBytes(kSecRandomDefault, 32, bytes.baseAddress!)
    }
    guard status == errSecSuccess else {
      throw SecureStorageError.randomGenerationFailed(status)
    }
    try keychain.set(key, for: Self.protectionKeyAccount)
  }
}

enum SecureStorageError: Error, Equatable {
  case invalidProtectionKey
  case randomGenerationFailed(OSStatus)
}
