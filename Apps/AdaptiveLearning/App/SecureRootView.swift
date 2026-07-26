import Combine
import SwiftUI

struct SecureRootView: View {
  @Environment(\.accessibilityReduceMotion) private var reducesMotion
  @Environment(\.scenePhase) private var scenePhase
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var securitySettings: SecuritySettings
  @EnvironmentObject private var lockController: AppLockController
  @Binding var selection: AppSection

  let allowsAutomaticUnlock: Bool

  private let autoLockTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

  var body: some View {
    ZStack {
      if lockController.state == .unlocked {
        RootTabView(selection: $selection)
          .transition(.opacity)
      } else {
        LockScreenView()
          .transition(.opacity)
      }

      if lockController.isPrivacyShieldVisible {
        PrivacyShieldView()
          .zIndex(10)
      }
    }
    .animation(reducesMotion ? nil : .easeOut(duration: 0.15), value: lockController.state)
    .background(
      UserActivityMonitor {
        lockController.recordActivity()
      }
    )
    .onKeyPress(phases: [.down, .repeat]) { _ in
      lockController.recordActivity()
      return .ignored
    }
    .onReceive(autoLockTimer) { date in
      lockController.evaluateAutoLock(
        interval: securitySettings.autoLockInterval,
        at: date
      )
    }
    .onReceive(
      NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)
    ) {
      _ in
      lockController.prepareForInactivity()
    }
    .onReceive(
      NotificationCenter.default.publisher(
        for: UIApplication.protectedDataWillBecomeUnavailableNotification
      )
    ) { _ in
      lockController.lock(cause: .background, keepPrivacyShield: true)
    }
    .onChange(of: securitySettings.autoLockInterval) { _, _ in
      lockController.recordActivity()
    }
    .onChange(of: scenePhase, initial: true) { _, phase in
      handleScenePhase(phase)
    }
  }

  private func handleScenePhase(_ phase: ScenePhase) {
    switch phase {
    case .active:
      lockController.handleLifecycle(
        .active,
        autoLockInterval: securitySettings.autoLockInterval
      )
      guard allowsAutomaticUnlock else { return }
      Task {
        await lockController.requestAutomaticUnlock(
          reason: L10n.string(.authenticationReason, language: languageSettings.uiLocale)
        )
      }
    case .inactive:
      lockController.handleLifecycle(.inactive)
    case .background:
      lockController.handleLifecycle(.background)
    @unknown default:
      lockController.prepareForInactivity()
    }
  }
}
