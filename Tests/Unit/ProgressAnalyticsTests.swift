import XCTest

@testable import AdaptiveLearning

final class ProgressAnalyticsTests: XCTestCase {
  private let itemID = UUID(uuidString: "10100000-0000-4000-8000-000000000001")!
  private let unitID = UUID(uuidString: "10100000-0000-4000-8000-000000000002")!
  private let completedSessionID = UUID(uuidString: "10100000-0000-4000-8000-000000000003")!
  private let abandonedSessionID = UUID(uuidString: "10100000-0000-4000-8000-000000000004")!

  func testSyntheticFixtureProducesExpectedTransparentIndicators() throws {
    let dates = [
      date(2026, 1, 1),
      date(2026, 1, 2),
      date(2026, 1, 9),
      date(2026, 2, 8),
    ]
    let events = [
      event(at: dates[0], score: 0, confidence: 90, hints: 1, latency: 100_000),
      event(at: dates[1], score: 1, confidence: 80, latency: 50_000),
      event(at: dates[2], score: 0.5, confidence: 50, latency: 200_000, transfer: nil),
      event(at: dates[3], score: 1, confidence: 100, latency: 50_000),
    ]
    let context = itemContext(events: events, lapseCount: 2)
    let completed = session(
      id: completedSessionID,
      status: .completed,
      startedAt: dates[0],
      completedAt: dates[3]
    )
    let abandoned = session(
      id: abandonedSessionID,
      status: .abandoned,
      startedAt: date(2026, 2, 9),
      completedAt: date(2026, 2, 9)
    )

    let snapshot = ProgressAnalytics().makeSnapshot(
      items: [context],
      sessions: [completed, abandoned],
      calendar: calendar
    )

    XCTAssertEqual(snapshot.eligibleAttemptCount, 4)
    XCTAssertEqual(snapshot.practicedConceptCount, 1)
    XCTAssertEqual(snapshot.independentRecallCount, 2)
    XCTAssertEqual(try XCTUnwrap(snapshot.independentRecallRate), 0.5, accuracy: 0.0001)
    XCTAssertEqual(snapshot.confidenceSampleCount, 4)
    XCTAssertEqual(try XCTUnwrap(snapshot.confidenceCalibration), 0.725, accuracy: 0.0001)
    XCTAssertEqual(snapshot.highConfidenceErrorCount, 1)
    XCTAssertEqual(snapshot.hintedAttemptCount, 1)
    XCTAssertEqual(snapshot.totalHintCount, 1)
    XCTAssertEqual(try XCTUnwrap(snapshot.hintUseRate), 0.25, accuracy: 0.0001)
    XCTAssertEqual(snapshot.latencyComparisonCount, 1)
    XCTAssertEqual(try XCTUnwrap(snapshot.typicalLatencyRatio), 0.5, accuracy: 0.0001)
    XCTAssertEqual(snapshot.transferAttemptCount, 3)
    XCTAssertEqual(try XCTUnwrap(snapshot.transferAverageScore), 2.0 / 3.0, accuracy: 0.0001)
    XCTAssertEqual(snapshot.completedSessionCount, 1)
    XCTAssertEqual(snapshot.abandonedSessionCount, 1)
    XCTAssertEqual(try XCTUnwrap(snapshot.sessionContinuityRate), 0.5, accuracy: 0.0001)

    XCTAssertEqual(snapshot.delayedRecall.map(\.attemptCount), [3, 2, 1])
    XCTAssertEqual(
      try XCTUnwrap(snapshot.delayedRecall[0].averageScore), 5.0 / 6.0, accuracy: 0.0001)
    XCTAssertEqual(try XCTUnwrap(snapshot.delayedRecall[1].averageScore), 0.75, accuracy: 0.0001)
    XCTAssertEqual(try XCTUnwrap(snapshot.delayedRecall[2].averageScore), 1, accuracy: 0.0001)

    let concept = try XCTUnwrap(snapshot.concepts.first)
    XCTAssertEqual(concept.weakReasons, [.repeatedLapses])
    XCTAssertEqual(concept.highConfidenceErrorCount, 1)
    XCTAssertEqual(concept.attempts.map(\.completedAt), Array(dates.reversed()))
  }

  func testDraftSkippedAndUnfinishedRecordsCannotCreateOrImproveMetrics() {
    var draft = event(
      at: date(2026, 3, 1),
      score: 1,
      confidence: 100,
      latency: 1
    )
    draft.learningCompletedAt = nil
    var skipped = event(
      at: date(2026, 3, 2),
      score: 1,
      confidence: 100,
      latency: 1
    )
    skipped.skippedAt = skipped.occurredAt
    let startedOnly = session(
      id: completedSessionID,
      status: .active,
      startedAt: date(2026, 3, 3),
      completedAt: nil
    )

    let snapshot = ProgressAnalytics().makeSnapshot(
      items: [itemContext(events: [draft, skipped])],
      sessions: [startedOnly],
      calendar: calendar
    )

    XCTAssertEqual(snapshot.eligibleAttemptCount, 0)
    XCTAssertEqual(snapshot.practicedConceptCount, 0)
    XCTAssertNil(snapshot.independentRecallRate)
    XCTAssertNil(snapshot.confidenceCalibration)
    XCTAssertNil(snapshot.hintUseRate)
    XCTAssertNil(snapshot.transferAverageScore)
    XCTAssertTrue(snapshot.delayedRecall.allSatisfy { $0.attemptCount == 0 })
    XCTAssertEqual(snapshot.activeSessionCount, 1)
    XCTAssertNil(snapshot.sessionContinuityRate)
  }

  func testDelayedRecallUsesCalendarDaysAcrossDaylightSavingChange() throws {
    var losAngeles = Calendar(identifier: .gregorian)
    losAngeles.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
    let beforeChange = try XCTUnwrap(
      losAngeles.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 23, minute: 30))
    )
    let afterChange = try XCTUnwrap(
      losAngeles.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 23, minute: 30))
    )
    let events = [
      event(at: beforeChange, score: 0.5, confidence: 50, latency: 50_000),
      event(at: afterChange, score: 1, confidence: 100, latency: 40_000),
    ]

    let snapshot = ProgressAnalytics().makeSnapshot(
      items: [itemContext(events: events)],
      sessions: [],
      calendar: losAngeles
    )

    XCTAssertEqual(snapshot.delayedRecall[0].attemptCount, 1)
    XCTAssertEqual(try XCTUnwrap(snapshot.delayedRecall[0].averageScore), 1)
  }

  func testScheduledReviewQueueUsesLatestReviewDatesWithoutCreatingRecallOutcomes() {
    let now = date(2026, 6, 10)
    let contexts = [-1, 0, 1, 3, 12, 31].map { offset in
      scheduledContext(
        dueAt: calendar.date(byAdding: .day, value: offset, to: now)!
      )
    }

    let snapshot = ProgressAnalytics().makeSnapshot(
      items: contexts,
      sessions: [],
      calendar: calendar,
      now: now
    )

    XCTAssertEqual(snapshot.dueReviewCount, 2)
    XCTAssertEqual(snapshot.scheduledReviews.map(\.itemCount), [1, 2, 3])
    XCTAssertEqual(snapshot.laterReviewCount, 1)
    XCTAssertEqual(snapshot.scheduledReviewItemCount, 6)
    XCTAssertEqual(snapshot.eligibleAttemptCount, 0)
    XCTAssertTrue(snapshot.delayedRecall.allSatisfy { $0.attemptCount == 0 })
  }

  func testLargeSingleConceptHistoryComputesPriorMediansWithoutPrefixSorting() throws {
    let start = date(2026, 1, 1)
    let events = (0..<10_000).map { index in
      event(
        at: start.addingTimeInterval(Double(index)),
        score: index.isMultiple(of: 2) ? 1 : 0.5,
        confidence: 70,
        latency: 1_000 + (index % 101)
      )
    }

    let snapshot = ProgressAnalytics().makeSnapshot(
      items: [itemContext(events: events)],
      sessions: [],
      calendar: calendar
    )

    let concept = try XCTUnwrap(snapshot.concepts.first)
    XCTAssertEqual(concept.attemptCount, 10_000)
    XCTAssertEqual(snapshot.eligibleAttemptCount, 10_000)
    XCTAssertNotNil(concept.latestLatencyRatioToPriorTypical)
  }

  @MainActor
  func testProgressRefreshPolicyRunsOnlyForSelectedReadyProgress() {
    XCTAssertFalse(
      ProgressRefreshTrigger(selection: .session, persistenceState: .ready).shouldReload
    )
    XCTAssertFalse(
      ProgressRefreshTrigger(selection: .progress, persistenceState: .preparing).shouldReload
    )
    XCTAssertTrue(
      ProgressRefreshTrigger(selection: .progress, persistenceState: .ready).shouldReload
    )
  }

  @MainActor
  func testReloadingProgressReadsEncryptedRecordsWithoutWriting() async throws {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("Phase10ProgressTests-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let defaultsName = "Phase10ProgressTests.\(UUID().uuidString)"
    let defaults = try XCTUnwrap(UserDefaults(suiteName: defaultsName))
    defer { defaults.removePersistentDomain(forName: defaultsName) }

    let controller = PersistenceController(
      protectedDirectory: ProtectedDataDirectory(rootURL: root),
      keyProvider: StaticDatabaseProtectionKeyProvider(key: Data(repeating: 0x10, count: 32))
    )
    await controller.prepareIfNeeded(
      languageSettings: LanguageSettings(defaults: defaults),
      securitySettings: SecuritySettings(defaults: defaults)
    )
    let repository = try XCTUnwrap(controller.repository)
    let preview = try LearningPackContractValidator.makePreview(
      from: Data(try Phase06SyntheticLearningPack.english.json().utf8)
    )
    _ = try await repository.importLearningPackRevision(preview.aggregate)
    try await repository.saveUserProfile(
      UserProfile(
        id: PersistenceController.localLearnerProfileID,
        displayName: "Phase 10 synthetic local learner"
      )
    )
    let importedItem = try XCTUnwrap(preview.aggregate.items.first)
    let now = date(2026, 4, 1)
    let session = SessionRecord(
      profileID: PersistenceController.localLearnerProfileID,
      plannedItemIDs: [importedItem.id],
      currentStep: .close,
      status: .completed,
      startedAt: now,
      completedAt: now,
      updatedAt: now,
      packID: preview.aggregate.pack.packID,
      packRevision: preview.aggregate.pack.revision,
      sessionDepth: .micro
    )
    let completedEvent = PracticeEvent(
      sessionID: session.id,
      memoryItemID: importedItem.id,
      occurredAt: now,
      answerText: "Synthetic answer",
      score: 1,
      confidenceBeforeFeedback: 90,
      behavior: PracticeBehaviorMetadata(
        inputMode: .keyboard,
        responseLatencyMilliseconds: 30_000,
        wasAnswerRevealed: true
      ),
      selfAssessment: .correct,
      correctionText: "Synthetic correction",
      transferText: "Synthetic transfer",
      scheduledIntervalDays: 3,
      scheduledReviewAt: calendar.date(byAdding: .day, value: 3, to: now),
      learningCompletedAt: now
    )
    try await repository.saveSessionCheckpoint(session, events: [completedEvent])
    let generationBefore = try await repository.writeGeneration()

    await controller.reloadProgress()
    let firstSnapshot = controller.progressAnalytics
    await controller.reloadProgress()
    let generationAfter = try await repository.writeGeneration()

    XCTAssertEqual(firstSnapshot.eligibleAttemptCount, 1)
    XCTAssertEqual(controller.progressAnalytics, firstSnapshot)
    XCTAssertEqual(generationAfter, generationBefore)
  }

  private var calendar: Calendar {
    var result = Calendar(identifier: .gregorian)
    result.timeZone = TimeZone(secondsFromGMT: 0)!
    return result
  }

  private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
  }

  private func event(
    at date: Date,
    score: Double,
    confidence: Int,
    hints: Int = 0,
    latency: Int,
    transfer: String? = "A synthetic transfer example"
  ) -> PracticeEvent {
    PracticeEvent(
      sessionID: completedSessionID,
      memoryItemID: itemID,
      occurredAt: date,
      answerText: "Synthetic answer",
      score: score,
      confidenceBeforeFeedback: confidence,
      behavior: PracticeBehaviorMetadata(
        inputMode: .keyboard,
        responseLatencyMilliseconds: latency,
        hintCount: hints,
        wasAnswerRevealed: true
      ),
      selfAssessment: score == 0 ? .incorrect : (score == 1 ? .correct : .partial),
      correctionText: "Synthetic correction",
      transferText: transfer,
      scheduledIntervalDays: 1,
      scheduledReviewAt: calendar.date(byAdding: .day, value: 1, to: date),
      learningCompletedAt: date
    )
  }

  private func itemContext(
    events: [PracticeEvent],
    lapseCount: Int = 0
  ) -> ProgressItemContext {
    ProgressItemContext(
      item: MemoryItem(
        id: itemID,
        unitID: unitID,
        prompt: "Why does retrieval practice help?",
        answer: "Synthetic reference answer"
      ),
      packID: "phase10.synthetic",
      packRevision: 1,
      packTitle: "Phase 10 synthetic pack",
      unitTitle: "Recall",
      reviewState: ReviewState(
        memoryItemID: itemID,
        dueAt: date(2026, 3, 1),
        intervalDays: 7,
        lapseCount: lapseCount
      ),
      events: events
    )
  }

  private func scheduledContext(dueAt: Date) -> ProgressItemContext {
    let scheduledItemID = UUID()
    return ProgressItemContext(
      item: MemoryItem(
        id: scheduledItemID,
        unitID: unitID,
        prompt: "Scheduled review prompt",
        answer: "Scheduled review answer"
      ),
      packID: "phase10.synthetic",
      packRevision: 1,
      packTitle: "Phase 10 synthetic pack",
      unitTitle: "Recall",
      reviewState: ReviewState(
        memoryItemID: scheduledItemID,
        dueAt: dueAt,
        intervalDays: 1,
        lapseCount: 0
      ),
      events: []
    )
  }

  private func session(
    id: UUID,
    status: SessionStatus,
    startedAt: Date,
    completedAt: Date?
  ) -> SessionRecord {
    SessionRecord(
      id: id,
      profileID: UUID(uuidString: "07070000-0000-4000-8000-000000000001")!,
      plannedItemIDs: [itemID],
      currentItemIndex: 0,
      currentStep: status == .completed ? .close : .attempt,
      status: status,
      startedAt: startedAt,
      completedAt: completedAt,
      updatedAt: completedAt ?? startedAt,
      packID: "phase10.synthetic",
      packRevision: 1,
      sessionDepth: .micro
    )
  }
}
