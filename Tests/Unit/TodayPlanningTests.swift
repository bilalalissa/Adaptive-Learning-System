import Foundation
import XCTest

@testable import AdaptiveLearning

@MainActor
final class TodayPlanningTests: XCTestCase {
  func testWeeklyPathRepresentsAllSixNonPunitiveStates() throws {
    let calendar = utcCalendar()
    let now = try date(2026, 7, 25, calendar: calendar)
    let monday = try date(2026, 7, 20, calendar: calendar)
    let tuesday = try date(2026, 7, 21, calendar: calendar)
    let wednesday = try date(2026, 7, 22, calendar: calendar)
    let thursday = try date(2026, 7, 23, calendar: calendar)

    let complete = session(
      status: .completed,
      startedAt: monday,
      completedAt: monday,
      updatedAt: monday
    )
    let partial = session(status: .paused, startedAt: tuesday, updatedAt: tuesday)
    let overrides = [
      StudyDayOverride(
        dateKey: TodayPlanningSnapshot.dateKey(for: wednesday, calendar: calendar),
        kind: .plannedRest,
        updatedAt: wednesday
      ),
      StudyDayOverride(
        dateKey: TodayPlanningSnapshot.dateKey(for: thursday, calendar: calendar),
        kind: .deferred,
        updatedAt: thursday
      ),
    ]

    let snapshot = TodayPlanningSnapshot.make(
      now: now,
      calendar: calendar,
      sessions: [complete, partial],
      currentSession: partial,
      overrides: overrides
    )

    XCTAssertEqual(
      snapshot.week.map(\.state),
      [.complete, .partial, .plannedRest, .deferred, .recovery, .upcoming, .upcoming]
    )
    XCTAssertEqual(Set(snapshot.week.map(\.state)), Set(WeeklyDayState.allCases))
  }

  func testSpatialProgressCombinesDaySessionStepAndItemLocation() throws {
    let calendar = utcCalendar()
    let now = try date(2026, 7, 20, calendar: calendar).addingTimeInterval(12 * 60 * 60)
    let completed = session(
      itemCount: 2,
      status: .completed,
      currentItemIndex: 1,
      currentStep: .close,
      startedAt: now.addingTimeInterval(-600),
      completedAt: now.addingTimeInterval(-300),
      updatedAt: now.addingTimeInterval(-300)
    )
    let current = session(
      itemCount: 3,
      status: .paused,
      currentItemIndex: 1,
      currentStep: .confidence,
      startedAt: now.addingTimeInterval(-120),
      updatedAt: now
    )

    let snapshot = TodayPlanningSnapshot.make(
      now: now,
      calendar: calendar,
      sessions: [completed, current],
      currentSession: current,
      overrides: []
    )
    let progress = try XCTUnwrap(snapshot.spatialProgress)

    XCTAssertEqual(progress.sessionNumber, 2)
    XCTAssertEqual(progress.sessionCount, 2)
    XCTAssertEqual(progress.stepNumber, SessionStep.confidence.phase07Ordinal)
    XCTAssertEqual(progress.stepCount, SessionStep.phase07Order.count)
    XCTAssertEqual(progress.itemNumber, 2)
    XCTAssertEqual(progress.itemCount, 3)
    XCTAssertEqual(progress.completedItemsToday, 3)
    XCTAssertEqual(progress.plannedItemsToday, 5)
    XCTAssertEqual(progress.dayFraction, 0.6, accuracy: 0.001)
    XCTAssertEqual(snapshot.completedSessionsToday, 1)
    XCTAssertEqual(snapshot.completedItemsToday, 3)
    XCTAssertEqual(snapshot.plannedItemsToday, 5)
    XCTAssertEqual(snapshot.dayFraction, 0.6, accuracy: 0.001)
    XCTAssertTrue(snapshot.showsCompletionEncouragement)
    XCTAssertEqual(snapshot.resumableSessionID, current.id)
    XCTAssertEqual(snapshot.resumableSessionStatus, .paused)
  }

  func testSessionDepthChoicesAreBoundedAndTransparent() {
    XCTAssertEqual(TodaySessionDepth.allCases.count, 3)
    XCTAssertEqual(TodaySessionDepth.micro.plannedItemCount(availableItemCount: 8), 1)
    XCTAssertEqual(TodaySessionDepth.normal.plannedItemCount(availableItemCount: 8), 3)
    XCTAssertEqual(TodaySessionDepth.deep.plannedItemCount(availableItemCount: 8), 8)
    XCTAssertEqual(TodaySessionDepth.deep.plannedItemCount(availableItemCount: 2), 2)
    XCTAssertEqual(TodaySessionDepth.micro.plannedItemCount(availableItemCount: 0), 0)
  }

  func testOpeningTodayWithoutLearningActivityDoesNotCreateCompletion() throws {
    let calendar = utcCalendar()
    let now = try date(2026, 7, 20, calendar: calendar)

    let snapshot = TodayPlanningSnapshot.make(
      now: now,
      calendar: calendar,
      sessions: [],
      currentSession: nil,
      overrides: []
    )

    XCTAssertEqual(snapshot.completedSessionsToday, 0)
    XCTAssertEqual(snapshot.completedItemsToday, 0)
    XCTAssertEqual(snapshot.plannedItemsToday, 0)
    XCTAssertFalse(snapshot.showsCompletionEncouragement)
    XCTAssertNil(snapshot.spatialProgress)
    XCTAssertNil(snapshot.resumableSessionID)
  }

  func testDuplicateDayOverridesResolveWithoutCrashing() throws {
    let calendar = utcCalendar()
    let now = try date(2026, 7, 26, calendar: calendar)
    let key = TodayPlanningSnapshot.dateKey(for: now, calendar: calendar)

    let snapshot = TodayPlanningSnapshot.make(
      now: now,
      calendar: calendar,
      sessions: [],
      currentSession: nil,
      overrides: [
        StudyDayOverride(dateKey: key, kind: .plannedRest, updatedAt: now),
        StudyDayOverride(dateKey: key, kind: .deferred, updatedAt: now),
      ]
    )

    XCTAssertEqual(snapshot.todayOverride, .deferred)
  }

  private func session(
    itemCount: Int = 1,
    status: SessionStatus,
    currentItemIndex: Int = 0,
    currentStep: SessionStep = .attempt,
    startedAt: Date,
    completedAt: Date? = nil,
    updatedAt: Date
  ) -> SessionRecord {
    SessionRecord(
      profileID: PersistenceController.localLearnerProfileID,
      plannedItemIDs: (0..<itemCount).map { _ in UUID() },
      currentItemIndex: currentItemIndex,
      currentStep: currentStep,
      status: status,
      startedAt: startedAt,
      completedAt: completedAt,
      updatedAt: updatedAt,
      packID: "phase08.pack",
      packRevision: 1,
      sessionDepth: .normal
    )
  }

  private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .iso8601)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    calendar.firstWeekday = 2
    return calendar
  }

  private func date(
    _ year: Int,
    _ month: Int,
    _ day: Int,
    calendar: Calendar
  ) throws -> Date {
    try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
  }
}
