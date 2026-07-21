import XCTest

@testable import AdaptiveLearning

final class SecureStorageTests: XCTestCase {
  func testKeychainRoundTripUsesDeviceLocalItem() throws {
    let service = "SecureStorageTests.\(UUID().uuidString)"
    let keychain = KeychainStore(service: service)
    let account = "synthetic-key"
    let value = Data("synthetic-value".utf8)
    defer { try? keychain.delete(account) }

    XCTAssertNil(try keychain.data(for: account))
    try keychain.set(value, for: account)
    XCTAssertEqual(try keychain.data(for: account), value)
    try keychain.delete(account)
    XCTAssertNil(try keychain.data(for: account))
  }

  func testBootstrapCreatesProtectedDirectoryAndStableKey() throws {
    let temporaryRoot = FileManager.default.temporaryDirectory
      .appendingPathComponent("SecureStorageTests-\(UUID().uuidString)", isDirectory: true)
    let service = "SecureStorageTests.\(UUID().uuidString)"
    let keychain = KeychainStore(service: service)
    defer {
      try? keychain.delete(SecureStorageBootstrapper.protectionKeyAccount)
      try? FileManager.default.removeItem(at: temporaryRoot)
    }

    let bootstrapper = SecureStorageBootstrapper(
      protectedDirectory: ProtectedDataDirectory(rootURL: temporaryRoot),
      keychain: keychain
    )

    try bootstrapper.prepare()
    let firstKey = try XCTUnwrap(
      keychain.data(for: SecureStorageBootstrapper.protectionKeyAccount)
    )
    try bootstrapper.prepare()
    let secondKey = try XCTUnwrap(
      keychain.data(for: SecureStorageBootstrapper.protectionKeyAccount)
    )

    XCTAssertTrue(FileManager.default.fileExists(atPath: temporaryRoot.path))
    XCTAssertEqual(firstKey.count, 32)
    XCTAssertEqual(secondKey, firstKey)
    let attributes = try FileManager.default.attributesOfItem(atPath: temporaryRoot.path)
    #if targetEnvironment(simulator)
      if let protection = attributes[.protectionKey] as? FileProtectionType {
        XCTAssertEqual(protection, .complete)
      }
    #else
      XCTAssertEqual(attributes[.protectionKey] as? FileProtectionType, .complete)
    #endif
  }

  func testDatabaseProtectionProviderCreatesAStableIndependentRecordKey() throws {
    let service = "DatabaseProtectionProviderTests.\(UUID().uuidString)"
    let keychain = KeychainStore(service: service)
    let provider = KeychainDatabaseProtectionKeyProvider(keychain: keychain)
    defer { try? keychain.delete(KeychainDatabaseProtectionKeyProvider.account) }

    let firstKey = try provider.loadOrCreateKey()
    let secondKey = try provider.loadOrCreateKey()

    XCTAssertEqual(firstKey.count, 32)
    XCTAssertEqual(secondKey, firstKey)
  }
}
