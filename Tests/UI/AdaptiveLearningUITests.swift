import XCTest

final class AdaptiveLearningUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testLaunchShowsIdentityBuildAndOfflineStatus() {
    let app = XCUIApplication()
    app.launch()

    XCTAssertTrue(app.staticTexts["app.name"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["app.build"].exists)
    XCTAssertTrue(app.staticTexts["app.offlineStatus"].exists)
  }

  func testAllFiveAreasAreReachable() {
    let app = XCUIApplication()
    app.launch()

    let destinations = ["Today", "Session", "Library", "Progress", "Settings"]
    for destination in destinations {
      let tab = app.buttons
        .matching(NSPredicate(format: "label == %@", destination))
        .firstMatch
      XCTAssertTrue(tab.waitForExistence(timeout: 5), "Missing \(destination) tab")
      tab.tap()
      XCTAssertTrue(
        app.navigationBars[destination].waitForExistence(timeout: 5),
        "Missing \(destination) navigation title"
      )
    }
  }
}
