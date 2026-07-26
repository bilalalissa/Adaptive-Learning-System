import Foundation

extension PersistenceController {
  func setCloudAssessmentPolicy(_ policy: CloudAssessmentPolicy) async {
    let previous = cloudAssessmentPolicy
    cloudAssessmentPolicy = policy
    guard await persistAssessmentPolicies() else {
      cloudAssessmentPolicy = previous
      sessionNotice = .saveFailed
      return
    }
  }

  func setSensitiveContentPolicy(_ policy: SensitiveContentPolicy) async {
    let previous = sensitiveContentPolicy
    sensitiveContentPolicy = policy
    guard await persistAssessmentPolicies() else {
      sensitiveContentPolicy = previous
      sessionNotice = .saveFailed
      return
    }
  }

  func assessCurrentResponse(
    answerLanguage: AppLanguage,
    feedbackLanguage: AppLanguage,
    cloudConsent: CloudAssessmentConsentReceipt? = nil
  ) async {
    guard let repository, var next = sessionRuntime, state == .ready,
      next.record.status == .active,
      next.record.currentStep == .feedback,
      !isSessionWorking,
      !isSemanticAssessmentWorking
    else {
      return
    }

    isSessionWorking = true
    isSemanticAssessmentWorking = true
    semanticAssessmentFailure = nil
    sessionNotice = nil
    defer {
      isSemanticAssessmentWorking = false
      isSessionWorking = false
    }

    do {
      let request = try await makeSemanticAssessmentRequest(
        runtime: next,
        repository: repository,
        answerLanguage: answerLanguage,
        feedbackLanguage: feedbackLanguage
      )
      let configuredProvider = semanticAssessmentProvider
      let route = OfflineLearningCorePolicy.assessmentDecision(
        cloudPolicy: cloudAssessmentPolicy,
        sensitiveContentPolicy: sensitiveContentPolicy,
        sensitivity: request.sensitivity,
        cloudProvider: configuredProvider.descriptor.route == .cloud
          ? configuredProvider.descriptor : nil,
        consent: cloudConsent,
        at: Date()
      )

      let provider: any SemanticAssessmentProviding
      let consentReceiptID: UUID?
      switch route {
      case .onDevice:
        provider =
          configuredProvider.descriptor.route == .onDevice
          ? configuredProvider : LocalSemanticAssessmentProvider()
        consentReceiptID = nil
      case .cloud(let receiptID):
        provider = configuredProvider
        consentReceiptID = receiptID
      case .requiresCloudConsent:
        throw SemanticAssessmentError.cloudConsentRequired
      }

      let assessment = try await SemanticAssessmentCoordinator(provider: provider).assess(
        request,
        consentReceiptID: consentReceiptID
      )
      try next.apply(.submitSemanticAssessment(assessment), at: Date(), resumeToken: UUID())
      try await repository.saveSessionCheckpoint(
        next.record,
        events: next.allEvents,
        reviewStates: next.allReviewStates,
        inkArtifacts: linkedSemanticInkArtifacts(in: next),
        deletingInkArtifactIDs: []
      )
      writeGeneration = try await repository.writeGeneration()
      sessionRuntime = next
      await reloadToday()
    } catch let error as SemanticAssessmentError {
      semanticAssessmentFailure = error
    } catch is SessionEngineError {
      semanticAssessmentFailure = .invalidProviderResult
    } catch {
      semanticAssessmentFailure = .providerFailure
    }
  }

  func dismissSemanticAssessmentFailure() {
    semanticAssessmentFailure = nil
  }

  private func persistAssessmentPolicies() async -> Bool {
    guard let repository, state == .ready else { return false }
    do {
      guard var settings = try await repository.appSettings(id: "current") else {
        return false
      }
      settings.cloudAssessmentPolicy = cloudAssessmentPolicy
      settings.sensitiveContentPolicy = sensitiveContentPolicy
      settings.updatedAt = Date()
      try await repository.saveAppSettings(settings)
      writeGeneration = try await repository.writeGeneration()
      return true
    } catch {
      return false
    }
  }

  private func makeSemanticAssessmentRequest(
    runtime: SessionRuntimeState,
    repository: SQLiteLearningRepository,
    answerLanguage: AppLanguage,
    feedbackLanguage: AppLanguage
  ) async throws -> SemanticAssessmentRequest {
    guard let item = runtime.currentItem,
      let event = runtime.currentEvent,
      event.behavior.wasAnswerRevealed,
      let learnerConfidence = event.confidenceBeforeFeedback
    else {
      throw SemanticAssessmentError.responseUnavailable
    }
    let response = event.answerText ?? event.approvedRecognitionText ?? ""
    guard !response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      throw SemanticAssessmentError.responseUnavailable
    }

    var evidence: [SemanticAssessmentEvidenceInput] = []
    var misconceptions: [SemanticAssessmentMisconceptionInput] = []
    if let packID = runtime.record.packID,
      let revision = runtime.record.packRevision,
      let pack = try await repository.learningPack(packID: packID, revision: revision),
      let document = pack.importedDocument,
      let itemDocument = document.units.flatMap(\.items).first(where: { documentItem in
        LearningPackStableIdentifier.uuid(
          packID: packID,
          revision: revision,
          kind: "item",
          externalID: documentItem.id
        ) == item.id
      })
    {
      let allowedEvidenceIDs = Set(itemDocument.evidenceIDs)
      evidence = document.evidence.compactMap { input in
        guard allowedEvidenceIDs.contains(input.id) else { return nil }
        return SemanticAssessmentEvidenceInput(
          id: input.id,
          sourceID: input.sourceID,
          locator: input.locator
        )
      }
      misconceptions = document.misconceptions.compactMap { input in
        guard input.itemID == itemDocument.id else { return nil }
        return SemanticAssessmentMisconceptionInput(
          id: input.id,
          claim: input.claim,
          correction: input.correction,
          evidenceIDs: input.evidenceIDs
        )
      }
    }

    return SemanticAssessmentRequest(
      id: UUID(),
      sessionID: runtime.record.id,
      itemID: item.id,
      attemptID: event.id,
      prompt: item.prompt,
      response: response,
      confidenceBeforeFeedback: learnerConfidence,
      answerLanguage: answerLanguage,
      feedbackLanguage: feedbackLanguage,
      sensitivity: sensitiveContentPolicy == .alwaysLocal ? .sensitive : .standard,
      rubric: SemanticAssessmentRubric(
        referenceAnswer: item.answer,
        evidence: evidence,
        misconceptions: misconceptions
      )
    )
  }

  private func linkedSemanticInkArtifacts(in runtime: SessionRuntimeState) -> [InkArtifact] {
    sessionInkArtifactsByItemID.values.filter { artifact in
      guard let event = runtime.eventsByItemID[artifact.memoryItemID] else { return false }
      return event.inkArtifactID == artifact.id && artifact.practiceEventID == event.id
    }
  }
}
