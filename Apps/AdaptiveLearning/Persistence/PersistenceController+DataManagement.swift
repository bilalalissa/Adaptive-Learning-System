import Foundation

enum DataManagementNotice: Equatable {
  case restoreCompleted(recordCount: Int)
  case deletionCompleted(LocalDataDeletionScope)
  case packDeleted(title: String)
  case failed
}

extension PersistenceController {
  func reloadLocalDataSummary() async {
    guard let repository, state == .ready else {
      localDataSummary = .empty
      return
    }
    do {
      localDataSummary = try await repository.localDataSummary()
    } catch {
      dataManagementNotice = .failed
    }
  }

  func makePortableArchiveData(scope: PortableArchiveScope) async -> Data? {
    guard let repository, state == .ready, !isDataOperationWorking else { return nil }
    isDataOperationWorking = true
    dataManagementNotice = nil
    defer { isDataOperationWorking = false }

    await flushPendingSessionDraftsForDataOperation()
    do {
      let summary = try await repository.localDataSummary()
      guard summary.totalRecordCount <= PortableLearningArchive.maximumRecordCount else {
        throw PortableArchiveError.tooManyRecords
      }
      guard
        summary.approximateStoreBytes
          <= PortableLearningArchive.maximumPreflightStoreByteCount
      else {
        throw PortableArchiveError.fileTooLarge
      }
      let archive = try await repository.makePortableArchive(scope: scope)
      let data = try PortableLearningArchive.encoder().encode(archive)
      guard data.count <= PortableLearningArchive.maximumFileByteCount else {
        throw PortableArchiveError.fileTooLarge
      }
      return data
    } catch {
      dataManagementNotice = .failed
      return nil
    }
  }

  func readPortableArchiveFile(at url: URL) async -> PortableLearningArchive? {
    guard !isDataOperationWorking else { return nil }
    isDataOperationWorking = true
    dataManagementNotice = nil
    defer { isDataOperationWorking = false }

    let hasSecurityScope = url.startAccessingSecurityScopedResource()
    defer {
      if hasSecurityScope {
        url.stopAccessingSecurityScopedResource()
      }
    }

    do {
      let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
      guard values.isRegularFile != false else {
        throw PortableArchiveError.unreadableFile
      }
      if let fileSize = values.fileSize,
        fileSize > PortableLearningArchive.maximumFileByteCount
      {
        throw PortableArchiveError.fileTooLarge
      }
      let data = try Data(contentsOf: url, options: [.mappedIfSafe])
      guard data.count <= PortableLearningArchive.maximumFileByteCount else {
        throw PortableArchiveError.fileTooLarge
      }
      let archive = try PortableLearningArchive.decoder().decode(
        PortableLearningArchive.self,
        from: data
      )
      try archive.validate()
      guard archive.scope == .all else {
        throw PortableArchiveError.fullRestoreRequiresCompleteArchive
      }
      return archive
    } catch {
      dataManagementNotice = .failed
      return nil
    }
  }

  func restoreCompletePortableArchive(
    _ archive: PortableLearningArchive,
    languageSettings: LanguageSettings,
    securitySettings: SecuritySettings
  ) async {
    guard let repository, state == .ready, !isDataOperationWorking else { return }
    isDataOperationWorking = true
    dataManagementNotice = nil
    defer { isDataOperationWorking = false }

    await flushPendingSessionDraftsForDataOperation()
    do {
      try await repository.restoreCompletePortableArchive(archive)
      sessionRuntime = nil
      checkpoint = nil
      sessionInkArtifactsByItemID = [:]
      pendingSessionDraft = nil
      pendingSessionInkDraft = nil
      hasAttemptedSessionRecovery = false

      if let restoredSettings = archive.payload.appSettings.first(where: { $0.id == "current" }) {
        languageSettings.apply(restoredSettings)
        securitySettings.apply(restoredSettings)
        applyDataManagedSettings(restoredSettings)
      }

      writeGeneration = try await repository.writeGeneration()
      await reloadLibrary()
      await recoverLatestSessionIfNeeded()
      await reloadToday()
      await reloadProgress()
      await reloadLocalDataSummary()
      dataManagementNotice = .restoreCompleted(recordCount: archive.payload.recordCount)
    } catch {
      dataManagementNotice = .failed
    }
  }

  func deleteLocalData(
    scope: LocalDataDeletionScope,
    languageSettings: LanguageSettings,
    securitySettings: SecuritySettings
  ) async {
    guard let repository, state == .ready, !isDataOperationWorking else { return }
    isDataOperationWorking = true
    dataManagementNotice = nil
    defer { isDataOperationWorking = false }

    await flushPendingSessionDraftsForDataOperation()
    do {
      try await repository.deleteLocalData(scope: scope)
      sessionRuntime = nil
      checkpoint = nil
      sessionInkArtifactsByItemID = [:]
      pendingSessionDraft = nil
      pendingSessionInkDraft = nil
      hasAttemptedSessionRecovery = false
      if scope == .allLearningData {
        let defaults = AppSettings()
        languageSettings.apply(defaults)
        securitySettings.apply(defaults)
        applyDataManagedSettings(defaults)
      }
      writeGeneration = try await repository.writeGeneration()
      await reloadLibrary()
      await reloadToday()
      await reloadProgress()
      await reloadLocalDataSummary()
      dataManagementNotice = .deletionCompleted(scope)
    } catch {
      dataManagementNotice = .failed
    }
  }

  func deleteLearningPackAndHistory(_ summary: LibraryPackSummary) async {
    guard let repository, state == .ready, !isDataOperationWorking else { return }
    isDataOperationWorking = true
    dataManagementNotice = nil
    defer { isDataOperationWorking = false }

    await flushPendingSessionDraftsForDataOperation()
    do {
      try await repository.deleteLearningPackAndHistory(
        packID: summary.latest.packID,
        revision: summary.latest.revision
      )
      if sessionRuntime?.record.packID == summary.latest.packID,
        sessionRuntime?.record.packRevision == summary.latest.revision
      {
        sessionRuntime = nil
        sessionInkArtifactsByItemID = [:]
      }
      writeGeneration = try await repository.writeGeneration()
      await reloadLibrary()
      await reloadToday()
      await reloadProgress()
      await reloadLocalDataSummary()
      dataManagementNotice = .packDeleted(title: summary.latest.title)
    } catch {
      dataManagementNotice = .failed
    }
  }

  func deleteLearningTopicAndHistory(
    _ unit: LearningPackUnitDocument,
    from summary: LibraryPackSummary
  ) async {
    guard let repository, state == .ready, !isDataOperationWorking else { return }
    isDataOperationWorking = true
    dataManagementNotice = nil
    defer { isDataOperationWorking = false }

    await flushPendingSessionDraftsForDataOperation()
    do {
      let unitID = LearningPackStableIdentifier.uuid(
        packID: summary.latest.packID,
        revision: summary.latest.revision,
        kind: "unit",
        externalID: unit.id
      )
      try await repository.deleteLearningUnitAndHistory(
        unitID: unitID,
        packID: summary.latest.packID,
        revision: summary.latest.revision
      )
      if sessionRuntime?.record.packID == summary.latest.packID,
        sessionRuntime?.record.packRevision == summary.latest.revision
      {
        sessionRuntime = nil
        sessionInkArtifactsByItemID = [:]
      }
      writeGeneration = try await repository.writeGeneration()
      await reloadLibrary()
      await reloadToday()
      await reloadProgress()
      await reloadLocalDataSummary()
      dataManagementNotice = .packDeleted(title: unit.title)
    } catch {
      dataManagementNotice = .failed
    }
  }

  func dismissDataManagementNotice() {
    dataManagementNotice = nil
  }

  private func applyDataManagedSettings(_ settings: AppSettings) {
    dailyStudyLimitMinutes = settings.dailyStudyLimitMinutes
    dailyNewItemLimit = settings.dailyNewItemLimit ?? 3
    dailyReviewItemLimit = settings.dailyReviewItemLimit ?? 10
    studyDayEnergyPreferences = settings.studyDayEnergyPreferences ?? []
    preferredSessionDepth = settings.preferredSessionDepth ?? .normal
    studyDayOverrides = settings.studyDayOverrides ?? []
    cloudAssessmentPolicy = settings.cloudAssessmentPolicy ?? .localOnly
    sensitiveContentPolicy = settings.sensitiveContentPolicy ?? .alwaysLocal
    renewalWarningsEnabled = settings.renewalWarningsEnabled ?? false
    renewalStandingAuthorization = settings.renewalStandingAuthorization ?? false
    renewalAuditEvents = settings.renewalAuditEvents ?? []
  }
}
