import Foundation
import XCTest

@testable import AdaptiveLearning

final class AdaptiveSchedulerTests: XCTestCase {
  func testAccuracySelectsExplainableFirstReviewRungs() throws {
    let expectations: [(SessionSelfAssessment, Int, SchedulerGrade)] = [
      (.incorrect, 1, .again),
      (.partial, 3, .developing),
      (.correct, 7, .recalled),
    ]

    for (assessment, expectedDays, expectedGrade) in expectations {
      let decision = try schedule(assessment: assessment)
      XCTAssertEqual(decision.intervalDays, expectedDays)
      XCTAssertEqual(decision.grade, expectedGrade)
      XCTAssertTrue(decision.reasons.contains(.firstReview))
    }
  }

  func testConfidenceChangesTheDecisionAndFlagsConfidentError() throws {
    let baseline = try schedule(assessment: .correct, confidence: 60)
    let confident = try schedule(assessment: .correct, confidence: 90)
    let confidentError = try schedule(assessment: .incorrect, confidence: 90)

    XCTAssertEqual(baseline.intervalDays, 7)
    XCTAssertEqual(confident.intervalDays, 14)
    XCTAssertTrue(confident.reasons.contains(.confidentRecall))
    XCTAssertEqual(confidentError.intervalDays, 1)
    XCTAssertTrue(confidentError.reasons.contains(.confidentError))
  }

  func testHintsAndLatencyShortenIntervalsWhileFastRecallCanLengthenThem() throws {
    let hinted = try schedule(assessment: .partial, hintCount: 1)
    let slow = try schedule(assessment: .correct, latencyMilliseconds: 150_000)
    let fast = try schedule(assessment: .correct, latencyMilliseconds: 20_000)

    XCTAssertEqual(hinted.intervalDays, 1)
    XCTAssertTrue(hinted.reasons.contains(.hintsUsed))
    XCTAssertEqual(slow.intervalDays, 3)
    XCTAssertTrue(slow.reasons.contains(.slowRecall))
    XCTAssertEqual(fast.intervalDays, 14)
    XCTAssertTrue(fast.reasons.contains(.fastRecall))
  }

  func testRepeatedLapsesAndImportanceAffectTheLadderDeterministically() throws {
    let stable = try schedule(
      assessment: .correct,
      previousIntervalDays: 14,
      previousLapseCount: 0
    )
    let lapsed = try schedule(
      assessment: .correct,
      previousIntervalDays: 14,
      previousLapseCount: 4
    )
    let important = try schedule(assessment: .correct, importance: 0.9)
    let lowImportance = try schedule(assessment: .correct, importance: 0.1)

    XCTAssertEqual(stable.intervalDays, 30)
    XCTAssertEqual(lapsed.intervalDays, 7)
    XCTAssertTrue(lapsed.reasons.contains(.repeatedLapses))
    XCTAssertEqual(important.intervalDays, 3)
    XCTAssertTrue(important.reasons.contains(.highImportance))
    XCTAssertEqual(lowImportance.intervalDays, 14)
    XCTAssertTrue(lowImportance.reasons.contains(.lowImportance))
  }

  func testMaximumImportedLapseCountCannotOverflowScheduling() throws {
    let result = try AdaptiveScheduler().decision(
      item: makeItem(),
      event: makeEvent(
        assessment: .incorrect,
        confidence: 90,
        latencyMilliseconds: 5_000
      ),
      previousIntervalDays: 1,
      previousLapseCount: ReviewState.maximumLapseCount,
      at: Date(timeIntervalSince1970: 10_000),
      calendar: utcCalendar()
    )

    XCTAssertEqual(result.resultingLapseCount, ReviewState.maximumLapseCount)
  }

  func testIncorrectAssessmentAddsExactlyOneLapse() throws {
    let incorrect = try schedule(assessment: .incorrect, previousLapseCount: 3)
    let correct = try schedule(assessment: .correct, previousLapseCount: 3)

    XCTAssertEqual(incorrect.resultingLapseCount, 4)
    XCTAssertEqual(correct.resultingLapseCount, 3)
  }

  func testCalendarDayArithmeticCrossesDaylightSavingWithoutHourDrift() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
    let now = try XCTUnwrap(
      calendar.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 12))
    )
    let decision = try schedule(
      assessment: .partial,
      now: now,
      calendar: calendar
    )
    let components = calendar.dateComponents([.year, .month, .day, .hour], from: decision.dueAt)

    XCTAssertEqual(decision.intervalDays, 3)
    XCTAssertEqual(components.year, 2026)
    XCTAssertEqual(components.month, 3)
    XCTAssertEqual(components.day, 10)
    XCTAssertEqual(components.hour, 0)
    XCTAssertEqual(decision.dueAt.timeIntervalSince(calendar.startOfDay(for: now)), 71 * 60 * 60)
  }

  func testSkipReturnsTomorrowWithoutAddingALapse() throws {
    var event = makeEvent(assessment: nil)
    event.skippedAt = testDate
    let decision = try AdaptiveScheduler().decision(
      item: makeItem(),
      event: event,
      previousIntervalDays: 14,
      previousLapseCount: 2,
      at: testDate,
      calendar: utcCalendar()
    )

    XCTAssertEqual(decision.grade, .skipped)
    XCTAssertEqual(decision.intervalDays, 1)
    XCTAssertEqual(decision.resultingLapseCount, 2)
    XCTAssertEqual(decision.reasons, [.skipped])
  }

  private func schedule(
    assessment: SessionSelfAssessment,
    confidence: Int = 60,
    hintCount: Int = 0,
    latencyMilliseconds: Int = 60_000,
    importance: Double = 0.5,
    previousIntervalDays: Int? = nil,
    previousLapseCount: Int = 0,
    now: Date? = nil,
    calendar: Calendar? = nil
  ) throws -> AdaptiveSchedulingDecision {
    try AdaptiveScheduler().decision(
      item: makeItem(importance: importance),
      event: makeEvent(
        assessment: assessment,
        confidence: confidence,
        hintCount: hintCount,
        latencyMilliseconds: latencyMilliseconds
      ),
      previousIntervalDays: previousIntervalDays,
      previousLapseCount: previousLapseCount,
      at: now ?? testDate,
      calendar: calendar ?? utcCalendar()
    )
  }

  private func makeItem(importance: Double = 0.5) -> MemoryItem {
    MemoryItem(
      unitID: UUID(uuidString: "90000000-0000-0000-0000-000000000001")!,
      prompt: "Prompt",
      answer: "Answer",
      importance: importance,
      updatedAt: testDate
    )
  }

  private func makeEvent(
    assessment: SessionSelfAssessment?,
    confidence: Int = 60,
    hintCount: Int = 0,
    latencyMilliseconds: Int = 60_000
  ) -> PracticeEvent {
    PracticeEvent(
      sessionID: UUID(uuidString: "90000000-0000-0000-0000-000000000002")!,
      memoryItemID: UUID(uuidString: "90000000-0000-0000-0000-000000000003")!,
      occurredAt: testDate,
      confidenceBeforeFeedback: confidence,
      behavior: PracticeBehaviorMetadata(
        inputMode: .keyboard,
        responseLatencyMilliseconds: latencyMilliseconds,
        hintCount: hintCount,
        wasAnswerRevealed: assessment != nil
      ),
      selfAssessment: assessment
    )
  }

  private var testDate: Date {
    Date(timeIntervalSince1970: 1_800_000_000)
  }

  private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
  }
}
