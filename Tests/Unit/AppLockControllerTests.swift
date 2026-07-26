import XCTest

@testable import AdaptiveLearning

@MainActor
final class AppLockControllerTests: XCTestCase {
  func testStartsLockedAndContentIsNotAccessible() {
    let controller = makeController()

    XCTAssertEqual(controller.state, .locked)
    XCTAssertEqual(controller.lockCause, .launch)
    XCTAssertFalse(controller.isContentAccessible)
  }

  func testSuccessfulDeviceOwnerAuthenticationUnlocksAfterSecureStoragePreparation() async {
    let authenticator = StubAuthenticator(result: .success)
    let storage = StubSecureStorage()
    let controller = makeController(authenticator: authenticator, storage: storage)
    controller.handleLifecycle(.active)

    await controller.requestUnlock(reason: "Synthetic reason")

    XCTAssertEqual(controller.state, .unlocked)
    XCTAssertTrue(controller.isContentAccessible)
    XCTAssertEqual(authenticator.authenticationCount, 1)
    XCTAssertEqual(storage.preparationCount, 1)
  }

  func testConfiguredAppPasscodeUnlocksWithoutInvokingFaceID() async {
    let authenticator = StubAuthenticator(result: .failure(.failed))
    let passcodeStore = StubPasscodeStore(passcode: "123456")
    let storage = StubSecureStorage()
    let controller = makeController(
      authenticator: authenticator,
      storage: storage,
      passcodeStore: passcodeStore
    )
    controller.handleLifecycle(.active)

    await controller.requestPasscodeUnlock("123456")

    XCTAssertEqual(controller.state, .unlocked)
    XCTAssertTrue(controller.isContentAccessible)
    XCTAssertEqual(authenticator.authenticationCount, 0)
    XCTAssertEqual(storage.preparationCount, 1)
  }

  func testIncorrectAppPasscodeRemainsLockedAndReportsRemainingAttempts() async {
    let controller = makeController(passcodeStore: StubPasscodeStore(passcode: "123456"))
    controller.handleLifecycle(.active)

    await controller.requestPasscodeUnlock("654321")

    XCTAssertEqual(controller.state, .locked)
    XCTAssertEqual(controller.safeError, .incorrectPasscode(remainingAttempts: 4))
    XCTAssertFalse(controller.isContentAccessible)
  }

  func testSettingChangingAndRemovingAppPasscodeRequiresMatchingCodes() async {
    let passcodeStore = StubPasscodeStore()
    let controller = makeController(passcodeStore: passcodeStore)

    let mismatchResult = await controller.setAppPasscode("123456", confirmation: "123000")
    XCTAssertEqual(mismatchResult, .mismatch)
    XCTAssertFalse(controller.hasAppPasscode)

    let setResult = await controller.setAppPasscode("123456", confirmation: "123456")
    XCTAssertEqual(setResult, .success)
    XCTAssertTrue(controller.hasAppPasscode)

    let incorrectResult = await controller.verifyAppPasscode("000000")
    XCTAssertEqual(incorrectResult, .incorrect(remainingAttempts: 4))
    let incorrectRemoval = await controller.removeAppPasscode(currentPasscode: "000000")
    XCTAssertEqual(incorrectRemoval, .incorrect(remainingAttempts: 4))
    XCTAssertTrue(controller.hasAppPasscode)

    let removalResult = await controller.removeAppPasscode(currentPasscode: "123456")
    XCTAssertEqual(removalResult, .success)
    XCTAssertFalse(controller.hasAppPasscode)
  }

  func testFailureAndCancellationRemainLockedWithSafeTypedErrors() async {
    for failure in [AuthenticationFailure.failed, .cancelled, .interrupted, .unavailable] {
      let controller = makeController(authenticator: StubAuthenticator(result: .failure(failure)))
      controller.handleLifecycle(.active)

      await controller.requestUnlock(reason: "Synthetic reason")

      XCTAssertEqual(controller.state, .locked)
      XCTAssertEqual(controller.safeError, .authentication(failure))
      XCTAssertFalse(controller.isContentAccessible)
    }
  }

  func testSecureStorageFailurePreventsContentExposure() async {
    let storage = StubSecureStorage(error: SyntheticError.failed)
    let controller = makeController(storage: storage)
    controller.handleLifecycle(.active)

    await controller.requestUnlock(reason: "Synthetic reason")

    XCTAssertEqual(controller.state, .locked)
    XCTAssertEqual(controller.lockCause, .storageFailure)
    XCTAssertEqual(controller.safeError, .secureStorageUnavailable)
    XCTAssertFalse(controller.isContentAccessible)
  }

  func testInactiveStateShieldsWithoutCancellingUnlockedState() async {
    let controller = makeController()
    controller.handleLifecycle(.active)
    await controller.requestUnlock(reason: "Synthetic reason")

    controller.handleLifecycle(.inactive)

    XCTAssertEqual(controller.state, .unlocked)
    XCTAssertTrue(controller.isPrivacyShieldVisible)
    XCTAssertFalse(controller.isContentAccessible)

    controller.handleLifecycle(.active)
    XCTAssertFalse(controller.isPrivacyShieldVisible)
    XCTAssertTrue(controller.isContentAccessible)
  }

  func testReturningActiveAfterInactiveTimeoutLocksBeforeRemovingShield() async {
    var currentDate = Date(timeIntervalSince1970: 1_000)
    let controller = makeController(now: { currentDate })
    controller.handleLifecycle(.active)
    await controller.requestUnlock(reason: "Synthetic reason")
    controller.handleLifecycle(.inactive)

    currentDate.addTimeInterval(AutoLockInterval.thirtySeconds.duration + 1)
    controller.handleLifecycle(
      .active,
      autoLockInterval: .thirtySeconds
    )

    XCTAssertEqual(controller.state, .locked)
    XCTAssertEqual(controller.lockCause, .timeout)
    XCTAssertFalse(controller.isContentAccessible)
  }

  func testBackgroundAlwaysCancelsAndLocksImmediately() async {
    let authenticator = StubAuthenticator(result: .success)
    let controller = makeController(authenticator: authenticator)
    controller.handleLifecycle(.active)
    await controller.requestUnlock(reason: "Synthetic reason")

    controller.handleLifecycle(.background)

    XCTAssertEqual(controller.state, .locked)
    XCTAssertEqual(controller.lockCause, .background)
    XCTAssertTrue(controller.isPrivacyShieldVisible)
    XCTAssertFalse(controller.isContentAccessible)
    XCTAssertEqual(authenticator.cancellationCount, 1)
  }

  func testStaleAuthenticationSuccessCannotBypassBackgroundLock() async {
    let authenticator = SuspendedAuthenticator()
    let controller = makeController(authenticator: authenticator)
    controller.handleLifecycle(.active)

    let authenticationTask = Task {
      await controller.requestUnlock(reason: "Synthetic reason")
    }
    await Task.yield()
    XCTAssertEqual(controller.state, .authenticating)

    controller.handleLifecycle(.background)
    authenticator.resolve(with: .success)
    await authenticationTask.value

    XCTAssertEqual(controller.state, .locked)
    XCTAssertEqual(controller.lockCause, .background)
    XCTAssertFalse(controller.isContentAccessible)
  }

  func testManualLockDoesNotAutomaticallyPromptAgain() async {
    let authenticator = StubAuthenticator(result: .success)
    let controller = makeController(authenticator: authenticator)
    controller.handleLifecycle(.active)
    await controller.requestUnlock(reason: "Synthetic reason")

    controller.lock(cause: .manual)
    await controller.requestAutomaticUnlock(reason: "Synthetic reason")

    XCTAssertEqual(controller.state, .locked)
    XCTAssertEqual(controller.lockCause, .manual)
    XCTAssertEqual(authenticator.authenticationCount, 1)
  }

  func testAutoLockUsesLastRecordedActivity() async {
    var currentDate = Date(timeIntervalSince1970: 1_000)
    let controller = makeController(now: { currentDate })
    controller.handleLifecycle(.active)
    await controller.requestUnlock(reason: "Synthetic reason")

    currentDate = Date(timeIntervalSince1970: 1_040)
    controller.recordActivity()
    currentDate = Date(timeIntervalSince1970: 1_099)
    controller.evaluateAutoLock(interval: .oneMinute)
    XCTAssertEqual(controller.state, .unlocked)

    currentDate = Date(timeIntervalSince1970: 1_100)
    controller.evaluateAutoLock(interval: .oneMinute)
    XCTAssertEqual(controller.state, .locked)
    XCTAssertEqual(controller.lockCause, .timeout)
  }

  func testNewControllerIsLockedEvenAfterPreviousInstanceUnlocked() async {
    let firstController = makeController()
    firstController.handleLifecycle(.active)
    await firstController.requestUnlock(reason: "Synthetic reason")
    XCTAssertEqual(firstController.state, .unlocked)

    let relaunchedController = makeController()
    relaunchedController.handleLifecycle(.active)

    XCTAssertEqual(relaunchedController.state, .locked)
    XCTAssertFalse(relaunchedController.isContentAccessible)
  }

  private func makeController(
    authenticator: DeviceOwnerAuthenticating? = nil,
    storage: SecureStoragePreparing = StubSecureStorage(),
    passcodeStore: AppPasscodeStoring = StubPasscodeStore(),
    now: @escaping () -> Date = Date.init
  ) -> AppLockController {
    AppLockController(
      authenticator: authenticator ?? StubAuthenticator(result: .success),
      secureStorage: storage,
      passcodeStore: passcodeStore,
      now: now
    )
  }
}

@MainActor
private final class StubAuthenticator: DeviceOwnerAuthenticating {
  private let result: AuthenticationResult
  private(set) var authenticationCount = 0
  private(set) var cancellationCount = 0

  init(result: AuthenticationResult) {
    self.result = result
  }

  func authenticate(reason: String) async -> AuthenticationResult {
    authenticationCount += 1
    return result
  }

  func cancel() {
    cancellationCount += 1
  }
}

@MainActor
private final class SuspendedAuthenticator: DeviceOwnerAuthenticating {
  private var continuation: CheckedContinuation<AuthenticationResult, Never>?

  func authenticate(reason: String) async -> AuthenticationResult {
    await withCheckedContinuation { continuation in
      self.continuation = continuation
    }
  }

  func cancel() {}

  func resolve(with result: AuthenticationResult) {
    continuation?.resume(returning: result)
    continuation = nil
  }
}

private final class StubSecureStorage: SecureStoragePreparing {
  private let error: Error?
  private(set) var preparationCount = 0

  init(error: Error? = nil) {
    self.error = error
  }

  func prepare() throws {
    preparationCount += 1
    if let error {
      throw error
    }
  }
}

private enum SyntheticError: Error {
  case failed
}

private final class StubPasscodeStore: AppPasscodeStoring, @unchecked Sendable {
  private var passcode: String?

  init(passcode: String? = nil) {
    self.passcode = passcode
  }

  var isConfigured: Bool {
    passcode != nil
  }

  func set(_ passcode: String) throws {
    self.passcode = passcode
  }

  func verify(_ passcode: String, now: Date) throws -> AppPasscodeVerification {
    self.passcode == passcode ? .success : .incorrect(remainingAttempts: 4)
  }

  func remove() throws {
    passcode = nil
  }
}
