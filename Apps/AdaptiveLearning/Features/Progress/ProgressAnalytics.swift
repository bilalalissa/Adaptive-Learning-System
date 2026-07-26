import Foundation

struct ProgressItemContext: Equatable, Sendable {
  let item: MemoryItem
  let packID: String
  let packRevision: Int
  let packTitle: String
  let unitTitle: String
  let reviewState: ReviewState?
  let events: [PracticeEvent]
}

struct DelayedRecallMetric: Equatable, Identifiable, Sendable {
  var id: Int { minimumDays }

  let minimumDays: Int
  let attemptCount: Int
  let averageScore: Double?
}

struct ScheduledReviewMetric: Equatable, Identifiable, Sendable {
  var id: Int { maximumDays }

  let maximumDays: Int
  let itemCount: Int
}

struct ProgressAttemptDetail: Equatable, Identifiable, Sendable {
  let id: UUID
  let completedAt: Date
  let score: Double
  let confidence: Int?
  let hintCount: Int
  let latencyMilliseconds: Int
  let latencyRatioToPriorTypical: Double?
  let includedTransfer: Bool
}

enum WeakConceptReason: String, Equatable, Sendable {
  case recentRecall
  case repeatedLapses
}

struct ConceptProgress: Equatable, Identifiable, Sendable {
  var id: UUID { itemID }

  let itemID: UUID
  let prompt: String
  let packTitle: String
  let unitTitle: String
  let attemptCount: Int
  let averageScore: Double
  let latestScore: Double
  let independentRecallRate: Double
  let hintUseRate: Double
  let confidenceCalibration: Double?
  let highConfidenceErrorCount: Int
  let latestLatencyRatioToPriorTypical: Double?
  let transferAttemptCount: Int
  let weakReasons: [WeakConceptReason]
  let attempts: [ProgressAttemptDetail]

  var isWeak: Bool { !weakReasons.isEmpty }
  var hasHighConfidenceError: Bool { highConfidenceErrorCount > 0 }
}

struct SessionProgressSummary: Equatable, Identifiable, Sendable {
  var id: UUID { sessionID }

  let sessionID: UUID
  let packTitle: String?
  let status: SessionStatus
  let depth: TodaySessionDepth?
  let startedAt: Date
  let endedAt: Date?
  let plannedItemCount: Int
  let completedItemCount: Int
  let currentStep: SessionStep
}

struct ProgressAnalyticsSnapshot: Equatable, Sendable {
  let eligibleAttemptCount: Int
  let practicedConceptCount: Int
  let dueReviewCount: Int
  let scheduledReviews: [ScheduledReviewMetric]
  let laterReviewCount: Int
  let delayedRecall: [DelayedRecallMetric]
  let independentRecallCount: Int
  let independentRecallRate: Double?
  let confidenceSampleCount: Int
  let confidenceCalibration: Double?
  let highConfidenceErrorCount: Int
  let hintedAttemptCount: Int
  let totalHintCount: Int
  let hintUseRate: Double?
  let latencyComparisonCount: Int
  let typicalLatencyRatio: Double?
  let transferAttemptCount: Int
  let transferAverageScore: Double?
  let completedSessionCount: Int
  let abandonedSessionCount: Int
  let activeSessionCount: Int
  let pausedSessionCount: Int
  let sessionContinuityRate: Double?
  let concepts: [ConceptProgress]
  let sessions: [SessionProgressSummary]

  var scheduledReviewItemCount: Int {
    dueReviewCount + (scheduledReviews.last?.itemCount ?? 0) + laterReviewCount
  }

  static let empty = ProgressAnalyticsSnapshot(
    eligibleAttemptCount: 0,
    practicedConceptCount: 0,
    dueReviewCount: 0,
    scheduledReviews: [1, 7, 30].map {
      ScheduledReviewMetric(maximumDays: $0, itemCount: 0)
    },
    laterReviewCount: 0,
    delayedRecall: [1, 7, 30].map {
      DelayedRecallMetric(minimumDays: $0, attemptCount: 0, averageScore: nil)
    },
    independentRecallCount: 0,
    independentRecallRate: nil,
    confidenceSampleCount: 0,
    confidenceCalibration: nil,
    highConfidenceErrorCount: 0,
    hintedAttemptCount: 0,
    totalHintCount: 0,
    hintUseRate: nil,
    latencyComparisonCount: 0,
    typicalLatencyRatio: nil,
    transferAttemptCount: 0,
    transferAverageScore: nil,
    completedSessionCount: 0,
    abandonedSessionCount: 0,
    activeSessionCount: 0,
    pausedSessionCount: 0,
    sessionContinuityRate: nil,
    concepts: [],
    sessions: []
  )
}

struct ProgressAnalytics: Sendable {
  static let successfulRecallScore = 0.75
  static let highConfidenceThreshold = 75
  static let clearlyWrongScore = 0.5

  func makeSnapshot(
    items: [ProgressItemContext],
    sessions: [SessionRecord],
    calendar: Calendar,
    now: Date = Date()
  ) -> ProgressAnalyticsSnapshot {
    let concepts = items.compactMap { conceptProgress(for: $0) }
      .sorted { left, right in
        if left.isWeak != right.isWeak { return left.isWeak }
        if left.highConfidenceErrorCount != right.highConfidenceErrorCount {
          return left.highConfidenceErrorCount > right.highConfidenceErrorCount
        }
        return left.prompt.localizedStandardCompare(right.prompt) == .orderedAscending
      }
    let attempts = concepts.flatMap(\.attempts)

    let independentCount = attempts.filter {
      $0.hintCount == 0 && $0.score >= Self.successfulRecallScore
    }.count
    let confidenceAttempts = attempts.filter { $0.confidence != nil }
    let confidenceCalibration = average(
      confidenceAttempts.map { attempt in
        let confidence = Double(attempt.confidence ?? 0) / 100
        return 1 - abs(confidence - attempt.score)
      })
    let highConfidenceErrors = attempts.filter {
      ($0.confidence ?? -1) >= Self.highConfidenceThreshold && $0.score < Self.clearlyWrongScore
    }.count
    let hintedAttempts = attempts.filter { $0.hintCount > 0 }
    let latencyRatios = concepts.compactMap(\.latestLatencyRatioToPriorTypical)
    let transferAttempts = attempts.filter(\.includedTransfer)

    let sessionSummaries = makeSessionSummaries(
      sessions: sessions,
      items: items,
      eligibleEvents: Set(attempts.map(\.id))
    )
    let completedSessions = sessionSummaries.filter { $0.status == .completed }.count
    let abandonedSessions = sessionSummaries.filter { $0.status == .abandoned }.count
    let terminalSessions = completedSessions + abandonedSessions
    let scheduledQueue = scheduledReviewQueue(items: items, calendar: calendar, now: now)

    return ProgressAnalyticsSnapshot(
      eligibleAttemptCount: attempts.count,
      practicedConceptCount: concepts.count,
      dueReviewCount: scheduledQueue.dueCount,
      scheduledReviews: scheduledQueue.windows,
      laterReviewCount: scheduledQueue.laterCount,
      delayedRecall: [1, 7, 30].map { threshold in
        delayedRecallMetric(
          minimumDays: threshold,
          concepts: concepts,
          calendar: calendar
        )
      },
      independentRecallCount: independentCount,
      independentRecallRate: rate(independentCount, attempts.count),
      confidenceSampleCount: confidenceAttempts.count,
      confidenceCalibration: confidenceCalibration,
      highConfidenceErrorCount: highConfidenceErrors,
      hintedAttemptCount: hintedAttempts.count,
      totalHintCount: hintedAttempts.reduce(0) { total, attempt in
        total > Int.max - attempt.hintCount ? Int.max : total + attempt.hintCount
      },
      hintUseRate: rate(hintedAttempts.count, attempts.count),
      latencyComparisonCount: latencyRatios.count,
      typicalLatencyRatio: median(latencyRatios),
      transferAttemptCount: transferAttempts.count,
      transferAverageScore: average(transferAttempts.map(\.score)),
      completedSessionCount: completedSessions,
      abandonedSessionCount: abandonedSessions,
      activeSessionCount: sessionSummaries.filter { $0.status == .active }.count,
      pausedSessionCount: sessionSummaries.filter { $0.status == .paused }.count,
      sessionContinuityRate: rate(completedSessions, terminalSessions),
      concepts: concepts,
      sessions: sessionSummaries
    )
  }

  private func scheduledReviewQueue(
    items: [ProgressItemContext],
    calendar: Calendar,
    now: Date
  ) -> (dueCount: Int, windows: [ScheduledReviewMetric], laterCount: Int) {
    let today = calendar.startOfDay(for: now)
    let dayOffsets = items.compactMap { context -> Int? in
      guard let dueAt = context.reviewState?.dueAt else { return nil }
      return calendar.dateComponents(
        [.day],
        from: today,
        to: calendar.startOfDay(for: dueAt)
      ).day
    }
    let futureOffsets = dayOffsets.filter { $0 > 0 }
    return (
      dueCount: dayOffsets.filter { $0 <= 0 }.count,
      windows: [1, 7, 30].map { maximumDays in
        ScheduledReviewMetric(
          maximumDays: maximumDays,
          itemCount: futureOffsets.filter { $0 <= maximumDays }.count
        )
      },
      laterCount: futureOffsets.filter { $0 > 30 }.count
    )
  }

  private func conceptProgress(for context: ProgressItemContext) -> ConceptProgress? {
    let eligibleEvents = context.events
      .filter(isEligible)
      .sorted { completionDate($0) < completionDate($1) }
    guard !eligibleEvents.isEmpty else { return nil }

    var attemptDetails: [ProgressAttemptDetail] = []
    var priorLatencies = RunningMedian()
    for event in eligibleEvents {
      let priorTypical = priorLatencies.value
      let latencyRatio = priorTypical.flatMap { typical in
        typical > 0 ? Double(event.behavior.responseLatencyMilliseconds) / typical : nil
      }
      attemptDetails.append(
        ProgressAttemptDetail(
          id: event.id,
          completedAt: completionDate(event),
          score: min(max(event.score ?? 0, 0), 1),
          confidence: event.confidenceBeforeFeedback,
          hintCount: event.behavior.hintCount,
          latencyMilliseconds: event.behavior.responseLatencyMilliseconds,
          latencyRatioToPriorTypical: latencyRatio,
          includedTransfer: nonempty(event.transferText) != nil
        )
      )
      priorLatencies.insert(Double(event.behavior.responseLatencyMilliseconds))
    }

    let recent = Array(attemptDetails.suffix(3))
    let recentAverage = average(recent.map(\.score)) ?? 0
    var weakReasons: [WeakConceptReason] = []
    if recentAverage < Self.successfulRecallScore { weakReasons.append(.recentRecall) }
    if (context.reviewState?.lapseCount ?? 0) >= 2 { weakReasons.append(.repeatedLapses) }
    let confidenceAttempts = attemptDetails.filter { $0.confidence != nil }
    let calibration = average(
      confidenceAttempts.map { attempt in
        1 - abs(Double(attempt.confidence ?? 0) / 100 - attempt.score)
      })
    let highConfidenceErrors = attemptDetails.filter {
      ($0.confidence ?? -1) >= Self.highConfidenceThreshold && $0.score < Self.clearlyWrongScore
    }.count
    let independentCount = attemptDetails.filter {
      $0.hintCount == 0 && $0.score >= Self.successfulRecallScore
    }.count

    return ConceptProgress(
      itemID: context.item.id,
      prompt: context.item.prompt,
      packTitle: context.packTitle,
      unitTitle: context.unitTitle,
      attemptCount: attemptDetails.count,
      averageScore: average(attemptDetails.map(\.score)) ?? 0,
      latestScore: attemptDetails.last?.score ?? 0,
      independentRecallRate: rate(independentCount, attemptDetails.count) ?? 0,
      hintUseRate: rate(attemptDetails.filter { $0.hintCount > 0 }.count, attemptDetails.count)
        ?? 0,
      confidenceCalibration: calibration,
      highConfidenceErrorCount: highConfidenceErrors,
      latestLatencyRatioToPriorTypical: attemptDetails.last?.latencyRatioToPriorTypical,
      transferAttemptCount: attemptDetails.filter(\.includedTransfer).count,
      weakReasons: weakReasons,
      attempts: attemptDetails.sorted { $0.completedAt > $1.completedAt }
    )
  }

  private func delayedRecallMetric(
    minimumDays: Int,
    concepts: [ConceptProgress],
    calendar: Calendar
  ) -> DelayedRecallMetric {
    var eligibleScores: [Double] = []
    for concept in concepts {
      let ordered = concept.attempts.sorted { $0.completedAt < $1.completedAt }
      for index in ordered.indices.dropFirst() {
        let previous = ordered[index - 1]
        let current = ordered[index]
        let previousDay = calendar.startOfDay(for: previous.completedAt)
        let currentDay = calendar.startOfDay(for: current.completedAt)
        let days = calendar.dateComponents([.day], from: previousDay, to: currentDay).day ?? 0
        if days >= minimumDays { eligibleScores.append(current.score) }
      }
    }
    return DelayedRecallMetric(
      minimumDays: minimumDays,
      attemptCount: eligibleScores.count,
      averageScore: average(eligibleScores)
    )
  }

  private func makeSessionSummaries(
    sessions: [SessionRecord],
    items: [ProgressItemContext],
    eligibleEvents: Set<UUID>
  ) -> [SessionProgressSummary] {
    let packTitles = items.reduce(into: [String: String]()) { result, item in
      let key = LearningPackRevisionID(
        packID: item.packID,
        revision: item.packRevision
      ).persistenceKey
      result[key] = item.packTitle
    }
    let eventsBySession = Dictionary(
      grouping: items.flatMap(\.events).filter { eligibleEvents.contains($0.id) },
      by: \.sessionID
    )
    return sessions.map { session in
      let packKey = session.packID.flatMap { packID in
        session.packRevision.map {
          LearningPackRevisionID(packID: packID, revision: $0).persistenceKey
        }
      }
      return SessionProgressSummary(
        sessionID: session.id,
        packTitle: packKey.flatMap { packTitles[$0] },
        status: session.status,
        depth: session.sessionDepth,
        startedAt: session.startedAt,
        endedAt: session.completedAt,
        plannedItemCount: session.plannedItemIDs.count,
        completedItemCount: eventsBySession[session.id]?.count ?? 0,
        currentStep: session.currentStep
      )
    }
    .sorted { $0.startedAt > $1.startedAt }
  }

  private func isEligible(_ event: PracticeEvent) -> Bool {
    event.learningCompletedAt != nil && event.skippedAt == nil && event.score != nil
  }

  private func completionDate(_ event: PracticeEvent) -> Date {
    event.learningCompletedAt ?? event.occurredAt
  }

  private func nonempty(_ text: String?) -> String? {
    guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty
    else { return nil }
    return trimmed
  }

  private func rate(_ numerator: Int, _ denominator: Int) -> Double? {
    denominator > 0 ? Double(numerator) / Double(denominator) : nil
  }

  private func average(_ values: [Double]) -> Double? {
    values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
  }

  private func median(_ values: [Double]) -> Double? {
    guard !values.isEmpty else { return nil }
    let sorted = values.sorted()
    let middle = sorted.count / 2
    if sorted.count.isMultiple(of: 2) {
      return (sorted[middle - 1] + sorted[middle]) / 2
    }
    return sorted[middle]
  }
}

private struct RunningMedian {
  private var lower = BinaryHeap<Double>(areSorted: >)
  private var upper = BinaryHeap<Double>(areSorted: <)

  var value: Double? {
    guard let lowerRoot = lower.root else { return nil }
    if lower.count == upper.count, let upperRoot = upper.root {
      return (lowerRoot + upperRoot) / 2
    }
    return lowerRoot
  }

  mutating func insert(_ value: Double) {
    if let lowerRoot = lower.root, value > lowerRoot {
      upper.insert(value)
    } else {
      lower.insert(value)
    }

    if lower.count > upper.count + 1, let moved = lower.removeRoot() {
      upper.insert(moved)
    } else if upper.count > lower.count, let moved = upper.removeRoot() {
      lower.insert(moved)
    }
  }
}

private struct BinaryHeap<Element> {
  private var elements: [Element] = []
  private let areSorted: (Element, Element) -> Bool

  init(areSorted: @escaping (Element, Element) -> Bool) {
    self.areSorted = areSorted
  }

  var count: Int { elements.count }
  var root: Element? { elements.first }

  mutating func insert(_ element: Element) {
    elements.append(element)
    var index = elements.count - 1
    while index > 0 {
      let parent = (index - 1) / 2
      guard areSorted(elements[index], elements[parent]) else { break }
      elements.swapAt(index, parent)
      index = parent
    }
  }

  mutating func removeRoot() -> Element? {
    guard !elements.isEmpty else { return nil }
    if elements.count == 1 { return elements.removeLast() }

    let result = elements[0]
    elements[0] = elements.removeLast()
    var index = 0
    while true {
      let left = index * 2 + 1
      let right = left + 1
      var candidate = index
      if left < elements.count, areSorted(elements[left], elements[candidate]) {
        candidate = left
      }
      if right < elements.count, areSorted(elements[right], elements[candidate]) {
        candidate = right
      }
      guard candidate != index else { break }
      elements.swapAt(index, candidate)
      index = candidate
    }
    return result
  }
}
