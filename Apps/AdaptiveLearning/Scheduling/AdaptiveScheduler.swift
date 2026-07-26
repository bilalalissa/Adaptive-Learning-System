import Foundation

enum SchedulerGrade: String, Codable, CaseIterable, Sendable {
  case again
  case developing
  case recalled
  case skipped
}

enum SchedulingReasonCode: String, Codable, CaseIterable, Sendable {
  case firstReview
  case priorHistory
  case incorrect
  case partial
  case correct
  case confidentRecall
  case confidentError
  case lowConfidence
  case hintsUsed
  case fastRecall
  case slowRecall
  case repeatedLapses
  case highImportance
  case lowImportance
  case skipped
}

struct AdaptiveSchedulingDecision: Equatable, Sendable {
  static let version = "adaptive-v1"

  let grade: SchedulerGrade
  let intervalDays: Int
  let dueAt: Date
  let resultingLapseCount: Int
  let reasons: [SchedulingReasonCode]
}

enum AdaptiveSchedulerError: Error, Equatable, Sendable {
  case missingAssessment
  case invalidCalendar
}

struct AdaptiveScheduler: Sendable {
  static let intervalLadder = [1, 3, 7, 14, 30]

  func decision(
    item: MemoryItem,
    event: PracticeEvent,
    previousIntervalDays: Int?,
    previousLapseCount: Int,
    at date: Date,
    calendar inputCalendar: Calendar
  ) throws -> AdaptiveSchedulingDecision {
    let calendar = inputCalendar
    let dayStart = calendar.startOfDay(for: date)

    if event.skippedAt != nil {
      guard let dueAt = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
        throw AdaptiveSchedulerError.invalidCalendar
      }
      return AdaptiveSchedulingDecision(
        grade: .skipped,
        intervalDays: 1,
        dueAt: dueAt,
        resultingLapseCount: max(previousLapseCount, 0),
        reasons: [.skipped]
      )
    }

    guard let assessment = event.selfAssessment else {
      throw AdaptiveSchedulerError.missingAssessment
    }

    let previousIndex = previousIntervalDays.map(nearestLadderIndex)
    var reasons: [SchedulingReasonCode] = [
      previousIntervalDays == nil ? .firstReview : .priorHistory
    ]
    let grade: SchedulerGrade
    var intervalIndex: Int

    switch assessment {
    case .incorrect:
      grade = .again
      intervalIndex = 0
      reasons.append(.incorrect)
    case .partial:
      grade = .developing
      intervalIndex = previousIndex.map { max($0 - 1, 1) } ?? 1
      reasons.append(.partial)
    case .correct:
      grade = .recalled
      intervalIndex = previousIndex.map { min($0 + 1, Self.intervalLadder.count - 1) } ?? 2
      reasons.append(.correct)
    }

    if let confidence = event.confidenceBeforeFeedback {
      if assessment == .incorrect, confidence >= 75 {
        reasons.append(.confidentError)
      } else if assessment == .correct, confidence >= 80 {
        intervalIndex += 1
        reasons.append(.confidentRecall)
      } else if confidence <= 25 {
        intervalIndex -= 1
        reasons.append(.lowConfidence)
      }
    }

    if event.behavior.hintCount > 0 {
      intervalIndex -= min(event.behavior.hintCount, 2)
      reasons.append(.hintsUsed)
    }

    if assessment == .correct, event.behavior.responseLatencyMilliseconds <= 30_000 {
      intervalIndex += 1
      reasons.append(.fastRecall)
    } else if event.behavior.responseLatencyMilliseconds >= 120_000 {
      intervalIndex -= 1
      reasons.append(.slowRecall)
    }

    let boundedPreviousLapseCount = min(
      max(previousLapseCount, 0),
      ReviewState.maximumLapseCount
    )
    let currentLapseCount = min(
      boundedPreviousLapseCount + (assessment == .incorrect ? 1 : 0),
      ReviewState.maximumLapseCount
    )
    if currentLapseCount >= 2 {
      intervalIndex -= currentLapseCount >= 4 ? 2 : 1
      reasons.append(.repeatedLapses)
    }

    if item.importance >= 0.8 {
      intervalIndex -= 1
      reasons.append(.highImportance)
    } else if item.importance <= 0.2, assessment == .correct {
      intervalIndex += 1
      reasons.append(.lowImportance)
    }

    intervalIndex = min(max(intervalIndex, 0), Self.intervalLadder.count - 1)
    let intervalDays = Self.intervalLadder[intervalIndex]
    guard let dueAt = calendar.date(byAdding: .day, value: intervalDays, to: dayStart) else {
      throw AdaptiveSchedulerError.invalidCalendar
    }

    return AdaptiveSchedulingDecision(
      grade: grade,
      intervalDays: intervalDays,
      dueAt: dueAt,
      resultingLapseCount: currentLapseCount,
      reasons: reasons
    )
  }

  private func nearestLadderIndex(to interval: Int) -> Int {
    Self.intervalLadder.enumerated().min { left, right in
      let leftDistance = abs(left.element - interval)
      let rightDistance = abs(right.element - interval)
      if leftDistance == rightDistance {
        return left.offset < right.offset
      }
      return leftDistance < rightDistance
    }?.offset ?? 0
  }
}
