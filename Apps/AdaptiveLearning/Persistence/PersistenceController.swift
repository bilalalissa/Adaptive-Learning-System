import Foundation

@MainActor
final class PersistenceController: ObservableObject {
  enum State: Equatable {
    case idle
    case preparing
    case ready
    case failed
  }

  enum FailureReason: Equatable {
    case protectedDataUnavailable
    case protectionKeyUnavailable
    case storeUnavailable
  }

  static let syntheticProfileID = UUID(uuidString: "05050000-0000-4000-8000-000000000001")!
  static let syntheticSessionID = UUID(uuidString: "05050000-0000-4000-8000-000000000002")!
  static let localLearnerProfileID = UUID(uuidString: "07070000-0000-4000-8000-000000000001")!
  static let syntheticSettingsID = "phase05-synthetic-settings"

  @Published private(set) var state: State = .idle
  @Published private(set) var failureReason: FailureReason?
  @Published private(set) var recoveryArchiveName: String?
  @Published var checkpoint: SessionRecord?
  @Published private(set) var snapshotFilename: String?
  @Published private(set) var schemaVersion: Int?
  @Published var writeGeneration: Int = 0
  @Published var libraryPacks: [LibraryPackSummary] = []
  @Published var pendingLearningPack: LearningPackImportPreview?
  @Published var learningPackNotice: LearningPackImportNotice?
  @Published var isLearningPackImporting = false
  @Published var sessionRuntime: SessionRuntimeState?
  @Published var sessionInkArtifactsByItemID: [UUID: InkArtifact] = [:]
  @Published var sessionNotice: SessionNotice?
  @Published var isSessionWorking = false
  @Published var todaySessions: [SessionRecord] = []
  @Published var dailyPlan: DailyPlanSnapshot?
  @Published var dailyStudyLimitMinutes = 30
  @Published var dailyNewItemLimit = 3
  @Published var dailyReviewItemLimit = 10
  @Published var studyDayEnergyPreferences: [StudyDayEnergyPreference] = []
  @Published var preferredSessionDepth: TodaySessionDepth = .normal
  @Published var studyDayOverrides: [StudyDayOverride] = []
  @Published var todayNotice: TodayNotice?
  @Published var progressAnalytics: ProgressAnalyticsSnapshot = .empty
  @Published var isProgressLoading = false
  @Published var progressLoadFailed = false
  @Published var cloudAssessmentPolicy: CloudAssessmentPolicy = .localOnly
  @Published var sensitiveContentPolicy: SensitiveContentPolicy = .alwaysLocal
  @Published var isSemanticAssessmentWorking = false
  @Published var semanticAssessmentFailure: SemanticAssessmentError?
  @Published var renewalWarningsEnabled = false
  @Published var renewalStandingAuthorization = false
  @Published var renewalAuditEvents: [RenewalAuditEvent] = []
  @Published var localDataSummary: LocalDataSummary = .empty
  @Published var dataManagementNotice: DataManagementNotice?
  @Published var isDataOperationWorking = false

  private(set) var repository: SQLiteLearningRepository?
  private var protectedDirectoryURL: URL?
  private let fileManager: FileManager
  private let protectedDirectory: ProtectedDataDirectory
  private let keyProvider: DatabaseProtectionKeyProviding
  let semanticAssessmentProvider: any SemanticAssessmentProviding
  var hasAttemptedSessionRecovery = false
  var pendingSessionDraft: SessionDraftUpdate?
  var pendingSessionInkDraft: SessionInkDraftUpdate?
  var sessionDraftSaveTask: Task<Void, Never>?

  init(
    fileManager: FileManager = .default,
    protectedDirectory: ProtectedDataDirectory = ProtectedDataDirectory(),
    keyProvider: DatabaseProtectionKeyProviding = KeychainDatabaseProtectionKeyProvider(),
    semanticAssessmentProvider: any SemanticAssessmentProviding = LocalSemanticAssessmentProvider()
  ) {
    self.fileManager = fileManager
    self.protectedDirectory = protectedDirectory
    self.keyProvider = keyProvider
    self.semanticAssessmentProvider = semanticAssessmentProvider
  }

  func prepareIfNeeded(
    languageSettings: LanguageSettings,
    securitySettings: SecuritySettings
  ) async {
    guard state == .idle || state == .failed else { return }
    state = .preparing
    failureReason = nil
    repository = nil

    do {
      let protectedURL = try protectedDirectory.prepare()
      protectedDirectoryURL = protectedURL
      let databaseURL = protectedURL.appendingPathComponent("learning.sqlite3")

      #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--reset-persistence-store") {
          try Self.removeTestingStore(
            databaseURL: databaseURL,
            protectedDirectoryURL: protectedURL,
            fileManager: fileManager
          )
        }
      #endif

      let key = try keyProvider.loadOrCreateKey(
        hasExistingStore: fileManager.fileExists(atPath: databaseURL.path)
      )
      let repository = try SQLiteLearningRepository(databaseURL: databaseURL, keyData: key)
      self.repository = repository

      if let persistedSettings = try await repository.appSettings(id: "current") {
        languageSettings.apply(persistedSettings)
        securitySettings.apply(persistedSettings)
        dailyStudyLimitMinutes = persistedSettings.dailyStudyLimitMinutes
        dailyNewItemLimit = persistedSettings.dailyNewItemLimit ?? 3
        dailyReviewItemLimit = persistedSettings.dailyReviewItemLimit ?? 10
        studyDayEnergyPreferences = persistedSettings.studyDayEnergyPreferences ?? []
        preferredSessionDepth = persistedSettings.preferredSessionDepth ?? .normal
        studyDayOverrides = persistedSettings.studyDayOverrides ?? []
        cloudAssessmentPolicy = persistedSettings.cloudAssessmentPolicy ?? .localOnly
        sensitiveContentPolicy = persistedSettings.sensitiveContentPolicy ?? .alwaysLocal
        renewalWarningsEnabled = persistedSettings.renewalWarningsEnabled ?? false
        renewalStandingAuthorization = persistedSettings.renewalStandingAuthorization ?? false
        renewalAuditEvents = persistedSettings.renewalAuditEvents ?? []
      } else {
        try await repository.saveAppSettings(
          currentSettings(
            id: "current",
            languageSettings: languageSettings,
            securitySettings: securitySettings
          )
        )
      }

      checkpoint = try await repository.sessionRecord(id: Self.syntheticSessionID)
      schemaVersion = await repository.schemaVersion()
      writeGeneration = try await repository.writeGeneration()
      snapshotFilename = existingSnapshotFilename(in: protectedURL)
      state = .ready
      await reloadLibrary()
      await recoverLatestSessionIfNeeded()
      await reloadToday()
      await reloadLocalDataSummary()
    } catch {
      recordFailure(error)
    }
  }

  func persistCurrentSettings(
    languageSettings: LanguageSettings,
    securitySettings: SecuritySettings
  ) async {
    guard let repository, state == .ready else { return }
    do {
      try await repository.saveAppSettings(
        currentSettings(
          id: "current",
          languageSettings: languageSettings,
          securitySettings: securitySettings
        )
      )
      writeGeneration = try await repository.writeGeneration()
    } catch {
      recordFailure(error)
    }
  }

  func saveSyntheticCheckpoint(
    languageSettings: LanguageSettings,
    securitySettings: SecuritySettings
  ) async {
    guard let repository, state == .ready else { return }
    do {
      let now = Date()
      let existingProfile = try await repository.userProfile(id: Self.syntheticProfileID)
      let profile = UserProfile(
        id: Self.syntheticProfileID,
        displayName: "Phase 05 synthetic fixture",
        createdAt: existingProfile?.createdAt ?? now,
        updatedAt: now
      )
      try await repository.saveUserProfile(profile)

      try await repository.saveAppSettings(
        currentSettings(
          id: Self.syntheticSettingsID,
          languageSettings: languageSettings,
          securitySettings: securitySettings
        )
      )

      let existing = try await repository.sessionRecord(id: Self.syntheticSessionID)
      let priorSequence = existing?.checkpointSequence ?? 0
      guard priorSequence < SessionRecord.maximumCheckpointSequence else {
        throw DomainValidationError.invalidCheckpointSequence
      }
      let session = SessionRecord(
        id: Self.syntheticSessionID,
        profileID: Self.syntheticProfileID,
        plannedItemIDs: [],
        currentItemIndex: 0,
        currentStep: .prepare,
        status: .paused,
        startedAt: existing?.startedAt ?? now,
        completedAt: nil,
        resumeToken: UUID(),
        checkpointSequence: priorSequence + 1,
        updatedAt: now
      )
      try await repository.saveSessionCheckpoint(session, events: [])
      checkpoint = try await repository.sessionRecord(id: Self.syntheticSessionID)
      writeGeneration = try await repository.writeGeneration()
    } catch {
      recordFailure(error)
    }
  }

  func exportSyntheticSnapshot() async {
    guard let repository, let protectedDirectoryURL, state == .ready else { return }
    do {
      let snapshotsDirectory =
        protectedDirectoryURL
        .appendingPathComponent("Snapshots", isDirectory: true)
      let snapshotURL =
        snapshotsDirectory
        .appendingPathComponent("phase05-synthetic-snapshot.sqlite")
      if fileManager.fileExists(atPath: snapshotURL.path) {
        try fileManager.removeItem(at: snapshotURL)
      }
      try await repository.exportSnapshot(to: snapshotURL)
      snapshotFilename = snapshotURL.lastPathComponent
    } catch {
      recordFailure(error)
    }
  }

  func resetSyntheticCheckpoint() async {
    guard let repository, state == .ready else { return }
    do {
      try await repository.deleteSessionRecord(id: Self.syntheticSessionID)
      try await repository.deleteAppSettings(id: Self.syntheticSettingsID)
      try await repository.deleteUserProfile(id: Self.syntheticProfileID)
      if let protectedDirectoryURL {
        let snapshotURL =
          protectedDirectoryURL
          .appendingPathComponent("Snapshots", isDirectory: true)
          .appendingPathComponent("phase05-synthetic-snapshot.sqlite")
        if fileManager.fileExists(atPath: snapshotURL.path) {
          try fileManager.removeItem(at: snapshotURL)
        }
      }
      checkpoint = nil
      snapshotFilename = nil
      writeGeneration = try await repository.writeGeneration()
    } catch {
      recordFailure(error)
    }
  }

  func archiveUnreadableStoreAndReinitialize(
    languageSettings: LanguageSettings,
    securitySettings: SecuritySettings
  ) async {
    guard
      state == .failed,
      failureReason == .storeUnavailable,
      let protectedDirectoryURL
    else {
      return
    }

    do {
      sessionDraftSaveTask?.cancel()
      sessionDraftSaveTask = nil
      pendingSessionDraft = nil
      pendingSessionInkDraft = nil
      repository = nil

      let recoveryDirectory = protectedDirectoryURL.deletingLastPathComponent()
        .appendingPathComponent("Recovery", isDirectory: true)
      try fileManager.createDirectory(
        at: recoveryDirectory,
        withIntermediateDirectories: true
      )
      try fileManager.setAttributes(
        [.protectionKey: FileProtectionType.complete],
        ofItemAtPath: recoveryDirectory.path
      )

      let archiveURL = recoveryDirectory.appendingPathComponent(
        "ProtectedData-\(UUID().uuidString)",
        isDirectory: true
      )
      try fileManager.moveItem(at: protectedDirectoryURL, to: archiveURL)

      clearPublishedStoreState()
      self.protectedDirectoryURL = nil
      state = .idle
      failureReason = nil

      await prepareIfNeeded(
        languageSettings: languageSettings,
        securitySettings: securitySettings
      )
      if state == .ready {
        recoveryArchiveName = archiveURL.lastPathComponent
      }
    } catch {
      recordFailure(error)
    }
  }

  var checkpointToken: String? {
    checkpoint.map { String($0.resumeToken.uuidString.prefix(8)) }
  }

  private func currentSettings(
    id: String,
    languageSettings: LanguageSettings,
    securitySettings: SecuritySettings
  ) -> AppSettings {
    AppSettings(
      id: id,
      interfaceLanguage: languageSettings.uiLocale,
      contentLanguage: languageSettings.contentLanguage,
      answerLanguage: languageSettings.answerLanguage,
      feedbackLanguage: languageSettings.feedbackLanguage,
      autoLockInterval: securitySettings.autoLockInterval,
      dailyStudyLimitMinutes: dailyStudyLimitMinutes,
      dailyNewItemLimit: dailyNewItemLimit,
      dailyReviewItemLimit: dailyReviewItemLimit,
      studyDayEnergyPreferences: studyDayEnergyPreferences,
      preferredSessionDepth: preferredSessionDepth,
      studyDayOverrides: studyDayOverrides,
      cloudAssessmentPolicy: cloudAssessmentPolicy,
      sensitiveContentPolicy: sensitiveContentPolicy,
      renewalWarningsEnabled: renewalWarningsEnabled,
      renewalStandingAuthorization: renewalStandingAuthorization,
      renewalAuditEvents: renewalAuditEvents,
      updatedAt: Date()
    )
  }

  private func existingSnapshotFilename(in protectedURL: URL) -> String? {
    let snapshotURL =
      protectedURL
      .appendingPathComponent("Snapshots", isDirectory: true)
      .appendingPathComponent("phase05-synthetic-snapshot.sqlite")
    return fileManager.fileExists(atPath: snapshotURL.path) ? snapshotURL.lastPathComponent : nil
  }

  private func recordFailure(_ error: Error) {
    switch error {
    case is ProtectedDataDirectoryError:
      failureReason = .protectedDataUnavailable
    case is KeychainStoreError, is DatabaseProtectionKeyError:
      failureReason = .protectionKeyUnavailable
    default:
      failureReason = .storeUnavailable
    }
    state = .failed
  }

  private func clearPublishedStoreState() {
    checkpoint = nil
    snapshotFilename = nil
    schemaVersion = nil
    writeGeneration = 0
    libraryPacks = []
    pendingLearningPack = nil
    learningPackNotice = nil
    isLearningPackImporting = false
    sessionRuntime = nil
    sessionInkArtifactsByItemID = [:]
    sessionNotice = nil
    isSessionWorking = false
    todaySessions = []
    dailyPlan = nil
    dailyStudyLimitMinutes = 30
    dailyNewItemLimit = 3
    dailyReviewItemLimit = 10
    studyDayEnergyPreferences = []
    preferredSessionDepth = .normal
    studyDayOverrides = []
    todayNotice = nil
    progressAnalytics = .empty
    isProgressLoading = false
    progressLoadFailed = false
    cloudAssessmentPolicy = .localOnly
    sensitiveContentPolicy = .alwaysLocal
    isSemanticAssessmentWorking = false
    semanticAssessmentFailure = nil
    renewalWarningsEnabled = false
    renewalStandingAuthorization = false
    renewalAuditEvents = []
    localDataSummary = .empty
    dataManagementNotice = nil
    isDataOperationWorking = false
    hasAttemptedSessionRecovery = false
  }

  #if DEBUG && targetEnvironment(simulator)
    private static func removeTestingStore(
      databaseURL: URL,
      protectedDirectoryURL: URL,
      fileManager: FileManager
    ) throws {
      let urls = [
        databaseURL,
        URL(fileURLWithPath: databaseURL.path + "-wal"),
        URL(fileURLWithPath: databaseURL.path + "-shm"),
        protectedDirectoryURL
          .appendingPathComponent("Snapshots", isDirectory: true)
          .appendingPathComponent("phase05-synthetic-snapshot.sqlite"),
      ]
      for url in urls where fileManager.fileExists(atPath: url.path) {
        try fileManager.removeItem(at: url)
      }
    }
  #endif
}
