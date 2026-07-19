import XCTest

@testable import AdaptiveLearning

final class BuildInfoTests: XCTestCase {
  func testBuildDisplayIncludesVersionAndBuildNumber() {
    let info = BuildInfo(version: "0.1.0", build: "1")

    XCTAssertEqual(info.displayText, "Version 0.1.0 • Build 1")
  }

  func testOfflineStatusIsExplicit() {
    XCTAssertEqual(BuildInfo.offlineStatus, "Offline status: no network required")
  }
}
