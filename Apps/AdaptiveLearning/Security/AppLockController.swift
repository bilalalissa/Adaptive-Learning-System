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
    case secureStorageUnavailable
  }

  @Published private(set) var state: State = .locked
  @Published private(set) var lockCause: LockCause = .launch
  @Published private(set) var safeError: SafeError?
  @Published private(set) var isPrivacyShieldVisible = false

  private let authenticator: DeviceOwnerAuthenticating
  private let secureStorage: SecureStoragePreparing
  private let now: () -> Date
  private var lifecyclePhase: AppLifecyclePhase = .inactive
  private var lastActivityAt: Date?
  private var activeAttemptID: UUID?
  private var didAttemptAutomaticUnlock = false

  init(
    authenticator: DeviceOwnerAuthenticating,
    secureStorage: SecureStoragePreparing,
    now: @escaping () -> Date = Date.init
  ) {
    self.authenticator = authenticator
    self.secureStorage = secureStorage
    self.now = now
  }

  var isContentAccessible: Bool {
    state == .unlocked && lifecyclePhase == .active && !isPrivacyShieldVisible
  }

  func handleLifecycle(_ phase: AppLifecyclePhase) {
    lifecyclePhase = phase

    switch phase {
    case .active:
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
    case .failure(let failure):
      state = .locked
      safeError = .authentication(failure)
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
}
