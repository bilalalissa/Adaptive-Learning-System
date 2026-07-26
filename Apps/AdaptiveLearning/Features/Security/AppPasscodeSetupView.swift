import SwiftUI

struct AppPasscodeSetupView: View {
  enum Mode: String, Identifiable {
    case set
    case change
    case remove

    var id: String { rawValue }
  }

  private enum Stage {
    case current
    case new
    case confirm
  }

  @Environment(\.dismiss) private var dismiss
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var lockController: AppLockController

  let mode: Mode

  @State private var stage: Stage
  @State private var code = ""
  @State private var newCode = ""
  @State private var errorMessage = ""
  @State private var isWorking = false

  init(mode: Mode) {
    self.mode = mode
    _stage = State(initialValue: mode == .set ? .new : .current)
  }

  var body: some View {
    NavigationStack {
      VStack(spacing: 22) {
        Image(systemName: "lock.shield")
          .font(.system(size: 44))
          .foregroundStyle(.tint)
          .accessibilityHidden(true)

        Text(prompt)
          .font(.title2.bold())
          .multilineTextAlignment(.center)

        NumericCodePad(
          code: $code,
          length: AppPasscodeStore.requiredLength,
          masksDigits: true,
          accessibilityIdentifier: "passcode.setup.code",
          clearTitle: L10n.string(.numericCodeClear, language: languageSettings.uiLocale),
          deleteTitle: L10n.string(.numericCodeDelete, language: languageSettings.uiLocale),
          replacementHint: L10n.string(
            .numericCodeReplacementHint,
            language: languageSettings.uiLocale
          )
        )

        if !errorMessage.isEmpty {
          Text(errorMessage)
            .font(.callout)
            .foregroundStyle(.red)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier("passcode.setup.error")
        }

        Button {
          Task { await advance() }
        } label: {
          HStack {
            if isWorking {
              ProgressView()
                .controlSize(.small)
            }
            Text(primaryActionTitle)
          }
          .frame(maxWidth: 320)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(code.count != AppPasscodeStore.requiredLength || isWorking)
        .accessibilityIdentifier("passcode.setup.continue")

        Spacer(minLength: 0)
      }
      .padding(32)
      .navigationTitle(navigationTitle)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(L10n.string(.appPasscodeCancel, language: languageSettings.uiLocale)) {
            dismiss()
          }
        }
      }
    }
    .interactiveDismissDisabled(isWorking)
  }

  private var navigationTitle: String {
    let key: LocalizedCopy
    switch mode {
    case .set:
      key = .appPasscodeSet
    case .change:
      key = .appPasscodeChange
    case .remove:
      key = .appPasscodeRemove
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private var prompt: String {
    let key: LocalizedCopy
    switch stage {
    case .current:
      key = .appPasscodeCurrent
    case .new:
      key = .appPasscodeNew
    case .confirm:
      key = .appPasscodeConfirm
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private var primaryActionTitle: String {
    let key: LocalizedCopy
    if mode == .remove, stage == .current {
      key = .appPasscodeRemove
    } else if stage == .confirm {
      key = .appPasscodeSave
    } else {
      key = .appPasscodeContinue
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func advance() async {
    guard !isWorking else { return }
    isWorking = true
    errorMessage = ""
    defer { isWorking = false }

    switch stage {
    case .current:
      if mode == .remove {
        let result = await lockController.removeAppPasscode(currentPasscode: code)
        handle(result, success: { dismiss() })
      } else {
        let result = await lockController.verifyAppPasscode(code)
        handle(result) {
          code = ""
          stage = .new
        }
      }
    case .new:
      newCode = code
      code = ""
      stage = .confirm
    case .confirm:
      let result = await lockController.setAppPasscode(newCode, confirmation: code)
      handle(result, success: { dismiss() })
    }
  }

  private func handle(
    _ result: AppLockController.PasscodeManagementResult,
    success: () -> Void
  ) {
    if result == .success {
      success()
      return
    }
    code = ""
    errorMessage = message(for: result)
  }

  private func message(for result: AppLockController.PasscodeManagementResult) -> String {
    let key: LocalizedCopy
    switch result {
    case .success:
      return ""
    case .invalidFormat:
      key = .appPasscodeInvalid
    case .mismatch:
      key = .appPasscodeMismatch
    case .incorrect(let remainingAttempts):
      return String(
        format: L10n.string(.appPasscodeIncorrect, language: languageSettings.uiLocale),
        Int64(remainingAttempts)
      )
    case .locked:
      key = .appPasscodeLocked
    case .unavailable:
      key = .appPasscodeUnavailable
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }
}
