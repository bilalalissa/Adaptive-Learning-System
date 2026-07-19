import XCTest

final class AdaptiveLearningUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  func testLaunchShowsIdentityBuildAndOfflineStatus() {
    let app = launchResetApp()

    XCTAssertTrue(app.staticTexts["app.name"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["app.build"].exists)
    XCTAssertTrue(app.staticTexts["app.offlineStatus"].exists)
  }

  func testAllFiveAreasAreReachable() {
    let app = launchResetApp()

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

  func testSwitchingUILanguageMidScreenPreservesMixedContentAndPersists() {
    let app = launchResetApp()
    tabButton(in: app, label: "Settings").tap()

    let englishSample = "This is sample learning content in English."
    let arabicSample = "هذا مثال لمحتوى تعليمي باللغة العربية."
    XCTAssertTrue(app.staticTexts[englishSample].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts[arabicSample].exists)

    app.buttons["settings.uiLocale"].firstMatch.tap()
    app.buttons["Arabic"].firstMatch.tap()

    XCTAssertTrue(app.navigationBars["الإعدادات"].waitForExistence(timeout: 5))
    assertRightToLeftTabOrder(in: app)
    XCTAssertTrue(app.staticTexts[englishSample].exists)
    XCTAssertTrue(app.staticTexts[arabicSample].exists)
    assertMixedContentPhysicalAlignment(in: app)

    app.buttons["settings.uiLocale"].firstMatch.tap()
    app.buttons["الإنجليزية"].firstMatch.tap()

    XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
    assertLeftToRightTabOrder(in: app)
    XCTAssertTrue(app.staticTexts[englishSample].exists)
    XCTAssertTrue(app.staticTexts[arabicSample].exists)
    assertMixedContentPhysicalAlignment(in: app)

    app.buttons["settings.uiLocale"].firstMatch.tap()
    app.buttons["Arabic"].firstMatch.tap()
    XCTAssertTrue(app.navigationBars["الإعدادات"].waitForExistence(timeout: 5))

    app.terminate()
    app.launchArguments = []
    app.launch()

    XCTAssertTrue(tabButton(in: app, label: "اليوم").waitForExistence(timeout: 5))
    tabButton(in: app, label: "الإعدادات").tap()
    XCTAssertTrue(app.staticTexts[englishSample].exists)
    XCTAssertTrue(app.staticTexts[arabicSample].exists)
    assertMixedContentPhysicalAlignment(in: app)

    app.buttons["settings.uiLocale"].firstMatch.tap()
    app.buttons["الإنجليزية"].firstMatch.tap()
    XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
  }

  private func launchResetApp() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["--reset-language-settings"]
    app.launch()
    return app
  }

  private func tabButton(in app: XCUIApplication, label: String) -> XCUIElement {
    app.buttons
      .matching(NSPredicate(format: "label == %@", label))
      .firstMatch
  }

  private func assertLeftToRightTabOrder(in app: XCUIApplication) {
    let today = tabButton(in: app, label: "Today")
    let settings = tabButton(in: app, label: "Settings")

    XCTAssertTrue(today.waitForExistence(timeout: 5))
    XCTAssertTrue(settings.exists)
    XCTAssertLessThan(today.frame.midX, settings.frame.midX)
  }

  private func assertRightToLeftTabOrder(in app: XCUIApplication) {
    let today = tabButton(in: app, label: "اليوم")
    let settings = tabButton(in: app, label: "الإعدادات")

    XCTAssertTrue(today.waitForExistence(timeout: 5))
    XCTAssertTrue(settings.exists)
    XCTAssertGreaterThan(today.frame.midX, settings.frame.midX)
  }

  private func assertMixedContentPhysicalAlignment(in app: XCUIApplication) {
    let english = app.staticTexts["preview.english"]
    let arabic = app.staticTexts["preview.arabic"]
    let screenMidpoint = app.frame.midX

    XCTAssertTrue(english.waitForExistence(timeout: 5))
    XCTAssertTrue(arabic.exists)
    XCTAssertLessThan(english.frame.midX, screenMidpoint)
    XCTAssertGreaterThan(arabic.frame.midX, screenMidpoint)
  }
}
