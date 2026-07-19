import XCTest

@testable import AdaptiveLearning

final class BuildInfoTests: XCTestCase {
  func testBuildDisplayIncludesVersionAndBuildNumber() {
    let info = BuildInfo(version: "0.1.0", build: "1")

    XCTAssertEqual(info.displayText(language: .english), "Version 0.1.0 • Build 1")

    let arabicDisplay = info.displayText(language: .arabic)
    XCTAssertTrue(arabicDisplay.hasPrefix("الإصدار"))
    XCTAssertTrue(arabicDisplay.contains("0.1.0"))
    XCTAssertTrue(arabicDisplay.contains("البنية"))
    XCTAssertTrue(arabicDisplay.contains("1"))
  }

  func testOfflineStatusIsExplicit() {
    XCTAssertEqual(
      BuildInfo.offlineStatus(language: .english),
      "Offline status: no network required"
    )
    XCTAssertEqual(
      BuildInfo.offlineStatus(language: .arabic),
      "حالة عدم الاتصال: لا حاجة إلى شبكة"
    )
  }
}
