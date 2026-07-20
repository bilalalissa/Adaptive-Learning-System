#if DEBUG && targetEnvironment(simulator)
  import Foundation

  @MainActor
  final class DebugAuthenticationClient: DeviceOwnerAuthenticating {
    enum Outcome {
      case success
      case failure(AuthenticationFailure)
    }

    private let outcome: Outcome

    init(outcome: Outcome) {
      self.outcome = outcome
    }

    func authenticate(reason: String) async -> AuthenticationResult {
      switch outcome {
      case .success:
        return .success
      case .failure(let failure):
        return .failure(failure)
      }
    }

    func cancel() {}
  }
#endif
