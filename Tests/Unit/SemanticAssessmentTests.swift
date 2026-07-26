import XCTest

@testable import AdaptiveLearning

final class SemanticAssessmentTests: XCTestCase {
  func testLocalProviderRecognizesParaphraseAndReturnsEveryStructuredField() async throws {
    let result = try await LocalSemanticAssessmentProvider().assess(
      request(
        response: "Bringing knowledge back from memory before checking the solution."
      )
    )

    XCTAssertGreaterThanOrEqual(result.score, 0.75)
    XCTAssertEqual(result.suggestedAssessment, .correct)
    XCTAssertFalse(result.matchedPoints.isEmpty)
    XCTAssertTrue(result.missingPoints.count < result.matchedPoints.count)
    XCTAssertTrue(result.misconceptions.isEmpty)
    XCTAssertTrue(result.unsupportedClaims.isEmpty)
    XCTAssertFalse(result.feedback.isEmpty)
    XCTAssertFalse(result.correction.isEmpty)
    XCTAssertEqual(result.evidence.map(\.id), ["evidence.retrieval"])
    XCTAssertTrue((0...1).contains(result.confidence))
  }

  func testLocalProviderMarksPartialMeaningWithoutInventingCorrectness() async throws {
    let result = try await LocalSemanticAssessmentProvider().assess(
      request(response: "Recall knowledge from memory.")
    )

    XCTAssertGreaterThanOrEqual(result.score, 0.3)
    XCTAssertLessThan(result.score, 0.75)
    XCTAssertEqual(result.suggestedAssessment, .partial)
    XCTAssertFalse(result.missingPoints.isEmpty)
  }

  func testLocalProviderFlagsConfidentKnownMisconception() async throws {
    let result = try await LocalSemanticAssessmentProvider().assess(
      request(
        response: "Rereading is always the same as retrieval practice.",
        confidence: 100
      )
    )

    XCTAssertLessThan(result.score, 0.3)
    XCTAssertEqual(result.suggestedAssessment, .incorrect)
    XCTAssertEqual(
      result.misconceptions,
      ["Retrieval requires producing knowledge before reviewing it."]
    )
    XCTAssertFalse(result.unsupportedClaims.isEmpty)
    XCTAssertTrue(result.feedback.localizedCaseInsensitiveContains("confidence"))
  }

  func testLocalProviderAssessesArabicMeaningAndReturnsArabicFeedback() async throws {
    let base = request()
    let arabicRequest = SemanticAssessmentRequest(
      id: base.id,
      sessionID: base.sessionID,
      itemID: base.itemID,
      attemptID: base.attemptID,
      prompt: "ما المقصود بالاسترجاع النشط؟",
      response: "استحضار المعرفة من الذاكرة قبل مراجعة الإجابة.",
      confidenceBeforeFeedback: 75,
      answerLanguage: .arabic,
      feedbackLanguage: .arabic,
      sensitivity: .standard,
      rubric: SemanticAssessmentRubric(
        referenceAnswer: "استرجاع المعرفة من الذاكرة قبل قراءة الإجابة.",
        evidence: base.rubric.evidence,
        misconceptions: []
      )
    )

    let result = try await LocalSemanticAssessmentProvider().assess(arabicRequest)

    XCTAssertGreaterThanOrEqual(result.score, 0.75)
    XCTAssertEqual(result.suggestedAssessment, .correct)
    XCTAssertTrue(result.feedback.contains("الإجابة"))
    XCTAssertFalse(result.matchedPoints.isEmpty)
  }

  func testCoordinatorRejectsHallucinatedEvidenceAndDoesNotProduceAudit() async {
    let provider = FixedSemanticProvider(
      result: SemanticAssessmentResult(
        score: 1,
        matchedPoints: ["recall"],
        missingPoints: [],
        misconceptions: [],
        unsupportedClaims: [],
        feedback: "Looks correct.",
        correction: "Reference correction.",
        evidence: [SemanticAssessmentEvidence(id: "invented.evidence", rationale: "Made up")],
        confidence: 0.9
      )
    )

    await xctAssertThrowsErrorAsync(
      try await SemanticAssessmentCoordinator(provider: provider).assess(request())
    ) { error in
      XCTAssertEqual(error as? SemanticAssessmentError, .invalidProviderResult)
    }
  }

  func testStoredAssessmentRejectsOversizedNestedCollections() {
    let oversized = SemanticAssessmentResult(
      score: 1,
      matchedPoints: Array(
        repeating: "recall",
        count: SemanticAssessmentResultValidator.maximumCollectionCount + 1
      ),
      missingPoints: [],
      misconceptions: [],
      unsupportedClaims: [],
      feedback: "Looks correct.",
      correction: "Attempt recall before checking.",
      evidence: [],
      confidence: 0.9
    )

    XCTAssertThrowsError(
      try SemanticAssessmentResultValidator.validateStored(oversized)
    ) { error in
      XCTAssertEqual(error as? SemanticAssessmentError, .invalidProviderResult)
    }
  }

  func testCoordinatorPreservesOfflineFailureForPermanentManualFallback() async {
    let provider = ThrowingSemanticProvider(error: .providerOffline)

    await xctAssertThrowsErrorAsync(
      try await SemanticAssessmentCoordinator(provider: provider).assess(request())
    ) { error in
      XCTAssertEqual(error as? SemanticAssessmentError, .providerOffline)
    }
  }

  func testCoordinatorTimesOutWithoutAcceptingLateResult() async {
    let provider = DelayedSemanticProvider(delayNanoseconds: 50_000_000)

    await xctAssertThrowsErrorAsync(
      try await SemanticAssessmentCoordinator(
        provider: provider,
        timeoutNanoseconds: 1_000_000
      ).assess(request())
    ) { error in
      XCTAssertEqual(error as? SemanticAssessmentError, .providerTimedOut)
    }
  }

  func testCoordinatorAuditContainsOnlyIdentifiersAndPolicyFingerprint() async throws {
    let request = request(response: "Recall knowledge before checking the answer.")
    let record = try await SemanticAssessmentCoordinator(
      provider: LocalSemanticAssessmentProvider()
    ).assess(request)

    XCTAssertEqual(record.audit.sessionID, request.sessionID)
    XCTAssertEqual(record.audit.itemID, request.itemID)
    XCTAssertEqual(record.audit.attemptID, request.attemptID)
    XCTAssertEqual(record.audit.route, .onDevice)
    XCTAssertNil(record.audit.cloudConsentReceiptID)
    XCTAssertEqual(record.audit.requestFingerprint.count, 64)
    XCTAssertFalse(record.audit.requestFingerprint.contains(request.response))
    XCTAssertFalse(record.audit.requestFingerprint.contains(request.rubric.referenceAnswer))
  }

  func testCloudRouterRequiresMatchingFreshPerAssessmentConsent() {
    let now = Date(timeIntervalSince1970: 10_000)
    let provider = SemanticAssessmentProviderDescriptor(
      id: "example.cloud",
      version: "1",
      route: .cloud
    )

    XCTAssertEqual(
      SemanticAssessmentRouter.decision(
        cloudPolicy: .askEveryTime,
        sensitiveContentPolicy: .askEveryTime,
        sensitivity: .standard,
        cloudProvider: provider,
        consent: nil,
        at: now
      ),
      .requiresCloudConsent
    )

    let receipt = CloudAssessmentConsentReceipt(
      id: UUID(),
      providerID: provider.id,
      disclosureVersion: "phase13-v1",
      grantedAt: now.addingTimeInterval(-1),
      expiresAt: now.addingTimeInterval(60),
      permitsSensitiveContent: false
    )
    XCTAssertEqual(
      SemanticAssessmentRouter.decision(
        cloudPolicy: .askEveryTime,
        sensitiveContentPolicy: .askEveryTime,
        sensitivity: .standard,
        cloudProvider: provider,
        consent: receipt,
        at: now
      ),
      .cloud(consentReceiptID: receipt.id)
    )
  }

  func testSensitivePolicyForcesOnDeviceEvenWhenCloudConsentExists() {
    let now = Date(timeIntervalSince1970: 10_000)
    let provider = SemanticAssessmentProviderDescriptor(
      id: "example.cloud",
      version: "1",
      route: .cloud
    )
    let receipt = CloudAssessmentConsentReceipt(
      id: UUID(),
      providerID: provider.id,
      disclosureVersion: "phase13-v1",
      grantedAt: now.addingTimeInterval(-1),
      expiresAt: now.addingTimeInterval(60),
      permitsSensitiveContent: true
    )

    XCTAssertEqual(
      SemanticAssessmentRouter.decision(
        cloudPolicy: .askEveryTime,
        sensitiveContentPolicy: .alwaysLocal,
        sensitivity: .sensitive,
        cloudProvider: provider,
        consent: receipt,
        at: now
      ),
      .onDevice
    )
  }

  func testShippingOfflinePolicyRejectsAnOtherwiseAuthorizedCloudRoute() {
    let now = Date(timeIntervalSince1970: 10_000)
    let provider = SemanticAssessmentProviderDescriptor(
      id: "example.cloud",
      version: "1",
      route: .cloud
    )
    let receipt = CloudAssessmentConsentReceipt(
      id: UUID(),
      providerID: provider.id,
      disclosureVersion: "phase15-test",
      grantedAt: now.addingTimeInterval(-1),
      expiresAt: now.addingTimeInterval(60),
      permitsSensitiveContent: true
    )

    XCTAssertFalse(OfflineLearningCorePolicy.permitsNetworkedAssessment)
    XCTAssertFalse(OfflineLearningCorePolicy.emitsLearningTelemetry)
    XCTAssertEqual(
      OfflineLearningCorePolicy.assessmentDecision(
        cloudPolicy: .askEveryTime,
        sensitiveContentPolicy: .askEveryTime,
        sensitivity: .standard,
        cloudProvider: provider,
        consent: receipt,
        at: now
      ),
      .onDevice
    )
  }

  func testStateMachineBlocksAssessmentBeforeAttemptAndConfidence() throws {
    var runtime = try makeRuntime()
    let record = assessmentRecord(for: runtime)

    XCTAssertThrowsError(
      try runtime.apply(
        .submitSemanticAssessment(record),
        at: Date(),
        resumeToken: UUID()
      )
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidStep)
    }
  }

  func testStateMachinePersistsSequentialHintsAndLearnerOverride() throws {
    var runtime = try makeRuntimeAtFeedback()
    let record = assessmentRecord(for: runtime, score: 0.9)
    let date = Date(timeIntervalSince1970: 20_000)

    try runtime.apply(.submitSemanticAssessment(record), at: date, resumeToken: UUID())
    XCTAssertEqual(runtime.currentEvent?.semanticAssessment?.score, 0.9)
    XCTAssertThrowsError(
      try runtime.apply(.requestSemanticHint(2), at: date, resumeToken: UUID())
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidHintLevel)
    }

    try runtime.apply(.requestSemanticHint(1), at: date, resumeToken: UUID())
    try runtime.apply(.requestSemanticHint(2), at: date, resumeToken: UUID())
    try runtime.apply(.requestSemanticHint(3), at: date, resumeToken: UUID())
    XCTAssertEqual(runtime.currentEvent?.semanticHintLevelUsed, 3)
    XCTAssertEqual(runtime.currentEvent?.behavior.hintCount, 3)

    try runtime.apply(.submitSelfAssessment(.incorrect), at: date, resumeToken: UUID())
    XCTAssertEqual(runtime.currentEvent?.selfAssessment, .incorrect)
    XCTAssertEqual(runtime.currentEvent?.score, 0)
    XCTAssertEqual(runtime.currentEvent?.semanticAssessmentOverride?.providerSuggestion, .correct)
    XCTAssertEqual(runtime.currentEvent?.semanticAssessmentOverride?.learnerSelection, .incorrect)
    XCTAssertEqual(runtime.record.currentStep, .correct)
  }

  func testPermanentManualSelfAssessmentStillWorksWithoutProviderResult() throws {
    var runtime = try makeRuntimeAtFeedback()

    try runtime.apply(
      .submitSelfAssessment(.partial),
      at: Date(timeIntervalSince1970: 20_000),
      resumeToken: UUID()
    )

    XCTAssertNil(runtime.currentEvent?.semanticAssessment)
    XCTAssertNil(runtime.currentEvent?.semanticAssessmentAudit)
    XCTAssertNil(runtime.currentEvent?.semanticAssessmentOverride)
    XCTAssertEqual(runtime.currentEvent?.selfAssessment, .partial)
    XCTAssertEqual(runtime.record.currentStep, .correct)
  }

  private func request(
    response: String = "Recall knowledge before checking the answer.",
    confidence: Int = 75
  ) -> SemanticAssessmentRequest {
    SemanticAssessmentRequest(
      id: UUID(uuidString: "13130000-0000-4000-8000-000000000001")!,
      sessionID: UUID(uuidString: "13130000-0000-4000-8000-000000000002")!,
      itemID: UUID(uuidString: "13130000-0000-4000-8000-000000000003")!,
      attemptID: UUID(uuidString: "13130000-0000-4000-8000-000000000004")!,
      prompt: "What is retrieval practice?",
      response: response,
      confidenceBeforeFeedback: confidence,
      answerLanguage: .english,
      feedbackLanguage: .english,
      sensitivity: .standard,
      rubric: SemanticAssessmentRubric(
        referenceAnswer: "Attempting to recall knowledge before looking at the answer.",
        evidence: [
          SemanticAssessmentEvidenceInput(
            id: "evidence.retrieval",
            sourceID: "source.retrieval",
            locator: "Section 1"
          )
        ],
        misconceptions: [
          SemanticAssessmentMisconceptionInput(
            id: "misconception.rereading",
            claim: "Rereading is the same as retrieval practice.",
            correction: "Retrieval requires producing knowledge before reviewing it.",
            evidenceIDs: ["evidence.retrieval"]
          )
        ]
      )
    )
  }

  private func makeRuntime() throws -> SessionRuntimeState {
    let profileID = UUID(uuidString: "13130000-0000-4000-8000-000000000010")!
    let itemID = UUID(uuidString: "13130000-0000-4000-8000-000000000011")!
    let unitID = UUID(uuidString: "13130000-0000-4000-8000-000000000012")!
    let record = SessionRecord(
      id: UUID(uuidString: "13130000-0000-4000-8000-000000000013")!,
      profileID: profileID,
      plannedItemIDs: [itemID]
    )
    return try SessionRuntimeState(
      record: record,
      items: [
        MemoryItem(
          id: itemID,
          unitID: unitID,
          prompt: "What is retrieval practice?",
          answer: "Attempting recall before checking the answer."
        )
      ],
      context: SessionLearningContext(
        packTitle: "Synthetic",
        learningGoal: "Practice recall",
        unitSummaries: ["Recall first."]
      )
    )
  }

  private func makeRuntimeAtFeedback() throws -> SessionRuntimeState {
    var runtime = try makeRuntime()
    let date = Date(timeIntervalSince1970: 10_000)
    try runtime.apply(.begin, at: date, resumeToken: UUID())
    try runtime.apply(.submitActivation("Prior knowledge"), at: date, resumeToken: UUID())
    try runtime.apply(.continueLearning, at: date, resumeToken: UUID())
    try runtime.apply(
      .submitAnswer("Recall before checking"),
      at: date,
      resumeToken: UUID()
    )
    try runtime.apply(.submitConfidence(75), at: date, resumeToken: UUID())
    return runtime
  }

  private func assessmentRecord(
    for runtime: SessionRuntimeState,
    score: Double = 0.9
  ) -> SemanticAssessmentRecord {
    let assessmentID = UUID(uuidString: "13130000-0000-4000-8000-000000000020")!
    let eventID =
      runtime.currentEvent?.id
      ?? SessionStableIdentifier.practiceEventID(
        sessionID: runtime.record.id,
        itemID: runtime.currentItem!.id
      )
    return SemanticAssessmentRecord(
      result: SemanticAssessmentResult(
        score: score,
        matchedPoints: ["recall"],
        missingPoints: ["sequence"],
        misconceptions: [],
        unsupportedClaims: [],
        feedback: "Review the sequence.",
        correction: "Attempt recall before checking the answer.",
        evidence: [],
        confidence: 0.8
      ),
      audit: SemanticAssessmentAuditMetadata(
        assessmentID: assessmentID,
        requestFingerprint: String(repeating: "a", count: 64),
        sessionID: runtime.record.id,
        itemID: runtime.currentItem!.id,
        attemptID: eventID,
        providerID: "test.local",
        providerVersion: "1",
        route: .onDevice,
        cloudConsentReceiptID: nil,
        sensitivity: .standard,
        startedAt: Date(timeIntervalSince1970: 10_000),
        completedAt: Date(timeIntervalSince1970: 10_001),
        validationVersion: SemanticAssessmentAuditMetadata.currentValidationVersion
      )
    )
  }
}

private struct FixedSemanticProvider: SemanticAssessmentProviding {
  let descriptor = SemanticAssessmentProviderDescriptor(
    id: "test.fixed",
    version: "1",
    route: .onDevice
  )
  let result: SemanticAssessmentResult

  func assess(_ request: SemanticAssessmentRequest) async throws -> SemanticAssessmentResult {
    result
  }
}

private struct ThrowingSemanticProvider: SemanticAssessmentProviding {
  let descriptor = SemanticAssessmentProviderDescriptor(
    id: "test.throwing",
    version: "1",
    route: .onDevice
  )
  let error: SemanticAssessmentError

  func assess(_ request: SemanticAssessmentRequest) async throws -> SemanticAssessmentResult {
    throw error
  }
}

private struct DelayedSemanticProvider: SemanticAssessmentProviding {
  let descriptor = SemanticAssessmentProviderDescriptor(
    id: "test.delayed",
    version: "1",
    route: .onDevice
  )
  let delayNanoseconds: UInt64

  func assess(_ request: SemanticAssessmentRequest) async throws -> SemanticAssessmentResult {
    try await Task.sleep(nanoseconds: delayNanoseconds)
    return SemanticAssessmentResult(
      score: 1,
      matchedPoints: ["recall"],
      missingPoints: [],
      misconceptions: [],
      unsupportedClaims: [],
      feedback: "Correct.",
      correction: request.rubric.referenceAnswer,
      evidence: [],
      confidence: 0.9
    )
  }
}

private func xctAssertThrowsErrorAsync<T>(
  _ expression: @autoclosure () async throws -> T,
  _ errorHandler: (Error) -> Void = { _ in },
  file: StaticString = #filePath,
  line: UInt = #line
) async {
  do {
    _ = try await expression()
    XCTFail("Expected expression to throw", file: file, line: line)
  } catch {
    errorHandler(error)
  }
}
