import Foundation
import XCTest

@testable import AdaptiveLearning

final class SQLiteLearningRepositoryTests: XCTestCase {
  private let key = Data(repeating: 0x5A, count: 32)

  func testCRUDForEveryRequiredRepositoryAndRelationshipQuery() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()

    try await saveGraph(fixtures, to: repository)

    let storedProfile = try await repository.userProfile(id: fixtures.profile.id)
    let storedPack = try await repository.learningPack(packID: fixtures.pack.packID, revision: 1)
    let storedUnits = try await repository.learningUnits(packID: fixtures.pack.packID, revision: 1)
    let storedItems = try await repository.memoryItems(unitID: fixtures.unit.id)
    let storedSessions = try await repository.sessionRecords(profileID: fixtures.profile.id)
    let storedEvents = try await repository.practiceEvents(sessionID: fixtures.session.id)
    let storedItemEvents = try await repository.practiceEvents(memoryItemID: fixtures.item.id)
    let storedReview = try await repository.reviewState(memoryItemID: fixtures.item.id)
    let storedInk = try await repository.inkArtifacts(memoryItemID: fixtures.item.id)
    let storedSettings = try await repository.appSettings(id: fixtures.settings.id)
    let generation = try await repository.writeGeneration()
    XCTAssertEqual(storedProfile, fixtures.profile)
    XCTAssertEqual(storedPack, fixtures.pack)
    XCTAssertEqual(storedUnits, [fixtures.unit])
    XCTAssertEqual(storedItems, [fixtures.item])
    XCTAssertEqual(storedSessions, [fixtures.session])
    XCTAssertEqual(storedEvents, [fixtures.event])
    XCTAssertEqual(storedItemEvents, [fixtures.event])
    XCTAssertEqual(storedReview, fixtures.review)
    XCTAssertEqual(storedInk, [fixtures.ink])
    XCTAssertEqual(storedSettings, fixtures.settings)
    XCTAssertEqual(generation, 9)

    try await repository.deleteReviewState(id: fixtures.review.id)
    try await repository.deleteInkArtifact(id: fixtures.ink.id)
    try await repository.deletePracticeEvent(id: fixtures.event.id)
    try await repository.deleteSessionRecord(id: fixtures.session.id)
    try await repository.deleteMemoryItem(id: fixtures.item.id)
    try await repository.deleteLearningUnit(id: fixtures.unit.id)
    try await repository.deleteLearningPack(packID: fixtures.pack.packID, revision: 1)
    try await repository.deleteAppSettings(id: fixtures.settings.id)
    try await repository.deleteUserProfile(id: fixtures.profile.id)

    let deletedProfile = try await repository.userProfile(id: fixtures.profile.id)
    let deletedSettings = try await repository.appSettings(id: fixtures.settings.id)
    XCTAssertNil(deletedProfile)
    XCTAssertNil(deletedSettings)
  }

  func testLargeInkRoundTripsAndOversizedInkFailsBeforeWrite() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()
    try await repository.saveUserProfile(fixtures.profile)
    try await repository.saveLearningPack(fixtures.pack)
    try await repository.saveLearningUnit(fixtures.unit)
    try await repository.saveMemoryItem(fixtures.item)
    try await repository.saveSessionRecord(fixtures.session)
    let largeArtifact = InkArtifact(
      memoryItemID: fixtures.ink.memoryItemID,
      sessionID: fixtures.ink.sessionID,
      inkData: Data(repeating: 0xA5, count: 1_000_000),
      previewData: Data(repeating: 0x5A, count: 1_000_000),
      retentionPolicy: .keepWithAttempt,
      updatedAt: fixtures.ink.updatedAt
    )

    try await repository.saveInkArtifact(largeArtifact)
    let recoveredLargeArtifact = try await repository.inkArtifact(id: largeArtifact.id)
    XCTAssertEqual(recoveredLargeArtifact, largeArtifact)
    let generationAfterLargeWrite = try await repository.writeGeneration()

    let oversizedArtifact = InkArtifact(
      memoryItemID: fixtures.ink.memoryItemID,
      sessionID: fixtures.ink.sessionID,
      inkData: Data(
        repeating: 0xFF,
        count: InkArtifactStorageLimits.maximumInkByteCount + 1
      )
    )
    do {
      try await repository.saveInkArtifact(oversizedArtifact)
      XCTFail("Oversized handwriting must be rejected")
    } catch {
      XCTAssertEqual(error as? DomainValidationError, .inkArtifactTooLarge)
    }

    let rejectedArtifact = try await repository.inkArtifact(id: oversizedArtifact.id)
    let generationAfterRejectedWrite = try await repository.writeGeneration()
    XCTAssertNil(rejectedArtifact)
    XCTAssertEqual(generationAfterRejectedWrite, generationAfterLargeWrite)
  }

  func testCheckpointSurvivesRepositoryReopenAndCompletedSessionClearsAutosave() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let fixtures = Phase05SyntheticFixtures.make()

    do {
      let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
      try await repository.saveUserProfile(fixtures.profile)
      try await repository.saveLearningPack(fixtures.pack)
      try await repository.saveLearningUnit(fixtures.unit)
      try await repository.saveMemoryItem(fixtures.item)
      try await repository.saveSessionCheckpoint(fixtures.session, events: [fixtures.event])
    }

    let reopened = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let recoveredSession = try await reopened.recoverMostRecentSession()
    let recoveredEvent = try await reopened.practiceEvent(id: fixtures.event.id)
    XCTAssertEqual(recoveredSession, fixtures.session)
    XCTAssertEqual(recoveredEvent, fixtures.event)

    var completed = fixtures.session
    completed.status = .completed
    completed.completedAt = completed.updatedAt
    completed.checkpointSequence += 1
    try await reopened.saveSessionCheckpoint(completed, events: [])
    let clearedCheckpoint = try await reopened.recoverMostRecentSession()
    XCTAssertNil(clearedCheckpoint)
  }

  func testInterruptedCheckpointRollsBackSessionEventAutosaveAndJournal() async throws {
    enum SyntheticInterruption: Error { case powerLoss }

    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()
    try await repository.saveUserProfile(fixtures.profile)
    try await repository.saveLearningPack(fixtures.pack)
    try await repository.saveLearningUnit(fixtures.unit)
    try await repository.saveMemoryItem(fixtures.item)
    try await repository.saveSessionCheckpoint(fixtures.session, events: [])
    let generationBeforeFailure = try await repository.writeGeneration()

    var interrupted = fixtures.session
    interrupted.checkpointSequence = 2
    interrupted.resumeToken = UUID()
    let event = fixtures.event
    let review = fixtures.review

    do {
      try await repository.saveSessionCheckpointForTesting(
        interrupted,
        events: [event],
        reviewStates: [review]
      ) {
        throw SyntheticInterruption.powerLoss
      }
      XCTFail("Expected interruption")
    } catch is SyntheticInterruption {
      // Expected transaction rollback.
    }

    let recoveredSession = try await repository.recoverMostRecentSession()
    let rolledBackEvent = try await repository.practiceEvent(id: event.id)
    let rolledBackReview = try await repository.reviewState(memoryItemID: review.memoryItemID)
    let generationAfterFailure = try await repository.writeGeneration()
    XCTAssertEqual(recoveredSession, fixtures.session)
    XCTAssertNil(rolledBackEvent)
    XCTAssertNil(rolledBackReview)
    XCTAssertEqual(generationAfterFailure, generationBeforeFailure)
  }

  func testForwardMigrationPreservesEncryptedV1Data() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let fixtures = Phase05SyntheticFixtures.make()

    do {
      let v1 = try SQLiteLearningRepository(
        databaseURL: store.databaseURL,
        keyData: key,
        schemaTargetVersion: 1
      )
      try await v1.saveUserProfile(fixtures.profile)
      let v1Version = await v1.schemaVersion()
      XCTAssertEqual(v1Version, 1)
    }

    let migrated = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let migratedVersion = await migrated.schemaVersion()
    let migratedProfile = try await migrated.userProfile(id: fixtures.profile.id)
    XCTAssertEqual(migratedVersion, SQLiteSchema.currentVersion)
    XCTAssertEqual(migratedProfile, fixtures.profile)
  }

  func testFailedMigrationStepRollsBackDDLAndSchemaVersion() async throws {
    enum SyntheticMigrationFailure: Error { case interrupted }

    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    _ = try SQLiteLearningRepository(
      databaseURL: store.databaseURL,
      keyData: key,
      schemaTargetVersion: 1
    )

    XCTAssertThrowsError(
      try SQLiteLearningRepository(
        databaseURL: store.databaseURL,
        keyData: key,
        migrationHook: { version in
          if version == 2 { throw SyntheticMigrationFailure.interrupted }
        }
      )
    )

    let raw = try SQLiteConnection(databaseURL: store.databaseURL)
    XCTAssertEqual(try raw.scalarInteger("PRAGMA user_version"), 1)
    XCTAssertFalse(try raw.tableExists("write_journal"))

    let recovered = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let recoveredVersion = await recovered.schemaVersion()
    XCTAssertEqual(recoveredVersion, 2)
  }

  func testProtectedSnapshotContainsNoPlaintextAndRequiresOriginalKey() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()
    try await saveGraph(fixtures, to: repository)
    try await repository.saveSessionCheckpoint(fixtures.session, events: [fixtures.event])
    try await repository.exportSnapshot(to: store.snapshotURL)

    let bytes = try Data(contentsOf: store.snapshotURL)
    let plaintextSentinels = [
      "SYNTHETIC_PROFILE_SENTINEL",
      "SYNTHETIC_PACK_TITLE_SENTINEL",
      "SYNTHETIC_PROMPT_SENTINEL",
      "SYNTHETIC_MEMORY_ANSWER_SENTINEL",
      "SYNTHETIC_PRACTICE_ANSWER_SENTINEL",
      "SYNTHETIC_SELECTED_TEXT_SENTINEL",
      "SYNTHETIC_INK_SENTINEL",
    ]
    for sentinel in plaintextSentinels {
      XCTAssertNil(bytes.range(of: Data(sentinel.utf8)), "Leaked plaintext: \(sentinel)")
    }

    let restored = try SQLiteLearningRepository(databaseURL: store.snapshotURL, keyData: key)
    let restoredItem = try await restored.memoryItem(id: fixtures.item.id)
    XCTAssertEqual(restoredItem, fixtures.item)

    let wrongKey = try SQLiteLearningRepository(
      databaseURL: store.snapshotURL,
      keyData: Data(repeating: 0xA5, count: 32)
    )
    do {
      _ = try await wrongKey.memoryItem(id: fixtures.item.id)
      XCTFail("A snapshot must not decrypt under another key")
    } catch {
      // Expected authenticated-decryption failure.
    }
  }

  func testCorruptAutosaveFailsClosedWithoutDamagingCommittedSession() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()
    try await repository.saveUserProfile(fixtures.profile)
    try await repository.saveSessionCheckpoint(fixtures.session, events: [])

    let raw = try SQLiteConnection(databaseURL: store.databaseURL)
    try raw.execute(
      "UPDATE session_autosaves SET payload = ? WHERE session_key = ?",
      bindings: [.blob(Data([0x00])), .text(fixtures.session.id.uuidString)]
    )

    do {
      _ = try await repository.recoverMostRecentSession()
      XCTFail("Corrupt authenticated payload must fail closed")
    } catch {
      // Expected authenticated-decryption failure.
    }
    let committedSession = try await repository.sessionRecord(id: fixtures.session.id)
    XCTAssertEqual(committedSession, fixtures.session)
    try await repository.verifyDatabaseIntegrity()
  }

  private func saveGraph(
    _ fixtures: Phase05SyntheticFixtures,
    to repository: SQLiteLearningRepository
  ) async throws {
    try await repository.saveUserProfile(fixtures.profile)
    try await repository.saveLearningPack(fixtures.pack)
    try await repository.saveLearningUnit(fixtures.unit)
    try await repository.saveMemoryItem(fixtures.item)
    try await repository.saveSessionRecord(fixtures.session)
    try await repository.savePracticeEvent(fixtures.event)
    try await repository.saveReviewState(fixtures.review)
    try await repository.saveInkArtifact(fixtures.ink)
    try await repository.saveAppSettings(fixtures.settings)
  }
}

private struct TemporaryPersistenceStore {
  let directoryURL: URL
  let databaseURL: URL
  let snapshotURL: URL

  init() throws {
    directoryURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("phase-05-tests-\(UUID().uuidString)", isDirectory: true)
    databaseURL = directoryURL.appendingPathComponent("learning.sqlite3")
    snapshotURL = directoryURL.appendingPathComponent("snapshot.sqlite3")
    try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
  }

  func remove() {
    try? FileManager.default.removeItem(at: directoryURL)
  }
}
