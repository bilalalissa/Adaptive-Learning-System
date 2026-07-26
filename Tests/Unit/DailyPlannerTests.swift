import Foundation
import XCTest

@testable import AdaptiveLearning

final class DailyPlannerTests: XCTestCase {
  func testPriorityOrderAndReasonsAreDeterministic() throws {
    let calendar = utcCalendar()
    let today = calendar.startOfDay(for: testDate)
    let candidates = [
      candidate(index: 4),
      candidate(index: 2, dueAt: today, interval: 3),
      candidate(index: 1, dueAt: day(-2), interval: 3, lapses: 2, score: 0.4),
      candidate(index: 3, dueAt: today, interval: 14, transferText: "Apply it"),
    ]

    let plan = makePlan(candidates: candidates)

    XCTAssertEqual(plan.items.map(\.priority), [.fragile, .due, .transfer, .new])
    XCTAssertEqual(plan.items[0].reasons, [.overdue, .fragileLapses, .fragilePerformance])
    XCTAssertEqual(plan.items[1].reasons, [.dueToday])
    XCTAssertEqual(plan.items[2].reasons, [.dueToday, .transferPractice])
    XCTAssertEqual(plan.items[3].reasons, [.newItem])
    XCTAssertEqual(plan.plannedMinutes, 18)
  }

  func testEnergyTimeAndItemCapsAreHardLimits() {
    let candidates = [
      candidate(index: 1, dueAt: day(0), interval: 3),
      candidate(index: 2, dueAt: day(0), interval: 3),
      candidate(index: 3),
      candidate(index: 4),
    ]

    let low = makePlan(
      candidates: candidates,
      energy: .low,
      minutes: 20,
      newLimit: 1,
      reviewLimit: 1
    )

    XCTAssertLessThanOrEqual(low.plannedMinutes + low.usedMinutes, low.capacityMinutes)
    XCTAssertEqual(low.capacityMinutes, 10)
    XCTAssertEqual(low.reviewItemCount, 1)
    XCTAssertEqual(low.newItemCount, 1)
    XCTAssertEqual(low.omittedForLimits, 2)
  }

  func testRestAndDeferralPauseWithoutCreatingDebt() {
    let candidates = [candidate(index: 1, dueAt: day(-30), interval: 1)]

    for override in StudyDayOverrideKind.allCases {
      let plan = makePlan(candidates: candidates, override: override)
      XCTAssertTrue(plan.items.isEmpty)
      XCTAssertEqual(plan.dayOverride, override)
      XCTAssertEqual(plan.omittedForLimits, 0)
    }
  }

  func testOverdueRecoveryNeverInflatesConfiguredCapacity() {
    let overdue = (1...20).map { candidate(index: $0, dueAt: day(-$0), interval: 1) }
    let first = makePlan(candidates: overdue, energy: .high, minutes: 15)
    let recovered = makePlan(candidates: overdue, energy: .high, minutes: 15)

    XCTAssertEqual(first, recovered)
    XCTAssertEqual(first.capacityMinutes, 15)
    XCTAssertLessThanOrEqual(first.plannedMinutes, 15)
    XCTAssertGreaterThan(first.omittedForLimits, 0)
  }

  func testOpeningOrAbandoningSessionWithoutLearningDoesNotConsumeThePlan() {
    let untouched = candidate(index: 1)
    let session = SessionRecord(
      profileID: UUID(),
      plannedItemIDs: [untouched.item.id],
      currentStep: .attempt,
      status: .abandoned,
      startedAt: testDate,
      completedAt: testDate,
      updatedAt: testDate
    )

    let plan = makePlan(candidates: [untouched, candidate(index: 2)], sessions: [session])

    XCTAssertEqual(plan.items.map(\.itemID), [itemID(1), itemID(2)])
    XCTAssertEqual(plan.usedMinutes, 0)
  }

  func testOnlyPersistedLearningCompletionConsumesDailyCapacity() {
    let sessionID = UUID(uuidString: "99000000-0000-0000-0000-000000000099")!
    let completed = candidate(
      index: 1,
      dueAt: day(7),
      interval: 7,
      sessionID: sessionID,
      learningCompletedAt: testDate,
      schedulerPreviousIntervalDays: nil
    )
    let session = SessionRecord(
      id: sessionID,
      profileID: UUID(),
      plannedItemIDs: [completed.item.id],
      currentStep: .close,
      status: .completed,
      startedAt: day(-1),
      completedAt: testDate,
      updatedAt: testDate
    )

    let plan = makePlan(candidates: [completed, candidate(index: 2)], sessions: [session])

    XCTAssertEqual(plan.items.map(\.itemID), [itemID(2)])
    XCTAssertEqual(plan.usedMinutes, 6)
  }

  func testDateKeysAndDueClassificationUseTheSelectedTimezone() throws {
    var losAngeles = Calendar(identifier: .gregorian)
    losAngeles.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
    let now = try XCTUnwrap(
      losAngeles.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 23, minute: 30))
    )
    let dueTomorrow = try XCTUnwrap(
      losAngeles.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 12))
    )
    let plan = DailyPlanner().makePlan(
      now: now,
      calendar: losAngeles,
      candidates: [candidate(index: 1, dueAt: dueTomorrow, interval: 3)],
      sessions: [],
      energy: .steady,
      dailyStudyLimitMinutes: 30,
      newItemLimit: 3,
      reviewItemLimit: 10,
      dayOverride: nil
    )

    XCTAssertEqual(plan.dateKey, "2026-03-08")
    XCTAssertTrue(plan.items.isEmpty)
  }

  private func makePlan(
    candidates: [DailyPlanCandidate],
    sessions: [SessionRecord] = [],
    energy: StudyEnergyLevel = .high,
    minutes: Int = 30,
    newLimit: Int = 10,
    reviewLimit: Int = 10,
    override: StudyDayOverrideKind? = nil
  ) -> DailyPlanSnapshot {
    DailyPlanner().makePlan(
      now: testDate,
      calendar: utcCalendar(),
      candidates: candidates,
      sessions: sessions,
      energy: energy,
      dailyStudyLimitMinutes: minutes,
      newItemLimit: newLimit,
      reviewItemLimit: reviewLimit,
      dayOverride: override
    )
  }

  private func candidate(
    index: Int,
    dueAt: Date? = nil,
    interval: Int = 0,
    lapses: Int = 0,
    score: Double = 1,
    transferText: String? = nil,
    sessionID: UUID = UUID(),
    learningCompletedAt: Date? = nil,
    schedulerPreviousIntervalDays: Int? = nil
  ) -> DailyPlanCandidate {
    let event = dueAt.map { _ in
      PracticeEvent(
        sessionID: sessionID,
        memoryItemID: itemID(index),
        occurredAt: day(-1),
        score: score,
        behavior: PracticeBehaviorMetadata(
          inputMode: .keyboard,
          responseLatencyMilliseconds: 60_000,
          wasAnswerRevealed: true
        ),
        selfAssessment: score < 0.75 ? .partial : .correct,
        transferText: transferText,
        scheduledIntervalDays: interval,
        scheduledReviewAt: dueAt,
        learningCompletedAt: learningCompletedAt,
        schedulerPreviousIntervalDays: schedulerPreviousIntervalDays
      )
    }
    let review = dueAt.map {
      ReviewState(
        memoryItemID: itemID(index),
        dueAt: $0,
        intervalDays: interval,
        lapseCount: lapses,
        updatedAt: day(-1)
      )
    }
    return DailyPlanCandidate(
      item: MemoryItem(
        id: itemID(index),
        unitID: UUID(uuidString: "99000000-0000-0000-0000-000000000001")!,
        prompt: "Prompt \(index)",
        answer: "Answer \(index)",
        importance: 0.5,
        updatedAt: day(-1)
      ),
      packID: "planner-pack",
      packRevision: 1,
      packTitle: "Planner pack",
      reviewState: review,
      latestEvent: event
    )
  }

  private func itemID(_ index: Int) -> UUID {
    UUID(uuidString: String(format: "99000000-0000-0000-0000-%012d", index))!
  }

  private func day(_ offset: Int) -> Date {
    utcCalendar().date(byAdding: .day, value: offset, to: testDate)!
  }

  private var testDate: Date {
    var components = DateComponents()
    components.year = 2026
    components.month = 7
    components.day = 21
    components.hour = 12
    return utcCalendar().date(from: components)!
  }

  private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
  }
}
