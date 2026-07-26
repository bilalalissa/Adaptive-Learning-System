import Foundation

struct UserProfile: Codable, Equatable, Identifiable, Sendable {
  let id: UUID
  var displayName: String
  let createdAt: Date
  var updatedAt: Date

  init(
    id: UUID = UUID(),
    displayName: String,
    createdAt: Date = Date(),
    updatedAt: Date = Date()
  ) {
    self.id = id
    self.displayName = displayName
    self.createdAt = createdAt
    self.updatedAt = updatedAt
  }
}

struct LearningPackRevisionID: Codable, Equatable, Hashable, Sendable {
  let packID: String
  let revision: Int

  var persistenceKey: String {
    "\(packID)#\(revision)"
  }
}

struct LearningPack: Codable, Equatable, Identifiable, Sendable {
  var id: LearningPackRevisionID {
    LearningPackRevisionID(packID: packID, revision: revision)
  }

  let packID: String
  let revision: Int
  var title: String
  var learningGoal: String
  var languages: [AppLanguage]
  var sourceReferences: [String]
  var importedDocument: LearningPackDocument?
  var libraryState: LibraryLearningState?
  let createdAt: Date
  var updatedAt: Date

  init(
    packID: String,
    revision: Int,
    title: String,
    learningGoal: String,
    languages: [AppLanguage],
    sourceReferences: [String] = [],
    importedDocument: LearningPackDocument? = nil,
    libraryState: LibraryLearningState? = nil,
    createdAt: Date = Date(),
    updatedAt: Date = Date()
  ) {
    self.packID = packID
    self.revision = revision
    self.title = title
    self.learningGoal = learningGoal
    self.languages = languages
    self.sourceReferences = sourceReferences
    self.importedDocument = importedDocument
    self.libraryState = libraryState
    self.createdAt = createdAt
    self.updatedAt = updatedAt
  }
}

struct LearningUnit: Codable, Equatable, Identifiable, Sendable {
  let id: UUID
  let packID: String
  let packRevision: Int
  var order: Int
  var title: String
  var summary: String
  var updatedAt: Date

  var packPersistenceKey: String {
    LearningPackRevisionID(packID: packID, revision: packRevision).persistenceKey
  }

  init(
    id: UUID = UUID(),
    packID: String,
    packRevision: Int,
    order: Int,
    title: String,
    summary: String,
    updatedAt: Date = Date()
  ) {
    self.id = id
    self.packID = packID
    self.packRevision = packRevision
    self.order = order
    self.title = title
    self.summary = summary
    self.updatedAt = updatedAt
  }
}

struct MemoryItem: Codable, Equatable, Identifiable, Sendable {
  let id: UUID
  let unitID: UUID
  var prompt: String
  var answer: String
  var importance: Double
  var updatedAt: Date

  init(
    id: UUID = UUID(),
    unitID: UUID,
    prompt: String,
    answer: String,
    importance: Double = 0.5,
    updatedAt: Date = Date()
  ) {
    self.id = id
    self.unitID = unitID
    self.prompt = prompt
    self.answer = answer
    self.importance = importance
    self.updatedAt = updatedAt
  }
}

enum SessionStatus: String, Codable, CaseIterable, Sendable {
  case active
  case paused
  case completed
  case abandoned
}

enum SessionStep: String, Codable, CaseIterable, Sendable {
  case prepare
  case activation
  case learning
  case attempt
  case confidence
  case feedback
  case correct
  case transfer
  case scheduling
  case close
}

struct SessionRecord: Codable, Equatable, Identifiable, Sendable {
  static let maximumCheckpointSequence = 1_000_000_000

  let id: UUID
  let profileID: UUID
  var plannedItemIDs: [UUID]
  var currentItemIndex: Int
  var currentStep: SessionStep
  var status: SessionStatus
  let startedAt: Date
  var completedAt: Date?
  var resumeToken: UUID
  var checkpointSequence: Int
  var updatedAt: Date
  var packID: String?
  var packRevision: Int?
  var activationText: String?
  var sessionDepth: TodaySessionDepth?

  init(
    id: UUID = UUID(),
    profileID: UUID,
    plannedItemIDs: [UUID] = [],
    currentItemIndex: Int = 0,
    currentStep: SessionStep = .prepare,
    status: SessionStatus = .active,
    startedAt: Date = Date(),
    completedAt: Date? = nil,
    resumeToken: UUID = UUID(),
    checkpointSequence: Int = 0,
    updatedAt: Date = Date(),
    packID: String? = nil,
    packRevision: Int? = nil,
    activationText: String? = nil,
    sessionDepth: TodaySessionDepth? = nil
  ) {
    self.id = id
    self.profileID = profileID
    self.plannedItemIDs = plannedItemIDs
    self.currentItemIndex = currentItemIndex
    self.currentStep = currentStep
    self.status = status
    self.startedAt = startedAt
    self.completedAt = completedAt
    self.resumeToken = resumeToken
    self.checkpointSequence = checkpointSequence
    self.updatedAt = updatedAt
    self.packID = packID
    self.packRevision = packRevision
    self.activationText = activationText
    self.sessionDepth = sessionDepth
  }
}

enum PracticeInputMode: String, Codable, CaseIterable, Sendable {
  case keyboard
  case handwriting
  case voice
  case selfAssessment
}

enum InkContentKind: String, Codable, CaseIterable, Identifiable, Sendable {
  case unknown
  case text
  case equation
  case drawing

  var id: Self { self }
}

enum InkRecognitionReviewStatus: String, Codable, CaseIterable, Sendable {
  case candidate
  case approved
  case manualFallback
}

struct InkRecognitionCandidate: Codable, Equatable, Sendable {
  let text: String
  let confidence: Double
}

/// Deliberately contains behavior only. Answer text belongs on `PracticeEvent.answerText`
/// and can never be inserted into analytics metadata by adding an arbitrary dictionary key.
struct PracticeBehaviorMetadata: Codable, Equatable, Sendable {
  static let maximumHintCount = 10_000

  var inputMode: PracticeInputMode
  var responseLatencyMilliseconds: Int
  var hintCount: Int
  var attemptNumber: Int
  var wasAnswerRevealed: Bool

  init(
    inputMode: PracticeInputMode,
    responseLatencyMilliseconds: Int,
    hintCount: Int = 0,
    attemptNumber: Int = 1,
    wasAnswerRevealed: Bool = false
  ) {
    self.inputMode = inputMode
    self.responseLatencyMilliseconds = responseLatencyMilliseconds
    self.hintCount = hintCount
    self.attemptNumber = attemptNumber
    self.wasAnswerRevealed = wasAnswerRevealed
  }
}

struct PracticeEvent: Codable, Equatable, Identifiable, Sendable {
  let id: UUID
  let sessionID: UUID
  let memoryItemID: UUID
  let occurredAt: Date
  var answerText: String?
  var inkArtifactID: UUID?
  var approvedRecognitionText: String?
  var handwritingContentKind: InkContentKind?
  var handwritingReviewStatus: InkRecognitionReviewStatus?
  var score: Double?
  var confidenceBeforeFeedback: Int?
  var behavior: PracticeBehaviorMetadata
  var selfAssessment: SessionSelfAssessment?
  var correctionText: String?
  var transferText: String?
  var scheduledIntervalDays: Int?
  var scheduledReviewAt: Date?
  var skippedAt: Date?
  var learningCompletedAt: Date?
  var schedulerVersion: String?
  var schedulerGrade: SchedulerGrade?
  var schedulingReasonCodes: [SchedulingReasonCode]?
  var schedulerPreviousIntervalDays: Int?
  var schedulerPreviousLapseCount: Int?
  var semanticAssessment: SemanticAssessmentResult?
  var semanticAssessmentAudit: SemanticAssessmentAuditMetadata?
  var semanticHintLevelUsed: Int?
  var semanticAssessmentOverride: SemanticAssessmentOverride?

  init(
    id: UUID = UUID(),
    sessionID: UUID,
    memoryItemID: UUID,
    occurredAt: Date = Date(),
    answerText: String? = nil,
    inkArtifactID: UUID? = nil,
    approvedRecognitionText: String? = nil,
    handwritingContentKind: InkContentKind? = nil,
    handwritingReviewStatus: InkRecognitionReviewStatus? = nil,
    score: Double? = nil,
    confidenceBeforeFeedback: Int? = nil,
    behavior: PracticeBehaviorMetadata,
    selfAssessment: SessionSelfAssessment? = nil,
    correctionText: String? = nil,
    transferText: String? = nil,
    scheduledIntervalDays: Int? = nil,
    scheduledReviewAt: Date? = nil,
    skippedAt: Date? = nil,
    learningCompletedAt: Date? = nil,
    schedulerVersion: String? = nil,
    schedulerGrade: SchedulerGrade? = nil,
    schedulingReasonCodes: [SchedulingReasonCode]? = nil,
    schedulerPreviousIntervalDays: Int? = nil,
    schedulerPreviousLapseCount: Int? = nil,
    semanticAssessment: SemanticAssessmentResult? = nil,
    semanticAssessmentAudit: SemanticAssessmentAuditMetadata? = nil,
    semanticHintLevelUsed: Int? = nil,
    semanticAssessmentOverride: SemanticAssessmentOverride? = nil
  ) {
    self.id = id
    self.sessionID = sessionID
    self.memoryItemID = memoryItemID
    self.occurredAt = occurredAt
    self.answerText = answerText
    self.inkArtifactID = inkArtifactID
    self.approvedRecognitionText = approvedRecognitionText
    self.handwritingContentKind = handwritingContentKind
    self.handwritingReviewStatus = handwritingReviewStatus
    self.score = score
    self.confidenceBeforeFeedback = confidenceBeforeFeedback
    self.behavior = behavior
    self.selfAssessment = selfAssessment
    self.correctionText = correctionText
    self.transferText = transferText
    self.scheduledIntervalDays = scheduledIntervalDays
    self.scheduledReviewAt = scheduledReviewAt
    self.skippedAt = skippedAt
    self.learningCompletedAt = learningCompletedAt
    self.schedulerVersion = schedulerVersion
    self.schedulerGrade = schedulerGrade
    self.schedulingReasonCodes = schedulingReasonCodes
    self.schedulerPreviousIntervalDays = schedulerPreviousIntervalDays
    self.schedulerPreviousLapseCount = schedulerPreviousLapseCount
    self.semanticAssessment = semanticAssessment
    self.semanticAssessmentAudit = semanticAssessmentAudit
    self.semanticHintLevelUsed = semanticHintLevelUsed
    self.semanticAssessmentOverride = semanticAssessmentOverride
  }
}

struct ReviewState: Codable, Equatable, Identifiable, Sendable {
  static let maximumLapseCount = 1_000_000

  let id: UUID
  let memoryItemID: UUID
  var dueAt: Date
  var intervalDays: Int
  var lapseCount: Int
  var lastPracticeEventID: UUID?
  var updatedAt: Date

  init(
    id: UUID = UUID(),
    memoryItemID: UUID,
    dueAt: Date,
    intervalDays: Int,
    lapseCount: Int = 0,
    lastPracticeEventID: UUID? = nil,
    updatedAt: Date = Date()
  ) {
    self.id = id
    self.memoryItemID = memoryItemID
    self.dueAt = dueAt
    self.intervalDays = intervalDays
    self.lapseCount = lapseCount
    self.lastPracticeEventID = lastPracticeEventID
    self.updatedAt = updatedAt
  }
}

enum InkRetentionPolicy: String, Codable, CaseIterable, Sendable {
  case keepUntilUserDeletes
  case keepWithAttempt
  case discardAfterAssessment
}

enum InkArtifactStorageLimits {
  static let maximumInkByteCount = 16 * 1_024 * 1_024
  static let maximumPreviewByteCount = 8 * 1_024 * 1_024
  static let maximumRecognitionCandidateCount = 5
  static let maximumRecognitionTextLength = 8_192
}

struct InkArtifact: Codable, Equatable, Identifiable, Sendable {
  let id: UUID
  let memoryItemID: UUID
  let sessionID: UUID
  var practiceEventID: UUID?
  var inkData: Data
  var previewData: Data?
  var recognitionCandidates: [String]
  var recognitionCandidateDetails: [InkRecognitionCandidate]?
  var selectedText: String?
  var recognitionConfidence: Double?
  var contentKind: InkContentKind?
  var recognitionProvider: String?
  var recognitionReviewStatus: InkRecognitionReviewStatus?
  var recognitionApprovedAt: Date?
  var languages: [AppLanguage]
  var retentionPolicy: InkRetentionPolicy
  var updatedAt: Date

  init(
    id: UUID = UUID(),
    memoryItemID: UUID,
    sessionID: UUID,
    practiceEventID: UUID? = nil,
    inkData: Data,
    previewData: Data? = nil,
    recognitionCandidates: [String] = [],
    recognitionCandidateDetails: [InkRecognitionCandidate]? = nil,
    selectedText: String? = nil,
    recognitionConfidence: Double? = nil,
    contentKind: InkContentKind? = nil,
    recognitionProvider: String? = nil,
    recognitionReviewStatus: InkRecognitionReviewStatus? = nil,
    recognitionApprovedAt: Date? = nil,
    languages: [AppLanguage] = [],
    retentionPolicy: InkRetentionPolicy = .keepWithAttempt,
    updatedAt: Date = Date()
  ) {
    self.id = id
    self.memoryItemID = memoryItemID
    self.sessionID = sessionID
    self.practiceEventID = practiceEventID
    self.inkData = inkData
    self.previewData = previewData
    self.recognitionCandidates = recognitionCandidates
    self.recognitionCandidateDetails = recognitionCandidateDetails
    self.selectedText = selectedText
    self.recognitionConfidence = recognitionConfidence
    self.contentKind = contentKind
    self.recognitionProvider = recognitionProvider
    self.recognitionReviewStatus = recognitionReviewStatus
    self.recognitionApprovedAt = recognitionApprovedAt
    self.languages = languages
    self.retentionPolicy = retentionPolicy
    self.updatedAt = updatedAt
  }
}

struct AppSettings: Codable, Equatable, Identifiable, Sendable {
  let id: String
  var interfaceLanguage: AppLanguage
  var contentLanguage: LearningLanguagePreference
  var answerLanguage: LearningLanguagePreference
  var feedbackLanguage: LearningLanguagePreference
  var autoLockInterval: AutoLockInterval
  var dailyStudyLimitMinutes: Int
  var dailyNewItemLimit: Int?
  var dailyReviewItemLimit: Int?
  var studyDayEnergyPreferences: [StudyDayEnergyPreference]?
  var preferredSessionDepth: TodaySessionDepth?
  var studyDayOverrides: [StudyDayOverride]?
  var cloudAssessmentPolicy: CloudAssessmentPolicy?
  var sensitiveContentPolicy: SensitiveContentPolicy?
  var renewalWarningsEnabled: Bool?
  var renewalStandingAuthorization: Bool?
  var renewalAuditEvents: [RenewalAuditEvent]?
  var updatedAt: Date

  init(
    id: String = "current",
    interfaceLanguage: AppLanguage = .english,
    contentLanguage: LearningLanguagePreference = .english,
    answerLanguage: LearningLanguagePreference = .english,
    feedbackLanguage: LearningLanguagePreference = .english,
    autoLockInterval: AutoLockInterval = .oneMinute,
    dailyStudyLimitMinutes: Int = 30,
    dailyNewItemLimit: Int? = nil,
    dailyReviewItemLimit: Int? = nil,
    studyDayEnergyPreferences: [StudyDayEnergyPreference]? = nil,
    preferredSessionDepth: TodaySessionDepth? = nil,
    studyDayOverrides: [StudyDayOverride]? = nil,
    cloudAssessmentPolicy: CloudAssessmentPolicy? = nil,
    sensitiveContentPolicy: SensitiveContentPolicy? = nil,
    renewalWarningsEnabled: Bool? = nil,
    renewalStandingAuthorization: Bool? = nil,
    renewalAuditEvents: [RenewalAuditEvent]? = nil,
    updatedAt: Date = Date()
  ) {
    self.id = id
    self.interfaceLanguage = interfaceLanguage
    self.contentLanguage = contentLanguage
    self.answerLanguage = answerLanguage
    self.feedbackLanguage = feedbackLanguage
    self.autoLockInterval = autoLockInterval
    self.dailyStudyLimitMinutes = dailyStudyLimitMinutes
    self.dailyNewItemLimit = dailyNewItemLimit
    self.dailyReviewItemLimit = dailyReviewItemLimit
    self.studyDayEnergyPreferences = studyDayEnergyPreferences
    self.preferredSessionDepth = preferredSessionDepth
    self.studyDayOverrides = studyDayOverrides
    self.cloudAssessmentPolicy = cloudAssessmentPolicy
    self.sensitiveContentPolicy = sensitiveContentPolicy
    self.renewalWarningsEnabled = renewalWarningsEnabled
    self.renewalStandingAuthorization = renewalStandingAuthorization
    self.renewalAuditEvents = renewalAuditEvents
    self.updatedAt = updatedAt
  }
}

enum DomainValidationError: Error, Equatable {
  case emptyIdentifier
  case invalidRevision
  case invalidOrder
  case invalidImportance
  case invalidCurrentItemIndex
  case invalidCheckpointSequence
  case invalidSessionPackIdentity
  case invalidBehaviorValue
  case invalidScore
  case invalidConfidence
  case invalidReviewInterval
  case invalidSchedulingDecision
  case invalidRecognitionConfidence
  case invalidRecognitionReview
  case invalidSemanticAssessment
  case invalidAssessmentAudit
  case invalidAssessmentOverride
  case inkArtifactTooLarge
  case inkPreviewTooLarge
  case invalidStudyLimit
  case invalidDailyPlanLimits
  case invalidStudyDayOverrides
  case invalidRenewalAudit
}

extension LearningPack {
  func validate() throws {
    guard !packID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      packID.count <= 256,
      packID.unicodeScalars.allSatisfy({
        !CharacterSet.controlCharacters.contains($0)
      })
    else {
      throw DomainValidationError.emptyIdentifier
    }
    guard revision > 0 else { throw DomainValidationError.invalidRevision }
  }
}

extension LearningUnit {
  func validate() throws {
    guard order >= 0 else { throw DomainValidationError.invalidOrder }
    guard packRevision > 0 else { throw DomainValidationError.invalidRevision }
  }
}

extension MemoryItem {
  func validate() throws {
    guard (0...1).contains(importance) else { throw DomainValidationError.invalidImportance }
  }
}

extension SessionRecord {
  func validate() throws {
    guard currentItemIndex >= 0 && currentItemIndex <= plannedItemIDs.count else {
      throw DomainValidationError.invalidCurrentItemIndex
    }
    guard (0...Self.maximumCheckpointSequence).contains(checkpointSequence) else {
      throw DomainValidationError.invalidCheckpointSequence
    }
    guard (packID == nil) == (packRevision == nil), (packRevision ?? 1) > 0 else {
      throw DomainValidationError.invalidSessionPackIdentity
    }
  }
}

extension PracticeEvent {
  func validate() throws {
    guard behavior.responseLatencyMilliseconds >= 0,
      (0...PracticeBehaviorMetadata.maximumHintCount).contains(behavior.hintCount),
      behavior.attemptNumber > 0
    else {
      throw DomainValidationError.invalidBehaviorValue
    }
    if let score, !(0...1).contains(score) {
      throw DomainValidationError.invalidScore
    }
    if let confidenceBeforeFeedback, !(0...100).contains(confidenceBeforeFeedback) {
      throw DomainValidationError.invalidConfidence
    }
    if let scheduledIntervalDays, scheduledIntervalDays <= 0 {
      throw DomainValidationError.invalidReviewInterval
    }
    if let schedulerPreviousLapseCount, schedulerPreviousLapseCount < 0 {
      throw DomainValidationError.invalidSchedulingDecision
    }
    if learningCompletedAt != nil,
      scheduledIntervalDays == nil || scheduledReviewAt == nil
    {
      throw DomainValidationError.invalidSchedulingDecision
    }
    if schedulerVersion != nil,
      schedulerGrade == nil || schedulingReasonCodes?.isEmpty != false
    {
      throw DomainValidationError.invalidSchedulingDecision
    }
    if handwritingReviewStatus == .approved {
      guard handwritingContentKind == .text,
        let approvedRecognitionText,
        !approvedRecognitionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        approvedRecognitionText.count <= InkArtifactStorageLimits.maximumRecognitionTextLength,
        inkArtifactID != nil
      else {
        throw DomainValidationError.invalidRecognitionReview
      }
    }
    if handwritingReviewStatus == .manualFallback, inkArtifactID == nil {
      throw DomainValidationError.invalidRecognitionReview
    }
    if handwritingReviewStatus != nil, behavior.inputMode != .handwriting {
      throw DomainValidationError.invalidRecognitionReview
    }
    if handwritingReviewStatus != .approved, approvedRecognitionText != nil {
      throw DomainValidationError.invalidRecognitionReview
    }
    guard (semanticAssessment == nil) == (semanticAssessmentAudit == nil) else {
      throw DomainValidationError.invalidSemanticAssessment
    }
    if let semanticAssessment {
      do {
        try SemanticAssessmentResultValidator.validateStored(semanticAssessment)
      } catch {
        throw DomainValidationError.invalidSemanticAssessment
      }
      guard let semanticAssessmentAudit,
        semanticAssessmentAudit.sessionID == sessionID,
        semanticAssessmentAudit.itemID == memoryItemID,
        semanticAssessmentAudit.attemptID == id,
        semanticAssessmentAudit.startedAt <= semanticAssessmentAudit.completedAt,
        semanticAssessmentAudit.validationVersion
          == SemanticAssessmentAuditMetadata.currentValidationVersion,
        !semanticAssessmentAudit.providerID.isEmpty,
        !semanticAssessmentAudit.providerVersion.isEmpty,
        semanticAssessmentAudit.requestFingerprint.count == 64
      else {
        throw DomainValidationError.invalidAssessmentAudit
      }
      if semanticAssessmentAudit.route == .onDevice,
        semanticAssessmentAudit.cloudConsentReceiptID != nil
      {
        throw DomainValidationError.invalidAssessmentAudit
      }
    }
    if let semanticHintLevelUsed {
      guard semanticAssessment != nil,
        (1...3).contains(semanticHintLevelUsed),
        behavior.hintCount >= semanticHintLevelUsed
      else {
        throw DomainValidationError.invalidSemanticAssessment
      }
    }
    if let semanticAssessmentOverride {
      guard let semanticAssessment,
        semanticAssessmentOverride.providerSuggestion
          == semanticAssessment.suggestedAssessment,
        semanticAssessmentOverride.learnerSelection == selfAssessment,
        semanticAssessmentOverride.providerSuggestion
          != semanticAssessmentOverride.learnerSelection
      else {
        throw DomainValidationError.invalidAssessmentOverride
      }
    }
  }
}

extension ReviewState {
  func validate() throws {
    guard intervalDays >= 0, (0...Self.maximumLapseCount).contains(lapseCount) else {
      throw DomainValidationError.invalidReviewInterval
    }
  }
}

extension InkArtifact {
  func validate() throws {
    guard inkData.count <= InkArtifactStorageLimits.maximumInkByteCount else {
      throw DomainValidationError.inkArtifactTooLarge
    }
    if let previewData,
      previewData.count > InkArtifactStorageLimits.maximumPreviewByteCount
    {
      throw DomainValidationError.inkPreviewTooLarge
    }
    if let recognitionConfidence, !(0...1).contains(recognitionConfidence) {
      throw DomainValidationError.invalidRecognitionConfidence
    }
    guard recognitionCandidates.count <= InkArtifactStorageLimits.maximumRecognitionCandidateCount,
      recognitionCandidateDetails?.count ?? 0
        <= InkArtifactStorageLimits.maximumRecognitionCandidateCount
    else {
      throw DomainValidationError.invalidRecognitionReview
    }
    let candidateDetails = recognitionCandidateDetails ?? []
    let recognitionTexts =
      recognitionCandidates + candidateDetails.map(\.text)
      + [selectedText].compactMap { $0 }
    guard
      recognitionTexts.allSatisfy({
        !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          && $0.count <= InkArtifactStorageLimits.maximumRecognitionTextLength
      }), candidateDetails.allSatisfy({ (0...1).contains($0.confidence) })
    else {
      throw DomainValidationError.invalidRecognitionReview
    }
    switch recognitionReviewStatus {
    case .approved:
      guard contentKind == .text,
        selectedText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false,
        recognitionApprovedAt != nil
      else {
        throw DomainValidationError.invalidRecognitionReview
      }
    case .manualFallback:
      guard recognitionApprovedAt != nil else {
        throw DomainValidationError.invalidRecognitionReview
      }
    case .candidate:
      guard recognitionApprovedAt == nil else {
        throw DomainValidationError.invalidRecognitionReview
      }
    case nil:
      guard recognitionApprovedAt == nil else {
        throw DomainValidationError.invalidRecognitionReview
      }
    }
    if contentKind == .drawing || contentKind == .equation {
      guard recognitionReviewStatus != .approved else {
        throw DomainValidationError.invalidRecognitionReview
      }
    }
  }
}

extension AppSettings {
  func validate() throws {
    guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      id.count <= 128,
      id.unicodeScalars.allSatisfy({
        !CharacterSet.controlCharacters.contains($0)
      })
    else {
      throw DomainValidationError.emptyIdentifier
    }
    guard (1...1_440).contains(dailyStudyLimitMinutes) else {
      throw DomainValidationError.invalidStudyLimit
    }
    if let dailyNewItemLimit, !(0...100).contains(dailyNewItemLimit) {
      throw DomainValidationError.invalidDailyPlanLimits
    }
    if let dailyReviewItemLimit, !(0...500).contains(dailyReviewItemLimit) {
      throw DomainValidationError.invalidDailyPlanLimits
    }
    if let studyDayOverrides {
      let keys = studyDayOverrides.map(\.dateKey)
      guard studyDayOverrides.count <= 10_000,
        Set(keys).count == keys.count,
        keys.allSatisfy(Self.isValidStudyDayKey)
      else {
        throw DomainValidationError.invalidStudyDayOverrides
      }
    }
    if let renewalAuditEvents {
      guard renewalAuditEvents.count <= 20,
        renewalAuditEvents.allSatisfy({ event in
          !event.previousBuildID.isEmpty && event.previousBuildID.count <= 64
            && (event.installedBuildID?.count ?? 0) <= 64
            && event.completedAt >= event.requestedAt
        })
      else {
        throw DomainValidationError.invalidRenewalAudit
      }
    }
  }

  private static func isValidStudyDayKey(_ key: String) -> Bool {
    guard key.count == 10 else { return false }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd"
    formatter.isLenient = false
    guard let date = formatter.date(from: key) else { return false }
    return formatter.string(from: date) == key
  }
}
