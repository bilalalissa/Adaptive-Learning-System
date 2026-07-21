import Foundation

enum SessionNotice: Equatable, Identifiable, Sendable {
  case noLearningPacks
  case unavailablePack
  case recoveryBlocked
  case saveFailed
  case actionBlocked

  var id: String {
    switch self {
    case .noLearningPacks: "no-learning-packs"
    case .unavailablePack: "unavailable-pack"
    case .recoveryBlocked: "recovery-blocked"
    case .saveFailed: "save-failed"
    case .actionBlocked: "action-blocked"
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
    sessionDraftSaveTask?.cancel()
    sessionDraftSaveTask = nil
    sessionNotice = nil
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
      await reloadToday()
    } catch SessionControllerError.unavailablePack {
      sessionNotice = .unavailablePack
    } catch {
      sessionNotice = .saveFailed
    }
  }

  func performSessionAction(_ action: SessionAction) async {
    guard let repository, var next = sessionRuntime, state == .ready, !isSessionWorking else {
      return
    }
    isSessionWorking = true
    sessionNotice = nil
    defer { isSessionWorking = false }

    do {
      try next.apply(action, at: Date(), resumeToken: UUID())
      try await repository.saveSessionCheckpoint(
        next.record,
        events: next.allEvents,
        reviewStates: next.allReviewStates
      )
      writeGeneration = try await repository.writeGeneration()
      sessionRuntime = next
      await reloadToday()
      if next.record.status == .completed || next.record.status == .abandoned {
        pendingSessionDraft = nil
        sessionDraftSaveTask?.cancel()
        sessionDraftSaveTask = nil
      }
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
    sessionDraftSaveTask?.cancel()
    sessionDraftSaveTask = nil
    sessionRuntime = nil
  }

  func queueSessionDraft(_ update: SessionDraftUpdate) {
    guard let runtime = sessionRuntime,
      runtime.record.id == update.sessionID,
      runtime.currentItem?.id == update.itemID,
      runtime.record.status == .active
    else {
      return
    }

    pendingSessionDraft = update
    guard sessionDraftSaveTask == nil else { return }
    sessionDraftSaveTask = Task { [weak self] in
      await self?.drainSessionDrafts()
    }
  }

  func dismissSessionNotice() {
    sessionNotice = nil
  }

  private func drainSessionDrafts() async {
    while !Task.isCancelled, let update = pendingSessionDraft {
      pendingSessionDraft = nil
      await persistSessionDraft(update)
    }
    sessionDraftSaveTask = nil

    if pendingSessionDraft != nil {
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
        reviewStates: next.allReviewStates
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
