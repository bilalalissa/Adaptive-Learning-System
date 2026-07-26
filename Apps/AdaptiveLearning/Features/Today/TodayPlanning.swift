import Foundation

enum TodaySessionDepth: String, Codable, CaseIterable, Identifiable, Sendable {
  case micro
  case normal
  case deep

  var id: Self { self }

  var nominalMinutes: Int {
    switch self {
    case .micro: 3
    case .normal: 10
    case .deep: 20
    }
  }

  func plannedItemCount(availableItemCount: Int) -> Int {
    guard availableItemCount > 0 else { return 0 }
    switch self {
    case .micro:
      return 1
    case .normal:
      return min(3, availableItemCount)
    case .deep:
      return availableItemCount
    }
  }
}

enum StudyDayOverrideKind: String, Codable, CaseIterable, Sendable {
  case plannedRest
  case deferred
}

struct StudyDayOverride: Codable, Equatable, Identifiable, Sendable {
  var id: String { dateKey }

  let dateKey: String
  var kind: StudyDayOverrideKind
  var updatedAt: Date
}

enum WeeklyDayState: String, Codable, CaseIterable, Sendable {
  case complete
  case partial
  case plannedRest
  case deferred
  case recovery
  case upcoming
}

struct WeeklyDaySummary: Equatable, Identifiable, Sendable {
  let date: Date
  let state: WeeklyDayState

  var id: Date { date }
}

struct SessionSpatialProgress: Equatable, Sendable {
  let sessionNumber: Int
  let sessionCount: Int
  let stepNumber: Int
  let stepCount: Int
  let itemNumber: Int
  let itemCount: Int
  let completedItemsToday: Int
  let plannedItemsToday: Int

  var dayFraction: Double {
    guard plannedItemsToday > 0 else { return 0 }
    return min(max(Double(completedItemsToday) / Double(plannedItemsToday), 0), 1)
  }

  var sessionFraction: Double {
    guard itemCount > 0 else { return 0 }
    let completedBeforeCurrent = max(itemNumber - 1, 0)
    let currentStepFraction = Double(stepNumber) / Double(max(stepCount, 1))
    return min(
      max((Double(completedBeforeCurrent) + currentStepFraction) / Double(itemCount), 0),
      1
    )
  }
}

struct TodayPlanningSnapshot: Equatable, Sendable {
  let week: [WeeklyDaySummary]
  let resumableSessionID: UUID?
  let resumableSessionStatus: SessionStatus?
  let spatialProgress: SessionSpatialProgress?
  let completedSessionsToday: Int
  let todayOverride: StudyDayOverrideKind?
  let completedItemsToday: Int
  let plannedItemsToday: Int

  var showsCompletionEncouragement: Bool {
    completedSessionsToday > 0
  }

  var dayFraction: Double {
    guard plannedItemsToday > 0 else { return 0 }
    return min(max(Double(completedItemsToday) / Double(plannedItemsToday), 0), 1)
  }

  static func make(
    now: Date,
    calendar inputCalendar: Calendar,
    sessions: [SessionRecord],
    currentSession: SessionRecord?,
    overrides: [StudyDayOverride]
  ) -> TodayPlanningSnapshot {
    var calendar = inputCalendar
    calendar.firstWeekday = 2
    let today = calendar.startOfDay(for: now)
    let mergedSessions = merging(currentSession: currentSession, into: sessions)
    let overridesByKey = overrides.reduce(into: [String: StudyDayOverrideKind]()) {
      $0[$1.dateKey] = $1.kind
    }
    let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
    let week = (0..<7).compactMap { offset -> WeeklyDaySummary? in
      guard let date = calendar.date(byAdding: .day, value: offset, to: weekStart) else {
        return nil
      }
      let records = mergedSessions.filter {
        calendar.isDate(activityDate(for: $0), inSameDayAs: date)
      }
      let state = weeklyState(
        for: date,
        today: today,
        records: records,
        override: overridesByKey[dateKey(for: date, calendar: calendar)]
      )
      return WeeklyDaySummary(date: date, state: state)
    }

    let todaysSessions =
      mergedSessions
      .filter { calendar.isDate(activityDate(for: $0), inSameDayAs: today) }
      .sorted { $0.startedAt < $1.startedAt }
    let completedSessions = todaysSessions.filter { $0.status == .completed }.count
    let completedItems = todaysSessions.reduce(0) { result, session in
      result + completedItemCount(for: session)
    }
    let plannedItems = todaysSessions.reduce(0) { $0 + $1.plannedItemIDs.count }
    let resumable = currentSession.flatMap {
      $0.status == .active || $0.status == .paused ? $0 : nil
    }
    let position = resumable.map { record in
      let sessionIndex =
        todaysSessions.firstIndex(where: { $0.id == record.id })
        .map { $0 + 1 } ?? max(todaysSessions.count, 1)
      return SessionSpatialProgress(
        sessionNumber: sessionIndex,
        sessionCount: max(todaysSessions.count, sessionIndex),
        stepNumber: record.currentStep.phase07Ordinal,
        stepCount: SessionStep.phase07Order.count,
        itemNumber: min(record.currentItemIndex + 1, max(record.plannedItemIDs.count, 1)),
        itemCount: record.plannedItemIDs.count,
        completedItemsToday: completedItems,
        plannedItemsToday: plannedItems
      )
    }

    return TodayPlanningSnapshot(
      week: week,
      resumableSessionID: resumable?.id,
      resumableSessionStatus: resumable?.status,
      spatialProgress: position,
      completedSessionsToday: completedSessions,
      todayOverride: overridesByKey[dateKey(for: today, calendar: calendar)],
      completedItemsToday: completedItems,
      plannedItemsToday: plannedItems
    )
  }

  static func dateKey(for date: Date, calendar: Calendar) -> String {
    let components = calendar.dateComponents([.year, .month, .day], from: date)
    return String(
      format: "%04d-%02d-%02d",
      components.year ?? 0,
      components.month ?? 0,
      components.day ?? 0
    )
  }

  private static func merging(
    currentSession: SessionRecord?,
    into sessions: [SessionRecord]
  ) -> [SessionRecord] {
    guard let currentSession else { return sessions }
    var result = sessions.filter { $0.id != currentSession.id }
    result.append(currentSession)
    return result
  }

  private static func activityDate(for session: SessionRecord) -> Date {
    switch session.status {
    case .completed, .abandoned:
      return session.completedAt ?? session.updatedAt
    case .active, .paused:
      return session.updatedAt
    }
  }

  private static func weeklyState(
    for date: Date,
    today: Date,
    records: [SessionRecord],
    override: StudyDayOverrideKind?
  ) -> WeeklyDayState {
    if records.contains(where: { $0.status == .completed }) {
      return .complete
    }
    if records.contains(where: { $0.status == .active || $0.status == .paused }) {
      return .partial
    }
    if records.contains(where: { $0.status == .abandoned }) || override == .deferred {
      return .deferred
    }
    if override == .plannedRest {
      return .plannedRest
    }
    if date > today {
      return .upcoming
    }
    if date == today {
      return .upcoming
    }
    return .recovery
  }

  private static func completedItemCount(for session: SessionRecord) -> Int {
    let itemCount = session.plannedItemIDs.count
    if session.status == .completed || session.currentStep == .close {
      return itemCount
    }
    let completedBeforeCurrent = min(max(session.currentItemIndex, 0), itemCount)
    if session.currentStep == .scheduling {
      return min(completedBeforeCurrent + 1, itemCount)
    }
    return completedBeforeCurrent
  }
}
