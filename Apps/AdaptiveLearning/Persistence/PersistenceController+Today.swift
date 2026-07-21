import Foundation

enum TodayNotice: Equatable, Identifiable, Sendable {
  case unavailable
  case saveFailed

  var id: String {
    switch self {
    case .unavailable: "today-unavailable"
    case .saveFailed: "today-save-failed"
    }
  }
}

extension PersistenceController {
  func reloadToday() async {
    guard let repository, state == .ready else { return }
    do {
      todaySessions = try await repository.sessionRecords(profileID: Self.localLearnerProfileID)
    } catch {
      todayNotice = .unavailable
    }
  }

  func startTodaySession(
    packID: String,
    revision: Int,
    depth: TodaySessionDepth
  ) async -> Bool {
    if let runtime = sessionRuntime,
      runtime.record.status == .completed || runtime.record.status == .abandoned
    {
      clearTerminalSession()
    }
    guard sessionRuntime == nil else {
      todayNotice = .unavailable
      return false
    }

    preferredSessionDepth = depth
    await persistTodayPreferences()
    await startSession(packID: packID, revision: revision, depth: depth)
    return sessionRuntime != nil
  }

  func continueTodaySession() async -> Bool {
    guard let runtime = sessionRuntime,
      runtime.record.status == .active || runtime.record.status == .paused
    else {
      todayNotice = .unavailable
      return false
    }
    if runtime.record.status == .paused {
      await performSessionAction(.resume)
    }
    return sessionRuntime?.record.status == .active
  }

  func setTodayOverride(_ kind: StudyDayOverrideKind?, at date: Date = Date()) async {
    let key = TodayPlanningSnapshot.dateKey(for: date, calendar: .autoupdatingCurrent)
    studyDayOverrides.removeAll { $0.dateKey == key }
    if let kind {
      studyDayOverrides.append(StudyDayOverride(dateKey: key, kind: kind, updatedAt: Date()))
    }
    studyDayOverrides.sort { $0.dateKey < $1.dateKey }
    await persistTodayPreferences()
  }

  func dismissTodayNotice() {
    todayNotice = nil
  }

  private func persistTodayPreferences() async {
    guard let repository, state == .ready else { return }
    do {
      guard var settings = try await repository.appSettings(id: "current") else {
        todayNotice = .saveFailed
        return
      }
      settings.preferredSessionDepth = preferredSessionDepth
      settings.studyDayOverrides = studyDayOverrides
      settings.updatedAt = Date()
      try await repository.saveAppSettings(settings)
      writeGeneration = try await repository.writeGeneration()
    } catch {
      todayNotice = .saveFailed
    }
  }
}
