import SwiftUI

struct LockScreenView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var lockController: AppLockController
  @State private var passcode = ""

  var body: some View {
    ScrollView {
      VStack(spacing: 22) {
        Image("BrandLock")
          .resizable()
          .scaledToFit()
          .frame(width: 112, height: 112)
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

        if lockController.hasAppPasscode {
          NumericCodePad(
            code: $passcode,
            length: AppPasscodeStore.requiredLength,
            masksDigits: true,
            accessibilityIdentifier: "lock.passcode",
            clearTitle: L10n.string(.numericCodeClear, language: languageSettings.uiLocale),
            deleteTitle: L10n.string(.numericCodeDelete, language: languageSettings.uiLocale),
            replacementHint: L10n.string(
              .numericCodeReplacementHint,
              language: languageSettings.uiLocale
            )
          )

          Button {
            let submittedPasscode = passcode
            passcode = ""
            Task {
              await lockController.requestPasscodeUnlock(submittedPasscode)
            }
          } label: {
            progressLabel(
              L10n.string(.appPasscodeUnlock, language: languageSettings.uiLocale)
            )
          }
          .buttonStyle(.borderedProminent)
          .controlSize(.large)
          .disabled(
            passcode.count != AppPasscodeStore.requiredLength
              || lockController.state == .authenticating
          )
          .accessibilityIdentifier("lock.passcode.unlock")
        }

        Button {
          Task {
            await lockController.requestUnlock(
              reason: L10n.string(.authenticationReason, language: languageSettings.uiLocale)
            )
          }
        } label: {
          progressLabel(
            lockController.hasAppPasscode
              ? L10n.string(.biometricUnlock, language: languageSettings.uiLocale)
              : L10n.string(.unlockAction, language: languageSettings.uiLocale)
          )
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(lockController.state == .authenticating)
        .accessibilityIdentifier("lock.unlock")
      }
      .padding(40)
      .frame(maxWidth: 560)
      .frame(maxWidth: .infinity, minHeight: 700)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(.systemGroupedBackground))
  }

  private func progressLabel(_ title: String) -> some View {
    HStack(spacing: 10) {
      if lockController.state == .authenticating {
        SwiftUI.ProgressView()
          .controlSize(.small)
      }
      Text(title)
    }
    .frame(minWidth: 220)
  }

  private func message(for error: AppLockController.SafeError) -> String {
    let key: LocalizedCopy
    switch error {
    case .secureStorageUnavailable:
      key = .secureStorageUnavailable
    case .incorrectPasscode(let remainingAttempts):
      return String(
        format: L10n.string(.appPasscodeIncorrect, language: languageSettings.uiLocale),
        Int64(remainingAttempts)
      )
    case .passcodeLocked:
      key = .appPasscodeLocked
    case .passcodeUnavailable:
      key = .appPasscodeUnavailable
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
