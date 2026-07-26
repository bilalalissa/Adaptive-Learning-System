import Foundation

enum StudyEnergyLevel: String, Codable, CaseIterable, Identifiable, Sendable {
  case low
  case steady
  case high

  var id: Self { self }

  var capacityFraction: Double {
    switch self {
    case .low: 0.5
    case .steady: 0.75
    case .high: 1
    }
  }
}

struct StudyDayEnergyPreference: Codable, Equatable, Identifiable, Sendable {
  var id: String { dateKey }

  let dateKey: String
  var energy: StudyEnergyLevel
  var updatedAt: Date
}

enum DailyPlanPriority: String, Codable, CaseIterable, Sendable {
  case fragile
  case due
  case transfer
  case new

  var rank: Int {
    switch self {
    case .fragile: 0
    case .due: 1
    case .transfer: 2
    case .new: 3
    }
  }

  var estimatedMinutes: Int {
    switch self {
    case .fragile: 4
    case .due: 3
    case .transfer: 5
    case .new: 6
    }
  }

  var isReview: Bool { self != .new }
}

enum DailyPlanReasonCode: String, Codable, CaseIterable, Sendable {
  case overdue
  case dueToday
  case fragileLapses
  case fragilePerformance
  case transferPractice
  case newItem
  case highImportance
}

struct DailyPlanCandidate: Equatable, Sendable {
  let item: MemoryItem
  let packID: String
  let packRevision: Int
  let packTitle: String
  let reviewState: ReviewState?
  let latestEvent: PracticeEvent?
}

struct DailyPlannedItem: Equatable, Identifiable, Sendable {
  var id: UUID { itemID }

  let itemID: UUID
  let packID: String
  let packRevision: Int
  let packTitle: String
  let prompt: String
  let importance: Double
  let priority: DailyPlanPriority
  let estimatedMinutes: Int
  let dueAt: Date?
  let reasons: [DailyPlanReasonCode]
}

struct DailyPlanSnapshot: Equatable, Sendable {
  let dateKey: String
  let energy: StudyEnergyLevel
  let configuredMinutes: Int
  let capacityMinutes: Int
  let usedMinutes: Int
  let newItemLimit: Int
  let reviewItemLimit: Int
  let items: [DailyPlannedItem]
  let omittedForLimits: Int
  let dayOverride: StudyDayOverrideKind?

  var plannedMinutes: Int { items.reduce(0) { $0 + $1.estimatedMinutes } }
  var remainingMinutes: Int { max(capacityMinutes - usedMinutes - plannedMinutes, 0) }
  var newItemCount: Int { items.filter { $0.priority == .new }.count }
  var reviewItemCount: Int { items.filter { $0.priority.isReview }.count }
  var isPausedByDayChoice: Bool { dayOverride != nil }

  func items(packID: String, revision: Int) -> [DailyPlannedItem] {
    items.filter { $0.packID == packID && $0.packRevision == revision }
  }
}

struct DailyPlanner: Sendable {
  func makePlan(
    now: Date,
    calendar inputCalendar: Calendar,
    candidates: [DailyPlanCandidate],
    sessions: [SessionRecord],
    energy: StudyEnergyLevel,
    dailyStudyLimitMinutes: Int,
    newItemLimit: Int,
    reviewItemLimit: Int,
    dayOverride: StudyDayOverrideKind?
  ) -> DailyPlanSnapshot {
    let calendar = inputCalendar
    let today = calendar.startOfDay(for: now)
    let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now
    let dateKey = TodayPlanningSnapshot.dateKey(for: today, calendar: calendar)
    let configuredMinutes = max(dailyStudyLimitMinutes, 0)
    let capacityMinutes = min(
      Int((Double(configuredMinutes) * energy.capacityFraction).rounded(.down)),
      configuredMinutes
    )
    let knownSessionIDs = Set(sessions.map(\.id))
    let completedCandidates = candidates.filter { candidate in
      guard let event = candidate.latestEvent,
        knownSessionIDs.contains(event.sessionID),
        let learningCompletedAt = event.learningCompletedAt
      else {
        return false
      }
      return calendar.isDate(learningCompletedAt, inSameDayAs: today)
    }
    let reservedItemIDs = Set(completedCandidates.map(\.item.id))
    let candidatesByID = Dictionary(uniqueKeysWithValues: candidates.map { ($0.item.id, $0) })
    let usedMinutes = min(
      reservedItemIDs.reduce(0) { total, itemID in
        guard let candidate = candidatesByID[itemID] else { return total + 3 }
        return total + completedEstimate(for: candidate)
      },
      capacityMinutes
    )

    guard dayOverride == nil else {
      return DailyPlanSnapshot(
        dateKey: dateKey,
        energy: energy,
        configuredMinutes: configuredMinutes,
        capacityMinutes: capacityMinutes,
        usedMinutes: usedMinutes,
        newItemLimit: max(newItemLimit, 0),
        reviewItemLimit: max(reviewItemLimit, 0),
        items: [],
        omittedForLimits: 0,
        dayOverride: dayOverride
      )
    }

    let eligible = candidates.compactMap { candidate -> DailyPlannedItem? in
      guard !reservedItemIDs.contains(candidate.item.id) else { return nil }
      return classify(candidate, today: today, tomorrow: tomorrow)
    }
    .sorted(by: orderedBefore)

    var selected: [DailyPlannedItem] = []
    var selectedMinutes = 0
    var selectedNewItems = 0
    var selectedReviews = 0
    var omittedForLimits = 0
    let remainingCapacity = max(capacityMinutes - usedMinutes, 0)
    let boundedNewLimit = max(newItemLimit, 0)
    let boundedReviewLimit = max(reviewItemLimit, 0)

    for item in eligible {
      if item.priority == .new, selectedNewItems >= boundedNewLimit {
        omittedForLimits += 1
        continue
      }
      if item.priority.isReview, selectedReviews >= boundedReviewLimit {
        omittedForLimits += 1
        continue
      }
      guard selectedMinutes + item.estimatedMinutes <= remainingCapacity else {
        omittedForLimits += 1
        continue
      }

      selected.append(item)
      selectedMinutes += item.estimatedMinutes
      if item.priority == .new {
        selectedNewItems += 1
      } else {
        selectedReviews += 1
      }
    }

    return DailyPlanSnapshot(
      dateKey: dateKey,
      energy: energy,
      configuredMinutes: configuredMinutes,
      capacityMinutes: capacityMinutes,
      usedMinutes: usedMinutes,
      newItemLimit: boundedNewLimit,
      reviewItemLimit: boundedReviewLimit,
      items: selected,
      omittedForLimits: omittedForLimits,
      dayOverride: nil
    )
  }

  private func classify(
    _ candidate: DailyPlanCandidate,
    today: Date,
    tomorrow: Date
  ) -> DailyPlannedItem? {
    var reasons: [DailyPlanReasonCode] = []
    let priority: DailyPlanPriority
    let dueAt = candidate.reviewState?.dueAt

    if let reviewState = candidate.reviewState {
      guard reviewState.dueAt < tomorrow else { return nil }
      reasons.append(reviewState.dueAt < today ? .overdue : .dueToday)

      let fragileLapses = reviewState.lapseCount > 0
      let fragilePerformance =
        (candidate.latestEvent?.score ?? 1) < 0.75
        || candidate.latestEvent?.schedulingReasonCodes?.contains(.confidentError) == true
      let transferReady =
        reviewState.intervalDays >= 14
        && candidate.latestEvent?.transferText?.trimmingCharacters(in: .whitespacesAndNewlines)
          .isEmpty == false

      if fragileLapses || fragilePerformance {
        priority = .fragile
        if fragileLapses { reasons.append(.fragileLapses) }
        if fragilePerformance { reasons.append(.fragilePerformance) }
      } else if transferReady {
        priority = .transfer
        reasons.append(.transferPractice)
      } else {
        priority = .due
      }
    } else {
      priority = .new
      reasons.append(.newItem)
    }

    if candidate.item.importance >= 0.8 {
      reasons.append(.highImportance)
    }

    return DailyPlannedItem(
      itemID: candidate.item.id,
      packID: candidate.packID,
      packRevision: candidate.packRevision,
      packTitle: candidate.packTitle,
      prompt: candidate.item.prompt,
      importance: candidate.item.importance,
      priority: priority,
      estimatedMinutes: priority.estimatedMinutes,
      dueAt: dueAt,
      reasons: reasons
    )
  }

  private func orderedBefore(_ left: DailyPlannedItem, _ right: DailyPlannedItem) -> Bool {
    if left.priority.rank != right.priority.rank {
      return left.priority.rank < right.priority.rank
    }
    if left.dueAt != right.dueAt {
      return (left.dueAt ?? .distantFuture) < (right.dueAt ?? .distantFuture)
    }
    if left.importance != right.importance {
      return left.importance > right.importance
    }
    return left.itemID.uuidString < right.itemID.uuidString
  }

  private func completedEstimate(for candidate: DailyPlanCandidate) -> Int {
    guard let event = candidate.latestEvent else { return 3 }
    if event.schedulerPreviousIntervalDays == nil {
      return DailyPlanPriority.new.estimatedMinutes
    }
    if event.schedulerGrade == .again
      || event.schedulingReasonCodes?.contains(.repeatedLapses) == true
    {
      return DailyPlanPriority.fragile.estimatedMinutes
    }
    if (event.schedulerPreviousIntervalDays ?? 0) >= 14,
      event.transferText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    {
      return DailyPlanPriority.transfer.estimatedMinutes
    }
    return DailyPlanPriority.due.estimatedMinutes
  }
}
