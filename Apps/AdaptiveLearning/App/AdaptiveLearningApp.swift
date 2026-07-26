import SwiftUI
import UIKit

@main
struct AdaptiveLearningApp: App {
  @StateObject private var languageSettings = LanguageSettings()
  @StateObject private var securitySettings = SecuritySettings()
  @StateObject private var persistenceController = PersistenceController()
  @StateObject private var lockController: AppLockController
  #if RENEWAL_BRIDGE_ENABLED
    @StateObject private var renewalBridgeController = RenewalBridgeController()
  #endif
  @State private var selectedSection: AppSection = .today

  init() {
    _lockController = StateObject(
      wrappedValue: AppLockController(
        authenticator: Self.makeAuthenticator(),
        secureStorage: SecureStorageBootstrapper(),
        passcodeStore: AppPasscodeStore()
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
      .environmentObject(persistenceController)
      .environmentObject(lockController)
      #if RENEWAL_BRIDGE_ENABLED
        .environmentObject(renewalBridgeController)
      #endif
      .environment(\.locale, languageSettings.uiLocale.locale)
      .environment(\.layoutDirection, languageSettings.uiLocale.layoutDirection)
      .onChange(of: lockController.state, initial: true) { _, state in
        guard state == .unlocked else { return }
        preparePersistence()
      }
      .onReceive(
        NotificationCenter.default.publisher(
          for: UIApplication.protectedDataDidBecomeAvailableNotification
        )
      ) { _ in
        guard lockController.state == .unlocked else { return }
        preparePersistence()
      }
      .onChange(of: languageSettings.uiLocale) { _, _ in
        persistCurrentSettings()
      }
      .onChange(of: languageSettings.contentLanguage) { _, _ in
        persistCurrentSettings()
      }
      .onChange(of: languageSettings.answerLanguage) { _, _ in
        persistCurrentSettings()
      }
      .onChange(of: languageSettings.feedbackLanguage) { _, _ in
        persistCurrentSettings()
      }
      .onChange(of: securitySettings.autoLockInterval) { _, _ in
        persistCurrentSettings()
      }
      .onOpenURL { url in
        selectedSection = .library
        Task {
          await persistenceController.previewLearningPackFile(at: url)
        }
      }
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

  private func persistCurrentSettings() {
    Task {
      await persistenceController.persistCurrentSettings(
        languageSettings: languageSettings,
        securitySettings: securitySettings
      )
    }
  }

  private func preparePersistence() {
    Task {
      await persistenceController.prepareIfNeeded(
        languageSettings: languageSettings,
        securitySettings: securitySettings
      )
    }
  }
}
