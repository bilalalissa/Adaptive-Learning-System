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
    let legacyService = "DatabaseProtectionProviderTests.legacy.\(UUID().uuidString)"
    let keychain = KeychainStore(service: service)
    let provider = KeychainDatabaseProtectionKeyProvider(
      keychain: keychain,
      legacyKeychain: KeychainStore(service: legacyService)
    )
    defer { try? keychain.delete(KeychainDatabaseProtectionKeyProvider.account) }

    let firstKey = try provider.loadOrCreateKey()
    let secondKey = try provider.loadOrCreateKey()

    XCTAssertEqual(firstKey.count, 32)
    XCTAssertEqual(secondKey, firstKey)
  }

  func testDatabaseProtectionProviderDoesNotReplaceMissingKeyForExistingStore() throws {
    let service = "DatabaseProtectionProviderTests.\(UUID().uuidString)"
    let legacyService = "DatabaseProtectionProviderTests.legacy.\(UUID().uuidString)"
    let keychain = KeychainStore(service: service)
    let provider = KeychainDatabaseProtectionKeyProvider(
      keychain: keychain,
      legacyKeychain: KeychainStore(service: legacyService)
    )

    XCTAssertThrowsError(try provider.loadOrCreateKey(hasExistingStore: true)) { error in
      XCTAssertEqual(
        error as? DatabaseProtectionKeyError,
        .missingKeyForExistingStore
      )
    }
    XCTAssertNil(try keychain.data(for: KeychainDatabaseProtectionKeyProvider.account))
  }

  func testDatabaseProtectionProviderRecoversSameAccountFromLegacyService() throws {
    let legacyService = "DatabaseProtectionProviderTests.legacy.\(UUID().uuidString)"
    let currentService = "DatabaseProtectionProviderTests.current.\(UUID().uuidString)"
    let legacyKeychain = KeychainStore(service: legacyService)
    let currentKeychain = KeychainStore(service: currentService)
    let key = Data(repeating: 0x43, count: 32)
    defer {
      try? legacyKeychain.delete(KeychainDatabaseProtectionKeyProvider.account)
      try? currentKeychain.delete(KeychainDatabaseProtectionKeyProvider.account)
    }
    try legacyKeychain.set(key, for: KeychainDatabaseProtectionKeyProvider.account)

    let provider = KeychainDatabaseProtectionKeyProvider(
      keychain: currentKeychain,
      legacyKeychain: legacyKeychain
    )
    XCTAssertEqual(try provider.loadOrCreateKey(hasExistingStore: true), key)
  }

  @MainActor
  func testPersistencePreparationRetriesWithoutReplacingPreservedStore() async throws {
    let temporaryRoot = FileManager.default.temporaryDirectory
      .appendingPathComponent("PersistenceRetryTests-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: temporaryRoot) }
    let databaseURL = temporaryRoot.appendingPathComponent("learning.sqlite3")
    let key = Data(repeating: 0x58, count: 32)

    do {
      let repository = try SQLiteLearningRepository(databaseURL: databaseURL, keyData: key)
      try await repository.saveAppSettings(
        AppSettings(id: "current", dailyStudyLimitMinutes: 27)
      )
    }

    let keyProvider = TransientDatabaseProtectionKeyProvider(key: key)
    let controller = PersistenceController(
      protectedDirectory: ProtectedDataDirectory(rootURL: temporaryRoot),
      keyProvider: keyProvider
    )
    let languageSettings = LanguageSettings(defaults: isolatedDefaults())
    let securitySettings = SecuritySettings(defaults: isolatedDefaults())

    await controller.prepareIfNeeded(
      languageSettings: languageSettings,
      securitySettings: securitySettings
    )
    XCTAssertEqual(controller.state, .failed)
    XCTAssertTrue(FileManager.default.fileExists(atPath: databaseURL.path))

    await controller.prepareIfNeeded(
      languageSettings: languageSettings,
      securitySettings: securitySettings
    )
    XCTAssertEqual(controller.state, .ready)
    XCTAssertEqual(keyProvider.attemptCount, 2)
    XCTAssertTrue(FileManager.default.fileExists(atPath: databaseURL.path))
  }

  @MainActor
  func testUnreadableStoreIsMovedIntactBeforeFreshStoreIsCreated() async throws {
    let testRoot = FileManager.default.temporaryDirectory
      .appendingPathComponent("StoreRecoveryTests-\(UUID().uuidString)", isDirectory: true)
    let protectedRoot = testRoot.appendingPathComponent("ProtectedData", isDirectory: true)
    let databaseURL = protectedRoot.appendingPathComponent("learning.sqlite3")
    defer { try? FileManager.default.removeItem(at: testRoot) }

    do {
      let originalRepository = try SQLiteLearningRepository(
        databaseURL: databaseURL,
        keyData: Data(repeating: 0x31, count: 32)
      )
      try await originalRepository.saveAppSettings(
        AppSettings(id: "current", dailyStudyLimitMinutes: 23)
      )
    }

    let replacementKey = Data(repeating: 0x79, count: 32)
    let controller = PersistenceController(
      protectedDirectory: ProtectedDataDirectory(rootURL: protectedRoot),
      keyProvider: StaticDatabaseProtectionKeyProvider(key: replacementKey)
    )
    let languageSettings = LanguageSettings(defaults: isolatedDefaults())
    let securitySettings = SecuritySettings(defaults: isolatedDefaults())

    await controller.prepareIfNeeded(
      languageSettings: languageSettings,
      securitySettings: securitySettings
    )
    XCTAssertEqual(controller.state, .failed)
    XCTAssertEqual(controller.failureReason, .storeUnavailable)

    await controller.archiveUnreadableStoreAndReinitialize(
      languageSettings: languageSettings,
      securitySettings: securitySettings
    )

    XCTAssertEqual(controller.state, .ready)
    let archiveName = try XCTUnwrap(controller.recoveryArchiveName)
    let archivedDatabaseURL =
      testRoot
      .appendingPathComponent("Recovery", isDirectory: true)
      .appendingPathComponent(archiveName, isDirectory: true)
      .appendingPathComponent("learning.sqlite3")
    let archivedRepository = try SQLiteLearningRepository(
      databaseURL: archivedDatabaseURL,
      keyData: Data(repeating: 0x31, count: 32)
    )
    let archivedSettings = try await archivedRepository.appSettings(id: "current")
    XCTAssertEqual(archivedSettings?.dailyStudyLimitMinutes, 23)
    XCTAssertTrue(FileManager.default.fileExists(atPath: databaseURL.path))
    let freshRepository = try XCTUnwrap(controller.repository)
    let freshSettings = try await freshRepository.appSettings(id: "current")
    XCTAssertNotNil(freshSettings)
  }

  @MainActor
  func testDeletingTopicImmediatelyRemovesItFromLibraryProjection() async throws {
    let temporaryRoot = FileManager.default.temporaryDirectory
      .appendingPathComponent("LibraryTopicDeletionTests-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: temporaryRoot) }

    let controller = PersistenceController(
      protectedDirectory: ProtectedDataDirectory(rootURL: temporaryRoot),
      keyProvider: StaticDatabaseProtectionKeyProvider(key: Data(repeating: 0x6C, count: 32))
    )
    let languageSettings = LanguageSettings(defaults: isolatedDefaults())
    let securitySettings = SecuritySettings(defaults: isolatedDefaults())
    await controller.prepareIfNeeded(
      languageSettings: languageSettings,
      securitySettings: securitySettings
    )

    await controller.previewLearningPackText(try Phase06SyntheticLearningPack.english.json())
    await controller.importPendingLearningPack()
    let importedSummary = try XCTUnwrap(controller.libraryPacks.first)
    let importedTopic = try XCTUnwrap(importedSummary.activeUnits.first)
    XCTAssertEqual(importedSummary.activeUnits.count, 1)
    XCTAssertEqual(importedSummary.unitCount, 1)

    await controller.deleteLearningTopicAndHistory(importedTopic, from: importedSummary)

    XCTAssertTrue(controller.libraryPacks.isEmpty)
    XCTAssertEqual(controller.localDataSummary.learningPackCount, 0)
    XCTAssertEqual(controller.localDataSummary.learningUnitCount, 0)
    XCTAssertEqual(controller.dataManagementNotice, .packDeleted(title: importedTopic.title))
  }

  private func isolatedDefaults() -> UserDefaults {
    let suiteName = "SecureStorageTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
  }
}

private final class TransientDatabaseProtectionKeyProvider: DatabaseProtectionKeyProviding {
  enum SyntheticFailure: Error {
    case unavailable
  }

  let key: Data
  private(set) var attemptCount = 0

  init(key: Data) {
    self.key = key
  }

  func loadOrCreateKey(hasExistingStore _: Bool) throws -> Data {
    attemptCount += 1
    if attemptCount == 1 {
      throw SyntheticFailure.unavailable
    }
    return key
  }
}
