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

  func testSQLiteTextBindingRoundTripsEmbeddedNullWithoutTruncation() throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let raw = try SQLiteConnection(databaseURL: store.databaseURL)
    try raw.execute("CREATE TABLE text_round_trip(value TEXT PRIMARY KEY)")
    let original = "current\u{0000}suffix"

    try raw.execute(
      "INSERT INTO text_round_trip(value) VALUES (?)",
      bindings: [.text(original)]
    )

    XCTAssertEqual(
      try raw.scalarText(
        "SELECT value FROM text_round_trip WHERE value = ?",
        bindings: [.text(original)]
      ),
      original
    )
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

  func testPortableArchiveRoundTripsEveryRecordAndRejectsTampering() async throws {
    let sourceStore = try TemporaryPersistenceStore()
    let restoredStore = try TemporaryPersistenceStore()
    defer {
      sourceStore.remove()
      restoredStore.remove()
    }
    let source = try SQLiteLearningRepository(databaseURL: sourceStore.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()
    try await saveGraph(fixtures, to: source)
    try await source.saveAppSettings(
      AppSettings(
        id: "current",
        interfaceLanguage: .arabic,
        contentLanguage: .automatic,
        answerLanguage: .automatic,
        feedbackLanguage: .english,
        autoLockInterval: .fiveMinutes,
        dailyStudyLimitMinutes: 20
      )
    )
    try await source.saveSessionCheckpoint(
      fixtures.session,
      events: [fixtures.event],
      reviewStates: [fixtures.review]
    )

    let archive = try await source.makePortableArchive(scope: .all)
    let encoded = try PortableLearningArchive.encoder().encode(archive)
    let decoded = try PortableLearningArchive.decoder().decode(
      PortableLearningArchive.self,
      from: encoded
    )
    try decoded.validate()

    let restored = try SQLiteLearningRepository(
      databaseURL: restoredStore.databaseURL,
      keyData: Data(repeating: 0xC3, count: 32)
    )
    try await restored.restoreCompletePortableArchive(decoded)

    let restoredProfile = try await restored.userProfile(id: fixtures.profile.id)
    let restoredItem = try await restored.memoryItem(id: fixtures.item.id)
    let restoredEvent = try await restored.practiceEvent(id: fixtures.event.id)
    let restoredInk = try await restored.inkArtifact(id: fixtures.ink.id)
    let restoredSession = try await restored.recoverMostRecentSession()
    XCTAssertEqual(restoredProfile, fixtures.profile)
    XCTAssertEqual(restoredItem, fixtures.item)
    XCTAssertEqual(restoredEvent, fixtures.event)
    XCTAssertEqual(restoredInk, fixtures.ink)
    XCTAssertEqual(restoredSession, fixtures.session)
    let restoredContentLanguage = try await restored.appSettings(id: "current")?.contentLanguage
    XCTAssertEqual(restoredContentLanguage, .automatic)

    var object = try XCTUnwrap(
      JSONSerialization.jsonObject(with: encoded) as? [String: Any]
    )
    object["payloadSHA256"] = String(repeating: "0", count: 64)
    let tamperedData = try JSONSerialization.data(withJSONObject: object)
    let tampered = try PortableLearningArchive.decoder().decode(
      PortableLearningArchive.self,
      from: tamperedData
    )
    XCTAssertThrowsError(try tampered.validate()) {
      XCTAssertEqual($0 as? PortableArchiveError, .checksumMismatch)
    }
  }

  func testInterruptedPortableRestoreRollsBackExistingData() async throws {
    enum SyntheticRestoreInterruption: Error { case powerLoss }

    let sourceStore = try TemporaryPersistenceStore()
    let targetStore = try TemporaryPersistenceStore()
    defer {
      sourceStore.remove()
      targetStore.remove()
    }
    let fixtures = Phase05SyntheticFixtures.make()
    let source = try SQLiteLearningRepository(databaseURL: sourceStore.databaseURL, keyData: key)
    try await saveGraph(fixtures, to: source)
    let archive = try await source.makePortableArchive(scope: .all)

    let target = try SQLiteLearningRepository(databaseURL: targetStore.databaseURL, keyData: key)
    let preserved = UserProfile(displayName: "PRESERVE_AFTER_FAILED_RESTORE")
    try await target.saveUserProfile(preserved)
    let generationBefore = try await target.writeGeneration()

    do {
      try await target.restoreCompletePortableArchiveForTesting(archive) {
        throw SyntheticRestoreInterruption.powerLoss
      }
      XCTFail("Expected interrupted restore")
    } catch is SyntheticRestoreInterruption {
      // Expected.
    }

    let preservedAfterFailure = try await target.userProfile(id: preserved.id)
    let uncommittedProfile = try await target.userProfile(id: fixtures.profile.id)
    let generationAfterFailure = try await target.writeGeneration()
    XCTAssertEqual(preservedAfterFailure?.id, preserved.id)
    XCTAssertEqual(preservedAfterFailure?.displayName, preserved.displayName)
    XCTAssertEqual(
      preservedAfterFailure?.createdAt.timeIntervalSince1970 ?? 0,
      preserved.createdAt.timeIntervalSince1970,
      accuracy: 0.001
    )
    XCTAssertEqual(
      preservedAfterFailure?.updatedAt.timeIntervalSince1970 ?? 0,
      preserved.updatedAt.timeIntervalSince1970,
      accuracy: 0.001
    )
    XCTAssertNil(uncommittedProfile)
    XCTAssertEqual(generationAfterFailure, generationBefore)
  }

  func testPortableArchiveRejectsCheckpointThatDiffersFromDurableSession() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()
    try await saveGraph(fixtures, to: repository)
    try await repository.saveSessionCheckpoint(fixtures.session, events: [fixtures.event])

    let archive = try await repository.makePortableArchive(scope: .all)
    var payload = archive.payload
    var mismatchedCheckpoint = try XCTUnwrap(payload.sessionCheckpoints.first)
    mismatchedCheckpoint.checkpointSequence += 1
    payload.sessionCheckpoints = [mismatchedCheckpoint]

    XCTAssertThrowsError(
      try PortableLearningArchive(
        sourceSchemaVersion: archive.sourceSchemaVersion,
        scope: .all,
        payload: payload
      )
    ) { error in
      XCTAssertEqual(error as? PortableArchiveError, .invalidRelationship)
    }
  }

  func testPortableArchiveRejectsSessionItemsOutsideItsPackAndPlan() throws {
    let fixtures = Phase05SyntheticFixtures.make()
    let unrelatedPack = LearningPack(
      packID: "phase15.unrelated",
      revision: 1,
      title: "Unrelated pack",
      learningGoal: "Graph validation",
      languages: [.english]
    )
    let unrelatedUnit = LearningUnit(
      packID: unrelatedPack.packID,
      packRevision: unrelatedPack.revision,
      order: 0,
      title: "Unrelated unit",
      summary: "Must not enter the original session"
    )
    let unrelatedItem = MemoryItem(
      unitID: unrelatedUnit.id,
      prompt: "Unrelated prompt",
      answer: "Unrelated answer"
    )
    var invalidSession = fixtures.session
    invalidSession.plannedItemIDs = [unrelatedItem.id]

    let payload = PortableLearningArchivePayload(
      userProfiles: [fixtures.profile],
      learningPacks: [fixtures.pack, unrelatedPack],
      learningUnits: [fixtures.unit, unrelatedUnit],
      memoryItems: [fixtures.item, unrelatedItem],
      sessionRecords: [invalidSession],
      practiceEvents: [fixtures.event],
      reviewStates: [],
      inkArtifacts: [],
      appSettings: [AppSettings()],
      sessionCheckpoints: []
    )

    XCTAssertThrowsError(
      try PortableLearningArchive(
        sourceSchemaVersion: SQLiteSchema.currentVersion,
        scope: .all,
        payload: payload
      )
    ) {
      XCTAssertEqual($0 as? PortableArchiveError, .invalidRelationship)
    }
  }

  func testGranularDeletionPreservesContentThenFullDeletionClearsEverything() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()
    try await saveGraph(fixtures, to: repository)

    try await repository.deleteLocalData(scope: .learningHistory)
    let contentPack = try await repository.learningPack(
      packID: fixtures.pack.packID,
      revision: 1
    )
    let contentItem = try await repository.memoryItem(id: fixtures.item.id)
    let deletedSession = try await repository.sessionRecord(id: fixtures.session.id)
    let deletedEvent = try await repository.practiceEvent(id: fixtures.event.id)
    let deletedReview = try await repository.reviewState(id: fixtures.review.id)
    let deletedInk = try await repository.inkArtifact(id: fixtures.ink.id)
    XCTAssertNotNil(contentPack)
    XCTAssertNotNil(contentItem)
    XCTAssertNil(deletedSession)
    XCTAssertNil(deletedEvent)
    XCTAssertNil(deletedReview)
    XCTAssertNil(deletedInk)

    try await repository.deleteLocalData(scope: .allLearningData)
    let summary = try await repository.localDataSummary()
    XCTAssertEqual(summary.learningPackCount, 0)
    XCTAssertEqual(summary.memoryItemCount, 0)
    XCTAssertEqual(summary.sessionCount, 0)
    let deletedSettings = try await repository.appSettings(id: fixtures.settings.id)
    let deletedProfile = try await repository.userProfile(id: fixtures.profile.id)
    XCTAssertNil(deletedSettings)
    XCTAssertNil(deletedProfile)
  }

  func testSameSequenceDifferentResumeTokenCannotOverwriteAcceptedCheckpoint() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()
    try await repository.saveUserProfile(fixtures.profile)
    try await repository.saveLearningPack(fixtures.pack)
    try await repository.saveLearningUnit(fixtures.unit)
    try await repository.saveMemoryItem(fixtures.item)
    try await repository.saveSessionCheckpoint(fixtures.session, events: [])

    var competing = fixtures.session
    competing.resumeToken = UUID()
    competing.updatedAt = competing.updatedAt.addingTimeInterval(1)
    do {
      try await repository.saveSessionCheckpoint(competing, events: [])
      XCTFail("A competing checkpoint at the same sequence must be rejected")
    } catch {
      XCTAssertEqual(error as? LearningRepositoryError, .staleSessionCheckpoint)
    }
    let recovered = try await repository.recoverMostRecentSession()
    XCTAssertEqual(recovered, fixtures.session)
  }

  func testPortableArchiveRejectsCrossLinkedInkAttempt() throws {
    let fixtures = Phase05SyntheticFixtures.make()
    let secondItem = MemoryItem(
      unitID: fixtures.unit.id,
      prompt: "Second prompt",
      answer: "Second answer"
    )
    let secondSession = SessionRecord(
      profileID: fixtures.profile.id,
      plannedItemIDs: [secondItem.id],
      currentStep: .feedback,
      packID: fixtures.pack.packID,
      packRevision: fixtures.pack.revision
    )
    let artifactID = UUID()
    let secondEvent = PracticeEvent(
      sessionID: secondSession.id,
      memoryItemID: secondItem.id,
      inkArtifactID: artifactID,
      behavior: PracticeBehaviorMetadata(
        inputMode: .handwriting,
        responseLatencyMilliseconds: 100
      )
    )
    let crossLinkedArtifact = InkArtifact(
      id: artifactID,
      memoryItemID: fixtures.item.id,
      sessionID: fixtures.session.id,
      practiceEventID: secondEvent.id,
      inkData: Data([1])
    )
    let payload = PortableLearningArchivePayload(
      userProfiles: [fixtures.profile],
      learningPacks: [fixtures.pack],
      learningUnits: [fixtures.unit],
      memoryItems: [fixtures.item, secondItem],
      sessionRecords: [fixtures.session, secondSession],
      practiceEvents: [secondEvent],
      reviewStates: [],
      inkArtifacts: [crossLinkedArtifact],
      appSettings: [AppSettings()],
      sessionCheckpoints: []
    )

    XCTAssertThrowsError(
      try PortableLearningArchive(
        sourceSchemaVersion: SQLiteSchema.currentVersion,
        scope: .all,
        payload: payload
      )
    ) {
      XCTAssertEqual($0 as? PortableArchiveError, .invalidRelationship)
    }
  }

  func testLargePortableArchiveRestoresWithinPerformanceBudget() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let profile = UserProfile(displayName: "Large archive test")
    let pack = LearningPack(
      packID: "phase15.large",
      revision: 1,
      title: "Large archive",
      learningGoal: "Performance rehearsal",
      languages: [.english]
    )
    let unit = LearningUnit(
      packID: pack.packID,
      packRevision: pack.revision,
      order: 0,
      title: "Large unit",
      summary: "Five thousand items"
    )
    let items = (0..<5_000).map { index in
      MemoryItem(
        unitID: unit.id,
        prompt: "Prompt \(index)",
        answer: "Answer \(index)",
        importance: Double(index % 10) / 10
      )
    }
    let archive = try PortableLearningArchive(
      sourceSchemaVersion: SQLiteSchema.currentVersion,
      scope: .all,
      payload: PortableLearningArchivePayload(
        userProfiles: [profile],
        learningPacks: [pack],
        learningUnits: [unit],
        memoryItems: items,
        sessionRecords: [],
        practiceEvents: [],
        reviewStates: [],
        inkArtifacts: [],
        appSettings: [AppSettings()],
        sessionCheckpoints: []
      )
    )
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let clock = ContinuousClock()

    let elapsed = try await clock.measure {
      try await repository.restoreCompletePortableArchive(archive)
    }

    XCTAssertLessThan(elapsed, .seconds(20))
    let summary = try await repository.localDataSummary()
    XCTAssertEqual(summary.memoryItemCount, items.count)
  }

  func testDeletingOneTopicPreservesSiblingTopicSessionHistory() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let fixtures = Phase05SyntheticFixtures.make()
    let siblingUnit = LearningUnit(
      packID: fixtures.pack.packID,
      packRevision: fixtures.pack.revision,
      order: 1,
      title: "Sibling topic",
      summary: "History that must remain"
    )
    let siblingItem = MemoryItem(
      unitID: siblingUnit.id,
      prompt: "Sibling prompt",
      answer: "Sibling answer",
      importance: 0.5,
      updatedAt: fixtures.item.updatedAt.addingTimeInterval(1)
    )
    var mixedSession = fixtures.session
    mixedSession.plannedItemIDs = [fixtures.item.id, siblingItem.id]
    mixedSession.currentItemIndex = 2
    let siblingEvent = PracticeEvent(
      sessionID: mixedSession.id,
      memoryItemID: siblingItem.id,
      occurredAt: fixtures.event.occurredAt.addingTimeInterval(1),
      answerText: "Sibling answer",
      score: 1,
      behavior: PracticeBehaviorMetadata(
        inputMode: .keyboard,
        responseLatencyMilliseconds: 1_000
      )
    )

    try await repository.saveUserProfile(fixtures.profile)
    try await repository.saveLearningPack(fixtures.pack)
    try await repository.saveLearningUnit(fixtures.unit)
    try await repository.saveLearningUnit(siblingUnit)
    try await repository.saveMemoryItem(fixtures.item)
    try await repository.saveMemoryItem(siblingItem)
    try await repository.saveSessionRecord(mixedSession)
    try await repository.savePracticeEvent(fixtures.event)
    try await repository.savePracticeEvent(siblingEvent)

    try await repository.deleteLearningUnitAndHistory(
      unitID: fixtures.unit.id,
      packID: fixtures.pack.packID,
      revision: fixtures.pack.revision
    )

    let deletedItems = try await repository.memoryItems(unitID: fixtures.unit.id)
    let retainedItems = try await repository.memoryItems(unitID: siblingUnit.id)
    let storedSession = try await repository.sessionRecord(id: mixedSession.id)
    let retainedSession = try XCTUnwrap(storedSession)
    let deletedEvent = try await repository.practiceEvent(id: fixtures.event.id)
    let retainedEvent = try await repository.practiceEvent(id: siblingEvent.id)

    XCTAssertTrue(deletedItems.isEmpty)
    XCTAssertEqual(retainedItems, [siblingItem])
    XCTAssertEqual(retainedSession.plannedItemIDs, [siblingItem.id])
    XCTAssertEqual(retainedSession.currentItemIndex, 1)
    XCTAssertNil(deletedEvent)
    XCTAssertEqual(retainedEvent, siblingEvent)
  }

  func testDeletingOnlyImportedTopicRemovesEmptyPackAndItsHistory() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let preview = try LearningPackContractValidator.makePreview(
      from: Data(try Phase06SyntheticLearningPack.english.json().utf8)
    )
    _ = try await repository.importLearningPackRevision(preview.aggregate)

    let profile = UserProfile(displayName: "Topic deletion synthetic profile")
    let item = try XCTUnwrap(preview.aggregate.items.first)
    let completedSession = SessionRecord(
      profileID: profile.id,
      plannedItemIDs: preview.aggregate.items.map(\.id),
      currentItemIndex: preview.aggregate.items.count,
      currentStep: .close,
      status: .completed,
      completedAt: Date(),
      packID: preview.aggregate.pack.packID,
      packRevision: preview.aggregate.pack.revision
    )
    let event = PracticeEvent(
      sessionID: completedSession.id,
      memoryItemID: item.id,
      answerText: "Synthetic deleted answer",
      score: 1,
      behavior: PracticeBehaviorMetadata(
        inputMode: .keyboard,
        responseLatencyMilliseconds: 500
      )
    )
    try await repository.saveUserProfile(profile)
    try await repository.saveSessionRecord(completedSession)
    try await repository.savePracticeEvent(event)

    try await repository.deleteLearningUnitAndHistory(
      unitID: preview.aggregate.units[0].id,
      packID: preview.aggregate.pack.packID,
      revision: preview.aggregate.pack.revision
    )

    let deletedPack = try await repository.learningPack(
      packID: preview.aggregate.pack.packID,
      revision: preview.aggregate.pack.revision
    )
    let deletedSession = try await repository.sessionRecord(id: completedSession.id)
    let deletedEvent = try await repository.practiceEvent(id: event.id)
    XCTAssertNil(deletedPack)
    XCTAssertNil(deletedSession)
    XCTAssertNil(deletedEvent)
    let summary = try await repository.localDataSummary()
    XCTAssertEqual(summary.learningPackCount, 0)
    XCTAssertEqual(summary.learningUnitCount, 0)
    XCTAssertEqual(summary.memoryItemCount, 0)
    XCTAssertEqual(summary.sessionCount, 0)
    XCTAssertEqual(summary.practiceEventCount, 0)
  }

  func testDeletingImportedTopicRedactsDocumentAndPreservesSiblingTopic() async throws {
    let store = try TemporaryPersistenceStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let original = try LearningPackContractValidator.makePreview(
      from: Data(try Phase06SyntheticLearningPack.english.json().utf8)
    ).document
    let siblingSource = LearningPackSourceDocument(
      id: "source.sibling",
      title: "Sibling synthetic source",
      locator: "Section 2",
      url: "https://example.invalid/phase15/sibling"
    )
    let siblingEvidence = LearningPackEvidenceDocument(
      id: "evidence.sibling",
      sourceID: siblingSource.id,
      locator: "Section 2, paragraph 1",
      excerpt: "Synthetic evidence that must remain."
    )
    let siblingUnit = LearningPackUnitDocument(
      id: "unit.sibling",
      order: 1,
      title: "Sibling topic",
      summary: "Content that must remain after granular deletion.",
      evidenceIDs: [siblingEvidence.id],
      items: [
        LearningPackItemDocument(
          id: "item.sibling",
          kind: .fact,
          prompt: "Sibling prompt",
          answer: "Sibling answer",
          importance: 0.5,
          evidenceIDs: [siblingEvidence.id]
        )
      ]
    )
    let expandedDocument = LearningPackDocument(
      schemaVersion: original.schemaVersion,
      packID: original.packID,
      revision: original.revision,
      title: original.title,
      languages: original.languages,
      learningGoal: original.learningGoal,
      sources: original.sources + [siblingSource],
      evidence: original.evidence + [siblingEvidence],
      units: original.units + [siblingUnit],
      relationships: original.relationships,
      misconceptions: original.misconceptions,
      checksum: LearningPackChecksum(algorithm: "sha256", value: "")
    )
    let preview = try LearningPackContractValidator.makePreview(
      from: expandedDocument.encodedWithComputedChecksum()
    )
    _ = try await repository.importLearningPackRevision(preview.aggregate)

    try await repository.deleteLearningUnitAndHistory(
      unitID: preview.aggregate.units[0].id,
      packID: preview.aggregate.pack.packID,
      revision: preview.aggregate.pack.revision
    )

    let fetchedPack = try await repository.learningPack(
      packID: preview.aggregate.pack.packID,
      revision: preview.aggregate.pack.revision
    )
    let storedPack = try XCTUnwrap(fetchedPack)
    let storedDocument = try XCTUnwrap(storedPack.importedDocument)
    XCTAssertEqual(storedDocument.units, [siblingUnit])
    XCTAssertEqual(storedDocument.evidence, [siblingEvidence])
    XCTAssertEqual(storedDocument.sources, [siblingSource])
    XCTAssertTrue(storedDocument.relationships.isEmpty)
    XCTAssertTrue(storedDocument.misconceptions.isEmpty)
    let retainedUnits = try await repository.learningUnits(
      packID: preview.aggregate.pack.packID,
      revision: preview.aggregate.pack.revision
    )
    XCTAssertEqual(retainedUnits.map(\.title), [siblingUnit.title])

    let encodedStoredDocument = try JSONEncoder().encode(storedDocument)
    _ = try LearningPackContractValidator.makePreview(from: encodedStoredDocument)
    let archive = try await repository.makePortableArchive(scope: .all)
    let archiveText = String(
      decoding: try PortableLearningArchive.encoder().encode(archive), as: UTF8.self)
    XCTAssertFalse(archiveText.contains("What is retrieval practice?"))
    XCTAssertFalse(
      archiveText.contains("Attempting to recall knowledge before looking at the answer."))
    XCTAssertFalse(
      archiveText.contains("Synthetic evidence: effortful recall reinforces later access."))
    XCTAssertTrue(archiveText.contains("Sibling prompt"))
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
