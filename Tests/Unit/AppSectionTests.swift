import XCTest

@testable import AdaptiveLearning

final class AppSectionTests: XCTestCase {
  func testNavigationContainsExactlyTheFivePhaseOneAreas() {
    XCTAssertEqual(
      AppSection.allCases.map { $0.title(language: .english) },
      ["Today", "Session", "Library", "Progress", "Settings"]
    )

    XCTAssertEqual(
      AppSection.allCases.map { $0.title(language: .arabic) },
      ["اليوم", "الجلسة", "المكتبة", "التقدّم", "الإعدادات"]
    )
  }

  func testEverySectionHasStableIdentifiersAndSymbols() {
    for section in AppSection.allCases {
      XCTAssertEqual(section.tabIdentifier, "tab.\(section.rawValue)")
      XCTAssertEqual(section.screenIdentifier, "screen.\(section.rawValue)")
      XCTAssertFalse(section.systemImage.isEmpty)
    }
  }
}
