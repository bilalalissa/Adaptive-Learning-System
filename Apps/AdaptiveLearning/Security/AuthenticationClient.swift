import Foundation

enum AuthenticationFailure: Equatable {
  case cancelled
  case interrupted
  case failed
  case unavailable
  case passcodeNotSet
}

enum AuthenticationResult: Equatable {
  case success
  case failure(AuthenticationFailure)
}

@MainActor
protocol DeviceOwnerAuthenticating: AnyObject {
  func authenticate(reason: String) async -> AuthenticationResult
  func cancel()
}
