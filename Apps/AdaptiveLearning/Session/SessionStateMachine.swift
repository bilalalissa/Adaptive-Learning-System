import CryptoKit
import Foundation

enum SessionLifecycleState: String, CaseIterable, Sendable {
  case idle
  case preparing
  case activation
  case learning
  case recall
  case confidence
  case feedback
  case correction
  case transfer
  case scheduling
  case closeout
  case completed
  case paused
  case abandoned
}

enum SessionSelfAssessment: String, Codable, CaseIterable, Identifiable, Sendable {
  case incorrect
  case partial
  case correct

  var id: Self { self }

  var score: Double {
    switch self {
    case .incorrect: 0
    case .partial: 0.5
    case .correct: 1
    }
  }
}

extension SessionStep {
  static let phase07Order: [SessionStep] = [
    .prepare,
    .activation,
    .learning,
    .attempt,
    .confidence,
    .feedback,
    .correct,
    .transfer,
    .scheduling,
    .close,
  ]

  var phase07Ordinal: Int {
    Self.phase07Order.firstIndex(of: self).map { $0 + 1 } ?? 1
  }

  var permitsReferenceAnswer: Bool {
    switch self {
    case .feedback, .correct, .transfer, .scheduling:
      true
    case .prepare, .activation, .learning, .attempt, .confidence, .close:
      false
    }
  }
}

enum SessionEngineError: Error, Equatable, Sendable {
  case noItems
  case invalidItemPlan
  case invalidStatus
  case invalidStep
  case responseRequired
  case confidenceRequired
  case invalidConfidence
  case attemptRequired
  case handwritingReviewRequired
  case answerRevealBlocked
  case semanticAssessmentRequired
  case invalidSemanticAssessment
  case invalidHintLevel
  case selfAssessmentRequired
  case correctionRequired
  case transferRequired
  case scheduleRequired
  case invalidRecoveredState
}

enum SessionAction: Equatable, Sendable {
  case begin
  case submitActivation(String)
  case continueLearning
  case submitAnswer(String)
  case submitHandwriting(UUID)
  case submitConfidence(Int)
  case submitSemanticAssessment(SemanticAssessmentRecord)
  case requestSemanticHint(Int)
  case submitSelfAssessment(SessionSelfAssessment)
  case submitCorrection(String)
  case submitTransfer(String)
  case advance
  case previous
  case skip
  case pause
  case resume
  case finish
  case abandon
}

struct SessionDraftUpdate: Equatable, Sendable {
  enum Field: Equatable, Sendable {
    case activation
    case answer
    case correction
    case transfer
  }

  let sessionID: UUID
  let itemID: UUID
  let field: Field
  let text: String
}

struct SessionInkDraftUpdate: Equatable, Sendable {
  let sessionID: UUID
  let itemID: UUID
  let artifactID: UUID
  let inkData: Data
  let previewData: Data?
  let isEmpty: Bool
  let language: AppLanguage
  let retentionPolicy: InkRetentionPolicy
  let contentKind: InkContentKind?
  let recognitionCandidates: [InkRecognitionCandidate]
  let selectedText: String?
  let recognitionConfidence: Double?
  let recognitionProvider: String?
  let recognitionReviewStatus: InkRecognitionReviewStatus?
  let recognitionApprovedAt: Date?

  init(
    sessionID: UUID,
    itemID: UUID,
    artifactID: UUID,
    inkData: Data,
    previewData: Data?,
    isEmpty: Bool,
    language: AppLanguage,
    retentionPolicy: InkRetentionPolicy,
    contentKind: InkContentKind? = nil,
    recognitionCandidates: [InkRecognitionCandidate] = [],
    selectedText: String? = nil,
    recognitionConfidence: Double? = nil,
    recognitionProvider: String? = nil,
    recognitionReviewStatus: InkRecognitionReviewStatus? = nil,
    recognitionApprovedAt: Date? = nil
  ) {
    self.sessionID = sessionID
    self.itemID = itemID
    self.artifactID = artifactID
    self.inkData = inkData
    self.previewData = previewData
    self.isEmpty = isEmpty
    self.language = language
    self.retentionPolicy = retentionPolicy
    self.contentKind = contentKind
    self.recognitionCandidates = recognitionCandidates
    self.selectedText = selectedText
    self.recognitionConfidence = recognitionConfidence
    self.recognitionProvider = recognitionProvider
    self.recognitionReviewStatus = recognitionReviewStatus
    self.recognitionApprovedAt = recognitionApprovedAt
  }
}

struct SessionLearningContext: Equatable, Sendable {
  let packTitle: String
  let learningGoal: String
  let unitSummaries: [String]
}

struct SessionRuntimeState: Equatable, Sendable {
  var record: SessionRecord
  let items: [MemoryItem]
  var eventsByItemID: [UUID: PracticeEvent]
  var reviewStatesByItemID: [UUID: ReviewState]
  let context: SessionLearningContext

  init(
    record: SessionRecord,
    items: [MemoryItem],
    events: [PracticeEvent] = [],
    reviewStates: [ReviewState] = [],
    context: SessionLearningContext
  ) throws {
    guard !items.isEmpty else { throw SessionEngineError.noItems }
    guard items.map(\.id) == record.plannedItemIDs else {
      throw SessionEngineError.invalidItemPlan
    }

    self.record = record
    self.items = items
    var mappedEvents: [UUID: PracticeEvent] = [:]
    for event in events {
      guard mappedEvents[event.memoryItemID] == nil else {
        throw SessionEngineError.invalidRecoveredState
      }
      mappedEvents[event.memoryItemID] = event
    }
    eventsByItemID = mappedEvents

    let plannedItemIDs = Set(record.plannedItemIDs)
    var mappedReviews: [UUID: ReviewState] = [:]
    for reviewState in reviewStates {
      guard plannedItemIDs.contains(reviewState.memoryItemID),
        mappedReviews[reviewState.memoryItemID] == nil
      else {
        throw SessionEngineError.invalidRecoveredState
      }
      mappedReviews[reviewState.memoryItemID] = reviewState
    }
    reviewStatesByItemID = mappedReviews
    self.context = context
    try validateForRecovery()
  }

  var currentItem: MemoryItem? {
    guard items.indices.contains(record.currentItemIndex) else { return nil }
    return items[record.currentItemIndex]
  }

  var lifecycleState: SessionLifecycleState {
    switch record.status {
    case .paused: return .paused
    case .completed: return .completed
    case .abandoned: return .abandoned
    case .active:
      switch record.currentStep {
      case .prepare: return .preparing
      case .activation: return .activation
      case .learning: return .learning
      case .attempt: return .recall
      case .confidence: return .confidence
      case .feedback: return .feedback
      case .correct: return .correction
      case .transfer: return .transfer
      case .scheduling: return .scheduling
      case .close: return .closeout
      }
    }
  }

  var currentEvent: PracticeEvent? {
    guard let itemID = currentItem?.id else { return nil }
    return eventsByItemID[itemID]
  }

  var referenceAnswer: String? {
    guard record.currentStep.permitsReferenceAnswer,
      let item = currentItem,
      let event = eventsByItemID[item.id],
      event.behavior.wasAnswerRevealed,
      event.hasAttemptResponse,
      event.confidenceBeforeFeedback != nil
    else {
      return nil
    }
    return item.answer
  }

  var allEvents: [PracticeEvent] {
    eventsByItemID.values.sorted { left, right in
      let leftIndex = record.plannedItemIDs.firstIndex(of: left.memoryItemID) ?? .max
      let rightIndex = record.plannedItemIDs.firstIndex(of: right.memoryItemID) ?? .max
      return leftIndex < rightIndex
    }
  }

  var allReviewStates: [ReviewState] {
    reviewStatesByItemID.values.sorted { left, right in
      let leftIndex = record.plannedItemIDs.firstIndex(of: left.memoryItemID) ?? .max
      let rightIndex = record.plannedItemIDs.firstIndex(of: right.memoryItemID) ?? .max
      return leftIndex < rightIndex
    }
  }

  var canGoPrevious: Bool {
    guard record.status == .active else { return false }
    switch record.currentStep {
    case .prepare, .feedback:
      return false
    case .activation, .learning, .confidence, .correct, .transfer, .scheduling, .close:
      return true
    case .attempt:
      return true
    }
  }

  var canSkip: Bool {
    record.status == .active && record.currentStep == .attempt
  }

  mutating func apply(
    _ action: SessionAction,
    at date: Date,
    resumeToken: UUID,
    calendar: Calendar = .autoupdatingCurrent
  ) throws {
    switch action {
    case .pause:
      guard record.status == .active else { throw SessionEngineError.invalidStatus }
      record.status = .paused
      try checkpoint(at: date, resumeToken: resumeToken)
      return
    case .resume:
      guard record.status == .paused else { throw SessionEngineError.invalidStatus }
      record.status = .active
      try checkpoint(at: date, resumeToken: resumeToken)
      return
    case .abandon:
      guard record.status == .active || record.status == .paused else {
        throw SessionEngineError.invalidStatus
      }
      record.status = .abandoned
      record.completedAt = date
      try checkpoint(at: date, resumeToken: resumeToken)
      return
    default:
      guard record.status == .active else { throw SessionEngineError.invalidStatus }
    }

    switch action {
    case .begin:
      try require(step: .prepare)
      record.currentStep = .activation

    case .submitActivation(let text):
      try require(step: .activation)
      record.activationText = text.trimmingCharacters(in: .whitespacesAndNewlines)
      record.currentStep = .learning

    case .continueLearning:
      try require(step: .learning)
      _ = try ensureCurrentEvent(at: date)
      record.currentStep = .attempt

    case .submitAnswer(let text):
      try require(step: .attempt)
      let answer = text.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !answer.isEmpty else { throw SessionEngineError.responseRequired }
      var event = try ensureCurrentEvent(at: date)
      guard !event.behavior.wasAnswerRevealed else {
        throw SessionEngineError.answerRevealBlocked
      }
      event.answerText = answer
      event.inkArtifactID = nil
      event.approvedRecognitionText = nil
      event.handwritingContentKind = nil
      event.handwritingReviewStatus = nil
      event.behavior.inputMode = .keyboard
      event.confidenceBeforeFeedback = nil
      event.selfAssessment = nil
      event.correctionText = nil
      event.transferText = nil
      event.scheduledIntervalDays = nil
      event.scheduledReviewAt = nil
      event.skippedAt = nil
      event.learningCompletedAt = nil
      event.schedulerVersion = nil
      event.schedulerGrade = nil
      event.schedulingReasonCodes = nil
      event.schedulerPreviousIntervalDays = nil
      event.schedulerPreviousLapseCount = nil
      Self.resetSemanticAssessment(on: &event)
      event.score = nil
      event.behavior.responseLatencyMilliseconds = Self.milliseconds(
        from: event.occurredAt,
        to: date
      )
      eventsByItemID[event.memoryItemID] = event
      record.currentStep = .confidence

    case .submitHandwriting(let artifactID):
      try require(step: .attempt)
      var event = try ensureCurrentEvent(at: date)
      guard !event.behavior.wasAnswerRevealed else {
        throw SessionEngineError.answerRevealBlocked
      }
      guard event.inkArtifactID == artifactID,
        event.handwritingReviewStatus == .approved
          || event.handwritingReviewStatus == .manualFallback
      else {
        throw SessionEngineError.handwritingReviewRequired
      }
      if event.handwritingReviewStatus == .approved {
        guard event.handwritingContentKind == .text,
          nonempty(event.approvedRecognitionText) != nil
        else {
          throw SessionEngineError.handwritingReviewRequired
        }
      }
      event.answerText = nil
      event.inkArtifactID = artifactID
      event.behavior.inputMode = .handwriting
      event.confidenceBeforeFeedback = nil
      event.selfAssessment = nil
      event.correctionText = nil
      event.transferText = nil
      event.scheduledIntervalDays = nil
      event.scheduledReviewAt = nil
      event.skippedAt = nil
      event.learningCompletedAt = nil
      event.schedulerVersion = nil
      event.schedulerGrade = nil
      event.schedulingReasonCodes = nil
      event.schedulerPreviousIntervalDays = nil
      event.schedulerPreviousLapseCount = nil
      Self.resetSemanticAssessment(on: &event)
      event.score = nil
      event.behavior.responseLatencyMilliseconds = Self.milliseconds(
        from: event.occurredAt,
        to: date
      )
      eventsByItemID[event.memoryItemID] = event
      record.currentStep = .confidence

    case .submitConfidence(let confidence):
      try require(step: .confidence)
      guard (0...100).contains(confidence) else {
        throw SessionEngineError.invalidConfidence
      }
      guard var event = currentEvent, event.hasAttemptResponse else {
        throw SessionEngineError.attemptRequired
      }
      guard !event.behavior.wasAnswerRevealed else {
        throw SessionEngineError.answerRevealBlocked
      }
      event.confidenceBeforeFeedback = confidence
      event.behavior.wasAnswerRevealed = true
      eventsByItemID[event.memoryItemID] = event
      record.currentStep = .feedback

    case .submitSemanticAssessment(let assessmentRecord):
      try require(step: .feedback)
      guard var event = currentEvent,
        event.behavior.wasAnswerRevealed,
        event.hasAttemptResponse,
        event.confidenceBeforeFeedback != nil
      else {
        throw SessionEngineError.answerRevealBlocked
      }
      guard assessmentRecord.audit.sessionID == record.id,
        assessmentRecord.audit.itemID == event.memoryItemID,
        assessmentRecord.audit.attemptID == event.id
      else {
        throw SessionEngineError.invalidSemanticAssessment
      }
      do {
        try SemanticAssessmentResultValidator.validateStored(assessmentRecord.result)
      } catch {
        throw SessionEngineError.invalidSemanticAssessment
      }
      event.semanticAssessment = assessmentRecord.result
      event.semanticAssessmentAudit = assessmentRecord.audit
      event.semanticHintLevelUsed = nil
      event.semanticAssessmentOverride = nil
      event.behavior.hintCount = 0
      eventsByItemID[event.memoryItemID] = event

    case .requestSemanticHint(let level):
      try require(step: .feedback)
      guard (1...3).contains(level) else {
        throw SessionEngineError.invalidHintLevel
      }
      guard var event = currentEvent,
        event.semanticAssessment != nil,
        event.semanticAssessmentAudit != nil
      else {
        throw SessionEngineError.semanticAssessmentRequired
      }
      let previousLevel = event.semanticHintLevelUsed ?? 0
      guard level == min(previousLevel + 1, 3) || level <= previousLevel else {
        throw SessionEngineError.invalidHintLevel
      }
      event.semanticHintLevelUsed = max(previousLevel, level)
      event.behavior.hintCount = max(event.behavior.hintCount, level)
      eventsByItemID[event.memoryItemID] = event

    case .submitSelfAssessment(let assessment):
      try require(step: .feedback)
      guard var event = currentEvent,
        event.behavior.wasAnswerRevealed,
        event.confidenceBeforeFeedback != nil
      else {
        throw SessionEngineError.answerRevealBlocked
      }
      event.selfAssessment = assessment
      event.score = assessment.score
      if let semanticAssessment = event.semanticAssessment,
        semanticAssessment.suggestedAssessment != assessment
      {
        event.semanticAssessmentOverride = SemanticAssessmentOverride(
          providerSuggestion: semanticAssessment.suggestedAssessment,
          learnerSelection: assessment,
          recordedAt: date
        )
      } else {
        event.semanticAssessmentOverride = nil
      }
      eventsByItemID[event.memoryItemID] = event
      record.currentStep = .correct

    case .submitCorrection(let text):
      try require(step: .correct)
      let correction = text.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !correction.isEmpty else { throw SessionEngineError.correctionRequired }
      guard var event = currentEvent, event.selfAssessment != nil else {
        throw SessionEngineError.selfAssessmentRequired
      }
      event.correctionText = correction
      eventsByItemID[event.memoryItemID] = event
      record.currentStep = .transfer

    case .submitTransfer(let text):
      try require(step: .transfer)
      let transfer = text.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !transfer.isEmpty else { throw SessionEngineError.transferRequired }
      guard var event = currentEvent,
        event.selfAssessment != nil,
        nonempty(event.correctionText) != nil
      else {
        throw SessionEngineError.correctionRequired
      }
      event.transferText = transfer
      try schedule(event: &event, at: date, calendar: calendar)
      eventsByItemID[event.memoryItemID] = event
      record.currentStep = .scheduling

    case .advance:
      try require(step: .scheduling)
      guard let event = currentEvent,
        event.scheduledIntervalDays != nil,
        event.scheduledReviewAt != nil
      else {
        throw SessionEngineError.scheduleRequired
      }
      try advanceToNextItemOrClose(at: date)

    case .previous:
      try movePrevious()

    case .skip:
      try require(step: .attempt)
      var event = try ensureCurrentEvent(at: date)
      guard !event.behavior.wasAnswerRevealed else {
        throw SessionEngineError.answerRevealBlocked
      }
      event.answerText = nil
      event.inkArtifactID = nil
      event.approvedRecognitionText = nil
      event.handwritingContentKind = nil
      event.handwritingReviewStatus = nil
      event.confidenceBeforeFeedback = nil
      event.score = nil
      event.selfAssessment = nil
      event.correctionText = nil
      event.transferText = nil
      event.skippedAt = date
      Self.resetSemanticAssessment(on: &event)
      try schedule(event: &event, at: date, calendar: calendar)
      eventsByItemID[event.memoryItemID] = event
      try advanceToNextItemOrClose(at: date)

    case .finish:
      try require(step: .close)
      record.status = .completed
      record.completedAt = date

    case .pause, .resume, .abandon:
      preconditionFailure("Handled before the active-session transition switch")
    }

    try checkpoint(at: date, resumeToken: resumeToken)
    try validateForRecovery()
  }

  mutating func applyDraft(
    _ update: SessionDraftUpdate,
    at date: Date,
    resumeToken: UUID
  ) throws {
    guard record.status == .active else { throw SessionEngineError.invalidStatus }
    guard record.id == update.sessionID, currentItem?.id == update.itemID else {
      throw SessionEngineError.invalidItemPlan
    }

    let draft = nonempty(update.text) == nil ? nil : update.text
    switch update.field {
    case .activation:
      try require(step: .activation)
      record.activationText = draft
    case .answer:
      try require(step: .attempt)
      var event = try ensureCurrentEvent(at: date)
      guard !event.behavior.wasAnswerRevealed else {
        throw SessionEngineError.answerRevealBlocked
      }
      event.answerText = draft
      event.inkArtifactID = nil
      event.approvedRecognitionText = nil
      event.handwritingContentKind = nil
      event.handwritingReviewStatus = nil
      event.behavior.inputMode = .keyboard
      Self.resetSemanticAssessment(on: &event)
      eventsByItemID[event.memoryItemID] = event
    case .correction:
      try require(step: .correct)
      guard var event = currentEvent, event.selfAssessment != nil else {
        throw SessionEngineError.selfAssessmentRequired
      }
      event.correctionText = draft
      eventsByItemID[event.memoryItemID] = event
    case .transfer:
      try require(step: .transfer)
      guard var event = currentEvent, nonempty(event.correctionText) != nil else {
        throw SessionEngineError.correctionRequired
      }
      event.transferText = draft
      eventsByItemID[event.memoryItemID] = event
    }

    try checkpoint(at: date, resumeToken: resumeToken)
    try validateForRecovery()
  }

  mutating func applyInkDraft(
    _ update: SessionInkDraftUpdate,
    at date: Date,
    resumeToken: UUID
  ) throws {
    guard record.status == .active else { throw SessionEngineError.invalidStatus }
    guard record.id == update.sessionID, currentItem?.id == update.itemID else {
      throw SessionEngineError.invalidItemPlan
    }
    try require(step: .attempt)
    var event = try ensureCurrentEvent(at: date)
    guard !event.behavior.wasAnswerRevealed else {
      throw SessionEngineError.answerRevealBlocked
    }
    event.answerText = nil
    event.inkArtifactID = update.artifactID
    event.approvedRecognitionText =
      update.recognitionReviewStatus == .approved
      ? nonempty(update.selectedText)
      : nil
    event.handwritingContentKind = update.contentKind
    event.handwritingReviewStatus = update.recognitionReviewStatus
    event.behavior.inputMode = .handwriting
    Self.resetSemanticAssessment(on: &event)
    eventsByItemID[event.memoryItemID] = event
    try checkpoint(at: date, resumeToken: resumeToken)
    try validateForRecovery()
  }

  mutating func removeInkDraft(
    sessionID: UUID,
    itemID: UUID,
    at date: Date,
    resumeToken: UUID
  ) throws {
    guard record.status == .active else { throw SessionEngineError.invalidStatus }
    guard record.id == sessionID, currentItem?.id == itemID else {
      throw SessionEngineError.invalidItemPlan
    }
    try require(step: .attempt)
    var event = try ensureCurrentEvent(at: date)
    guard !event.behavior.wasAnswerRevealed else {
      throw SessionEngineError.answerRevealBlocked
    }
    event.inkArtifactID = nil
    event.approvedRecognitionText = nil
    event.handwritingContentKind = nil
    event.handwritingReviewStatus = nil
    if nonempty(event.answerText) == nil {
      event.behavior.inputMode = .keyboard
    }
    Self.resetSemanticAssessment(on: &event)
    eventsByItemID[event.memoryItemID] = event
    try checkpoint(at: date, resumeToken: resumeToken)
    try validateForRecovery()
  }

  func validateForRecovery() throws {
    do {
      try record.validate()
    } catch {
      throw SessionEngineError.invalidRecoveredState
    }

    guard !items.isEmpty,
      items.map(\.id) == record.plannedItemIDs,
      items.indices.contains(record.currentItemIndex)
    else {
      throw SessionEngineError.invalidRecoveredState
    }

    let plannedIDs = Set(record.plannedItemIDs)
    for reviewState in reviewStatesByItemID.values {
      do {
        try reviewState.validate()
      } catch {
        throw SessionEngineError.invalidRecoveredState
      }
      guard plannedIDs.contains(reviewState.memoryItemID) else {
        throw SessionEngineError.invalidRecoveredState
      }
    }
    for event in eventsByItemID.values {
      do {
        try event.validate()
      } catch {
        throw SessionEngineError.invalidRecoveredState
      }
      guard event.sessionID == record.id, plannedIDs.contains(event.memoryItemID) else {
        throw SessionEngineError.invalidRecoveredState
      }
      if event.behavior.wasAnswerRevealed {
        guard event.hasAttemptResponse, event.confidenceBeforeFeedback != nil else {
          throw SessionEngineError.invalidRecoveredState
        }
      }
      if event.skippedAt != nil {
        guard !event.behavior.wasAnswerRevealed, event.answerText == nil else {
          throw SessionEngineError.invalidRecoveredState
        }
      }
      if event.selfAssessment != nil, !event.behavior.wasAnswerRevealed {
        throw SessionEngineError.invalidRecoveredState
      }
      if event.semanticAssessment != nil {
        guard event.semanticAssessmentAudit != nil,
          event.behavior.wasAnswerRevealed,
          event.hasAttemptResponse,
          event.confidenceBeforeFeedback != nil
        else {
          throw SessionEngineError.invalidRecoveredState
        }
      }
      if event.semanticHintLevelUsed != nil, event.semanticAssessment == nil {
        throw SessionEngineError.invalidRecoveredState
      }
      if let assessmentOverride = event.semanticAssessmentOverride {
        guard event.selfAssessment == assessmentOverride.learnerSelection,
          event.semanticAssessment?.suggestedAssessment
            == assessmentOverride.providerSuggestion
        else {
          throw SessionEngineError.invalidRecoveredState
        }
      }
      if nonempty(event.correctionText) != nil, event.selfAssessment == nil {
        throw SessionEngineError.invalidRecoveredState
      }
      if nonempty(event.transferText) != nil, nonempty(event.correctionText) == nil {
        throw SessionEngineError.invalidRecoveredState
      }
      if event.scheduledReviewAt != nil || event.scheduledIntervalDays != nil {
        let hasCompletedTransfer = nonempty(event.transferText) != nil
        guard hasCompletedTransfer || event.skippedAt != nil,
          event.scheduledReviewAt != nil,
          event.scheduledIntervalDays != nil,
          reviewStatesByItemID[event.memoryItemID]?.lastPracticeEventID == event.id
        else {
          throw SessionEngineError.invalidRecoveredState
        }
      }
    }

    for priorIndex in 0..<record.currentItemIndex {
      let priorItemID = record.plannedItemIDs[priorIndex]
      guard let priorEvent = eventsByItemID[priorItemID],
        priorEvent.scheduledReviewAt != nil,
        priorEvent.scheduledIntervalDays != nil
      else {
        throw SessionEngineError.invalidRecoveredState
      }
    }

    guard let event = currentEvent else {
      switch record.currentStep {
      case .prepare, .activation, .learning:
        guard record.currentItemIndex == 0 else {
          throw SessionEngineError.invalidRecoveredState
        }
        return
      case .attempt, .confidence, .feedback, .correct, .transfer, .scheduling, .close:
        throw SessionEngineError.invalidRecoveredState
      }
    }

    switch record.currentStep {
    case .prepare, .activation, .learning:
      guard record.currentItemIndex == 0, !event.behavior.wasAnswerRevealed else {
        throw SessionEngineError.invalidRecoveredState
      }
    case .attempt:
      guard !event.behavior.wasAnswerRevealed else {
        throw SessionEngineError.invalidRecoveredState
      }
    case .confidence:
      guard event.hasAttemptResponse, !event.behavior.wasAnswerRevealed else {
        throw SessionEngineError.invalidRecoveredState
      }
    case .feedback:
      guard event.behavior.wasAnswerRevealed, event.confidenceBeforeFeedback != nil else {
        throw SessionEngineError.invalidRecoveredState
      }
    case .correct:
      guard event.selfAssessment != nil, referenceAnswer != nil else {
        throw SessionEngineError.invalidRecoveredState
      }
    case .transfer:
      guard nonempty(event.correctionText) != nil, referenceAnswer != nil else {
        throw SessionEngineError.invalidRecoveredState
      }
    case .scheduling:
      guard nonempty(event.transferText) != nil,
        event.scheduledReviewAt != nil,
        event.scheduledIntervalDays != nil,
        referenceAnswer != nil
      else {
        throw SessionEngineError.invalidRecoveredState
      }
    case .close:
      for itemID in record.plannedItemIDs {
        guard let completedEvent = eventsByItemID[itemID],
          completedEvent.scheduledReviewAt != nil,
          completedEvent.scheduledIntervalDays != nil
        else {
          throw SessionEngineError.invalidRecoveredState
        }
      }
    }
  }

  private mutating func ensureCurrentEvent(at date: Date) throws -> PracticeEvent {
    guard let item = currentItem else { throw SessionEngineError.invalidItemPlan }
    if let event = eventsByItemID[item.id] {
      return event
    }
    let event = PracticeEvent(
      id: SessionStableIdentifier.practiceEventID(sessionID: record.id, itemID: item.id),
      sessionID: record.id,
      memoryItemID: item.id,
      occurredAt: date,
      behavior: PracticeBehaviorMetadata(
        inputMode: .keyboard,
        responseLatencyMilliseconds: 0
      )
    )
    eventsByItemID[item.id] = event
    return event
  }

  private mutating func schedule(
    event: inout PracticeEvent,
    at date: Date,
    calendar: Calendar
  ) throws {
    guard let item = items.first(where: { $0.id == event.memoryItemID }) else {
      throw SessionEngineError.invalidItemPlan
    }
    let existing = reviewStatesByItemID[event.memoryItemID]
    if event.schedulerVersion == nil {
      if existing?.lastPracticeEventID == event.id {
        event.schedulerPreviousIntervalDays = nil
        event.schedulerPreviousLapseCount = max(
          (existing?.lapseCount ?? 0) - (event.selfAssessment == .incorrect ? 1 : 0),
          0
        )
      } else {
        event.schedulerPreviousIntervalDays = existing?.intervalDays
        event.schedulerPreviousLapseCount = existing?.lapseCount ?? 0
      }
    }

    let decision = try AdaptiveScheduler().decision(
      item: item,
      event: event,
      previousIntervalDays: event.schedulerPreviousIntervalDays,
      previousLapseCount: event.schedulerPreviousLapseCount ?? 0,
      at: event.occurredAt,
      calendar: calendar
    )
    event.schedulerVersion = AdaptiveSchedulingDecision.version
    event.schedulerGrade = decision.grade
    event.schedulingReasonCodes = decision.reasons
    event.scheduledIntervalDays = decision.intervalDays
    event.scheduledReviewAt = decision.dueAt
    event.learningCompletedAt = event.learningCompletedAt ?? date

    let review = ReviewState(
      id: existing?.id ?? SessionStableIdentifier.reviewStateID(itemID: event.memoryItemID),
      memoryItemID: event.memoryItemID,
      dueAt: decision.dueAt,
      intervalDays: decision.intervalDays,
      lapseCount: decision.resultingLapseCount,
      lastPracticeEventID: event.id,
      updatedAt: date
    )
    reviewStatesByItemID[event.memoryItemID] = review
  }

  private mutating func advanceToNextItemOrClose(at date: Date) throws {
    if record.currentItemIndex + 1 < items.count {
      record.currentItemIndex += 1
      record.currentStep = .attempt
      _ = try ensureCurrentEvent(at: date)
    } else {
      record.currentStep = .close
    }
  }

  private mutating func movePrevious() throws {
    switch record.currentStep {
    case .prepare, .feedback:
      throw SessionEngineError.invalidStep
    case .activation:
      record.currentStep = .prepare
    case .learning:
      record.currentStep = .activation
    case .attempt:
      if record.currentItemIndex > 0 {
        record.currentItemIndex -= 1
        record.currentStep = .scheduling
      } else {
        record.currentStep = .learning
      }
    case .confidence:
      guard currentEvent?.behavior.wasAnswerRevealed == false else {
        throw SessionEngineError.answerRevealBlocked
      }
      record.currentStep = .attempt
    case .correct:
      record.currentStep = .feedback
    case .transfer:
      record.currentStep = .correct
    case .scheduling:
      record.currentStep = .transfer
    case .close:
      record.currentItemIndex = max(items.count - 1, 0)
      record.currentStep = .scheduling
    }
  }

  private func require(step: SessionStep) throws {
    guard record.currentStep == step else { throw SessionEngineError.invalidStep }
  }

  private mutating func checkpoint(at date: Date, resumeToken: UUID) throws {
    guard record.checkpointSequence < SessionRecord.maximumCheckpointSequence else {
      throw SessionEngineError.invalidRecoveredState
    }
    record.resumeToken = resumeToken
    record.checkpointSequence += 1
    record.updatedAt = date
  }

  private static func milliseconds(from start: Date, to end: Date) -> Int {
    let raw = max(0, end.timeIntervalSince(start) * 1_000)
    return Int(min(raw, Double(Int.max)))
  }

  private static func resetSemanticAssessment(on event: inout PracticeEvent) {
    event.semanticAssessment = nil
    event.semanticAssessmentAudit = nil
    event.semanticHintLevelUsed = nil
    event.semanticAssessmentOverride = nil
    event.behavior.hintCount = 0
  }
}

private func nonempty(_ value: String?) -> String? {
  guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty
  else {
    return nil
  }
  return trimmed
}

extension PracticeEvent {
  var hasAttemptResponse: Bool {
    nonempty(answerText) != nil || inkArtifactID != nil
  }
}

enum SessionStableIdentifier {
  static func practiceEventID(sessionID: UUID, itemID: UUID) -> UUID {
    uuid(input: "Session|\(sessionID.uuidString)|PracticeEvent|\(itemID.uuidString)")
  }

  static func reviewStateID(itemID: UUID) -> UUID {
    uuid(input: "ReviewState|\(itemID.uuidString)")
  }

  static func inkArtifactID(sessionID: UUID, itemID: UUID) -> UUID {
    uuid(input: "Session|\(sessionID.uuidString)|InkArtifact|\(itemID.uuidString)")
  }

  private static func uuid(input: String) -> UUID {
    var bytes = Array(SHA256.hash(data: Data(input.utf8)).prefix(16))
    bytes[6] = (bytes[6] & 0x0F) | 0x50
    bytes[8] = (bytes[8] & 0x3F) | 0x80
    return UUID(
      uuid: (
        bytes[0], bytes[1], bytes[2], bytes[3],
        bytes[4], bytes[5], bytes[6], bytes[7],
        bytes[8], bytes[9], bytes[10], bytes[11],
        bytes[12], bytes[13], bytes[14], bytes[15]
      )
    )
  }
}
