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
    element(in: app, label: "Arabic").tap()

    XCTAssertTrue(app.navigationBars["الإعدادات"].waitForExistence(timeout: 5))
    assertRightToLeftTabOrder(in: app)
    XCTAssertTrue(app.staticTexts[englishSample].exists)
    XCTAssertTrue(app.staticTexts[arabicSample].exists)
    assertMixedContentPhysicalAlignment(in: app)

    app.buttons["settings.uiLocale"].firstMatch.tap()
    element(in: app, label: "الإنجليزية").tap()

    XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
    assertLeftToRightTabOrder(in: app)
    XCTAssertTrue(app.staticTexts[englishSample].exists)
    XCTAssertTrue(app.staticTexts[arabicSample].exists)
    assertMixedContentPhysicalAlignment(in: app)

    app.buttons["settings.uiLocale"].firstMatch.tap()
    element(in: app, label: "Arabic").tap()
    XCTAssertTrue(app.navigationBars["الإعدادات"].waitForExistence(timeout: 5))

    app.terminate()
    app.launchArguments = ["--ui-testing-authentication-succeeds"]
    launchInForeground(app)

    XCTAssertTrue(tabButton(in: app, label: "اليوم").waitForExistence(timeout: 5))
    tabButton(in: app, label: "الإعدادات").tap()
    XCTAssertTrue(app.staticTexts[englishSample].exists)
    XCTAssertTrue(app.staticTexts[arabicSample].exists)
    assertMixedContentPhysicalAlignment(in: app)

    app.buttons["settings.uiLocale"].firstMatch.tap()
    element(in: app, label: "الإنجليزية").tap()
    XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
  }

  func testAuthenticationFailureAndCancellationDoNotExposeContent() {
    for argument in [
      "--ui-testing-authentication-fails",
      "--ui-testing-authentication-cancels",
    ] {
      let app = launchSecureApp(arguments: [argument])

      XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
      XCTAssertTrue(app.staticTexts["lock.error"].waitForExistence(timeout: 5))
      XCTAssertFalse(app.staticTexts["app.name"].exists)
      app.terminate()
    }
  }

  func testManualLockAndRelaunchRequireAuthenticationAgain() {
    let app = launchSecureApp(
      arguments: [
        "--ui-testing-authentication-succeeds",
        "--ui-testing-disable-auto-unlock",
      ]
    )
    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    app.buttons["lock.unlock"].tap()
    XCTAssertTrue(app.staticTexts["app.name"].waitForExistence(timeout: 5))

    tabButton(in: app, label: "Settings").tap()
    app.buttons["settings.lockNow"].tap()
    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.navigationBars["Settings"].exists)

    app.terminate()
    app.launch()
    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["app.name"].exists)
  }

  func testBackgroundingLocksBeforeContentCanReturn() {
    let app = launchSecureApp(
      arguments: [
        "--ui-testing-authentication-succeeds",
        "--ui-testing-disable-auto-unlock",
      ]
    )
    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    app.buttons["lock.unlock"].tap()
    XCTAssertTrue(app.staticTexts["app.name"].waitForExistence(timeout: 5))

    XCUIDevice.shared.press(.home)
    app.activate()

    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["app.name"].exists)
  }

  private func launchResetApp() -> XCUIApplication {
    launchSecureApp(
      arguments: [
        "--reset-language-settings",
        "--ui-testing-authentication-succeeds",
      ]
    )
  }

  private func launchSecureApp(arguments: [String]) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = arguments + ["--reset-security-settings"]
    launchInForeground(app)
    return app
  }

  private func launchInForeground(_ app: XCUIApplication) {
    app.launch()
    app.activate()
    XCTAssertTrue(
      app.wait(for: .runningForeground, timeout: 10),
      "Application did not reach the foreground"
    )
  }

  private func tabButton(in app: XCUIApplication, label: String) -> XCUIElement {
    app.buttons
      .matching(NSPredicate(format: "label == %@", label))
      .firstMatch
  }

  private func element(in app: XCUIApplication, label: String) -> XCUIElement {
    let element = app.descendants(matching: .any)
      .matching(NSPredicate(format: "label == %@", label))
      .firstMatch
    XCTAssertTrue(element.waitForExistence(timeout: 5), "Missing element labeled \(label)")
    return element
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
