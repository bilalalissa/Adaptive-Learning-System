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
      try await reloadDailyPlan(repository: repository)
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
    _ = await persistTodayPreferences()
    guard let plannedItemIDs = dailyPlan?.items(packID: packID, revision: revision).map(\.itemID),
      !plannedItemIDs.isEmpty
    else {
      todayNotice = .unavailable
      return false
    }
    await startSession(
      packID: packID,
      revision: revision,
      depth: depth,
      plannedItemIDs: plannedItemIDs
    )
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
    let previousOverrides = studyDayOverrides
    let key = TodayPlanningSnapshot.dateKey(for: date, calendar: .autoupdatingCurrent)
    studyDayOverrides.removeAll { $0.dateKey == key }
    if let kind {
      studyDayOverrides.append(StudyDayOverride(dateKey: key, kind: kind, updatedAt: Date()))
    }
    studyDayOverrides.sort { $0.dateKey < $1.dateKey }
    guard await persistTodayPreferences() else {
      studyDayOverrides = previousOverrides
      return
    }
    await reloadToday()
  }

  func setTodayEnergy(_ energy: StudyEnergyLevel, at date: Date = Date()) async {
    let previousPreferences = studyDayEnergyPreferences
    let calendar = Calendar.autoupdatingCurrent
    let key = TodayPlanningSnapshot.dateKey(for: date, calendar: calendar)
    studyDayEnergyPreferences.removeAll { $0.dateKey == key }
    studyDayEnergyPreferences.append(
      StudyDayEnergyPreference(dateKey: key, energy: energy, updatedAt: Date())
    )
    studyDayEnergyPreferences.sort { $0.dateKey < $1.dateKey }
    if studyDayEnergyPreferences.count > 35 {
      studyDayEnergyPreferences.removeFirst(studyDayEnergyPreferences.count - 35)
    }
    guard await persistTodayPreferences() else {
      studyDayEnergyPreferences = previousPreferences
      return
    }
    await reloadToday()
  }

  func setDailyPlanningLimits(
    minutes: Int? = nil,
    newItems: Int? = nil,
    reviews: Int? = nil
  ) async {
    let previousLimits = (dailyStudyLimitMinutes, dailyNewItemLimit, dailyReviewItemLimit)
    if let minutes { dailyStudyLimitMinutes = min(max(minutes, 1), 1_440) }
    if let newItems { dailyNewItemLimit = min(max(newItems, 0), 100) }
    if let reviews { dailyReviewItemLimit = min(max(reviews, 0), 500) }
    guard await persistTodayPreferences() else {
      dailyStudyLimitMinutes = previousLimits.0
      dailyNewItemLimit = previousLimits.1
      dailyReviewItemLimit = previousLimits.2
      return
    }
    await reloadToday()
  }

  func dismissTodayNotice() {
    todayNotice = nil
  }

  private func persistTodayPreferences() async -> Bool {
    guard let repository, state == .ready else { return false }
    do {
      guard var settings = try await repository.appSettings(id: "current") else {
        todayNotice = .saveFailed
        return false
      }
      settings.preferredSessionDepth = preferredSessionDepth
      settings.studyDayOverrides = studyDayOverrides
      settings.dailyStudyLimitMinutes = dailyStudyLimitMinutes
      settings.dailyNewItemLimit = dailyNewItemLimit
      settings.dailyReviewItemLimit = dailyReviewItemLimit
      settings.studyDayEnergyPreferences = studyDayEnergyPreferences
      settings.updatedAt = Date()
      try await repository.saveAppSettings(settings)
      writeGeneration = try await repository.writeGeneration()
      return true
    } catch {
      todayNotice = .saveFailed
      return false
    }
  }

  private func reloadDailyPlan(repository: SQLiteLearningRepository) async throws {
    let now = Date()
    let calendar = Calendar.autoupdatingCurrent
    let dateKey = TodayPlanningSnapshot.dateKey(for: now, calendar: calendar)
    let energy = studyDayEnergyPreferences.first { $0.dateKey == dateKey }?.energy ?? .steady
    let dayOverride = studyDayOverrides.first { $0.dateKey == dateKey }?.kind
    var candidates: [DailyPlanCandidate] = []

    for summary in libraryPacks {
      for unit in summary.document.units {
        for documentItem in unit.items {
          let itemID = LearningPackStableIdentifier.uuid(
            packID: summary.latest.packID,
            revision: summary.latest.revision,
            kind: "item",
            externalID: documentItem.id
          )
          guard let item = try await repository.memoryItem(id: itemID) else { continue }
          let events = try await repository.practiceEvents(memoryItemID: itemID)
          candidates.append(
            DailyPlanCandidate(
              item: item,
              packID: summary.latest.packID,
              packRevision: summary.latest.revision,
              packTitle: summary.latest.title,
              reviewState: try await repository.reviewState(memoryItemID: itemID),
              latestEvent: events.last
            )
          )
        }
      }
    }

    dailyPlan = DailyPlanner().makePlan(
      now: now,
      calendar: calendar,
      candidates: candidates,
      sessions: todaySessions,
      energy: energy,
      dailyStudyLimitMinutes: dailyStudyLimitMinutes,
      newItemLimit: dailyNewItemLimit,
      reviewItemLimit: dailyReviewItemLimit,
      dayOverride: dayOverride
    )
  }
}
