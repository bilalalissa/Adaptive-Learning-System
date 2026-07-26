import Foundation
import XCTest

@testable import AdaptiveLearning

final class LearningDomainModelTests: XCTestCase {
  func testRequiredDomainModelsRoundTripWithoutLosingSyntheticData() throws {
    let fixtures = Phase05SyntheticFixtures.make()
    let encoder = JSONEncoder()
    let decoder = JSONDecoder()

    XCTAssertEqual(
      try decoder.decode(UserProfile.self, from: encoder.encode(fixtures.profile)), fixtures.profile
    )
    XCTAssertEqual(
      try decoder.decode(LearningPack.self, from: encoder.encode(fixtures.pack)), fixtures.pack)
    XCTAssertEqual(
      try decoder.decode(LearningUnit.self, from: encoder.encode(fixtures.unit)), fixtures.unit)
    XCTAssertEqual(
      try decoder.decode(MemoryItem.self, from: encoder.encode(fixtures.item)), fixtures.item)
    XCTAssertEqual(
      try decoder.decode(SessionRecord.self, from: encoder.encode(fixtures.session)),
      fixtures.session)
    XCTAssertEqual(
      try decoder.decode(PracticeEvent.self, from: encoder.encode(fixtures.event)), fixtures.event)
    XCTAssertEqual(
      try decoder.decode(ReviewState.self, from: encoder.encode(fixtures.review)), fixtures.review)
    XCTAssertEqual(
      try decoder.decode(InkArtifact.self, from: encoder.encode(fixtures.ink)), fixtures.ink)
    XCTAssertEqual(
      try decoder.decode(AppSettings.self, from: encoder.encode(fixtures.settings)),
      fixtures.settings)
  }

  func testBehaviorMetadataCannotContainAnswerText() throws {
    let event = Phase05SyntheticFixtures.make().event
    let behaviorData = try JSONEncoder().encode(event.behavior)
    let behaviorJSON = try XCTUnwrap(String(data: behaviorData, encoding: .utf8))
    let behaviorObject = try XCTUnwrap(
      JSONSerialization.jsonObject(with: behaviorData) as? [String: Any]
    )

    XCTAssertNil(behaviorObject["answerText"])
    XCTAssertFalse(behaviorJSON.contains("SYNTHETIC_PRACTICE_ANSWER_SENTINEL"))
    XCTAssertEqual(event.answerText, "SYNTHETIC_PRACTICE_ANSWER_SENTINEL")
  }

  func testDomainInvariantsRejectInvalidAdaptiveState() {
    var item = Phase05SyntheticFixtures.make().item
    item.importance = 1.1
    XCTAssertThrowsError(try item.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidImportance)
    }

    var settings = Phase05SyntheticFixtures.make().settings
    settings.dailyStudyLimitMinutes = 0
    XCTAssertThrowsError(try settings.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidStudyLimit)
    }

    settings.dailyStudyLimitMinutes = 30
    settings.dailyNewItemLimit = -1
    XCTAssertThrowsError(try settings.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidDailyPlanLimits)
    }

    settings.dailyNewItemLimit = 3
    settings.studyDayOverrides = [
      StudyDayOverride(
        dateKey: "2026-07-26",
        kind: .plannedRest,
        updatedAt: Date()
      ),
      StudyDayOverride(
        dateKey: "2026-07-26",
        kind: .deferred,
        updatedAt: Date()
      ),
    ]
    XCTAssertThrowsError(try settings.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidStudyDayOverrides)
    }

    var event = Phase05SyntheticFixtures.make().event
    event.learningCompletedAt = event.occurredAt
    event.scheduledIntervalDays = nil
    event.scheduledReviewAt = nil
    XCTAssertThrowsError(try event.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidSchedulingDecision)
    }

    var session = Phase05SyntheticFixtures.make().session
    session.checkpointSequence = SessionRecord.maximumCheckpointSequence + 1
    XCTAssertThrowsError(try session.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidCheckpointSequence)
    }

    var review = Phase05SyntheticFixtures.make().review
    review.lapseCount = ReviewState.maximumLapseCount + 1
    XCTAssertThrowsError(try review.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidReviewInterval)
    }

    event = Phase05SyntheticFixtures.make().event
    event.behavior.hintCount = PracticeBehaviorMetadata.maximumHintCount + 1
    XCTAssertThrowsError(try event.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidBehaviorValue)
    }
  }

  func testPersistedStringIdentifiersRejectControlCharacters() {
    let invalidPack = LearningPack(
      packID: "pack\u{0}suffix",
      revision: 1,
      title: "Invalid",
      learningGoal: "Validate imported identifiers",
      languages: [.english]
    )
    XCTAssertThrowsError(try invalidPack.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .emptyIdentifier)
    }

    let invalidSettings = AppSettings(id: "settings\u{0}suffix")
    XCTAssertThrowsError(try invalidSettings.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .emptyIdentifier)
    }
  }

  func testInkArtifactStorageLimitsAcceptBoundariesAndRejectOversizedPayloads() throws {
    var artifact = Phase05SyntheticFixtures.make().ink
    artifact.inkData = Data(
      repeating: 0xA1,
      count: InkArtifactStorageLimits.maximumInkByteCount
    )
    artifact.previewData = Data(
      repeating: 0xB2,
      count: InkArtifactStorageLimits.maximumPreviewByteCount
    )
    XCTAssertNoThrow(try artifact.validate())

    artifact.inkData = Data(
      repeating: 0xA1,
      count: InkArtifactStorageLimits.maximumInkByteCount + 1
    )
    XCTAssertThrowsError(try artifact.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .inkArtifactTooLarge)
    }

    artifact.inkData = Data([0x01])
    artifact.previewData = Data(
      repeating: 0xB2,
      count: InkArtifactStorageLimits.maximumPreviewByteCount + 1
    )
    XCTAssertThrowsError(try artifact.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .inkPreviewTooLarge)
    }
  }

  func testPhaseFiveLearningPackPayloadDecodesWithoutPhaseSixOptionalFields() throws {
    let original = Phase05SyntheticFixtures.make().pack
    let encoded = try JSONEncoder().encode(original)
    var object = try XCTUnwrap(
      JSONSerialization.jsonObject(with: encoded) as? [String: Any]
    )
    object.removeValue(forKey: "importedDocument")
    object.removeValue(forKey: "libraryState")
    let legacyData = try JSONSerialization.data(withJSONObject: object)

    let decoded = try JSONDecoder().decode(LearningPack.self, from: legacyData)

    XCTAssertEqual(decoded.packID, original.packID)
    XCTAssertEqual(decoded.revision, original.revision)
    XCTAssertNil(decoded.importedDocument)
    XCTAssertNil(decoded.libraryState)
  }

  func testPhaseFiveSessionPayloadsDecodeWithoutPhaseSevenOptionalFields() throws {
    let fixtures = Phase05SyntheticFixtures.make()

    let sessionData = try removing(
      keys: ["packID", "packRevision", "activationText", "sessionDepth"],
      from: JSONEncoder().encode(fixtures.session)
    )
    let eventData = try removing(
      keys: [
        "selfAssessment", "correctionText", "transferText", "scheduledIntervalDays",
        "scheduledReviewAt", "skippedAt",
      ],
      from: JSONEncoder().encode(fixtures.event)
    )

    let session = try JSONDecoder().decode(SessionRecord.self, from: sessionData)
    let event = try JSONDecoder().decode(PracticeEvent.self, from: eventData)
    XCTAssertEqual(session.id, fixtures.session.id)
    XCTAssertNil(session.packID)
    XCTAssertNil(session.packRevision)
    XCTAssertNil(session.activationText)
    XCTAssertNil(session.sessionDepth)
    XCTAssertEqual(event.id, fixtures.event.id)
    XCTAssertNil(event.selfAssessment)
    XCTAssertNil(event.correctionText)
    XCTAssertNil(event.transferText)
    XCTAssertNil(event.scheduledIntervalDays)
    XCTAssertNil(event.scheduledReviewAt)
    XCTAssertNil(event.skippedAt)
  }

  func testPhaseFiveSettingsPayloadDecodesWithoutPhaseEightPlanningFields() throws {
    let fixtures = Phase05SyntheticFixtures.make()
    let settingsData = try removing(
      keys: ["preferredSessionDepth", "studyDayOverrides"],
      from: JSONEncoder().encode(fixtures.settings)
    )

    let settings = try JSONDecoder().decode(AppSettings.self, from: settingsData)

    XCTAssertEqual(settings.id, fixtures.settings.id)
    XCTAssertNil(settings.preferredSessionDepth)
    XCTAssertNil(settings.studyDayOverrides)
  }

  func testAutomaticLearningLanguagePreferencesRoundTripWithoutChangingInterfaceLanguage() throws {
    let settings = AppSettings(
      interfaceLanguage: .arabic,
      contentLanguage: .automatic,
      answerLanguage: .automatic,
      feedbackLanguage: .automatic
    )

    let decoded = try JSONDecoder().decode(
      AppSettings.self,
      from: JSONEncoder().encode(settings)
    )

    XCTAssertEqual(decoded.interfaceLanguage, .arabic)
    XCTAssertEqual(decoded.contentLanguage, .automatic)
    XCTAssertEqual(decoded.answerLanguage, .automatic)
    XCTAssertEqual(decoded.feedbackLanguage, .automatic)
  }

  func testOlderSettingsPayloadDecodesWithoutPhaseNinePlanningFields() throws {
    var original = Phase05SyntheticFixtures.make().settings
    original.dailyNewItemLimit = 3
    original.dailyReviewItemLimit = 10
    original.studyDayEnergyPreferences = [
      StudyDayEnergyPreference(
        dateKey: "2026-07-21",
        energy: .steady,
        updatedAt: original.updatedAt
      )
    ]
    let legacyData = try removing(
      keys: ["dailyNewItemLimit", "dailyReviewItemLimit", "studyDayEnergyPreferences"],
      from: JSONEncoder().encode(original)
    )

    let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyData)

    XCTAssertNil(decoded.dailyNewItemLimit)
    XCTAssertNil(decoded.dailyReviewItemLimit)
    XCTAssertNil(decoded.studyDayEnergyPreferences)
  }

  func testPhaseElevenHandwritingPayloadsDecodeWithoutRecognitionReviewFields() throws {
    let fixtures = Phase05SyntheticFixtures.make()
    let eventData = try removing(
      keys: [
        "approvedRecognitionText", "handwritingContentKind", "handwritingReviewStatus",
      ],
      from: JSONEncoder().encode(fixtures.event)
    )
    let artifactData = try removing(
      keys: [
        "recognitionCandidateDetails", "contentKind", "recognitionProvider",
        "recognitionReviewStatus", "recognitionApprovedAt",
      ],
      from: JSONEncoder().encode(fixtures.ink)
    )

    let event = try JSONDecoder().decode(PracticeEvent.self, from: eventData)
    let artifact = try JSONDecoder().decode(InkArtifact.self, from: artifactData)

    XCTAssertNil(event.approvedRecognitionText)
    XCTAssertNil(event.handwritingContentKind)
    XCTAssertNil(event.handwritingReviewStatus)
    XCTAssertNil(artifact.recognitionCandidateDetails)
    XCTAssertNil(artifact.contentKind)
    XCTAssertNil(artifact.recognitionReviewStatus)
  }

  func testPhaseTwelvePayloadsDecodeWithoutPhaseThirteenAssessmentFields() throws {
    let fixtures = Phase05SyntheticFixtures.make()
    let eventData = try removing(
      keys: [
        "semanticAssessment", "semanticAssessmentAudit", "semanticHintLevelUsed",
        "semanticAssessmentOverride",
      ],
      from: JSONEncoder().encode(fixtures.event)
    )
    let settingsData = try removing(
      keys: ["cloudAssessmentPolicy", "sensitiveContentPolicy"],
      from: JSONEncoder().encode(fixtures.settings)
    )

    let event = try JSONDecoder().decode(PracticeEvent.self, from: eventData)
    let settings = try JSONDecoder().decode(AppSettings.self, from: settingsData)

    XCTAssertNil(event.semanticAssessment)
    XCTAssertNil(event.semanticAssessmentAudit)
    XCTAssertNil(event.semanticHintLevelUsed)
    XCTAssertNil(event.semanticAssessmentOverride)
    XCTAssertNil(settings.cloudAssessmentPolicy)
    XCTAssertNil(settings.sensitiveContentPolicy)
  }

  func testPhaseThirteenSettingsPayloadDecodesWithoutRenewalBridgeFields() throws {
    let fixtures = Phase05SyntheticFixtures.make()
    let settingsData = try removing(
      keys: [
        "renewalWarningsEnabled", "renewalStandingAuthorization", "renewalAuditEvents",
      ],
      from: JSONEncoder().encode(fixtures.settings)
    )

    let settings = try JSONDecoder().decode(AppSettings.self, from: settingsData)

    XCTAssertNil(settings.renewalWarningsEnabled)
    XCTAssertNil(settings.renewalStandingAuthorization)
    XCTAssertNil(settings.renewalAuditEvents)
  }

  func testSemanticAssessmentAuditContainsNoLearnerOrReferenceAnswerText() throws {
    let fixtures = Phase05SyntheticFixtures.make()
    let sentinel = "PHASE13_PRIVATE_ANSWER_SENTINEL"
    let audit = SemanticAssessmentAuditMetadata(
      assessmentID: UUID(),
      requestFingerprint: String(repeating: "a", count: 64),
      sessionID: fixtures.event.sessionID,
      itemID: fixtures.event.memoryItemID,
      attemptID: fixtures.event.id,
      providerID: "local-test",
      providerVersion: "1",
      route: .onDevice,
      cloudConsentReceiptID: nil,
      sensitivity: .standard,
      startedAt: fixtures.event.occurredAt,
      completedAt: fixtures.event.occurredAt,
      validationVersion: SemanticAssessmentAuditMetadata.currentValidationVersion
    )

    let auditData = try JSONEncoder().encode(audit)
    let auditJSON = try XCTUnwrap(String(data: auditData, encoding: .utf8))

    XCTAssertFalse(auditJSON.contains(sentinel))
    XCTAssertFalse(auditJSON.contains("answerText"))
    XCTAssertFalse(auditJSON.contains("referenceAnswer"))
    XCTAssertFalse(auditJSON.contains("response"))
  }

  func testSemanticAssessmentValidationRejectsMismatchedAuditAndInvalidStoredResult() throws {
    let fixtures = Phase05SyntheticFixtures.make()
    var event = fixtures.event
    event.semanticAssessment = SemanticAssessmentResult(
      score: 0.5,
      matchedPoints: ["retrieval"],
      missingPoints: ["durability"],
      misconceptions: [],
      unsupportedClaims: [],
      feedback: "Partially matched.",
      correction: "Retrieval strengthens durable learning.",
      evidence: [],
      confidence: 0.8
    )
    event.semanticAssessmentAudit = SemanticAssessmentAuditMetadata(
      assessmentID: UUID(),
      requestFingerprint: String(repeating: "b", count: 64),
      sessionID: UUID(),
      itemID: event.memoryItemID,
      attemptID: event.id,
      providerID: "local-test",
      providerVersion: "1",
      route: .onDevice,
      cloudConsentReceiptID: nil,
      sensitivity: .standard,
      startedAt: event.occurredAt,
      completedAt: event.occurredAt,
      validationVersion: SemanticAssessmentAuditMetadata.currentValidationVersion
    )

    XCTAssertThrowsError(try event.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidAssessmentAudit)
    }

    event.semanticAssessmentAudit = nil
    event.semanticAssessment = SemanticAssessmentResult(
      score: 1.2,
      matchedPoints: [],
      missingPoints: [],
      misconceptions: [],
      unsupportedClaims: [],
      feedback: "Invalid score.",
      correction: "Correction.",
      evidence: [],
      confidence: 0.8
    )
    XCTAssertThrowsError(try event.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidSemanticAssessment)
    }
  }

  func testRecognitionReviewValidationRejectsFlattenedDrawingAndUnapprovedText() throws {
    var artifact = Phase05SyntheticFixtures.make().ink
    artifact.contentKind = .drawing
    artifact.selectedText = "unreliable flattening"
    artifact.recognitionReviewStatus = .approved
    artifact.recognitionApprovedAt = Date()
    XCTAssertThrowsError(try artifact.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidRecognitionReview)
    }

    var event = Phase05SyntheticFixtures.make().event
    event.inkArtifactID = artifact.id
    event.handwritingContentKind = .text
    event.handwritingReviewStatus = .approved
    event.approvedRecognitionText = nil
    XCTAssertThrowsError(try event.validate()) { error in
      XCTAssertEqual(error as? DomainValidationError, .invalidRecognitionReview)
    }
  }

  private func removing(keys: [String], from data: Data) throws -> Data {
    var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    for key in keys {
      object.removeValue(forKey: key)
    }
    return try JSONSerialization.data(withJSONObject: object)
  }
}
