import Foundation

@testable import AdaptiveLearning

struct Phase05SyntheticFixtures {
  let profile: UserProfile
  let pack: LearningPack
  let unit: LearningUnit
  let item: MemoryItem
  let session: SessionRecord
  let event: PracticeEvent
  let review: ReviewState
  let ink: InkArtifact
  let settings: AppSettings

  static func make(checkpointSequence: Int = 1) -> Self {
    let timestamp = Date(timeIntervalSince1970: 1_750_000_000)
    let profileID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
    let unitID = UUID(uuidString: "20000000-0000-0000-0000-000000000001")!
    let itemID = UUID(uuidString: "30000000-0000-0000-0000-000000000001")!
    let sessionID = UUID(uuidString: "40000000-0000-0000-0000-000000000001")!
    let eventID = UUID(uuidString: "50000000-0000-0000-0000-000000000001")!

    let profile = UserProfile(
      id: profileID,
      displayName: "SYNTHETIC_PROFILE_SENTINEL",
      createdAt: timestamp,
      updatedAt: timestamp
    )
    let pack = LearningPack(
      packID: "synthetic-pack",
      revision: 1,
      title: "SYNTHETIC_PACK_TITLE_SENTINEL",
      learningGoal: "Synthetic persistence verification only",
      languages: [.english, .arabic],
      sourceReferences: ["synthetic://phase-05"],
      createdAt: timestamp,
      updatedAt: timestamp
    )
    let unit = LearningUnit(
      id: unitID,
      packID: pack.packID,
      packRevision: pack.revision,
      order: 0,
      title: "Synthetic unit",
      summary: "Synthetic summary",
      updatedAt: timestamp
    )
    let item = MemoryItem(
      id: itemID,
      unitID: unitID,
      prompt: "SYNTHETIC_PROMPT_SENTINEL",
      answer: "SYNTHETIC_MEMORY_ANSWER_SENTINEL",
      importance: 0.75,
      updatedAt: timestamp
    )
    let session = SessionRecord(
      id: sessionID,
      profileID: profileID,
      plannedItemIDs: [itemID],
      currentItemIndex: 0,
      currentStep: .attempt,
      status: .active,
      startedAt: timestamp,
      resumeToken: UUID(uuidString: "60000000-0000-0000-0000-000000000001")!,
      checkpointSequence: checkpointSequence,
      updatedAt: timestamp.addingTimeInterval(Double(checkpointSequence))
    )
    let event = PracticeEvent(
      id: eventID,
      sessionID: sessionID,
      memoryItemID: itemID,
      occurredAt: timestamp,
      answerText: "SYNTHETIC_PRACTICE_ANSWER_SENTINEL",
      score: 0.8,
      confidenceBeforeFeedback: 65,
      behavior: PracticeBehaviorMetadata(
        inputMode: .handwriting,
        responseLatencyMilliseconds: 1_250,
        hintCount: 1,
        attemptNumber: 1
      )
    )
    let review = ReviewState(
      id: UUID(uuidString: "70000000-0000-0000-0000-000000000001")!,
      memoryItemID: itemID,
      dueAt: timestamp.addingTimeInterval(86_400),
      intervalDays: 1,
      lastPracticeEventID: eventID,
      updatedAt: timestamp
    )
    let ink = InkArtifact(
      id: UUID(uuidString: "80000000-0000-0000-0000-000000000001")!,
      memoryItemID: itemID,
      sessionID: sessionID,
      inkData: Data("SYNTHETIC_INK_SENTINEL".utf8),
      previewData: Data(
        base64Encoded:
          "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="
      ),
      recognitionCandidates: ["synthetic candidate"],
      selectedText: "SYNTHETIC_SELECTED_TEXT_SENTINEL",
      recognitionConfidence: 0.9,
      languages: [.english, .arabic],
      retentionPolicy: .keepWithAttempt,
      updatedAt: timestamp
    )
    let settings = AppSettings(
      id: "synthetic-current",
      interfaceLanguage: .arabic,
      contentLanguage: .english,
      answerLanguage: .arabic,
      feedbackLanguage: .english,
      autoLockInterval: .fiveMinutes,
      dailyStudyLimitMinutes: 25,
      updatedAt: timestamp
    )

    return Self(
      profile: profile,
      pack: pack,
      unit: unit,
      item: item,
      session: session,
      event: event,
      review: review,
      ink: ink,
      settings: settings
    )
  }
}
