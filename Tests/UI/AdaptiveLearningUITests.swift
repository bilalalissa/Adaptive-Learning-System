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
      XCTAssertLessThan(tab.frame.maxY, app.frame.height * 0.2)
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

  func testAllLearningLanguagePickersOfferAutoDetect() {
    let app = launchResetApp()
    let settingsTab = tabButton(in: app, label: "Settings")
    XCTAssertTrue(settingsTab.waitForExistence(timeout: 10))
    settingsTab.tap()

    for identifier in [
      "settings.contentLanguage",
      "settings.answerLanguage",
      "settings.feedbackLanguage",
    ] {
      let picker = app.buttons[identifier].firstMatch
      XCTAssertTrue(picker.waitForExistence(timeout: 5))
      picker.tap()
      element(in: app, label: "Auto Detect").tap()
      XCTAssertEqual(picker.value as? String, "Auto Detect")
    }
  }

  func testPrivacyDataAccessibilitySurfaceExposesOfflineExportRestoreAndDeletionControls() {
    let app = launchSecureApp(
      arguments: [
        "--reset-language-settings",
        "--reset-persistence-store",
        "--ui-testing-authentication-succeeds",
      ]
    )
    tabButton(in: app, label: "Settings").tap()

    let open = identifiedElement(in: app, identifier: "settings.dataPrivacy.open")
    scrollToElement(open, in: app)
    XCTAssertTrue(open.waitForExistence(timeout: 5))
    open.tap()

    XCTAssertTrue(
      identifiedElement(in: app, identifier: "settings.dataPrivacy")
        .waitForExistence(timeout: 5)
    )

    let exportAll = app.buttons["data.export.all"]
    scrollToElement(exportAll, in: app)
    XCTAssertTrue(exportAll.exists)

    let restore = app.buttons["data.restore"]
    scrollToElement(restore, in: app)
    XCTAssertTrue(restore.exists)

    let deleteAll = app.buttons["data.delete.allLearningData"]
    scrollToElement(deleteAll, in: app)
    XCTAssertTrue(deleteAll.exists)
  }

  func testDevelopmentRenewalSectionShowsRealBuildExpiryWarningAndSafePairingState() {
    let app = launchSecureApp(
      arguments: [
        "--reset-language-settings",
        "--reset-persistence-store",
        "--ui-testing-authentication-succeeds",
        "--ui-testing-renewal-bridge",
        "--ui-testing-renewal-expiry-six-hours",
      ]
    )
    tabButton(in: app, label: "Settings").tap()

    let buildID = identifiedElement(in: app, identifier: "settings.renewal.buildID")
    scrollToElement(buildID, in: app)
    XCTAssertTrue(buildID.waitForExistence(timeout: 5))
    XCTAssertTrue(identifiedElement(in: app, identifier: "settings.renewal.expiry").exists)
    XCTAssertTrue(identifiedElement(in: app, identifier: "settings.renewal.warning").exists)
    XCTAssertTrue(identifiedElement(in: app, identifier: "settings.renewal.status").exists)

    let firstDigit = app.buttons["settings.renewal.pairingCode.digit.1"]
    scrollToElement(firstDigit, in: app)
    XCTAssertTrue(firstDigit.waitForExistence(timeout: 5))
    let clear = app.buttons["settings.renewal.pairingCode.clear"]
    if clear.isEnabled {
      clear.tap()
    }
    for digit in [1, 2, 3, 4, 5, 6] {
      app.buttons["settings.renewal.pairingCode.digit.\(digit)"].tap()
    }

    let replacementDigit = app.buttons["settings.renewal.pairingCode.digit.9"]
    XCTAssertTrue(replacementDigit.isEnabled)
    XCTAssertTrue(clear.isEnabled)
    clear.tap()
    XCTAssertFalse(clear.isEnabled)

    for digit in [6, 5, 4, 3, 2, 1] {
      app.buttons["settings.renewal.pairingCode.digit.\(digit)"].tap()
    }
    replacementDigit.tap()
    let delete = app.buttons["settings.renewal.pairingCode.delete"]
    XCTAssertTrue(delete.isEnabled)
    delete.tap()
    XCTAssertFalse(delete.isEnabled)
    XCTAssertTrue(app.navigationBars["Settings"].exists)
    let pair = app.buttons["settings.renewal.pair"]
    scrollToElement(pair, in: app)
    XCTAssertTrue(pair.waitForExistence(timeout: 5))
    XCTAssertFalse(pair.isEnabled)
    XCTAssertFalse(app.buttons["settings.renewal.now"].exists)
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
        "--reset-persistence-store",
      ]
    )
    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    app.buttons["lock.unlock"].tap()
    XCTAssertTrue(app.staticTexts["app.name"].waitForExistence(timeout: 5))

    tabButton(in: app, label: "Settings").tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "settings.persistenceReady")
        .waitForExistence(timeout: 5)
    )
    app.buttons["settings.lockNow"].tap()
    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.navigationBars["Settings"].exists)

    app.terminate()
    app.launch()
    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["app.name"].exists)
  }

  func testAppPasscodeCanBeConfiguredAndUsedAlongsideFaceIDUnlock() {
    let app = launchSecureApp(
      arguments: [
        "--ui-testing-authentication-succeeds",
        "--reset-app-passcode",
        "--reset-language-settings",
      ]
    )
    tabButton(in: app, label: "Settings").tap()

    let setPasscode = app.buttons["settings.passcode.set"]
    scrollToElement(setPasscode, in: app)
    XCTAssertTrue(setPasscode.waitForExistence(timeout: 5))
    setPasscode.tap()

    for _ in 0..<2 {
      for digit in [1, 2, 3, 4, 5, 6] {
        app.buttons["passcode.setup.code.digit.\(digit)"].tap()
      }
      app.buttons["passcode.setup.continue"].tap()
    }

    let changePasscode = app.buttons["settings.passcode.change"]
    XCTAssertTrue(changePasscode.waitForExistence(timeout: 10))

    let lockNow = app.buttons["settings.lockNow"]
    scrollToElement(lockNow, in: app)
    lockNow.tap()
    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["lock.unlock"].exists)

    for digit in [1, 2, 3, 4, 5, 6] {
      app.buttons["lock.passcode.digit.\(digit)"].tap()
    }
    app.buttons["lock.passcode.unlock"].tap()

    XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 10))

    scrollToElement(lockNow, in: app)
    lockNow.tap()
    XCTAssertTrue(app.staticTexts["lock.title"].waitForExistence(timeout: 5))
    app.buttons["lock.unlock"].tap()
    XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 10))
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

  func testSessionHidesAnswerResumesExactTransitionAndCompletes() {
    let app = launchResetApp()
    tabButton(in: app, label: "Library").tap()
    importSyntheticPack("english", in: app)
    tabButton(in: app, label: "Session").tap()

    let start = app.buttons["session.start.phase06.english"]
    XCTAssertTrue(start.waitForExistence(timeout: 5))
    start.tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.prepare")
        .waitForExistence(timeout: 5)
    )
    app.buttons["session.begin"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.activation")
        .waitForExistence(timeout: 5)
    )
    app.buttons["session.activation.continue"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.learning")
        .waitForExistence(timeout: 5)
    )
    app.buttons["session.learning.continue"].tap()

    let attemptStep = identifiedElement(in: app, identifier: "session.step.attempt")
    XCTAssertTrue(attemptStep.waitForExistence(timeout: 5))
    let previousButton = app.buttons["session.previous"]
    let skipButton = app.buttons["session.skip"]
    XCTAssertTrue(previousButton.waitForExistence(timeout: 5))
    XCTAssertTrue(skipButton.exists)
    XCTAssertLessThanOrEqual(previousButton.frame.height, 44)
    XCTAssertLessThanOrEqual(skipButton.frame.height, 44)
    XCTAssertEqual(previousButton.frame.midY, skipButton.frame.midY, accuracy: 1)
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.answer.hidden").exists
    )
    XCTAssertFalse(
      identifiedElement(in: app, identifier: "session.answer.reference").exists
    )

    app.buttons["session.pause"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.paused").waitForExistence(timeout: 5)
    )
    app.buttons["session.resume"].tap()
    XCTAssertTrue(attemptStep.waitForExistence(timeout: 5))

    let answerEditor = app.textViews["session.answer.editor"]
    XCTAssertTrue(answerEditor.waitForExistence(timeout: 5))
    answerEditor.tap()
    let partialDraft = "Unsubmitted partial answer"
    answerEditor.typeText(partialDraft)
    let draftSaveExpectation = expectation(description: "Encrypted draft save")
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
      draftSaveExpectation.fulfill()
    }
    wait(for: [draftSaveExpectation], timeout: 2)

    app.terminate()
    app.launchArguments = [
      "--ui-testing-authentication-succeeds",
      "--reset-security-settings",
      "--reset-language-settings",
    ]
    launchInForeground(app)
    tabButton(in: app, label: "Session").tap()
    XCTAssertTrue(attemptStep.waitForExistence(timeout: 5))
    let restoredDraft = app.textViews["session.answer.editor"]
    XCTAssertTrue(restoredDraft.waitForExistence(timeout: 5))
    XCTAssertEqual(restoredDraft.value as? String, partialDraft)

    app.buttons["session.answer.submit"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.confidence")
        .waitForExistence(timeout: 5)
    )
    assertSessionDestinationRemainsSelected(in: app)
    XCTAssertFalse(
      identifiedElement(in: app, identifier: "session.answer.reference").exists
    )

    app.terminate()
    app.launchArguments = [
      "--ui-testing-authentication-succeeds",
      "--reset-security-settings",
      "--reset-language-settings",
    ]
    launchInForeground(app)
    tabButton(in: app, label: "Session").tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.confidence")
        .waitForExistence(timeout: 5)
    )
    XCTAssertFalse(
      identifiedElement(in: app, identifier: "session.answer.reference").exists
    )

    app.buttons["session.confidence.75"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.feedback")
        .waitForExistence(timeout: 5)
    )
    assertSessionDestinationRemainsSelected(in: app)
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.answer.reference").exists
    )
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.feedback.manualDisclosure").exists
    )
    app.buttons["session.assessment.partial"].tap()

    let correctionEditor = app.textViews["session.correction.editor"]
    XCTAssertTrue(correctionEditor.waitForExistence(timeout: 5))
    correctionEditor.tap()
    correctionEditor.typeText("Retrieval means answering before checking notes.")
    app.buttons["session.correction.submit"].tap()
    assertSessionDestinationRemainsSelected(in: app)

    let transferEditor = app.textViews["session.transfer.editor"]
    XCTAssertTrue(transferEditor.waitForExistence(timeout: 5))
    transferEditor.tap()
    transferEditor.typeText("Use a closed-book question after each section.")
    app.buttons["session.transfer.submit"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.schedule.interval")
        .waitForExistence(timeout: 5)
    )
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.schedule.reasons")
        .waitForExistence(timeout: 5)
    )
    assertSessionDestinationRemainsSelected(in: app)
    app.buttons["session.schedule.advance"].tap()

    XCTAssertTrue(attemptStep.waitForExistence(timeout: 5))
    assertSessionDestinationRemainsSelected(in: app)
    XCTAssertFalse(
      identifiedElement(in: app, identifier: "session.answer.reference").exists
    )
    let finalSkip = app.buttons["session.skip"]
    XCTAssertTrue(finalSkip.waitForExistence(timeout: 5))
    let skipReady = NSPredicate(format: "isEnabled == true AND isHittable == true")
    let skipExpectation = XCTNSPredicateExpectation(predicate: skipReady, object: finalSkip)
    XCTAssertEqual(XCTWaiter.wait(for: [skipExpectation], timeout: 5), .completed)
    finalSkip.tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.close")
        .waitForExistence(timeout: 5)
    )
    app.buttons["session.finish"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.completed").waitForExistence(timeout: 5)
    )

    tabButton(in: app, label: "Progress").tap()
    let completedAttempts = identifiedElement(in: app, identifier: "progress.attempts")
    XCTAssertTrue(completedAttempts.waitForExistence(timeout: 5))
    XCTAssertTrue(identifiedElement(in: app, identifier: "progress.conceptCount").exists)
    XCTAssertTrue(identifiedElement(in: app, identifier: "progress.independent").exists)
    XCTAssertTrue(identifiedElement(in: app, identifier: "progress.method").exists)
    XCTAssertEqual(
      app.staticTexts.matching(NSPredicate(format: "label == %@", "Delayed recall")).count,
      1
    )
    for horizon in [1, 7, 30] {
      XCTAssertTrue(
        identifiedElement(in: app, identifier: "progress.scheduled.\(horizon)").exists
      )
    }
    let historyRow = app.descendants(matching: .any)
      .matching(NSPredicate(format: "identifier BEGINSWITH 'progress.session.'"))
      .firstMatch
    scrollToElement(historyRow, in: app)
    XCTAssertTrue(historyRow.waitForExistence(timeout: 5))
    historyRow.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "progress.session.detail")
        .waitForExistence(timeout: 5)
    )
  }

  func testTodayOffersThreeDepthsAndOneTapResumesExactPosition() {
    let app = launchResetApp()
    XCTAssertTrue(
      app.buttons["today.primaryAction.import"].waitForExistence(timeout: 5)
    )

    tabButton(in: app, label: "Library").tap()
    importSyntheticPack("english", in: app)
    tabButton(in: app, label: "Today").tap()

    XCTAssertTrue(identifiedElement(in: app, identifier: "today.week").waitForExistence(timeout: 5))
    let plan = identifiedElement(in: app, identifier: "today.plan")
    scrollToElement(plan, in: app)
    XCTAssertTrue(plan.waitForExistence(timeout: 5))
    let choices = identifiedElement(in: app, identifier: "today.sessionChoices")
    scrollToElement(choices, in: app)
    XCTAssertTrue(
      choices.waitForExistence(timeout: 5)
    )
    let microAction = identifiedElement(in: app, identifier: "today.primaryAction.micro")
    scrollToElement(microAction, in: app)
    XCTAssertTrue(microAction.waitForExistence(timeout: 5))
    XCTAssertEqual(
      app.descendants(matching: .any)
        .matching(NSPredicate(format: "identifier BEGINSWITH 'today.primaryAction.'")).count,
      3
    )

    microAction.tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.prepare")
        .waitForExistence(timeout: 5)
    )
    XCTAssertTrue(app.staticTexts["Item 1 of 1"].exists)
    app.buttons["session.begin"].tap()
    app.buttons["session.activation.continue"].tap()
    app.buttons["session.learning.continue"].tap()

    let attempt = identifiedElement(in: app, identifier: "session.step.attempt")
    XCTAssertTrue(attempt.waitForExistence(timeout: 5))
    let editor = app.textViews["session.answer.editor"]
    XCTAssertTrue(editor.waitForExistence(timeout: 5))
    editor.tap()
    let draft = "Today exact-position draft"
    editor.typeText(draft)
    let draftSaveExpectation = expectation(description: "Today draft checkpoint")
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
      draftSaveExpectation.fulfill()
    }
    wait(for: [draftSaveExpectation], timeout: 2)
    app.buttons["session.pause"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.paused").waitForExistence(timeout: 5)
    )

    tabButton(in: app, label: "Today").tap()
    let dayProgress = identifiedElement(in: app, identifier: "today.progress.day")
    scrollToElement(dayProgress, in: app)
    XCTAssertTrue(dayProgress.waitForExistence(timeout: 5))
    XCTAssertTrue(identifiedElement(in: app, identifier: "today.progress.session").exists)
    XCTAssertTrue(identifiedElement(in: app, identifier: "today.progress.step").exists)
    XCTAssertTrue(identifiedElement(in: app, identifier: "today.progress.item").exists)
    XCTAssertEqual(
      app.descendants(matching: .any)
        .matching(NSPredicate(format: "identifier BEGINSWITH 'today.primaryAction.'")).count,
      1
    )

    let continueAction = identifiedElement(in: app, identifier: "today.primaryAction.continue")
    scrollToElement(continueAction, in: app)
    XCTAssertTrue(continueAction.waitForExistence(timeout: 5))
    continueAction.tap()
    XCTAssertTrue(attempt.waitForExistence(timeout: 5))
    XCTAssertEqual(app.textViews["session.answer.editor"].value as? String, draft)
    XCTAssertFalse(identifiedElement(in: app, identifier: "session.answer.reference").exists)
  }

  func testPhaseNineDailyPlanEnergyIsVisibleAndPersists() {
    let app = launchResetApp()
    tabButton(in: app, label: "Library").tap()
    importSyntheticPack("english", in: app)
    tabButton(in: app, label: "Today").tap()

    let plan = identifiedElement(in: app, identifier: "today.plan")
    scrollToElement(plan, in: app)
    XCTAssertTrue(plan.waitForExistence(timeout: 5))
    let lowEnergy = app.buttons["Low"]
    XCTAssertTrue(lowEnergy.waitForExistence(timeout: 5))
    lowEnergy.tap()
    expectation(
      for: NSPredicate(format: "isSelected == true"),
      evaluatedWith: lowEnergy
    )
    waitForExpectations(timeout: 5)

    app.terminate()
    app.launchArguments = [
      "--ui-testing-authentication-succeeds",
      "--reset-security-settings",
      "--reset-language-settings",
    ]
    launchInForeground(app)

    let restoredPlan = identifiedElement(in: app, identifier: "today.plan")
    scrollToElement(restoredPlan, in: app)
    XCTAssertTrue(restoredPlan.waitForExistence(timeout: 5))
    let restoredLowEnergy = app.buttons["Low"]
    XCTAssertTrue(restoredLowEnergy.waitForExistence(timeout: 5))
    expectation(
      for: NSPredicate(format: "isSelected == true"),
      evaluatedWith: restoredLowEnergy
    )
    waitForExpectations(timeout: 5)
  }

  func testAbandoningDeepSessionBeforeLearningKeepsTodayPlanAvailable() {
    let app = launchResetApp()
    tabButton(in: app, label: "Library").tap()
    importSyntheticPack("english", in: app)
    tabButton(in: app, label: "Today").tap()

    let plan = identifiedElement(in: app, identifier: "today.plan")
    scrollToElement(plan, in: app)
    XCTAssertTrue(plan.waitForExistence(timeout: 5))

    let deep = identifiedElement(in: app, identifier: "today.primaryAction.deep")
    scrollToElement(deep, in: app)
    XCTAssertTrue(deep.waitForExistence(timeout: 5))
    deep.tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.prepare")
        .waitForExistence(timeout: 5)
    )

    let toolbarEnd = app.buttons["session.end"]
    if toolbarEnd.exists {
      toolbarEnd.tap()
    } else {
      let more = app.buttons["OverflowBarButtonItem"]
      XCTAssertTrue(more.waitForExistence(timeout: 5))
      more.tap()
      element(in: app, label: "End session").tap()
    }
    let confirmEnd = app.buttons["End session"]
    XCTAssertTrue(confirmEnd.waitForExistence(timeout: 5))
    confirmEnd.tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.abandoned")
        .waitForExistence(timeout: 5)
    )
    app.buttons["session.done"].tap()

    tabButton(in: app, label: "Today").tap()
    let restoredPlan = identifiedElement(in: app, identifier: "today.plan")
    scrollToElement(restoredPlan, in: app)
    XCTAssertTrue(restoredPlan.waitForExistence(timeout: 5))
    XCTAssertFalse(identifiedElement(in: app, identifier: "today.plan.empty").exists)

    let restoredChoices = identifiedElement(in: app, identifier: "today.sessionChoices")
    scrollToElement(restoredChoices, in: app)
    XCTAssertTrue(restoredChoices.waitForExistence(timeout: 5))
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "today.primaryAction.deep").exists
    )
  }

  func testPhaseTwelveHandwritingDraftRecoversAndRequiresExplicitManualFallback() {
    let app = launchResetApp()
    tabButton(in: app, label: "Library").tap()
    importSyntheticPack("english", in: app)
    tabButton(in: app, label: "Session").tap()

    app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'session.start.'"))
      .firstMatch.tap()
    app.buttons["session.begin"].tap()
    app.buttons["session.activation.continue"].tap()
    app.buttons["session.learning.continue"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.attempt")
        .waitForExistence(timeout: 5)
    )

    app.buttons["Handwriting"].tap()
    let canvas = identifiedElement(in: app, identifier: "session.handwriting.canvas")
    XCTAssertTrue(canvas.waitForExistence(timeout: 5))
    let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.35))
    let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.65))
    start.press(forDuration: 0.1, thenDragTo: end)

    let submit = app.buttons["session.handwriting.manualFallback"]
    expectation(
      for: NSPredicate(format: "isEnabled == true"),
      evaluatedWith: submit
    )
    waitForExpectations(timeout: 5)

    let saveExpectation = expectation(description: "Encrypted ink autosave")
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
      saveExpectation.fulfill()
    }
    wait(for: [saveExpectation], timeout: 2)

    let undo = app.buttons["session.handwriting.undo"]
    let redo = app.buttons["session.handwriting.redo"]
    XCTAssertTrue(undo.isEnabled, "Autosave must preserve the PencilKit undo stack")
    undo.tap()
    expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: redo)
    waitForExpectations(timeout: 5)
    redo.tap()
    expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: submit)
    waitForExpectations(timeout: 5)

    app.terminate()
    app.launchArguments = [
      "--ui-testing-authentication-succeeds",
      "--reset-security-settings",
      "--reset-language-settings",
    ]
    launchInForeground(app)
    tabButton(in: app, label: "Session").tap()
    XCTAssertTrue(canvas.waitForExistence(timeout: 5))
    XCTAssertTrue(submit.isEnabled)
    XCTAssertFalse(
      identifiedElement(in: app, identifier: "session.step.confidence").exists,
      "Restored ink must remain in review until the learner approves text or chooses fallback"
    )

    scrollToElement(submit, in: app)
    submit.tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.step.confidence")
        .waitForExistence(timeout: 5)
    )
    app.buttons["session.confidence.50"].tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.handwriting.preview")
        .waitForExistence(timeout: 5)
    )
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.feedback.manualDisclosure").exists
    )
  }

  func testPhaseThirteenSemanticAssessmentHintsAndOverrideRemainLearnerControlled() {
    let app = launchResetApp()
    let libraryTab = tabButton(in: app, label: "Library")
    XCTAssertTrue(libraryTab.waitForExistence(timeout: 10))
    libraryTab.tap()
    importSyntheticPack("english", in: app)
    tabButton(in: app, label: "Session").tap()

    app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'session.start.'"))
      .firstMatch.tap()
    app.buttons["session.begin"].tap()
    app.buttons["session.activation.continue"].tap()
    app.buttons["session.learning.continue"].tap()

    let editor = app.textViews["session.answer.editor"]
    XCTAssertTrue(editor.waitForExistence(timeout: 5))
    editor.tap()
    editor.typeText("Bringing knowledge back from memory before checking the solution.")
    app.buttons["session.answer.submit"].tap()
    app.buttons["session.confidence.75"].tap()

    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.semantic.disclosure")
        .waitForExistence(timeout: 5)
    )
    let assess = app.buttons["session.semantic.assess"]
    scrollToElement(assess, in: app)
    XCTAssertTrue(assess.waitForExistence(timeout: 5))
    assess.tap()

    let result = identifiedElement(in: app, identifier: "session.semantic.result")
    scrollToElement(result, in: app)
    XCTAssertTrue(result.waitForExistence(timeout: 5))
    XCTAssertTrue(identifiedElement(in: app, identifier: "session.semantic.feedback").exists)

    for level in 1...3 {
      let hint = app.buttons["session.semantic.hint.\(level)"]
      scrollToElement(hint, in: app)
      XCTAssertTrue(hint.waitForExistence(timeout: 5))
      hint.tap()
    }
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.semantic.correction")
        .waitForExistence(timeout: 5)
    )
    XCTAssertTrue(identifiedElement(in: app, identifier: "session.semantic.evidence").exists)

    let override = app.buttons["session.assessment.incorrect"]
    scrollToElement(override, in: app)
    XCTAssertTrue(override.waitForExistence(timeout: 5))
    override.tap()
    XCTAssertTrue(
      identifiedElement(in: app, identifier: "session.semantic.override")
        .waitForExistence(timeout: 5)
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

  private func assertSessionDestinationRemainsSelected(in app: XCUIApplication) {
    XCTAssertTrue(app.navigationBars["Session"].exists)
    XCTAssertFalse(app.navigationBars["Progress"].exists)
    XCTAssertFalse(identifiedElement(in: app, identifier: "progress.loading").exists)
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
