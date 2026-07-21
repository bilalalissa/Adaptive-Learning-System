import Foundation
import XCTest

@testable import AdaptiveLearning

final class LearningPackImportRepositoryTests: XCTestCase {
  private let key = Data(repeating: 0x61, count: 32)

  func testImportIsAtomicAndExactDuplicatePerformsNoWrite() async throws {
    let store = try Phase06TemporaryStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let preview = try makePreview(.english)

    let firstOutcome = try await repository.importLearningPackRevision(preview.aggregate)
    let generationAfterFirstImport = try await repository.writeGeneration()
    let duplicateOutcome = try await repository.importLearningPackRevision(preview.aggregate)
    let generationAfterDuplicate = try await repository.writeGeneration()

    XCTAssertEqual(firstOutcome, .imported)
    XCTAssertEqual(duplicateOutcome, .duplicate)
    XCTAssertEqual(generationAfterFirstImport, 1)
    XCTAssertEqual(generationAfterDuplicate, generationAfterFirstImport)
    let storedPacks = try await repository.allLearningPacks()
    let storedUnits = try await repository.learningUnits(packID: "phase06.english", revision: 1)
    let storedItems = try await repository.memoryItems(unitID: preview.aggregate.units[0].id)
    XCTAssertEqual(storedPacks.count, 1)
    XCTAssertEqual(storedUnits.count, preview.unitCount)
    XCTAssertEqual(storedItems.count, preview.itemCount)
  }

  func testReusedRevisionWithDifferentChecksumIsRejectedWithoutMutation() async throws {
    let store = try Phase06TemporaryStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let original = try makePreview(.mixed)
    let conflict = try LearningPackContractValidator.makePreview(
      from: Data(try Phase06SyntheticLearningPack.conflictingMixedRevisionOneJSON().utf8)
    )
    _ = try await repository.importLearningPackRevision(original.aggregate)
    let generationBeforeConflict = try await repository.writeGeneration()

    do {
      _ = try await repository.importLearningPackRevision(conflict.aggregate)
      XCTFail("A reused revision with changed content must fail")
    } catch {
      XCTAssertEqual(
        error as? LearningRepositoryError,
        .learningPackRevisionConflict(packID: "phase06.mixed", revision: 1)
      )
    }

    let generationAfterConflict = try await repository.writeGeneration()
    let packsAfterConflict = try await repository.allLearningPacks()
    XCTAssertEqual(generationAfterConflict, generationBeforeConflict)
    XCTAssertEqual(packsAfterConflict.count, 1)
  }

  func testNewRevisionPreservesPriorItemsAndPracticeAttempts() async throws {
    let store = try Phase06TemporaryStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let first = try makePreview(.mixed)
    let second = try makePreview(.mixedRevision2)
    _ = try await repository.importLearningPackRevision(first.aggregate)

    let profile = UserProfile(displayName: "Phase 06 synthetic profile")
    try await repository.saveUserProfile(profile)
    let session = SessionRecord(
      profileID: profile.id,
      plannedItemIDs: [first.aggregate.items[0].id]
    )
    try await repository.saveSessionRecord(session)
    let event = PracticeEvent(
      sessionID: session.id,
      memoryItemID: first.aggregate.items[0].id,
      answerText: "Synthetic retained attempt",
      score: 1,
      confidenceBeforeFeedback: 80,
      behavior: PracticeBehaviorMetadata(
        inputMode: .keyboard,
        responseLatencyMilliseconds: 900
      )
    )
    try await repository.savePracticeEvent(event)

    let revisionOutcome = try await repository.importLearningPackRevision(second.aggregate)

    let revisions = try await repository.learningPackRevisions(packID: "phase06.mixed")
    let storedEvent = try await repository.practiceEvent(id: event.id)
    let storedPriorItem = try await repository.memoryItem(id: first.aggregate.items[0].id)
    XCTAssertEqual(revisionOutcome, .imported)
    XCTAssertEqual(revisions.map(\.revision), [1, 2])
    XCTAssertEqual(storedEvent?.id, event.id)
    XCTAssertEqual(storedEvent?.sessionID, event.sessionID)
    XCTAssertEqual(storedEvent?.memoryItemID, event.memoryItemID)
    XCTAssertEqual(storedEvent?.answerText, event.answerText)
    XCTAssertEqual(storedEvent?.score, event.score)
    XCTAssertEqual(storedEvent?.confidenceBeforeFeedback, event.confidenceBeforeFeedback)
    XCTAssertEqual(storedEvent?.behavior, event.behavior)
    XCTAssertEqual(
      storedEvent?.occurredAt.timeIntervalSince1970 ?? 0,
      event.occurredAt.timeIntervalSince1970,
      accuracy: 0.001
    )
    XCTAssertEqual(storedPriorItem?.id, first.aggregate.items[0].id)
    XCTAssertEqual(storedPriorItem?.unitID, first.aggregate.items[0].unitID)
    XCTAssertEqual(storedPriorItem?.prompt, first.aggregate.items[0].prompt)
    XCTAssertEqual(storedPriorItem?.answer, first.aggregate.items[0].answer)
    XCTAssertEqual(storedPriorItem?.importance, first.aggregate.items[0].importance)
    XCTAssertEqual(
      storedPriorItem?.updatedAt.timeIntervalSince1970 ?? 0,
      first.aggregate.items[0].updatedAt.timeIntervalSince1970,
      accuracy: 0.001
    )
    XCTAssertNotEqual(first.aggregate.items[0].id, second.aggregate.items[0].id)
  }

  func testImportedContentAndEvidenceAreAbsentFromSnapshotPlaintext() async throws {
    let store = try Phase06TemporaryStore()
    defer { store.remove() }
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let preview = try makePreview(.english)
    _ = try await repository.importLearningPackRevision(preview.aggregate)
    try await repository.exportSnapshot(to: store.snapshotURL)

    let bytes = try Data(contentsOf: store.snapshotURL)
    for sentinel in [
      "Evidence-Based Recall",
      "What is retrieval practice?",
      "Synthetic evidence: effortful recall reinforces later access.",
    ] {
      XCTAssertNil(bytes.range(of: Data(sentinel.utf8)), "Found plaintext sentinel: \(sentinel)")
    }
  }

  private func makePreview(
    _ sample: Phase06SyntheticLearningPack
  ) throws -> LearningPackImportPreview {
    try LearningPackContractValidator.makePreview(from: Data(try sample.json().utf8))
  }
}

private struct Phase06TemporaryStore {
  let directoryURL: URL
  let databaseURL: URL
  let snapshotURL: URL

  init() throws {
    directoryURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("phase-06-tests-\(UUID().uuidString)", isDirectory: true)
    databaseURL = directoryURL.appendingPathComponent("learning.sqlite3")
    snapshotURL = directoryURL.appendingPathComponent("snapshot.sqlite3")
    try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
  }

  func remove() {
    try? FileManager.default.removeItem(at: directoryURL)
  }
}
