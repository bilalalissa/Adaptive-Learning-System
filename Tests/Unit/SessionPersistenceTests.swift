import Foundation
import XCTest

@testable import AdaptiveLearning

final class SessionPersistenceTests: XCTestCase {
  private let key = Data(repeating: 0x37, count: 32)

  func testEveryTransitionRecoversAtTheExactSavedItemAndStepAfterRepositoryReopen()
    async throws
  {
    let store = try Phase07TemporaryStore()
    defer { store.remove() }
    let fixture = makeFixture()

    do {
      let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
      try await repository.saveUserProfile(fixture.profile)
      try await repository.saveLearningPack(fixture.pack)
      try await repository.saveLearningUnit(fixture.unit)
      try await repository.saveMemoryItem(fixture.item)
      try await repository.saveSessionCheckpoint(
        fixture.runtime.record,
        events: [],
        reviewStates: []
      )
    }

    var runtime = fixture.runtime
    let actions: [SessionAction] = [
      .begin,
      .submitActivation("I know one detail"),
      .continueLearning,
      .submitAnswer("Recalled response"),
      .pause,
      .resume,
      .submitConfidence(70),
      .submitSelfAssessment(.partial),
      .submitCorrection("Corrected response"),
      .submitTransfer("Transfer example"),
      .advance,
    ]

    for (offset, action) in actions.enumerated() {
      try runtime.apply(
        action,
        at: date(offset + 1),
        resumeToken: token(offset + 1)
      )
      let expected = runtime

      do {
        let repository = try SQLiteLearningRepository(
          databaseURL: store.databaseURL,
          keyData: key
        )
        try await repository.saveSessionCheckpoint(
          expected.record,
          events: expected.allEvents,
          reviewStates: expected.allReviewStates
        )
      }

      let reopened = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
      let recoveredCheckpoint = try await reopened.recoverMostRecentSession()
      let recoveredRecord = try XCTUnwrap(recoveredCheckpoint)
      let events = try await reopened.practiceEvents(sessionID: recoveredRecord.id)
      var reviews: [ReviewState] = []
      for item in expected.items {
        if let review = try await reopened.reviewState(memoryItemID: item.id) {
          reviews.append(review)
        }
      }
      runtime = try SessionRuntimeState(
        record: recoveredRecord,
        items: expected.items,
        events: events,
        reviewStates: reviews,
        context: expected.context
      )

      XCTAssertEqual(runtime, expected, "Recovery mismatch after action \(action)")
    }

    XCTAssertEqual(runtime.record.currentStep, .close)
    try runtime.apply(.finish, at: date(20), resumeToken: token(20))
    let terminalRepository = try SQLiteLearningRepository(
      databaseURL: store.databaseURL,
      keyData: key
    )
    try await terminalRepository.saveSessionCheckpoint(
      runtime.record,
      events: runtime.allEvents,
      reviewStates: runtime.allReviewStates
    )
    let clearedCheckpoint = try await terminalRepository.recoverMostRecentSession()
    let storedRecord = try await terminalRepository.sessionRecord(id: runtime.record.id)
    let storedEvents = try await terminalRepository.practiceEvents(sessionID: runtime.record.id)
    let storedReview = try await terminalRepository.reviewState(memoryItemID: fixture.item.id)
    XCTAssertNil(clearedCheckpoint)
    XCTAssertEqual(storedRecord, runtime.record)
    XCTAssertEqual(storedEvents, runtime.allEvents)
    XCTAssertEqual(storedReview, runtime.allReviewStates.first)
  }

  func testRecoveryCanExcludeThePhaseFiveSyntheticVerifierCheckpoint() async throws {
    let store = try Phase07TemporaryStore()
    defer { store.remove() }
    let fixture = makeFixture()
    let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    try await repository.saveUserProfile(fixture.profile)
    try await repository.saveSessionCheckpoint(fixture.runtime.record, events: [])

    let syntheticID = UUID(uuidString: "99999999-0000-0000-0000-000000000001")!
    var synthetic = fixture.runtime.record
    synthetic = SessionRecord(
      id: syntheticID,
      profileID: synthetic.profileID,
      plannedItemIDs: synthetic.plannedItemIDs,
      currentItemIndex: synthetic.currentItemIndex,
      currentStep: synthetic.currentStep,
      status: synthetic.status,
      startedAt: synthetic.startedAt,
      resumeToken: UUID(),
      checkpointSequence: synthetic.checkpointSequence + 1,
      updatedAt: synthetic.updatedAt.addingTimeInterval(60)
    )
    try await repository.saveSessionCheckpoint(synthetic, events: [])

    let newest = try await repository.recoverMostRecentSession()
    let excludingSynthetic = try await repository.recoverMostRecentSession(
      excludingSessionID: syntheticID
    )
    XCTAssertEqual(newest?.id, syntheticID)
    XCTAssertEqual(excludingSynthetic?.id, fixture.runtime.record.id)
  }

  func testUnsubmittedAnswerDraftSurvivesEncryptedRepositoryReopen() async throws {
    let store = try Phase07TemporaryStore()
    defer { store.remove() }
    let fixture = makeFixture()
    var runtime = fixture.runtime
    try runtime.apply(.begin, at: date(1), resumeToken: token(1))
    try runtime.apply(.submitActivation(""), at: date(2), resumeToken: token(2))
    try runtime.apply(.continueLearning, at: date(3), resumeToken: token(3))
    let draftText = "PHASE07_UNSUBMITTED_DRAFT_SENTINEL"
    try runtime.applyDraft(
      SessionDraftUpdate(
        sessionID: runtime.record.id,
        itemID: fixture.item.id,
        field: .answer,
        text: draftText
      ),
      at: date(4),
      resumeToken: token(4)
    )

    do {
      let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
      try await repository.saveUserProfile(fixture.profile)
      try await repository.saveLearningPack(fixture.pack)
      try await repository.saveLearningUnit(fixture.unit)
      try await repository.saveMemoryItem(fixture.item)
      try await repository.saveSessionCheckpoint(
        runtime.record,
        events: runtime.allEvents,
        reviewStates: runtime.allReviewStates
      )
    }

    let reopened = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let recoveredCheckpoint = try await reopened.recoverMostRecentSession()
    let recoveredRecord = try XCTUnwrap(recoveredCheckpoint)
    let events = try await reopened.practiceEvents(sessionID: recoveredRecord.id)
    let recovered = try SessionRuntimeState(
      record: recoveredRecord,
      items: runtime.items,
      events: events,
      context: runtime.context
    )
    XCTAssertEqual(recovered.record.currentStep, .attempt)
    XCTAssertEqual(recovered.currentEvent?.answerText, draftText)
    XCTAssertNil(recovered.referenceAnswer)

    let files = try FileManager.default.contentsOfDirectory(
      at: store.directoryURL,
      includingPropertiesForKeys: [.isRegularFileKey]
    )
    for file in files
    where (try file.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true {
      let bytes = try Data(contentsOf: file)
      XCTAssertNil(
        bytes.range(of: Data(draftText.utf8)), "Draft leaked in \(file.lastPathComponent)")
    }
  }

  func testHandwritingAndSessionCheckpointRecoverTogetherEncrypted() async throws {
    let store = try Phase07TemporaryStore()
    defer { store.remove() }
    let fixture = makeFixture()
    var runtime = fixture.runtime
    try runtime.apply(.begin, at: date(1), resumeToken: token(1))
    try runtime.apply(.submitActivation(""), at: date(2), resumeToken: token(2))
    try runtime.apply(.continueLearning, at: date(3), resumeToken: token(3))

    let artifactID = SessionStableIdentifier.inkArtifactID(
      sessionID: runtime.record.id,
      itemID: fixture.item.id
    )
    let inkSentinel = "PHASE11_ENCRYPTED_INK_SENTINEL"
    let previewSentinel = "PHASE11_ENCRYPTED_PREVIEW_SENTINEL"
    let recognitionSentinel = "PHASE12_APPROVED_RECOGNITION_SENTINEL"
    let update = SessionInkDraftUpdate(
      sessionID: runtime.record.id,
      itemID: fixture.item.id,
      artifactID: artifactID,
      inkData: Data(inkSentinel.utf8),
      previewData: Data(previewSentinel.utf8),
      isEmpty: false,
      language: .arabic,
      retentionPolicy: .keepUntilUserDeletes,
      contentKind: .text,
      recognitionCandidates: [
        InkRecognitionCandidate(text: recognitionSentinel, confidence: 0.76)
      ],
      selectedText: recognitionSentinel,
      recognitionConfidence: 0.76,
      recognitionProvider: "test-local",
      recognitionReviewStatus: .approved,
      recognitionApprovedAt: date(4)
    )
    try runtime.applyInkDraft(update, at: date(4), resumeToken: token(4))
    let event = try XCTUnwrap(runtime.currentEvent)
    let artifact = InkArtifact(
      id: artifactID,
      memoryItemID: fixture.item.id,
      sessionID: runtime.record.id,
      practiceEventID: event.id,
      inkData: update.inkData,
      previewData: update.previewData,
      recognitionCandidates: update.recognitionCandidates.map(\.text),
      recognitionCandidateDetails: update.recognitionCandidates,
      selectedText: update.selectedText,
      recognitionConfidence: update.recognitionConfidence,
      contentKind: update.contentKind,
      recognitionProvider: update.recognitionProvider,
      recognitionReviewStatus: update.recognitionReviewStatus,
      recognitionApprovedAt: update.recognitionApprovedAt,
      languages: [.arabic],
      retentionPolicy: update.retentionPolicy,
      updatedAt: date(4)
    )

    do {
      let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
      try await repository.saveUserProfile(fixture.profile)
      try await repository.saveLearningPack(fixture.pack)
      try await repository.saveLearningUnit(fixture.unit)
      try await repository.saveMemoryItem(fixture.item)
      try await repository.saveSessionCheckpoint(
        runtime.record,
        events: runtime.allEvents,
        reviewStates: runtime.allReviewStates,
        inkArtifacts: [artifact],
        deletingInkArtifactIDs: []
      )
    }

    let reopened = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let recoveredCheckpoint = try await reopened.recoverMostRecentSession()
    let recoveredRecord = try XCTUnwrap(recoveredCheckpoint)
    let recoveredEvents = try await reopened.practiceEvents(sessionID: recoveredRecord.id)
    let recoveredArtifacts = try await reopened.inkArtifacts(sessionID: recoveredRecord.id)
    XCTAssertEqual(recoveredEvents.first?.inkArtifactID, artifactID)
    XCTAssertEqual(recoveredArtifacts, [artifact])
    XCTAssertEqual(recoveredArtifacts.first?.practiceEventID, recoveredEvents.first?.id)
    XCTAssertEqual(recoveredEvents.first?.approvedRecognitionText, recognitionSentinel)
    XCTAssertEqual(recoveredEvents.first?.handwritingReviewStatus, .approved)

    try await reopened.saveSessionCheckpoint(
      runtime.record,
      events: runtime.allEvents,
      reviewStates: runtime.allReviewStates,
      inkArtifacts: [],
      deletingInkArtifactIDs: [artifact.id]
    )
    let deletedArtifact = try await reopened.inkArtifact(id: artifact.id)
    let eventAfterArtifactDeletion = try await reopened.practiceEvent(id: event.id)
    XCTAssertNil(deletedArtifact)
    XCTAssertEqual(
      eventAfterArtifactDeletion?.inkArtifactID,
      artifact.id,
      "Deleting retained strokes must preserve the historical fact that handwriting was used"
    )
    XCTAssertEqual(
      eventAfterArtifactDeletion?.approvedRecognitionText,
      recognitionSentinel,
      "Approved text remains part of the learning event when only the ink artifact is deleted"
    )

    for file in try FileManager.default.contentsOfDirectory(
      at: store.directoryURL,
      includingPropertiesForKeys: [.isRegularFileKey]
    ) where (try file.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true {
      let bytes = try Data(contentsOf: file)
      XCTAssertNil(bytes.range(of: Data(inkSentinel.utf8)))
      XCTAssertNil(bytes.range(of: Data(previewSentinel.utf8)))
      XCTAssertNil(bytes.range(of: Data(recognitionSentinel.utf8)))
    }
  }

  func testPhaseEightDepthAndDayChoiceSurviveEncryptedRepositoryReopen() async throws {
    let store = try Phase07TemporaryStore()
    defer { store.remove() }
    let fixture = makeFixture()
    var session = fixture.runtime.record
    session.sessionDepth = .micro
    let restDateKey = "2099-12-31"
    let settings = AppSettings(
      preferredSessionDepth: .deep,
      studyDayOverrides: [
        StudyDayOverride(
          dateKey: restDateKey,
          kind: .plannedRest,
          updatedAt: date(1)
        )
      ],
      updatedAt: date(1)
    )

    do {
      let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
      try await repository.saveUserProfile(fixture.profile)
      try await repository.saveSessionCheckpoint(session, events: [])
      try await repository.saveAppSettings(settings)
    }

    let reopened = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let recoveredSession = try await reopened.recoverMostRecentSession()
    let recoveredSettings = try await reopened.appSettings(id: settings.id)
    XCTAssertEqual(recoveredSession?.sessionDepth, .micro)
    XCTAssertEqual(recoveredSettings?.preferredSessionDepth, .deep)
    XCTAssertEqual(recoveredSettings?.studyDayOverrides, settings.studyDayOverrides)

    let files = try FileManager.default.contentsOfDirectory(
      at: store.directoryURL,
      includingPropertiesForKeys: [.isRegularFileKey]
    )
    for file in files
    where (try file.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true {
      let bytes = try Data(contentsOf: file)
      XCTAssertNil(bytes.range(of: Data(restDateKey.utf8)))
      XCTAssertNil(bytes.range(of: Data("plannedRest".utf8)))
    }
  }

  func testPhaseNinePlanningLimitsAndEnergySurviveEncryptedRepositoryReopen() async throws {
    let store = try Phase07TemporaryStore()
    defer { store.remove() }
    let energyDateKey = "2099-12-30"
    let settings = AppSettings(
      dailyStudyLimitMinutes: 45,
      dailyNewItemLimit: 5,
      dailyReviewItemLimit: 20,
      studyDayEnergyPreferences: [
        StudyDayEnergyPreference(
          dateKey: energyDateKey,
          energy: .low,
          updatedAt: date(2)
        )
      ],
      updatedAt: date(2)
    )

    do {
      let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
      try await repository.saveAppSettings(settings)
    }

    let reopened = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let recovered = try await reopened.appSettings(id: settings.id)
    XCTAssertEqual(recovered?.dailyStudyLimitMinutes, 45)
    XCTAssertEqual(recovered?.dailyNewItemLimit, 5)
    XCTAssertEqual(recovered?.dailyReviewItemLimit, 20)
    XCTAssertEqual(recovered?.studyDayEnergyPreferences, settings.studyDayEnergyPreferences)

    let files = try FileManager.default.contentsOfDirectory(
      at: store.directoryURL,
      includingPropertiesForKeys: [.isRegularFileKey]
    )
    for file in files
    where (try file.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true {
      let bytes = try Data(contentsOf: file)
      XCTAssertNil(bytes.range(of: Data(energyDateKey.utf8)))
      XCTAssertNil(bytes.range(of: Data("low".utf8)))
    }
  }

  func testPhaseThirteenAssessmentAndPoliciesSurviveEncryptedRepositoryReopen() async throws {
    let store = try Phase07TemporaryStore()
    defer { store.remove() }
    let fixture = makeFixture()
    var event = Phase05SyntheticFixtures.make().event
    event = PracticeEvent(
      id: event.id,
      sessionID: fixture.runtime.record.id,
      memoryItemID: fixture.item.id,
      occurredAt: event.occurredAt,
      answerText: "PHASE13_PRIVATE_RESPONSE_SENTINEL",
      score: 0.5,
      confidenceBeforeFeedback: 85,
      behavior: PracticeBehaviorMetadata(
        inputMode: .keyboard,
        responseLatencyMilliseconds: 0,
        hintCount: 2
      ),
      selfAssessment: .incorrect,
      semanticAssessment: SemanticAssessmentResult(
        score: 0.5,
        matchedPoints: ["exact transition"],
        missingPoints: ["encrypted checkpoint"],
        misconceptions: [],
        unsupportedClaims: [],
        feedback: "Partially matched.",
        correction: "The exact item and transition survive.",
        evidence: [],
        confidence: 0.8
      ),
      semanticAssessmentAudit: SemanticAssessmentAuditMetadata(
        assessmentID: UUID(),
        requestFingerprint: String(repeating: "c", count: 64),
        sessionID: fixture.runtime.record.id,
        itemID: fixture.item.id,
        attemptID: event.id,
        providerID: "local-test",
        providerVersion: "1",
        route: .onDevice,
        cloudConsentReceiptID: nil,
        sensitivity: .standard,
        startedAt: date(3),
        completedAt: date(4),
        validationVersion: SemanticAssessmentAuditMetadata.currentValidationVersion
      ),
      semanticHintLevelUsed: 2,
      semanticAssessmentOverride: SemanticAssessmentOverride(
        providerSuggestion: .partial,
        learnerSelection: .incorrect,
        recordedAt: date(5)
      )
    )
    try event.validate()
    let settings = AppSettings(
      cloudAssessmentPolicy: .askEveryTime,
      sensitiveContentPolicy: .alwaysLocal,
      updatedAt: date(5)
    )

    do {
      let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
      try await repository.saveUserProfile(fixture.profile)
      try await repository.saveLearningPack(fixture.pack)
      try await repository.saveLearningUnit(fixture.unit)
      try await repository.saveMemoryItem(fixture.item)
      try await repository.saveSessionCheckpoint(fixture.runtime.record, events: [event])
      try await repository.saveAppSettings(settings)
    }

    let reopened = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let recoveredEvents = try await reopened.practiceEvents(sessionID: fixture.runtime.record.id)
    let recoveredSettings = try await reopened.appSettings(id: settings.id)
    XCTAssertEqual(recoveredEvents, [event])
    XCTAssertEqual(recoveredSettings?.cloudAssessmentPolicy, .askEveryTime)
    XCTAssertEqual(recoveredSettings?.sensitiveContentPolicy, .alwaysLocal)

    for file in try FileManager.default.contentsOfDirectory(
      at: store.directoryURL,
      includingPropertiesForKeys: [.isRegularFileKey]
    ) where (try file.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true {
      let bytes = try Data(contentsOf: file)
      XCTAssertNil(bytes.range(of: Data("PHASE13_PRIVATE_RESPONSE_SENTINEL".utf8)))
      XCTAssertNil(bytes.range(of: Data("The exact item and transition survive.".utf8)))
    }
  }

  func testPhaseFourteenRenewalPreferencesAndSafeAuditSurviveEncryptedRepositoryReopen()
    async throws
  {
    let store = try Phase07TemporaryStore()
    defer { store.remove() }
    let buildSentinel = "PHASE14_PRIVATE_BUILD_SENTINEL"
    let event = RenewalAuditEvent(
      id: UUID(uuidString: "66000000-0000-0000-0000-000000000001")!,
      requestedAt: date(1),
      completedAt: date(2),
      resultCode: .success,
      authorization: .oneTap,
      previousBuildID: "13",
      installedBuildID: buildSentinel,
      signatureExpirationDate: date(3)
    )
    let settings = AppSettings(
      renewalWarningsEnabled: true,
      renewalStandingAuthorization: true,
      renewalAuditEvents: [event],
      updatedAt: date(4)
    )

    do {
      let repository = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
      try await repository.saveAppSettings(settings)
    }

    let reopened = try SQLiteLearningRepository(databaseURL: store.databaseURL, keyData: key)
    let recovered = try await reopened.appSettings(id: settings.id)
    XCTAssertEqual(recovered?.renewalWarningsEnabled, true)
    XCTAssertEqual(recovered?.renewalStandingAuthorization, true)
    XCTAssertEqual(recovered?.renewalAuditEvents, [event])

    for file in try FileManager.default.contentsOfDirectory(
      at: store.directoryURL,
      includingPropertiesForKeys: [.isRegularFileKey]
    ) where (try file.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true {
      let bytes = try Data(contentsOf: file)
      XCTAssertNil(bytes.range(of: Data(buildSentinel.utf8)))
    }
  }

  private func makeFixture() -> (
    profile: UserProfile,
    pack: LearningPack,
    unit: LearningUnit,
    item: MemoryItem,
    runtime: SessionRuntimeState
  ) {
    let profile = UserProfile(
      id: UUID(uuidString: "61000000-0000-0000-0000-000000000001")!,
      displayName: "Phase 07 local learner",
      createdAt: date(0),
      updatedAt: date(0)
    )
    let pack = LearningPack(
      packID: "phase07-persistence-pack",
      revision: 1,
      title: "Phase 07 persistence",
      learningGoal: "Recover every transition",
      languages: [.english],
      createdAt: date(0),
      updatedAt: date(0)
    )
    let unit = LearningUnit(
      id: UUID(uuidString: "62000000-0000-0000-0000-000000000001")!,
      packID: pack.packID,
      packRevision: pack.revision,
      order: 0,
      title: "Recovery",
      summary: "Every transition is atomically checkpointed.",
      updatedAt: date(0)
    )
    let item = MemoryItem(
      id: UUID(uuidString: "63000000-0000-0000-0000-000000000001")!,
      unitID: unit.id,
      prompt: "What must survive a restart?",
      answer: "The exact item and transition.",
      importance: 1,
      updatedAt: date(0)
    )
    let record = SessionRecord(
      id: UUID(uuidString: "64000000-0000-0000-0000-000000000001")!,
      profileID: profile.id,
      plannedItemIDs: [item.id],
      currentStep: .prepare,
      status: .active,
      startedAt: date(0),
      resumeToken: token(0),
      checkpointSequence: 0,
      updatedAt: date(0),
      packID: pack.packID,
      packRevision: pack.revision
    )
    let runtime = try! SessionRuntimeState(
      record: record,
      items: [item],
      context: SessionLearningContext(
        packTitle: pack.title,
        learningGoal: pack.learningGoal,
        unitSummaries: [unit.summary]
      )
    )
    return (profile, pack, unit, item, runtime)
  }

  private func date(_ second: Int) -> Date {
    Date(timeIntervalSince1970: 1_810_000_000 + Double(second))
  }

  private func token(_ second: Int) -> UUID {
    UUID(uuidString: String(format: "65000000-0000-0000-0000-%012d", second + 1))!
  }
}

private struct Phase07TemporaryStore {
  let directoryURL: URL
  let databaseURL: URL

  init() throws {
    directoryURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("phase-07-tests-\(UUID().uuidString)", isDirectory: true)
    databaseURL = directoryURL.appendingPathComponent("learning.sqlite3")
    try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
  }

  func remove() {
    try? FileManager.default.removeItem(at: directoryURL)
  }
}
