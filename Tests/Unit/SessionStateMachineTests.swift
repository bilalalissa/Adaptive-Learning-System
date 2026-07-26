import Foundation
import XCTest

@testable import AdaptiveLearning

final class SessionStateMachineTests: XCTestCase {
  func testHandwritingRetentionPoliciesDeleteOnlyAtTheirConfiguredBoundary() {
    XCTAssertFalse(
      SessionInkRetentionDecision.shouldDeleteArtifact(
        with: .keepUntilUserDeletes,
        after: .submitSelfAssessment(.correct)
      )
    )
    XCTAssertFalse(
      SessionInkRetentionDecision.shouldDeleteArtifact(
        with: .keepWithAttempt,
        after: .submitSelfAssessment(.incorrect)
      )
    )
    XCTAssertTrue(
      SessionInkRetentionDecision.shouldDeleteArtifact(
        with: .discardAfterAssessment,
        after: .submitSelfAssessment(.partial)
      )
    )
    XCTAssertFalse(
      SessionInkRetentionDecision.shouldDeleteArtifact(
        with: .discardAfterAssessment,
        after: .submitConfidence(50)
      )
    )
    XCTAssertTrue(
      SessionInkRetentionDecision.shouldDeleteArtifact(
        with: .keepUntilUserDeletes,
        after: .submitAnswer("typed replacement")
      )
    )
    XCTAssertTrue(
      SessionInkRetentionDecision.shouldDeleteArtifact(
        with: .keepWithAttempt,
        after: .skip
      )
    )
  }

  func testLifecycleVocabularyCoversTheProductFlowAndTerminalStates() {
    XCTAssertEqual(
      SessionLifecycleState.allCases,
      [
        .idle, .preparing, .activation, .learning, .recall, .confidence, .feedback,
        .correction, .transfer, .scheduling, .closeout, .completed, .paused, .abandoned,
      ]
    )
  }

  func testFullTwoItemFlowTraversesEveryRequiredTransitionAndCompletes() throws {
    var runtime = try makeRuntime(itemCount: 2)
    XCTAssertEqual(runtime.lifecycleState, .preparing)

    try apply(.begin, to: &runtime, second: 1)
    XCTAssertEqual(runtime.record.currentStep, .activation)
    XCTAssertEqual(runtime.lifecycleState, .activation)
    try apply(.submitActivation("Prior knowledge"), to: &runtime, second: 2)
    XCTAssertEqual(runtime.record.currentStep, .learning)
    try apply(.continueLearning, to: &runtime, second: 3)
    XCTAssertEqual(runtime.record.currentStep, .attempt)
    XCTAssertEqual(runtime.lifecycleState, .recall)
    XCTAssertNil(runtime.referenceAnswer)

    try apply(.submitAnswer("My recalled answer"), to: &runtime, second: 4)
    XCTAssertEqual(runtime.record.currentStep, .confidence)
    XCTAssertNil(runtime.referenceAnswer)
    try apply(.submitConfidence(75), to: &runtime, second: 5)
    XCTAssertEqual(runtime.record.currentStep, .feedback)
    XCTAssertEqual(runtime.lifecycleState, .feedback)
    XCTAssertEqual(runtime.referenceAnswer, "Reference answer 1")
    try apply(.submitSelfAssessment(.partial), to: &runtime, second: 6)
    XCTAssertEqual(runtime.record.currentStep, .correct)
    try apply(.submitCorrection("Corrected response"), to: &runtime, second: 7)
    XCTAssertEqual(runtime.record.currentStep, .transfer)
    try apply(.submitTransfer("A transfer example"), to: &runtime, second: 8)
    XCTAssertEqual(runtime.record.currentStep, .scheduling)
    XCTAssertEqual(runtime.lifecycleState, .scheduling)
    XCTAssertEqual(runtime.currentEvent?.scheduledIntervalDays, 3)
    XCTAssertEqual(runtime.currentEvent?.schedulerVersion, AdaptiveSchedulingDecision.version)
    XCTAssertEqual(runtime.currentEvent?.schedulerGrade, .developing)
    XCTAssertEqual(runtime.currentEvent?.learningCompletedAt, date(8))
    try apply(.advance, to: &runtime, second: 9)

    XCTAssertEqual(runtime.record.currentItemIndex, 1)
    XCTAssertEqual(runtime.record.currentStep, .attempt)
    XCTAssertNil(runtime.referenceAnswer)
    try apply(.skip, to: &runtime, second: 10)
    XCTAssertEqual(runtime.record.currentStep, .close)
    XCTAssertEqual(runtime.lifecycleState, .closeout)
    XCTAssertNil(runtime.referenceAnswer)
    try apply(.finish, to: &runtime, second: 11)

    XCTAssertEqual(runtime.record.status, .completed)
    XCTAssertEqual(runtime.lifecycleState, .completed)
    XCTAssertNotNil(runtime.record.completedAt)
    XCTAssertEqual(runtime.record.checkpointSequence, 11)
    XCTAssertEqual(runtime.allEvents.count, 2)
    XCTAssertEqual(runtime.allReviewStates.count, 2)
    XCTAssertEqual(runtime.allEvents[0].score, 0.5)
    XCTAssertEqual(runtime.allEvents[1].scheduledIntervalDays, 1)
    XCTAssertNotNil(runtime.allEvents[1].skippedAt)
    XCTAssertEqual(runtime.allEvents[1].learningCompletedAt, date(10))
    XCTAssertFalse(runtime.allEvents[1].behavior.wasAnswerRevealed)
  }

  func testReferenceAnswerCannotAppearBeforeAttemptAndConfidence() throws {
    var runtime = try makeRuntime()
    XCTAssertNil(runtime.referenceAnswer)
    try apply(.begin, to: &runtime, second: 1)
    XCTAssertNil(runtime.referenceAnswer)
    try apply(.submitActivation(""), to: &runtime, second: 2)
    XCTAssertNil(runtime.referenceAnswer)
    try apply(.continueLearning, to: &runtime, second: 3)
    XCTAssertNil(runtime.referenceAnswer)
    try apply(.submitAnswer("Attempt"), to: &runtime, second: 4)
    XCTAssertNil(runtime.referenceAnswer)

    try apply(.submitConfidence(50), to: &runtime, second: 5)

    XCTAssertEqual(runtime.referenceAnswer, "Reference answer 1")
  }

  func testHandwritingAttemptUsesArtifactLinkWithoutInventingAnswerText() throws {
    var runtime = try makeRuntimeAtAttempt()
    let itemID = try XCTUnwrap(runtime.currentItem?.id)
    let artifactID = SessionStableIdentifier.inkArtifactID(
      sessionID: runtime.record.id,
      itemID: itemID
    )
    let draft = SessionInkDraftUpdate(
      sessionID: runtime.record.id,
      itemID: itemID,
      artifactID: artifactID,
      inkData: Data("PHASE11_INK".utf8),
      previewData: Data("PHASE11_PREVIEW".utf8),
      isEmpty: false,
      language: .arabic,
      retentionPolicy: .keepWithAttempt,
      contentKind: .text,
      recognitionCandidates: [
        InkRecognitionCandidate(text: "إجابة معتمدة", confidence: 0.82)
      ],
      selectedText: "إجابة معتمدة",
      recognitionConfidence: 0.82,
      recognitionProvider: "test-local",
      recognitionReviewStatus: .approved,
      recognitionApprovedAt: date(4)
    )

    try runtime.applyInkDraft(draft, at: date(4), resumeToken: token(4))
    XCTAssertEqual(runtime.record.currentStep, .attempt)
    XCTAssertEqual(runtime.currentEvent?.inkArtifactID, artifactID)
    XCTAssertEqual(runtime.currentEvent?.behavior.inputMode, .handwriting)
    XCTAssertNil(runtime.currentEvent?.answerText)
    XCTAssertEqual(runtime.currentEvent?.approvedRecognitionText, "إجابة معتمدة")

    try apply(.submitHandwriting(artifactID), to: &runtime, second: 5)
    XCTAssertEqual(runtime.record.currentStep, .confidence)
    XCTAssertNil(runtime.referenceAnswer)
    try apply(.submitConfidence(75), to: &runtime, second: 6)
    XCTAssertEqual(runtime.referenceAnswer, "Reference answer 1")

    let recoveredRuntime = try recovered(runtime)
    XCTAssertEqual(recoveredRuntime.currentEvent?.inkArtifactID, artifactID)
    XCTAssertEqual(recoveredRuntime.currentEvent?.behavior.inputMode, .handwriting)
    XCTAssertEqual(recoveredRuntime.currentEvent?.approvedRecognitionText, "إجابة معتمدة")
  }

  func testHandwritingCannotReachAssessmentUntilRecognitionIsApprovedOrBypassed() throws {
    var runtime = try makeRuntimeAtAttempt()
    let itemID = try XCTUnwrap(runtime.currentItem?.id)
    let artifactID = SessionStableIdentifier.inkArtifactID(
      sessionID: runtime.record.id,
      itemID: itemID
    )
    let unreviewed = SessionInkDraftUpdate(
      sessionID: runtime.record.id,
      itemID: itemID,
      artifactID: artifactID,
      inkData: Data([1]),
      previewData: Data([2]),
      isEmpty: false,
      language: .english,
      retentionPolicy: .keepWithAttempt,
      contentKind: .text,
      recognitionCandidates: [InkRecognitionCandidate(text: "candidate", confidence: 0.4)],
      selectedText: "candidate",
      recognitionConfidence: 0.4,
      recognitionProvider: "test-local",
      recognitionReviewStatus: .candidate
    )
    try runtime.applyInkDraft(unreviewed, at: date(4), resumeToken: token(4))

    XCTAssertThrowsError(
      try runtime.apply(.submitHandwriting(artifactID), at: date(5), resumeToken: token(5))
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .handwritingReviewRequired)
    }
    XCTAssertEqual(runtime.record.currentStep, .attempt)

    let fallback = SessionInkDraftUpdate(
      sessionID: runtime.record.id,
      itemID: itemID,
      artifactID: artifactID,
      inkData: Data([1]),
      previewData: Data([2]),
      isEmpty: false,
      language: .english,
      retentionPolicy: .keepWithAttempt,
      contentKind: .drawing,
      recognitionProvider: "manual-self-assessment",
      recognitionReviewStatus: .manualFallback,
      recognitionApprovedAt: date(6)
    )
    try runtime.applyInkDraft(fallback, at: date(6), resumeToken: token(6))
    try runtime.apply(.submitHandwriting(artifactID), at: date(7), resumeToken: token(7))

    XCTAssertEqual(runtime.record.currentStep, .confidence)
    XCTAssertEqual(runtime.currentEvent?.handwritingContentKind, .drawing)
    XCTAssertEqual(runtime.currentEvent?.handwritingReviewStatus, .manualFallback)
    XCTAssertNil(runtime.currentEvent?.approvedRecognitionText)
  }

  func testConfirmedCanvasClearRemovesUnsubmittedInkLink() throws {
    var runtime = try makeRuntimeAtAttempt()
    let itemID = try XCTUnwrap(runtime.currentItem?.id)
    let artifactID = SessionStableIdentifier.inkArtifactID(
      sessionID: runtime.record.id,
      itemID: itemID
    )
    try runtime.applyInkDraft(
      SessionInkDraftUpdate(
        sessionID: runtime.record.id,
        itemID: itemID,
        artifactID: artifactID,
        inkData: Data([1, 2, 3]),
        previewData: Data([4, 5, 6]),
        isEmpty: false,
        language: .english,
        retentionPolicy: .keepUntilUserDeletes
      ),
      at: date(4),
      resumeToken: token(4)
    )

    try runtime.removeInkDraft(
      sessionID: runtime.record.id,
      itemID: itemID,
      at: date(5),
      resumeToken: token(5)
    )

    XCTAssertNil(runtime.currentEvent?.inkArtifactID)
    XCTAssertFalse(try XCTUnwrap(runtime.currentEvent).hasAttemptResponse)
    XCTAssertThrowsError(
      try runtime.apply(.submitConfidence(50), at: date(6), resumeToken: token(6))
    )
  }

  func testEncryptedDraftFieldsCheckpointWithoutAdvancingTheSession() throws {
    var runtime = try makeRuntime()
    let itemID = try XCTUnwrap(runtime.currentItem?.id)
    try apply(.begin, to: &runtime, second: 1)

    try applyDraft(.activation, text: "Partial prior knowledge", to: &runtime, second: 2)
    XCTAssertEqual(runtime.record.currentStep, .activation)
    XCTAssertEqual(runtime.record.activationText, "Partial prior knowledge")
    runtime = try recovered(runtime)
    XCTAssertEqual(runtime.record.activationText, "Partial prior knowledge")

    try apply(.submitActivation("Partial prior knowledge"), to: &runtime, second: 3)
    try apply(.continueLearning, to: &runtime, second: 4)
    try applyDraft(.answer, text: "Unsubmitted partial answer", to: &runtime, second: 5)
    XCTAssertEqual(runtime.record.currentStep, .attempt)
    XCTAssertEqual(runtime.currentEvent?.answerText, "Unsubmitted partial answer")
    XCTAssertNil(runtime.referenceAnswer)
    runtime = try recovered(runtime)
    XCTAssertEqual(runtime.record.currentStep, .attempt)
    XCTAssertEqual(runtime.currentEvent?.answerText, "Unsubmitted partial answer")

    try apply(.submitAnswer("Unsubmitted partial answer"), to: &runtime, second: 6)
    try apply(.submitConfidence(50), to: &runtime, second: 7)
    try apply(.submitSelfAssessment(.partial), to: &runtime, second: 8)
    try applyDraft(.correction, text: "Unsubmitted correction", to: &runtime, second: 9)
    XCTAssertEqual(runtime.record.currentStep, .correct)
    runtime = try recovered(runtime)
    XCTAssertEqual(runtime.currentEvent?.correctionText, "Unsubmitted correction")

    try apply(.submitCorrection("Unsubmitted correction"), to: &runtime, second: 10)
    try applyDraft(.transfer, text: "Unsubmitted transfer", to: &runtime, second: 11)
    XCTAssertEqual(runtime.record.currentStep, .transfer)
    runtime = try recovered(runtime)
    XCTAssertEqual(runtime.currentEvent?.transferText, "Unsubmitted transfer")
    XCTAssertEqual(runtime.currentItem?.id, itemID)
  }

  func testDraftForAnotherItemOrSessionIsRejected() throws {
    var runtime = try makeRuntimeAtAttempt()
    let itemID = try XCTUnwrap(runtime.currentItem?.id)

    XCTAssertThrowsError(
      try runtime.applyDraft(
        SessionDraftUpdate(
          sessionID: UUID(),
          itemID: itemID,
          field: .answer,
          text: "Wrong session"
        ),
        at: date(4),
        resumeToken: token(4)
      )
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidItemPlan)
    }
    XCTAssertThrowsError(
      try runtime.applyDraft(
        SessionDraftUpdate(
          sessionID: runtime.record.id,
          itemID: UUID(),
          field: .answer,
          text: "Wrong item"
        ),
        at: date(5),
        resumeToken: token(5)
      )
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidItemPlan)
    }
    XCTAssertNil(runtime.currentEvent?.answerText)
  }

  func testConfidenceRequiresAttemptAndValidRange() throws {
    var runtime = try makeRuntimeAtAttempt()

    XCTAssertThrowsError(
      try runtime.apply(.submitConfidence(50), at: date(4), resumeToken: token(4))
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidStep)
    }
    XCTAssertThrowsError(
      try runtime.apply(.submitAnswer("   "), at: date(4), resumeToken: token(4))
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .responseRequired)
    }

    try apply(.submitAnswer("Attempt"), to: &runtime, second: 4)
    XCTAssertThrowsError(
      try runtime.apply(.submitConfidence(101), at: date(5), resumeToken: token(5))
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidConfidence)
    }
    XCTAssertNil(runtime.referenceAnswer)
  }

  func testPreviousNeverCrossesTheRevealBoundary() throws {
    var runtime = try makeRuntimeAtAttempt()
    try apply(.submitAnswer("First draft"), to: &runtime, second: 4)
    try apply(.previous, to: &runtime, second: 5)
    XCTAssertEqual(runtime.record.currentStep, .attempt)
    XCTAssertNil(runtime.referenceAnswer)

    try apply(.submitAnswer("Second draft"), to: &runtime, second: 6)
    try apply(.submitConfidence(80), to: &runtime, second: 7)
    XCTAssertThrowsError(
      try runtime.apply(.previous, at: date(8), resumeToken: token(8))
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidStep)
    }
    XCTAssertEqual(runtime.record.currentStep, .feedback)
    XCTAssertEqual(runtime.referenceAnswer, "Reference answer 1")
  }

  func testPauseAndResumeKeepExactItemAndStep() throws {
    var runtime = try makeRuntimeAtAttempt()
    try apply(.submitAnswer("Attempt"), to: &runtime, second: 4)
    let itemIndex = runtime.record.currentItemIndex
    let step = runtime.record.currentStep

    try apply(.pause, to: &runtime, second: 5)
    XCTAssertEqual(runtime.record.status, .paused)
    XCTAssertEqual(runtime.record.currentItemIndex, itemIndex)
    XCTAssertEqual(runtime.record.currentStep, step)
    XCTAssertThrowsError(
      try runtime.apply(.submitConfidence(50), at: date(6), resumeToken: token(6))
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidStatus)
    }

    try apply(.resume, to: &runtime, second: 7)
    XCTAssertEqual(runtime.record.status, .active)
    XCTAssertEqual(runtime.record.currentItemIndex, itemIndex)
    XCTAssertEqual(runtime.record.currentStep, step)
    XCTAssertNil(runtime.referenceAnswer)
  }

  func testSkipSchedulesWithoutRevealingOrInventingAnAnswer() throws {
    var runtime = try makeRuntimeAtAttempt()
    let skippedAt = date(4)

    try runtime.apply(
      .skip,
      at: skippedAt,
      resumeToken: token(4),
      calendar: utcCalendar()
    )

    XCTAssertEqual(runtime.record.currentStep, .close)
    let event = try XCTUnwrap(runtime.allEvents.first)
    XCTAssertNil(event.answerText)
    XCTAssertNil(event.confidenceBeforeFeedback)
    XCTAssertFalse(event.behavior.wasAnswerRevealed)
    XCTAssertEqual(event.skippedAt, skippedAt)
    XCTAssertEqual(event.learningCompletedAt, skippedAt)
    XCTAssertEqual(event.scheduledIntervalDays, 1)
    XCTAssertEqual(
      event.scheduledReviewAt,
      utcCalendar().date(
        byAdding: .day,
        value: 1,
        to: utcCalendar().startOfDay(for: skippedAt)
      )
    )
    XCTAssertEqual(event.schedulerGrade, .skipped)
    XCTAssertEqual(event.schedulingReasonCodes, [.skipped])
  }

  func testAdaptiveSchedulingHandoffIsExplainableForEveryAssessment() throws {
    let expectations: [(SessionSelfAssessment, Int, Double)] = [
      (.incorrect, 1, 0),
      (.partial, 3, 0.5),
      (.correct, 14, 1),
    ]

    for (assessment, days, score) in expectations {
      var runtime = try makeRuntimeAtAttempt()
      try apply(.submitAnswer("Attempt"), to: &runtime, second: 4)
      try apply(.submitConfidence(60), to: &runtime, second: 5)
      try apply(.submitSelfAssessment(assessment), to: &runtime, second: 6)
      try apply(.submitCorrection("Correction"), to: &runtime, second: 7)
      try apply(.submitTransfer("Transfer"), to: &runtime, second: 8)

      XCTAssertEqual(runtime.currentEvent?.scheduledIntervalDays, days)
      XCTAssertEqual(runtime.currentEvent?.score, score)
      XCTAssertEqual(runtime.allReviewStates.first?.intervalDays, days)
      XCTAssertEqual(runtime.allReviewStates.first?.lapseCount, assessment == .incorrect ? 1 : 0)
      XCTAssertFalse(try XCTUnwrap(runtime.currentEvent?.schedulingReasonCodes).isEmpty)
    }
  }

  func testNewSessionBuildsOnExistingReviewHistory() throws {
    let base = try makeRuntime()
    let item = try XCTUnwrap(base.currentItem)
    let priorReview = ReviewState(
      memoryItemID: item.id,
      dueAt: date(-10),
      intervalDays: 2,
      lapseCount: 4,
      lastPracticeEventID: UUID(),
      updatedAt: date(-10)
    )
    var runtime = try SessionRuntimeState(
      record: base.record,
      items: base.items,
      reviewStates: [priorReview],
      context: base.context
    )
    try apply(.begin, to: &runtime, second: 1)
    try apply(.submitActivation(""), to: &runtime, second: 2)
    try apply(.continueLearning, to: &runtime, second: 3)
    try apply(.submitAnswer("Attempt"), to: &runtime, second: 4)
    try apply(.submitConfidence(60), to: &runtime, second: 5)
    try apply(.submitSelfAssessment(.incorrect), to: &runtime, second: 6)
    try apply(.submitCorrection("Correction"), to: &runtime, second: 7)
    try apply(.submitTransfer("Transfer"), to: &runtime, second: 8)

    XCTAssertEqual(runtime.allReviewStates.first?.lapseCount, 5)
  }

  func testCorrectionAndTransferAreRequiredBeforeScheduling() throws {
    var runtime = try makeRuntimeAtAttempt()
    try apply(.submitAnswer("Attempt"), to: &runtime, second: 4)
    try apply(.submitConfidence(60), to: &runtime, second: 5)
    try apply(.submitSelfAssessment(.correct), to: &runtime, second: 6)

    XCTAssertThrowsError(
      try runtime.apply(.submitCorrection(" "), at: date(7), resumeToken: token(7))
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .correctionRequired)
    }
    try apply(.submitCorrection("Correction"), to: &runtime, second: 8)
    XCTAssertThrowsError(
      try runtime.apply(.submitTransfer(""), at: date(9), resumeToken: token(9))
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .transferRequired)
    }
    XCTAssertEqual(runtime.record.currentStep, .transfer)
    XCTAssertTrue(runtime.allReviewStates.isEmpty)
  }

  func testReschedulingTheSameEventDoesNotDoubleCountAndAssessmentChangesReconcileLapses()
    throws
  {
    var runtime = try makeRuntimeAtAttempt()
    try apply(.submitAnswer("Attempt"), to: &runtime, second: 4)
    try apply(.submitConfidence(60), to: &runtime, second: 5)
    try apply(.submitSelfAssessment(.incorrect), to: &runtime, second: 6)
    try apply(.submitCorrection("Correction"), to: &runtime, second: 7)
    try apply(.submitTransfer("Transfer"), to: &runtime, second: 8)
    XCTAssertEqual(runtime.allReviewStates.first?.lapseCount, 1)
    let firstDecision = runtime.currentEvent?.scheduledIntervalDays
    let firstDueDate = runtime.currentEvent?.scheduledReviewAt
    let firstCompletionDate = runtime.currentEvent?.learningCompletedAt
    let firstReasons = runtime.currentEvent?.schedulingReasonCodes

    try apply(.previous, to: &runtime, second: 9)
    try apply(.submitTransfer("Updated transfer"), to: &runtime, second: 10)
    XCTAssertEqual(runtime.allReviewStates.first?.lapseCount, 1)
    XCTAssertEqual(runtime.currentEvent?.scheduledIntervalDays, firstDecision)
    XCTAssertEqual(runtime.currentEvent?.scheduledReviewAt, firstDueDate)
    XCTAssertEqual(runtime.currentEvent?.learningCompletedAt, firstCompletionDate)
    XCTAssertEqual(runtime.currentEvent?.schedulingReasonCodes, firstReasons)

    try apply(.previous, to: &runtime, second: 11)
    try apply(.previous, to: &runtime, second: 12)
    try apply(.previous, to: &runtime, second: 13)
    try apply(.submitSelfAssessment(.correct), to: &runtime, second: 14)
    try apply(.submitCorrection("Updated correction"), to: &runtime, second: 15)
    try apply(.submitTransfer("Updated transfer"), to: &runtime, second: 16)

    XCTAssertEqual(runtime.allReviewStates.first?.lapseCount, 0)
    XCTAssertEqual(runtime.currentEvent?.scheduledIntervalDays, 14)
  }

  func testRecoveryRejectsRevealedAnswerWithoutAttemptAndConfidence() throws {
    let base = try makeRuntimeAtAttempt()
    let item = try XCTUnwrap(base.currentItem)
    let invalidEvent = PracticeEvent(
      sessionID: base.record.id,
      memoryItemID: item.id,
      occurredAt: date(3),
      behavior: PracticeBehaviorMetadata(
        inputMode: .keyboard,
        responseLatencyMilliseconds: 0,
        wasAnswerRevealed: true
      )
    )
    var record = base.record
    record.currentStep = .feedback

    XCTAssertThrowsError(
      try SessionRuntimeState(
        record: record,
        items: base.items,
        events: [invalidEvent],
        context: base.context
      )
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidRecoveredState)
    }
  }

  func testAbandonIsTerminalAndPreservesCompletedWork() throws {
    var runtime = try makeRuntimeAtAttempt()
    try apply(.submitAnswer("Attempt"), to: &runtime, second: 4)
    try apply(.abandon, to: &runtime, second: 5)

    XCTAssertEqual(runtime.record.status, .abandoned)
    XCTAssertEqual(runtime.currentEvent?.answerText, "Attempt")
    XCTAssertNil(runtime.referenceAnswer)
    XCTAssertThrowsError(
      try runtime.apply(.resume, at: date(6), resumeToken: token(6))
    ) { error in
      XCTAssertEqual(error as? SessionEngineError, .invalidStatus)
    }
  }

  private func makeRuntimeAtAttempt() throws -> SessionRuntimeState {
    var runtime = try makeRuntime()
    try apply(.begin, to: &runtime, second: 1)
    try apply(.submitActivation(""), to: &runtime, second: 2)
    try apply(.continueLearning, to: &runtime, second: 3)
    return runtime
  }

  private func makeRuntime(itemCount: Int = 1) throws -> SessionRuntimeState {
    let unitID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
    let items = (1...itemCount).map { index in
      MemoryItem(
        id: UUID(uuidString: String(format: "20000000-0000-0000-0000-%012d", index))!,
        unitID: unitID,
        prompt: "Prompt \(index)",
        answer: "Reference answer \(index)",
        importance: 0.5,
        updatedAt: date(0)
      )
    }
    let record = SessionRecord(
      id: UUID(uuidString: "30000000-0000-0000-0000-000000000001")!,
      profileID: UUID(uuidString: "40000000-0000-0000-0000-000000000001")!,
      plannedItemIDs: items.map(\.id),
      currentStep: .prepare,
      status: .active,
      startedAt: date(0),
      resumeToken: token(0),
      checkpointSequence: 0,
      updatedAt: date(0),
      packID: "phase07-pack",
      packRevision: 1
    )
    return try SessionRuntimeState(
      record: record,
      items: items,
      context: SessionLearningContext(
        packTitle: "Phase 07 pack",
        learningGoal: "Exercise every transition",
        unitSummaries: ["A concise learning summary"]
      )
    )
  }

  private func apply(
    _ action: SessionAction,
    to runtime: inout SessionRuntimeState,
    second: Int
  ) throws {
    try runtime.apply(
      action,
      at: date(second),
      resumeToken: token(second),
      calendar: utcCalendar()
    )
  }

  private func applyDraft(
    _ field: SessionDraftUpdate.Field,
    text: String,
    to runtime: inout SessionRuntimeState,
    second: Int
  ) throws {
    let itemID = try XCTUnwrap(runtime.currentItem?.id)
    try runtime.applyDraft(
      SessionDraftUpdate(
        sessionID: runtime.record.id,
        itemID: itemID,
        field: field,
        text: text
      ),
      at: date(second),
      resumeToken: token(second)
    )
  }

  private func recovered(_ runtime: SessionRuntimeState) throws -> SessionRuntimeState {
    try SessionRuntimeState(
      record: runtime.record,
      items: runtime.items,
      events: runtime.allEvents,
      reviewStates: runtime.allReviewStates,
      context: runtime.context
    )
  }

  private func date(_ second: Int) -> Date {
    Date(timeIntervalSince1970: 1_800_000_000 + Double(second))
  }

  private func token(_ second: Int) -> UUID {
    UUID(uuidString: String(format: "50000000-0000-0000-0000-%012d", second + 1))!
  }

  private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
  }
}
