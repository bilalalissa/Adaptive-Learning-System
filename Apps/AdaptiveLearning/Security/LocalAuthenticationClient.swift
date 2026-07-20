import LocalAuthentication

@MainActor
final class LocalAuthenticationClient: DeviceOwnerAuthenticating {
  private var activeContext: LAContext?

  func authenticate(reason: String) async -> AuthenticationResult {
    cancel()

    let context = LAContext()
    activeContext = context

    var authorizationError: NSError?
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authorizationError) else {
      activeContext = nil
      return .failure(Self.map(error: authorizationError))
    }

    do {
      let authenticated = try await context.evaluatePolicy(
        .deviceOwnerAuthentication,
        localizedReason: reason
      )
      if activeContext === context {
        activeContext = nil
      }
      return authenticated ? .success : .failure(.failed)
    } catch {
      if activeContext === context {
        activeContext = nil
      }
      return .failure(Self.map(error: error as NSError))
    }
  }

  func cancel() {
    activeContext?.invalidate()
    activeContext = nil
  }

  private static func map(error: NSError?) -> AuthenticationFailure {
    guard
      let error,
      error.domain == LAError.errorDomain,
      let code = LAError.Code(rawValue: error.code)
    else {
      return .unavailable
    }

    switch code {
    case .userCancel, .userFallback:
      return .cancelled
    case .systemCancel, .appCancel, .invalidContext:
      return .interrupted
    case .authenticationFailed:
      return .failed
    case .passcodeNotSet:
      return .passcodeNotSet
    case .biometryNotAvailable, .biometryNotEnrolled, .biometryLockout,
      .touchIDNotAvailable, .touchIDNotEnrolled, .touchIDLockout,
      .notInteractive, .companionNotAvailable:
      return .unavailable
    default:
      return .unavailable
    }
  }
}
