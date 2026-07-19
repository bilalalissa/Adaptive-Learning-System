import XCTest

@testable import AdaptiveLearning

final class AppSectionTests: XCTestCase {
  func testNavigationContainsExactlyTheFivePhaseOneAreas() {
    XCTAssertEqual(
      AppSection.allCases.map(\.title),
      ["Today", "Session", "Library", "Progress", "Settings"]
    )
  }

  func testEverySectionHasStableIdentifiersAndSymbols() {
    for section in AppSection.allCases {
      XCTAssertEqual(section.tabIdentifier, "tab.\(section.rawValue)")
      XCTAssertFalse(section.systemImage.isEmpty)
    }
  }
}
