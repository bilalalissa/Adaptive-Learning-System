import SwiftUI

struct LockScreenView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var lockController: AppLockController

  var body: some View {
    VStack(spacing: 22) {
      Image(systemName: "lock.shield")
        .font(.system(size: 64, weight: .medium))
        .foregroundStyle(.tint)
        .accessibilityHidden(true)

      VStack(spacing: 8) {
        Text(L10n.string(.appLockedTitle, language: languageSettings.uiLocale))
          .font(.largeTitle.bold())
          .accessibilityIdentifier("lock.title")

        Text(L10n.string(.appLockedMessage, language: languageSettings.uiLocale))
          .font(.body)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
      }

      if let safeError = lockController.safeError {
        Text(message(for: safeError))
          .font(.callout)
          .foregroundStyle(.red)
          .multilineTextAlignment(.center)
          .accessibilityIdentifier("lock.error")
      }

      Button {
        Task {
          await lockController.requestUnlock(
            reason: L10n.string(.authenticationReason, language: languageSettings.uiLocale)
          )
        }
      } label: {
        HStack(spacing: 10) {
          if lockController.state == .authenticating {
            ProgressView()
              .controlSize(.small)
          }
          Text(L10n.string(.unlockAction, language: languageSettings.uiLocale))
        }
        .frame(minWidth: 180)
      }
      .buttonStyle(.borderedProminent)
      .controlSize(.large)
      .disabled(lockController.state == .authenticating)
      .accessibilityIdentifier("lock.unlock")
    }
    .padding(40)
    .frame(maxWidth: 560)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(.systemGroupedBackground))
  }

  private func message(for error: AppLockController.SafeError) -> String {
    let key: LocalizedCopy
    switch error {
    case .secureStorageUnavailable:
      key = .secureStorageUnavailable
    case .authentication(let failure):
      switch failure {
      case .cancelled:
        key = .authenticationCancelled
      case .interrupted:
        key = .authenticationInterrupted
      case .failed:
        key = .authenticationFailed
      case .unavailable:
        key = .authenticationUnavailable
      case .passcodeNotSet:
        key = .passcodeRequired
      }
    }

    return L10n.string(key, language: languageSettings.uiLocale)
  }
}
