import SwiftUI

@main
struct AdaptiveLearningApp: App {
  @StateObject private var languageSettings = LanguageSettings()
  @StateObject private var securitySettings = SecuritySettings()
  @StateObject private var lockController: AppLockController
  @State private var selectedSection: AppSection = .today

  init() {
    _lockController = StateObject(
      wrappedValue: AppLockController(
        authenticator: Self.makeAuthenticator(),
        secureStorage: SecureStorageBootstrapper()
      )
    )
  }

  var body: some Scene {
    WindowGroup {
      SecureRootView(
        selection: $selectedSection,
        allowsAutomaticUnlock: Self.allowsAutomaticUnlock
      )
      .id(languageSettings.uiLocale)
      .environmentObject(languageSettings)
      .environmentObject(securitySettings)
      .environmentObject(lockController)
      .environment(\.locale, languageSettings.uiLocale.locale)
      .environment(\.layoutDirection, languageSettings.uiLocale.layoutDirection)
    }
  }

  @MainActor
  private static func makeAuthenticator() -> DeviceOwnerAuthenticating {
    #if DEBUG && targetEnvironment(simulator)
      let arguments = ProcessInfo.processInfo.arguments
      if arguments.contains("--ui-testing-authentication-succeeds") {
        return DebugAuthenticationClient(outcome: .success)
      }
      if arguments.contains("--ui-testing-authentication-cancels") {
        return DebugAuthenticationClient(outcome: .failure(.cancelled))
      }
      if arguments.contains("--ui-testing-authentication-fails") {
        return DebugAuthenticationClient(outcome: .failure(.failed))
      }
    #endif

    return LocalAuthenticationClient()
  }

  private static var allowsAutomaticUnlock: Bool {
    #if DEBUG && targetEnvironment(simulator)
      let processInfo = ProcessInfo.processInfo
      let arguments = processInfo.arguments
      if arguments.contains("--ui-testing-disable-auto-unlock") {
        return false
      }
      if arguments.contains("--ui-testing-authentication-succeeds")
        || arguments.contains("--ui-testing-authentication-cancels")
        || arguments.contains("--ui-testing-authentication-fails")
      {
        return true
      }
      if processInfo.environment["XCTestConfigurationFilePath"] != nil {
        return false
      }
    #endif

    return true
  }
}
