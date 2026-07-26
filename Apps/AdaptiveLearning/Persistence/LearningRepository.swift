import Foundation

protocol UserProfileRepository: Sendable {
  func saveUserProfile(_ profile: UserProfile) async throws
  func userProfile(id: UUID) async throws -> UserProfile?
  func allUserProfiles() async throws -> [UserProfile]
  func deleteUserProfile(id: UUID) async throws
}

protocol LearningPackRepository: Sendable {
  func saveLearningPack(_ pack: LearningPack) async throws
  func learningPack(packID: String, revision: Int) async throws -> LearningPack?
  func allLearningPacks() async throws -> [LearningPack]
  func learningPackRevisions(packID: String) async throws -> [LearningPack]
  func importLearningPackRevision(
    _ aggregate: LearningPackImportAggregate
  ) async throws -> LearningPackStoredImportOutcome
  func deleteLearningPack(packID: String, revision: Int) async throws
}

protocol LearningUnitRepository: Sendable {
  func saveLearningUnit(_ unit: LearningUnit) async throws
  func learningUnit(id: UUID) async throws -> LearningUnit?
  func learningUnits(packID: String, revision: Int) async throws -> [LearningUnit]
  func deleteLearningUnit(id: UUID) async throws
}

protocol MemoryItemRepository: Sendable {
  func saveMemoryItem(_ item: MemoryItem) async throws
  func memoryItem(id: UUID) async throws -> MemoryItem?
  func memoryItems(unitID: UUID) async throws -> [MemoryItem]
  func deleteMemoryItem(id: UUID) async throws
}

protocol SessionRecordRepository: Sendable {
  func saveSessionRecord(_ session: SessionRecord) async throws
  func sessionRecord(id: UUID) async throws -> SessionRecord?
  func sessionRecords(profileID: UUID) async throws -> [SessionRecord]
  func deleteSessionRecord(id: UUID) async throws
}

protocol PracticeEventRepository: Sendable {
  func savePracticeEvent(_ event: PracticeEvent) async throws
  func practiceEvent(id: UUID) async throws -> PracticeEvent?
  func practiceEvents(sessionID: UUID) async throws -> [PracticeEvent]
  func practiceEvents(memoryItemID: UUID) async throws -> [PracticeEvent]
  func deletePracticeEvent(id: UUID) async throws
}

protocol ReviewStateRepository: Sendable {
  func saveReviewState(_ state: ReviewState) async throws
  func reviewState(id: UUID) async throws -> ReviewState?
  func reviewState(memoryItemID: UUID) async throws -> ReviewState?
  func reviewStates(dueBefore date: Date) async throws -> [ReviewState]
  func deleteReviewState(id: UUID) async throws
}

protocol InkArtifactRepository: Sendable {
  func saveInkArtifact(_ artifact: InkArtifact) async throws
  func inkArtifact(id: UUID) async throws -> InkArtifact?
  func inkArtifacts(memoryItemID: UUID) async throws -> [InkArtifact]
  func inkArtifacts(sessionID: UUID) async throws -> [InkArtifact]
  func deleteInkArtifact(id: UUID) async throws
}

protocol AppSettingsRepository: Sendable {
  func saveAppSettings(_ settings: AppSettings) async throws
  func appSettings(id: String) async throws -> AppSettings?
  func deleteAppSettings(id: String) async throws
}

protocol SessionCheckpointRepository: Sendable {
  func saveSessionCheckpoint(
    _ session: SessionRecord,
    events: [PracticeEvent]
  ) async throws
  func saveSessionCheckpoint(
    _ session: SessionRecord,
    events: [PracticeEvent],
    reviewStates: [ReviewState]
  ) async throws
  func saveSessionCheckpoint(
    _ session: SessionRecord,
    events: [PracticeEvent],
    reviewStates: [ReviewState],
    inkArtifacts: [InkArtifact],
    deletingInkArtifactIDs: [UUID]
  ) async throws
  func recoverMostRecentSession() async throws -> SessionRecord?
  func recoverMostRecentSession(excludingSessionID: UUID?) async throws -> SessionRecord?
  func clearSessionCheckpoint(sessionID: UUID) async throws
}

protocol PersistenceSnapshotExporting: Sendable {
  func exportSnapshot(to destinationURL: URL) async throws
}

protocol PortableLearningDataRepository: Sendable {
  func makePortableArchive(scope: PortableArchiveScope) async throws -> PortableLearningArchive
  func restoreCompletePortableArchive(_ archive: PortableLearningArchive) async throws
  func localDataSummary() async throws -> LocalDataSummary
  func deleteLocalData(scope: LocalDataDeletionScope) async throws
  func deleteLearningPackAndHistory(packID: String, revision: Int) async throws
  func deleteLearningUnitAndHistory(
    unitID: UUID,
    packID: String,
    revision: Int
  ) async throws
}

protocol LearningRepository:
  UserProfileRepository,
  LearningPackRepository,
  LearningUnitRepository,
  MemoryItemRepository,
  SessionRecordRepository,
  PracticeEventRepository,
  ReviewStateRepository,
  InkArtifactRepository,
  AppSettingsRepository,
  SessionCheckpointRepository,
  PersistenceSnapshotExporting,
  PortableLearningDataRepository
{}
