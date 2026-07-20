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

  func testEncryptedSyntheticCheckpointSurvivesForceCloseAndRelaunch() {
    let app = launchResetApp()
    tabButton(in: app, label: "Settings").tap()

    let ready = identifiedElement(in: app, identifier: "settings.persistenceReady")
    scrollToElement(ready, in: app)
    XCTAssertTrue(ready.waitForExistence(timeout: 5))

    let save = app.buttons["settings.persistenceSave"]
    scrollToElement(save, in: app)
    save.tap()

    let token = identifiedElement(in: app, identifier: "settings.persistenceToken")
    XCTAssertTrue(token.waitForExistence(timeout: 5))
    let tokenBeforeForceClose = token.label
    XCTAssertFalse(tokenBeforeForceClose.isEmpty)

    let export = app.buttons["settings.persistenceExport"]
    scrollToElement(export, in: app)
    export.tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "settings.persistenceSnapshot")
        .waitForExistence(timeout: 5)
    )

    app.terminate()
    app.launchArguments = [
      "--ui-testing-authentication-succeeds",
      "--reset-security-settings",
      "--reset-language-settings",
    ]
    launchInForeground(app)
    tabButton(in: app, label: "Settings").tap()

    let restoredToken = identifiedElement(in: app, identifier: "settings.persistenceToken")
    scrollToElement(restoredToken, in: app)
    XCTAssertTrue(restoredToken.waitForExistence(timeout: 5))
    XCTAssertEqual(restoredToken.label, tokenBeforeForceClose)
  }

  func testLearningPackImportMatrixIsValidatedAndRevisionSafe() {
    let app = launchResetApp()
    tabButton(in: app, label: "Library").tap()

    importSyntheticPack("english", in: app)
    XCTAssertTrue(
      app.buttons["library.pack.phase06.english"]
        .waitForExistence(timeout: 5)
    )

    importSyntheticPack("arabic", in: app)
    XCTAssertTrue(
      app.buttons["library.pack.phase06.arabic"]
        .waitForExistence(timeout: 5)
    )

    importSyntheticPack("mixed", in: app)
    XCTAssertTrue(
      app.buttons["library.pack.phase06.mixed"]
        .waitForExistence(timeout: 5)
    )

    importSyntheticPack(
      "english",
      expectedNotice: "Already imported — no duplicate created",
      in: app
    )
    XCTAssertEqual(
      app.buttons
        .matching(NSPredicate(format: "identifier BEGINSWITH 'library.pack.phase06.english'"))
        .count,
      1
    )

    importSyntheticPack("mixedRevision2", in: app)
    let mixedPack = app.buttons["library.pack.phase06.mixed"]
    XCTAssertTrue(mixedPack.waitForExistence(timeout: 5))
    mixedPack.tap()
    XCTAssertTrue(app.staticTexts["Revision 2"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Revision 1"].exists)
    app.navigationBars.buttons.firstMatch.tap()

    previewSyntheticPack("corrupted", in: app)
    XCTAssertTrue(app.staticTexts["Checksum does not match"].waitForExistence(timeout: 5))
    app.buttons.matching(identifier: "library.notice.dismiss").firstMatch.tap()
    XCTAssertEqual(
      app.buttons
        .matching(NSPredicate(format: "identifier BEGINSWITH 'library.pack.phase06.'"))
        .count,
      3
    )
  }

  private func launchResetApp() -> XCUIApplication {
    launchSecureApp(
      arguments: [
        "--reset-language-settings",
        "--reset-persistence-store",
        "--ui-testing-authentication-succeeds",
      ]
    )
  }

  private func importSyntheticPack(
    _ sample: String,
    expectedNotice: String = "LearningPack imported",
    in app: XCUIApplication
  ) {
    previewSyntheticPack(sample, in: app)
    let confirm = app.buttons["library.preview.confirm"]
    XCTAssertTrue(confirm.waitForExistence(timeout: 5))
    confirm.tap()
    XCTAssertTrue(app.staticTexts[expectedNotice].waitForExistence(timeout: 5))
    app.buttons.matching(identifier: "library.notice.dismiss").firstMatch.tap()
  }

  private func previewSyntheticPack(
    _ sample: String,
    in app: XCUIApplication
  ) {
    let menu = app.buttons["library.import.menu"]
    XCTAssertTrue(menu.waitForExistence(timeout: 5))
    menu.tap()
    app.buttons["library.import.paste"].tap()
    let sampleButton = app.buttons["library.sample.\(sample)"]
    scrollToElement(sampleButton, in: app)
    XCTAssertTrue(sampleButton.waitForExistence(timeout: 5))
    sampleButton.tap()
    app.buttons["library.paste.preview"].tap()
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

  private func identifiedElement(in app: XCUIApplication, identifier: String) -> XCUIElement {
    app.descendants(matching: .any)[identifier]
  }

  private func scrollToElement(_ element: XCUIElement, in app: XCUIApplication) {
    var attempts = 0
    while (!element.exists || !element.isHittable) && attempts < 6 {
      app.swipeUp()
      attempts += 1
    }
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
