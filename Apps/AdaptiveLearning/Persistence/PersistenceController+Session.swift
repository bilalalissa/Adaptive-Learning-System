import Foundation

enum SessionNotice: Equatable, Identifiable, Sendable {
  case noLearningPacks
  case unavailablePack
  case recoveryBlocked
  case saveFailed
  case inkTooLarge
  case actionBlocked

  var id: String {
    switch self {
    case .noLearningPacks: "no-learning-packs"
    case .unavailablePack: "unavailable-pack"
    case .recoveryBlocked: "recovery-blocked"
    case .saveFailed: "save-failed"
    case .inkTooLarge: "ink-too-large"
    case .actionBlocked: "action-blocked"
    }
  }
}

enum SessionInkRetentionDecision {
  static func shouldDeleteArtifact(
    with policy: InkRetentionPolicy,
    after action: SessionAction
  ) -> Bool {
    switch action {
    case .submitAnswer, .skip:
      true
    case .submitSelfAssessment:
      policy == .discardAfterAssessment
    default:
      false
    }
  }
}

extension PersistenceController {
  var sessionLifecycleState: SessionLifecycleState {
    if isSessionWorking, sessionRuntime == nil {
      return .preparing
    }
    return sessionRuntime?.lifecycleState ?? .idle
  }

  func recoverLatestSessionIfNeeded() async {
    guard !hasAttemptedSessionRecovery, let repository, state == .ready else { return }
    hasAttemptedSessionRecovery = true
    do {
      guard
        let record = try await repository.recoverMostRecentSession(
          excludingSessionID: Self.syntheticSessionID
        )
      else {
        return
      }
      sessionRuntime = try await loadSessionRuntime(record: record, repository: repository)
      let artifacts = try await repository.inkArtifacts(sessionID: record.id)
      sessionInkArtifactsByItemID = latestInkArtifactsByItemID(artifacts)
    } catch {
      sessionRuntime = nil
      sessionNotice = .recoveryBlocked
    }
  }

  func startSession(
    packID: String,
    revision: Int,
    depth: TodaySessionDepth? = nil,
    plannedItemIDs requestedItemIDs: [UUID]? = nil
  ) async {
    guard let repository, state == .ready, !isSessionWorking else { return }
    guard sessionRuntime == nil else {
      sessionNotice = .actionBlocked
      return
    }
    isSessionWorking = true
    pendingSessionDraft = nil
    pendingSessionInkDraft = nil
    sessionDraftSaveTask?.cancel()
    sessionDraftSaveTask = nil
    sessionNotice = nil
    semanticAssessmentFailure = nil
    defer { isSessionWorking = false }

    do {
      guard let pack = try await repository.learningPack(packID: packID, revision: revision),
        let document = pack.importedDocument
      else {
        throw SessionControllerError.unavailablePack
      }

      let availableItemIDs = document.units.flatMap { unit in
        unit.items.map { item in
          LearningPackStableIdentifier.uuid(
            packID: pack.packID,
            revision: pack.revision,
            kind: "item",
            externalID: item.id
          )
        }
      }
      let selectableItemIDs: [UUID]
      if let requestedItemIDs {
        let availableSet = Set(availableItemIDs)
        guard Set(requestedItemIDs).count == requestedItemIDs.count,
          requestedItemIDs.allSatisfy(availableSet.contains)
        else {
          throw SessionEngineError.invalidItemPlan
        }
        selectableItemIDs = requestedItemIDs
      } else {
        selectableItemIDs = availableItemIDs
      }
      let plannedItemCount =
        depth?.plannedItemCount(availableItemCount: selectableItemIDs.count)
        ?? selectableItemIDs.count
      let plannedItemIDs = Array(selectableItemIDs.prefix(plannedItemCount))
      guard !plannedItemIDs.isEmpty else { throw SessionEngineError.noItems }

      var items: [MemoryItem] = []
      var reviewStates: [ReviewState] = []
      for itemID in plannedItemIDs {
        guard let item = try await repository.memoryItem(id: itemID) else {
          throw SessionEngineError.invalidItemPlan
        }
        items.append(item)
        if let reviewState = try await repository.reviewState(memoryItemID: itemID) {
          reviewStates.append(reviewState)
        }
      }

      let now = Date()
      if try await repository.userProfile(id: Self.localLearnerProfileID) == nil {
        try await repository.saveUserProfile(
          UserProfile(
            id: Self.localLearnerProfileID,
            displayName: "Local learner",
            createdAt: now,
            updatedAt: now
          )
        )
      }

      let record = SessionRecord(
        profileID: Self.localLearnerProfileID,
        plannedItemIDs: plannedItemIDs,
        currentItemIndex: 0,
        currentStep: .prepare,
        status: .active,
        startedAt: now,
        resumeToken: UUID(),
        checkpointSequence: 1,
        updatedAt: now,
        packID: pack.packID,
        packRevision: pack.revision,
        sessionDepth: depth
      )
      let context = SessionLearningContext(
        packTitle: pack.title,
        learningGoal: pack.learningGoal,
        unitSummaries: document.units.map(\.summary)
      )
      let runtime = try SessionRuntimeState(
        record: record,
        items: items,
        reviewStates: reviewStates,
        context: context
      )
      try await repository.saveSessionCheckpoint(record, events: [], reviewStates: [])
      writeGeneration = try await repository.writeGeneration()
      sessionRuntime = runtime
      sessionInkArtifactsByItemID = [:]
      await reloadToday()
    } catch SessionControllerError.unavailablePack {
      sessionNotice = .unavailablePack
    } catch {
      sessionNotice = .saveFailed
    }
  }

  func performSessionAction(_ action: SessionAction) async {
    guard let repository, state == .ready, !isSessionWorking else {
      return
    }
    isSessionWorking = true
    sessionNotice = nil
    if action != .requestSemanticHint(1)
      && action != .requestSemanticHint(2)
      && action != .requestSemanticHint(3)
    {
      semanticAssessmentFailure = nil
    }
    defer { isSessionWorking = false }

    do {
      await flushPendingSessionDraftsForDataOperation()
      guard var next = sessionRuntime else {
        throw SessionEngineError.invalidStatus
      }
      let currentItemID = next.currentItem?.id
      let currentArtifact = currentItemID.flatMap { sessionInkArtifactsByItemID[$0] }
      try next.apply(action, at: Date(), resumeToken: UUID())
      var nextArtifacts = sessionInkArtifactsByItemID
      var deletingArtifactIDs: [UUID] = []
      if let currentItemID, let currentArtifact,
        SessionInkRetentionDecision.shouldDeleteArtifact(
          with: currentArtifact.retentionPolicy,
          after: action
        )
      {
        nextArtifacts[currentItemID] = nil
        deletingArtifactIDs.append(currentArtifact.id)
      }
      try await repository.saveSessionCheckpoint(
        next.record,
        events: next.allEvents,
        reviewStates: next.allReviewStates,
        inkArtifacts: linkedInkArtifacts(in: next, from: nextArtifacts),
        deletingInkArtifactIDs: deletingArtifactIDs
      )
      writeGeneration = try await repository.writeGeneration()
      sessionRuntime = next
      sessionInkArtifactsByItemID = nextArtifacts
      await reloadToday()
      if next.record.status == .completed || next.record.status == .abandoned {
        pendingSessionDraft = nil
        pendingSessionInkDraft = nil
        sessionDraftSaveTask?.cancel()
        sessionDraftSaveTask = nil
      }
    } catch DomainValidationError.inkArtifactTooLarge,
      DomainValidationError.inkPreviewTooLarge
    {
      sessionNotice = .inkTooLarge
    } catch is SessionEngineError {
      sessionNotice = .actionBlocked
    } catch {
      sessionNotice = .saveFailed
    }
  }

  func clearTerminalSession() {
    guard let runtime = sessionRuntime,
      runtime.record.status == .completed || runtime.record.status == .abandoned
    else {
      return
    }
    pendingSessionDraft = nil
    pendingSessionInkDraft = nil
    sessionDraftSaveTask?.cancel()
    sessionDraftSaveTask = nil
    sessionRuntime = nil
  }

  func queueSessionDraft(_ update: SessionDraftUpdate) {
    guard let runtime = sessionRuntime,
      runtime.record.id == update.sessionID,
      runtime.currentItem?.id == update.itemID,
      runtime.record.status == .active,
      !isSessionWorking
    else {
      return
    }

    pendingSessionDraft = update
    guard sessionDraftSaveTask == nil else { return }
    sessionDraftSaveTask = Task { [weak self] in
      await self?.drainSessionDrafts()
    }
  }

  func queueSessionInkDraft(_ update: SessionInkDraftUpdate) {
    guard let runtime = sessionRuntime,
      runtime.record.id == update.sessionID,
      runtime.currentItem?.id == update.itemID,
      runtime.record.status == .active,
      runtime.record.currentStep == .attempt,
      !isSessionWorking
    else {
      return
    }

    pendingSessionInkDraft = update
    guard sessionDraftSaveTask == nil else { return }
    sessionDraftSaveTask = Task { [weak self] in
      await self?.drainSessionDrafts()
    }
  }

  func submitHandwritingAttempt(_ update: SessionInkDraftUpdate) async {
    guard let repository, state == .ready, !isSessionWorking, !update.isEmpty
    else {
      return
    }
    isSessionWorking = true
    sessionNotice = nil
    pendingSessionInkDraft = nil
    sessionDraftSaveTask?.cancel()
    sessionDraftSaveTask = nil
    defer { isSessionWorking = false }

    do {
      await flushPendingSessionDraftsForDataOperation()
      guard var next = sessionRuntime else {
        throw SessionEngineError.invalidStatus
      }
      let now = Date()
      try next.applyInkDraft(update, at: now, resumeToken: UUID())
      try next.apply(.submitHandwriting(update.artifactID), at: now, resumeToken: UUID())
      let artifact = makeInkArtifact(update, runtime: next, at: now)
      var artifacts = sessionInkArtifactsByItemID
      artifacts[update.itemID] = artifact
      try await repository.saveSessionCheckpoint(
        next.record,
        events: next.allEvents,
        reviewStates: next.allReviewStates,
        inkArtifacts: linkedInkArtifacts(in: next, from: artifacts),
        deletingInkArtifactIDs: []
      )
      writeGeneration = try await repository.writeGeneration()
      sessionRuntime = next
      sessionInkArtifactsByItemID = artifacts
      await reloadToday()
    } catch DomainValidationError.inkArtifactTooLarge,
      DomainValidationError.inkPreviewTooLarge
    {
      sessionNotice = .inkTooLarge
    } catch is SessionEngineError {
      sessionNotice = .actionBlocked
    } catch {
      sessionNotice = .saveFailed
    }
  }

  func deleteSessionInkArtifact(itemID: UUID) async {
    guard let repository, state == .ready, !isSessionWorking
    else {
      return
    }
    isSessionWorking = true
    sessionNotice = nil
    defer { isSessionWorking = false }

    do {
      await flushPendingSessionDraftsForDataOperation()
      guard let runtime = sessionRuntime,
        let artifact = sessionInkArtifactsByItemID[itemID]
      else {
        throw SessionEngineError.invalidStatus
      }
      var artifacts = sessionInkArtifactsByItemID
      artifacts[itemID] = nil
      try await repository.saveSessionCheckpoint(
        runtime.record,
        events: runtime.allEvents,
        reviewStates: runtime.allReviewStates,
        inkArtifacts: linkedInkArtifacts(in: runtime, from: artifacts),
        deletingInkArtifactIDs: [artifact.id]
      )
      writeGeneration = try await repository.writeGeneration()
      sessionInkArtifactsByItemID = artifacts
    } catch {
      sessionNotice = .saveFailed
    }
  }

  func dismissSessionNotice() {
    sessionNotice = nil
  }

  func flushPendingSessionDraftsForDataOperation() async {
    if let task = sessionDraftSaveTask {
      await task.value
    }
    if pendingSessionDraft != nil || pendingSessionInkDraft != nil {
      await drainSessionDrafts()
    }
  }

  private func drainSessionDrafts() async {
    while !Task.isCancelled, pendingSessionDraft != nil || pendingSessionInkDraft != nil {
      if let update = pendingSessionInkDraft {
        pendingSessionInkDraft = nil
        await persistSessionInkDraft(update)
      } else if let update = pendingSessionDraft {
        pendingSessionDraft = nil
        await persistSessionDraft(update)
      }
    }
    sessionDraftSaveTask = nil

    if pendingSessionDraft != nil || pendingSessionInkDraft != nil {
      sessionDraftSaveTask = Task { [weak self] in
        await self?.drainSessionDrafts()
      }
    }
  }

  private func persistSessionDraft(_ update: SessionDraftUpdate) async {
    guard let repository, var next = sessionRuntime, state == .ready else { return }
    let baseSequence = next.record.checkpointSequence

    do {
      try next.applyDraft(update, at: Date(), resumeToken: UUID())
      try await repository.saveSessionCheckpoint(
        next.record,
        events: next.allEvents,
        reviewStates: next.allReviewStates,
        inkArtifacts: linkedInkArtifacts(in: next, from: sessionInkArtifactsByItemID),
        deletingInkArtifactIDs: []
      )
      let generation = try await repository.writeGeneration()
      if let current = sessionRuntime,
        current.record.id == next.record.id,
        current.record.checkpointSequence <= baseSequence
      {
        sessionRuntime = next
      }
      writeGeneration = max(writeGeneration, generation)
    } catch is SessionEngineError {
      // A transition can legitimately overtake a queued draft; its final text is persisted by
      // that transition, so the obsolete draft is discarded without interrupting the learner.
    } catch {
      sessionNotice = .saveFailed
    }
  }

  private func persistSessionInkDraft(_ update: SessionInkDraftUpdate) async {
    guard let repository, var next = sessionRuntime, state == .ready else { return }
    let baseSequence = next.record.checkpointSequence

    do {
      let now = Date()
      var artifacts = sessionInkArtifactsByItemID
      var deletingArtifactIDs: [UUID] = []
      if update.isEmpty {
        try next.removeInkDraft(
          sessionID: update.sessionID,
          itemID: update.itemID,
          at: now,
          resumeToken: UUID()
        )
        if let existing = artifacts.removeValue(forKey: update.itemID) {
          deletingArtifactIDs.append(existing.id)
        }
      } else {
        try next.applyInkDraft(update, at: now, resumeToken: UUID())
        artifacts[update.itemID] = makeInkArtifact(update, runtime: next, at: now)
      }
      try await repository.saveSessionCheckpoint(
        next.record,
        events: next.allEvents,
        reviewStates: next.allReviewStates,
        inkArtifacts: linkedInkArtifacts(in: next, from: artifacts),
        deletingInkArtifactIDs: deletingArtifactIDs
      )
      let generation = try await repository.writeGeneration()
      if let current = sessionRuntime,
        current.record.id == next.record.id,
        current.record.checkpointSequence <= baseSequence
      {
        sessionRuntime = next
        sessionInkArtifactsByItemID = artifacts
      }
      writeGeneration = max(writeGeneration, generation)
    } catch DomainValidationError.inkArtifactTooLarge,
      DomainValidationError.inkPreviewTooLarge
    {
      sessionNotice = .inkTooLarge
    } catch is SessionEngineError {
      // A transition may overtake a queued stroke save; the transition's checkpoint wins.
    } catch {
      sessionNotice = .saveFailed
    }
  }

  private func makeInkArtifact(
    _ update: SessionInkDraftUpdate,
    runtime: SessionRuntimeState,
    at date: Date
  ) -> InkArtifact {
    InkArtifact(
      id: update.artifactID,
      memoryItemID: update.itemID,
      sessionID: update.sessionID,
      practiceEventID: runtime.eventsByItemID[update.itemID]?.id,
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
      languages: [update.language],
      retentionPolicy: update.retentionPolicy,
      updatedAt: date
    )
  }

  private func linkedInkArtifacts(
    in runtime: SessionRuntimeState,
    from artifacts: [UUID: InkArtifact]
  ) -> [InkArtifact] {
    artifacts.values.filter { artifact in
      guard let event = runtime.eventsByItemID[artifact.memoryItemID] else { return false }
      return event.inkArtifactID == artifact.id && artifact.practiceEventID == event.id
    }
  }

  private func latestInkArtifactsByItemID(_ artifacts: [InkArtifact]) -> [UUID: InkArtifact] {
    artifacts.reduce(into: [:]) { result, artifact in
      if result[artifact.memoryItemID]?.updatedAt ?? .distantPast < artifact.updatedAt {
        result[artifact.memoryItemID] = artifact
      }
    }
  }

  private func loadSessionRuntime(
    record: SessionRecord,
    repository: SQLiteLearningRepository
  ) async throws -> SessionRuntimeState {
    var items: [MemoryItem] = []
    var reviewStates: [ReviewState] = []
    for itemID in record.plannedItemIDs {
      guard let item = try await repository.memoryItem(id: itemID) else {
        throw SessionEngineError.invalidRecoveredState
      }
      items.append(item)
      if let reviewState = try await repository.reviewState(memoryItemID: itemID) {
        reviewStates.append(reviewState)
      }
    }

    let events = try await repository.practiceEvents(sessionID: record.id)
    let context = try await sessionLearningContext(
      record: record,
      items: items,
      repository: repository
    )
    return try SessionRuntimeState(
      record: record,
      items: items,
      events: events,
      reviewStates: reviewStates,
      context: context
    )
  }

  private func sessionLearningContext(
    record: SessionRecord,
    items: [MemoryItem],
    repository: SQLiteLearningRepository
  ) async throws -> SessionLearningContext {
    if let packID = record.packID,
      let revision = record.packRevision,
      let pack = try await repository.learningPack(packID: packID, revision: revision)
    {
      return SessionLearningContext(
        packTitle: pack.title,
        learningGoal: pack.learningGoal,
        unitSummaries: pack.importedDocument?.units.map(\.summary) ?? []
      )
    }

    guard let firstItem = items.first,
      let unit = try await repository.learningUnit(id: firstItem.unitID),
      let pack = try await repository.learningPack(
        packID: unit.packID,
        revision: unit.packRevision
      )
    else {
      throw SessionEngineError.invalidRecoveredState
    }

    var summaries: [String] = []
    var seenUnitIDs: Set<UUID> = []
    for item in items where seenUnitIDs.insert(item.unitID).inserted {
      if let itemUnit = try await repository.learningUnit(id: item.unitID) {
        summaries.append(itemUnit.summary)
      }
    }
    return SessionLearningContext(
      packTitle: pack.title,
      learningGoal: pack.learningGoal,
      unitSummaries: summaries
    )
  }
}

private enum SessionControllerError: Error {
  case unavailablePack
}
