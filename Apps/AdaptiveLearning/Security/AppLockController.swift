import Foundation

enum AppLifecyclePhase {
  case active
  case inactive
  case background
}

@MainActor
final class AppLockController: ObservableObject {
  enum State: Equatable {
    case locked
    case authenticating
    case unlocked
  }

  enum LockCause: Equatable {
    case launch
    case manual
    case timeout
    case background
    case storageFailure
  }

  enum SafeError: Equatable {
    case authentication(AuthenticationFailure)
    case incorrectPasscode(remainingAttempts: Int)
    case passcodeLocked(until: Date)
    case passcodeUnavailable
    case secureStorageUnavailable
  }

  enum PasscodeManagementResult: Equatable {
    case success
    case invalidFormat
    case mismatch
    case incorrect(remainingAttempts: Int)
    case locked(until: Date)
    case unavailable
  }

  @Published private(set) var state: State = .locked
  @Published private(set) var lockCause: LockCause = .launch
  @Published private(set) var safeError: SafeError?
  @Published private(set) var isPrivacyShieldVisible = false
  @Published private(set) var hasAppPasscode: Bool

  private let authenticator: DeviceOwnerAuthenticating
  private let secureStorage: SecureStoragePreparing
  private let passcodeStore: AppPasscodeStoring
  private let now: () -> Date
  private var lifecyclePhase: AppLifecyclePhase = .inactive
  private var lastActivityAt: Date?
  private var activeAttemptID: UUID?
  private var didAttemptAutomaticUnlock = false

  init(
    authenticator: DeviceOwnerAuthenticating,
    secureStorage: SecureStoragePreparing,
    passcodeStore: AppPasscodeStoring,
    now: @escaping () -> Date = Date.init
  ) {
    self.authenticator = authenticator
    self.secureStorage = secureStorage
    self.passcodeStore = passcodeStore
    hasAppPasscode = passcodeStore.isConfigured
    self.now = now
  }

  var isContentAccessible: Bool {
    state == .unlocked && lifecyclePhase == .active && !isPrivacyShieldVisible
  }

  func handleLifecycle(
    _ phase: AppLifecyclePhase,
    autoLockInterval: AutoLockInterval? = nil
  ) {
    lifecyclePhase = phase

    switch phase {
    case .active:
      if let autoLockInterval {
        evaluateAutoLock(interval: autoLockInterval)
      }
      isPrivacyShieldVisible = false
    case .inactive:
      isPrivacyShieldVisible = true
    case .background:
      isPrivacyShieldVisible = true
      lock(cause: .background, keepPrivacyShield: true)
    }
  }

  func prepareForInactivity() {
    guard lifecyclePhase != .background else { return }
    lifecyclePhase = .inactive
    isPrivacyShieldVisible = true
  }

  func requestAutomaticUnlock(reason: String) async {
    guard
      lockCause == .launch || lockCause == .background,
      !didAttemptAutomaticUnlock
    else {
      return
    }

    didAttemptAutomaticUnlock = true
    await requestUnlock(reason: reason)
  }

  func requestUnlock(reason: String) async {
    guard state == .locked, lifecyclePhase != .background else { return }

    let attemptID = UUID()
    activeAttemptID = attemptID
    safeError = nil
    state = .authenticating

    let result = await authenticator.authenticate(reason: reason)
    guard activeAttemptID == attemptID, lifecyclePhase != .background else { return }
    activeAttemptID = nil

    switch result {
    case .success:
      completeUnlock()
    case .failure(let failure):
      state = .locked
      safeError = .authentication(failure)
    }
  }

  func requestPasscodeUnlock(_ passcode: String) async {
    guard state == .locked, lifecyclePhase != .background, hasAppPasscode else { return }

    let attemptID = UUID()
    activeAttemptID = attemptID
    safeError = nil
    state = .authenticating
    let verification = await verifyPasscode(passcode)
    guard activeAttemptID == attemptID, lifecyclePhase != .background else { return }
    activeAttemptID = nil

    switch verification {
    case .success:
      completeUnlock()
    case .incorrect(let remainingAttempts):
      state = .locked
      safeError = .incorrectPasscode(remainingAttempts: remainingAttempts)
    case .locked(let until):
      state = .locked
      safeError = .passcodeLocked(until: until)
    case .invalidFormat, .mismatch, .unavailable:
      state = .locked
      safeError = .passcodeUnavailable
    }
  }

  func setAppPasscode(_ passcode: String, confirmation: String) async
    -> PasscodeManagementResult
  {
    guard AppPasscodeStore.isValid(passcode) else { return .invalidFormat }
    guard passcode == confirmation else { return .mismatch }

    let store = passcodeStore
    do {
      try await Task.detached(priority: .userInitiated) {
        try store.set(passcode)
      }.value
      hasAppPasscode = true
      return .success
    } catch {
      return .unavailable
    }
  }

  func verifyAppPasscode(_ passcode: String) async -> PasscodeManagementResult {
    await verifyPasscode(passcode)
  }

  func removeAppPasscode(currentPasscode: String) async -> PasscodeManagementResult {
    let verification = await verifyPasscode(currentPasscode)
    guard verification == .success else { return verification }

    let store = passcodeStore
    do {
      try await Task.detached(priority: .userInitiated) {
        try store.remove()
      }.value
      hasAppPasscode = false
      return .success
    } catch {
      return .unavailable
    }
  }

  func lock(cause: LockCause = .manual, keepPrivacyShield: Bool = false) {
    activeAttemptID = nil
    authenticator.cancel()
    state = .locked
    lockCause = cause
    lastActivityAt = nil
    safeError = nil
    didAttemptAutomaticUnlock = false
    isPrivacyShieldVisible = keepPrivacyShield || lifecyclePhase != .active
  }

  func recordActivity(at date: Date? = nil) {
    guard state == .unlocked, lifecyclePhase == .active else { return }
    lastActivityAt = date ?? now()
  }

  func evaluateAutoLock(interval: AutoLockInterval, at date: Date? = nil) {
    guard
      state == .unlocked,
      lifecyclePhase == .active,
      let lastActivityAt
    else {
      return
    }

    let evaluationDate = date ?? now()
    guard evaluationDate.timeIntervalSince(lastActivityAt) >= interval.duration else { return }
    lock(cause: .timeout)
  }

  private func completeUnlock() {
    do {
      try secureStorage.prepare()
      state = .unlocked
      lastActivityAt = now()
      safeError = nil
      isPrivacyShieldVisible = lifecyclePhase != .active
    } catch {
      state = .locked
      lockCause = .storageFailure
      safeError = .secureStorageUnavailable
    }
  }

  private func verifyPasscode(_ passcode: String) async -> PasscodeManagementResult {
    guard hasAppPasscode, AppPasscodeStore.isValid(passcode) else {
      return .invalidFormat
    }

    let store = passcodeStore
    let verificationDate = now()
    do {
      let result = try await Task.detached(priority: .userInitiated) {
        try store.verify(passcode, now: verificationDate)
      }.value
      switch result {
      case .success:
        return .success
      case .incorrect(let remainingAttempts):
        return .incorrect(remainingAttempts: remainingAttempts)
      case .locked(let until):
        return .locked(until: until)
      }
    } catch {
      return .unavailable
    }
  }
}
