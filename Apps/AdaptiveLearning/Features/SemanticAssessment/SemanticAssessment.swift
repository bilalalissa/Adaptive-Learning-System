import CryptoKit
import Foundation

enum CloudAssessmentPolicy: String, Codable, CaseIterable, Identifiable, Sendable {
  case localOnly
  case askEveryTime

  var id: Self { self }
}

enum SensitiveContentPolicy: String, Codable, CaseIterable, Identifiable, Sendable {
  case alwaysLocal
  case askEveryTime

  var id: Self { self }
}

enum SemanticContentSensitivity: String, Codable, Sendable {
  case standard
  case sensitive
}

enum SemanticAssessmentProviderRoute: String, Codable, Sendable {
  case onDevice
  case cloud
}

struct SemanticAssessmentProviderDescriptor: Codable, Equatable, Sendable {
  let id: String
  let version: String
  let route: SemanticAssessmentProviderRoute
}

struct SemanticAssessmentEvidenceInput: Codable, Equatable, Sendable {
  let id: String
  let sourceID: String
  let locator: String
}

struct SemanticAssessmentMisconceptionInput: Codable, Equatable, Sendable {
  let id: String
  let claim: String
  let correction: String
  let evidenceIDs: [String]
}

struct SemanticAssessmentRubric: Codable, Equatable, Sendable {
  let referenceAnswer: String
  let evidence: [SemanticAssessmentEvidenceInput]
  let misconceptions: [SemanticAssessmentMisconceptionInput]
}

struct SemanticAssessmentRequest: Codable, Equatable, Sendable {
  let id: UUID
  let sessionID: UUID
  let itemID: UUID
  let attemptID: UUID
  let prompt: String
  let response: String
  let confidenceBeforeFeedback: Int
  let answerLanguage: AppLanguage
  let feedbackLanguage: AppLanguage
  let sensitivity: SemanticContentSensitivity
  let rubric: SemanticAssessmentRubric
}

struct SemanticAssessmentEvidence: Codable, Equatable, Identifiable, Sendable {
  let id: String
  let rationale: String
}

struct SemanticAssessmentResult: Codable, Equatable, Sendable {
  let score: Double
  let matchedPoints: [String]
  let missingPoints: [String]
  let misconceptions: [String]
  let unsupportedClaims: [String]
  let feedback: String
  let correction: String
  let evidence: [SemanticAssessmentEvidence]
  let confidence: Double

  var suggestedAssessment: SessionSelfAssessment {
    if score >= 0.75 { return .correct }
    if score >= 0.3 { return .partial }
    return .incorrect
  }
}

struct SemanticAssessmentAuditMetadata: Codable, Equatable, Sendable {
  static let currentValidationVersion = "semantic-result-v1"

  let assessmentID: UUID
  let requestFingerprint: String
  let sessionID: UUID
  let itemID: UUID
  let attemptID: UUID
  let providerID: String
  let providerVersion: String
  let route: SemanticAssessmentProviderRoute
  let cloudConsentReceiptID: UUID?
  let sensitivity: SemanticContentSensitivity
  let startedAt: Date
  let completedAt: Date
  let validationVersion: String
}

struct SemanticAssessmentRecord: Codable, Equatable, Sendable {
  let result: SemanticAssessmentResult
  let audit: SemanticAssessmentAuditMetadata
}

struct SemanticAssessmentOverride: Codable, Equatable, Sendable {
  let providerSuggestion: SessionSelfAssessment
  let learnerSelection: SessionSelfAssessment
  let recordedAt: Date
}

struct CloudAssessmentConsentReceipt: Codable, Equatable, Sendable {
  let id: UUID
  let providerID: String
  let disclosureVersion: String
  let grantedAt: Date
  let expiresAt: Date
  let permitsSensitiveContent: Bool

  func isValid(
    for provider: SemanticAssessmentProviderDescriptor,
    sensitivity: SemanticContentSensitivity,
    at date: Date
  ) -> Bool {
    provider.route == .cloud
      && providerID == provider.id
      && grantedAt <= date
      && date < expiresAt
      && (sensitivity != .sensitive || permitsSensitiveContent)
  }
}

enum SemanticAssessmentRouteDecision: Equatable, Sendable {
  case onDevice
  case cloud(consentReceiptID: UUID)
  case requiresCloudConsent
}

enum SemanticAssessmentRouter {
  static func decision(
    cloudPolicy: CloudAssessmentPolicy,
    sensitiveContentPolicy: SensitiveContentPolicy,
    sensitivity: SemanticContentSensitivity,
    cloudProvider: SemanticAssessmentProviderDescriptor?,
    consent: CloudAssessmentConsentReceipt?,
    at date: Date
  ) -> SemanticAssessmentRouteDecision {
    guard cloudPolicy == .askEveryTime,
      let cloudProvider,
      cloudProvider.route == .cloud
    else {
      return .onDevice
    }
    if sensitivity == .sensitive, sensitiveContentPolicy == .alwaysLocal {
      return .onDevice
    }
    guard let consent,
      consent.isValid(for: cloudProvider, sensitivity: sensitivity, at: date)
    else {
      return .requiresCloudConsent
    }
    return .cloud(consentReceiptID: consent.id)
  }
}

/// Phase 15's shipping learning loop is deliberately network-incapable. The
/// generic router remains testable for a future, separately approved provider,
/// while the app-level decision always falls back to the on-device assessor.
enum OfflineLearningCorePolicy {
  static let permitsNetworkedAssessment = false
  static let emitsLearningTelemetry = false

  static func assessmentDecision(
    cloudPolicy: CloudAssessmentPolicy,
    sensitiveContentPolicy: SensitiveContentPolicy,
    sensitivity: SemanticContentSensitivity,
    cloudProvider: SemanticAssessmentProviderDescriptor?,
    consent: CloudAssessmentConsentReceipt?,
    at date: Date
  ) -> SemanticAssessmentRouteDecision {
    guard permitsNetworkedAssessment else { return .onDevice }
    return SemanticAssessmentRouter.decision(
      cloudPolicy: cloudPolicy,
      sensitiveContentPolicy: sensitiveContentPolicy,
      sensitivity: sensitivity,
      cloudProvider: cloudProvider,
      consent: consent,
      at: date
    )
  }
}

enum SemanticAssessmentError: Error, Equatable, Sendable {
  case responseUnavailable
  case providerOffline
  case providerTimedOut
  case providerFailure
  case invalidProviderResult
  case cloudConsentRequired
}

protocol SemanticAssessmentProviding: Sendable {
  var descriptor: SemanticAssessmentProviderDescriptor { get }
  func assess(_ request: SemanticAssessmentRequest) async throws -> SemanticAssessmentResult
}

struct SemanticAssessmentCoordinator: Sendable {
  let provider: any SemanticAssessmentProviding
  let timeoutNanoseconds: UInt64

  init(
    provider: any SemanticAssessmentProviding,
    timeoutNanoseconds: UInt64 = 5_000_000_000
  ) {
    self.provider = provider
    self.timeoutNanoseconds = timeoutNanoseconds
  }

  func assess(
    _ request: SemanticAssessmentRequest,
    consentReceiptID: UUID? = nil,
    now: @Sendable () -> Date = { Date() }
  ) async throws -> SemanticAssessmentRecord {
    guard !request.response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      throw SemanticAssessmentError.responseUnavailable
    }
    let startedAt = now()
    let result = try await withThrowingTaskGroup(of: SemanticAssessmentResult.self) { group in
      group.addTask {
        try await provider.assess(request)
      }
      group.addTask {
        try await Task.sleep(nanoseconds: timeoutNanoseconds)
        throw SemanticAssessmentError.providerTimedOut
      }
      guard let first = try await group.next() else {
        throw SemanticAssessmentError.providerFailure
      }
      group.cancelAll()
      return first
    }
    try SemanticAssessmentResultValidator.validate(result, for: request)
    let completedAt = now()
    return SemanticAssessmentRecord(
      result: result,
      audit: SemanticAssessmentAuditMetadata(
        assessmentID: request.id,
        requestFingerprint: Self.requestFingerprint(request, provider: provider.descriptor),
        sessionID: request.sessionID,
        itemID: request.itemID,
        attemptID: request.attemptID,
        providerID: provider.descriptor.id,
        providerVersion: provider.descriptor.version,
        route: provider.descriptor.route,
        cloudConsentReceiptID: consentReceiptID,
        sensitivity: request.sensitivity,
        startedAt: startedAt,
        completedAt: completedAt,
        validationVersion: SemanticAssessmentAuditMetadata.currentValidationVersion
      )
    )
  }

  private static func requestFingerprint(
    _ request: SemanticAssessmentRequest,
    provider: SemanticAssessmentProviderDescriptor
  ) -> String {
    // Deliberately fingerprints identifiers and policy only. Prompt, answer, response, and
    // evidence text never enter audit metadata or generic logs.
    let input = [
      request.id.uuidString,
      request.sessionID.uuidString,
      request.itemID.uuidString,
      request.attemptID.uuidString,
      provider.id,
      provider.version,
      provider.route.rawValue,
      request.sensitivity.rawValue,
    ].joined(separator: "|")
    return SHA256.hash(data: Data(input.utf8))
      .map { String(format: "%02x", $0) }
      .joined()
  }
}

enum SemanticAssessmentResultValidator {
  static let maximumCollectionCount = 24
  static let maximumTextLength = 8_192

  static func validate(
    _ result: SemanticAssessmentResult,
    for request: SemanticAssessmentRequest
  ) throws {
    guard (0...1).contains(result.score),
      (0...1).contains(result.confidence),
      !trimmed(result.feedback).isEmpty,
      !trimmed(result.correction).isEmpty,
      result.correction.count <= maximumTextLength
    else {
      throw SemanticAssessmentError.invalidProviderResult
    }

    let collections = [
      result.matchedPoints,
      result.missingPoints,
      result.misconceptions,
      result.unsupportedClaims,
    ]
    guard
      collections.allSatisfy({ collection in
        collection.count <= maximumCollectionCount
          && collection.allSatisfy({ !trimmed($0).isEmpty && $0.count <= maximumTextLength })
      }), result.feedback.count <= maximumTextLength,
      result.evidence.count <= maximumCollectionCount,
      Set(result.matchedPoints).isDisjoint(with: Set(result.missingPoints))
    else {
      throw SemanticAssessmentError.invalidProviderResult
    }

    let allowedEvidenceIDs = Set(request.rubric.evidence.map(\.id))
    guard
      result.evidence.allSatisfy({ evidence in
        allowedEvidenceIDs.contains(evidence.id)
          && !trimmed(evidence.rationale).isEmpty
          && evidence.rationale.count <= maximumTextLength
      })
    else {
      throw SemanticAssessmentError.invalidProviderResult
    }
    if result.matchedPoints.isEmpty, result.score > 0.4 {
      throw SemanticAssessmentError.invalidProviderResult
    }
  }

  static func validateStored(_ result: SemanticAssessmentResult) throws {
    let collections = [
      result.matchedPoints,
      result.missingPoints,
      result.misconceptions,
      result.unsupportedClaims,
    ]
    guard (0...1).contains(result.score),
      (0...1).contains(result.confidence),
      !trimmed(result.feedback).isEmpty,
      !trimmed(result.correction).isEmpty,
      result.feedback.count <= maximumTextLength,
      result.correction.count <= maximumTextLength,
      collections.allSatisfy({ collection in
        collection.count <= maximumCollectionCount
          && collection.allSatisfy({
            !trimmed($0).isEmpty && $0.count <= maximumTextLength
          })
      }),
      result.evidence.count <= maximumCollectionCount,
      Set(result.matchedPoints).isDisjoint(with: Set(result.missingPoints)),
      result.evidence.allSatisfy({
        !trimmed($0.id).isEmpty && !trimmed($0.rationale).isEmpty
          && $0.id.count <= 256
          && $0.id.unicodeScalars.allSatisfy({
            !CharacterSet.controlCharacters.contains($0)
          })
          && $0.rationale.count <= maximumTextLength
      }),
      !result.matchedPoints.isEmpty || result.score <= 0.4
    else {
      throw SemanticAssessmentError.invalidProviderResult
    }
  }

  private static func trimmed(_ value: String) -> String {
    value.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

struct LocalSemanticAssessmentProvider: SemanticAssessmentProviding {
  let descriptor = SemanticAssessmentProviderDescriptor(
    id: "com.bilalalissa.adaptive-learning.local-rubric",
    version: "1.0.0",
    route: .onDevice
  )

  func assess(_ request: SemanticAssessmentRequest) async throws -> SemanticAssessmentResult {
    let referenceConcepts = Self.concepts(in: request.rubric.referenceAnswer)
    let responseConcepts = Self.concepts(in: request.response)
    let matched = referenceConcepts.intersection(responseConcepts)
    let missing = referenceConcepts.subtracting(responseConcepts)
    let denominator = max(referenceConcepts.count, 1)
    var score = Double(matched.count) / Double(denominator)

    let detectedMisconceptions = request.rubric.misconceptions.filter { misconception in
      Self.overlap(
        Self.concepts(in: misconception.claim),
        responseConcepts
      ) >= 0.6
    }
    if !detectedMisconceptions.isEmpty {
      score = max(0, score - 0.5)
    }

    let unsupported = Self.unsupportedClaims(
      response: request.response,
      responseConcepts: responseConcepts,
      supportedConcepts: referenceConcepts.union(Self.concepts(in: request.prompt))
    )
    if !unsupported.isEmpty {
      score = max(0, score - 0.15)
    }
    score = min(max(score, 0), 1)

    let language = request.feedbackLanguage
    let matchedLabels = matched.sorted().map { Self.label(for: $0, language: language) }
    let missingLabels = missing.sorted().map { Self.label(for: $0, language: language) }
    let misconceptionLabels = detectedMisconceptions.map { $0.correction }
    let evidence =
      matched.isEmpty
      ? []
      : request.rubric.evidence.prefix(3).map { input in
        SemanticAssessmentEvidence(
          id: input.id,
          rationale: language == .arabic
            ? "يدعم هذا الدليل نقاطًا مطابقة في الإجابة."
            : "This evidence supports matched rubric points in the response."
        )
      }

    return SemanticAssessmentResult(
      score: score,
      matchedPoints: matchedLabels,
      missingPoints: missingLabels,
      misconceptions: misconceptionLabels,
      unsupportedClaims: unsupported.map { _ in
        language == .arabic
          ? "تتضمن الإجابة ادعاءً لا يدعمه معيار الإجابة المتاح."
          : "The response includes a claim not supported by the available rubric."
      },
      feedback: Self.feedback(
        score: score,
        learnerConfidence: request.confidenceBeforeFeedback,
        language: language
      ),
      correction: request.rubric.referenceAnswer,
      evidence: evidence,
      confidence: Self.providerConfidence(
        referenceConceptCount: referenceConcepts.count,
        matchedConceptCount: matched.count,
        hasEvidence: !request.rubric.evidence.isEmpty
      )
    )
  }

  private static func concepts(in text: String) -> Set<String> {
    Set(
      tokens(in: text).compactMap { token in
        guard !stopWords.contains(token) else { return nil }
        return synonyms[token] ?? stem(token)
      })
  }

  private static func tokens(in text: String) -> [String] {
    var normalized = ""
    for scalar in text.lowercased().unicodeScalars {
      if CharacterSet.nonBaseCharacters.contains(scalar) {
        continue
      }
      if CharacterSet.alphanumerics.contains(scalar) {
        normalized.unicodeScalars.append(scalar)
      } else {
        normalized.append(" ")
      }
    }
    return normalized.split(whereSeparator: \.isWhitespace).map(String.init)
  }

  private static func stem(_ token: String) -> String {
    if token.count > 5 {
      for suffix in ["ing", "edly", "ed", "es"] where token.hasSuffix(suffix) {
        let candidate = String(token.dropLast(suffix.count))
        return synonyms[candidate] ?? candidate
      }
    }
    if token.count > 4, token.hasSuffix("s") {
      let candidate = String(token.dropLast())
      return synonyms[candidate] ?? candidate
    }
    return token
  }

  private static func overlap(_ left: Set<String>, _ right: Set<String>) -> Double {
    guard !left.isEmpty else { return 0 }
    return Double(left.intersection(right).count) / Double(left.count)
  }

  private static func unsupportedClaims(
    response: String,
    responseConcepts: Set<String>,
    supportedConcepts: Set<String>
  ) -> [String] {
    let claimMarkers = [
      "always", "never", "guarantee", "guarantees", "only", "same", "identical",
      "دائما", "أبدا", "يضمن", "فقط", "نفس", "مطابق",
    ]
    guard claimMarkers.contains(where: { response.localizedCaseInsensitiveContains($0) }) else {
      return []
    }
    let unsupported = responseConcepts.subtracting(supportedConcepts)
    return unsupported.isEmpty ? [] : ["unsupported-claim"]
  }

  private static func providerConfidence(
    referenceConceptCount: Int,
    matchedConceptCount: Int,
    hasEvidence: Bool
  ) -> Double {
    guard referenceConceptCount > 0 else { return 0.25 }
    let coverage = Double(matchedConceptCount) / Double(referenceConceptCount)
    let evidenceAdjustment = hasEvidence ? 0.1 : 0
    return min(0.95, max(0.35, 0.55 + (abs(coverage - 0.5) * 0.5) + evidenceAdjustment))
  }

  private static func feedback(
    score: Double,
    learnerConfidence: Int,
    language: AppLanguage
  ) -> String {
    if language == .arabic {
      if score < 0.3, learnerConfidence >= 75 {
        return
          "توجد فجوة واضحة بين الثقة العالية ومطابقة الإجابة للمعيار. راجع النقاط الناقصة بعناية."
      }
      if score >= 0.75 {
        return "تطابق الإجابة معظم المعاني الأساسية. راجع التفاصيل قبل اعتماد الحكم النهائي."
      }
      if score >= 0.3 {
        return "تتضمن الإجابة جزءًا من المعنى، لكنها تحتاج إلى استكمال نقاط أساسية."
      }
      return "لا تتطابق الإجابة بعد مع المعاني الأساسية في المعيار. استخدم التلميحات ثم صححها."
    }
    if score < 0.3, learnerConfidence >= 75 {
      return
        "High confidence does not match the rubric evidence. Review the missing points carefully."
    }
    if score >= 0.75 {
      return
        "The response matches most core meanings. Review the detail before choosing the final judgment."
    }
    if score >= 0.3 {
      return "The response captures part of the meaning but still needs important rubric points."
    }
    return
      "The response does not yet match the rubric's core meaning. Use the hints, then correct it."
  }

  private static func label(for concept: String, language: AppLanguage) -> String {
    let labels = language == .arabic ? arabicLabels : englishLabels
    return labels[concept] ?? concept
  }

  private static let stopWords: Set<String> = [
    "a", "an", "and", "as", "at", "by", "for", "from", "in", "is", "it", "of", "on",
    "or", "that", "the", "then", "to", "with", "هذا", "هذه", "ذلك", "التي", "الذي",
    "الى", "إلى", "عن", "في", "من", "هو", "هي", "و", "ثم", "على",
  ]

  private static let synonyms: [String: String] = [
    "attempt": "attempt", "attempting": "attempt", "try": "attempt", "trying": "attempt",
    "محاولة": "attempt", "يحاول": "attempt", "حاول": "attempt",
    "recall": "recall", "retrieval": "recall", "retrieve": "recall", "remember": "recall",
    "remembering": "recall", "bringing": "recall", "bring": "recall", "back": "recall",
    "استرجاع": "recall", "استحضار": "recall", "تذكر": "recall", "التذكر": "recall",
    "memory": "memory", "memorized": "memory", "ذاكرة": "memory", "الذاكرة": "memory",
    "knowledge": "knowledge", "information": "knowledge", "معرفة": "knowledge",
    "المعرفة": "knowledge", "معلومة": "knowledge", "المعلومة": "knowledge",
    "before": "before", "prior": "before", "first": "before", "قبل": "before", "أولا": "before",
    "looking": "review", "look": "review", "checking": "review", "check": "review",
    "review": "review", "reviewing": "review", "reading": "review", "read": "review",
    "مراجعة": "review", "راجع": "review", "قراءة": "review", "قراءةً": "review",
    "answer": "reference", "solution": "reference", "notes": "reference",
    "reference": "reference", "الإجابة": "reference", "اجابة": "reference",
    "إجابة": "reference", "الحل": "reference", "ملاحظات": "reference", "المرجع": "reference",
    "rereading": "rereading", "reread": "rereading", "إعادة": "rereading",
  ]

  private static let englishLabels: [String: String] = [
    "attempt": "attempt before assistance",
    "recall": "recall from memory",
    "memory": "memory retrieval",
    "knowledge": "the target knowledge",
    "before": "the required sequence",
    "review": "reviewing after recall",
    "reference": "the reference answer",
    "rereading": "rereading",
  ]

  private static let arabicLabels: [String: String] = [
    "attempt": "المحاولة قبل المساعدة",
    "recall": "الاسترجاع من الذاكرة",
    "memory": "الذاكرة",
    "knowledge": "المعرفة المستهدفة",
    "before": "الترتيب المطلوب",
    "review": "المراجعة بعد الاسترجاع",
    "reference": "الإجابة المرجعية",
    "rereading": "إعادة القراءة",
  ]
}
