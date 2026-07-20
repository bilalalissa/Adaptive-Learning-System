import SwiftUI

struct SettingsView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var securitySettings: SecuritySettings
  @EnvironmentObject private var persistenceController: PersistenceController
  @EnvironmentObject private var lockController: AppLockController

  var body: some View {
    NavigationStack {
      Form {
        Section {
          languagePicker(
            title: .uiLanguage,
            selection: $languageSettings.uiLocale,
            identifier: "settings.uiLocale"
          )
        } header: {
          Text(L10n.string(.interfaceSection, language: languageSettings.uiLocale))
        } footer: {
          Text(L10n.string(.interfaceFooter, language: languageSettings.uiLocale))
        }

        Section {
          languagePicker(
            title: .contentLanguage,
            selection: $languageSettings.contentLanguage,
            identifier: "settings.contentLanguage"
          )
          languagePicker(
            title: .answerLanguage,
            selection: $languageSettings.answerLanguage,
            identifier: "settings.answerLanguage"
          )
          languagePicker(
            title: .feedbackLanguage,
            selection: $languageSettings.feedbackLanguage,
            identifier: "settings.feedbackLanguage"
          )
        } header: {
          Text(L10n.string(.learningLanguagesSection, language: languageSettings.uiLocale))
        } footer: {
          Text(L10n.string(.learningLanguagesFooter, language: languageSettings.uiLocale))
        }

        Section {
          Picker(
            L10n.string(.autoLockPicker, language: languageSettings.uiLocale),
            selection: $securitySettings.autoLockInterval
          ) {
            ForEach(AutoLockInterval.allCases) { interval in
              Text(interval.title(language: languageSettings.uiLocale))
                .tag(interval)
            }
          }
          .accessibilityIdentifier("settings.autoLockInterval")

          Button {
            lockController.lock(cause: .manual)
          } label: {
            Label(
              L10n.string(.lockNowAction, language: languageSettings.uiLocale),
              systemImage: SemanticIcon.lock.systemName
            )
          }
          .accessibilityIdentifier("settings.lockNow")
        } header: {
          Text(L10n.string(.secureAccessSection, language: languageSettings.uiLocale))
        } footer: {
          Text(L10n.string(.secureAccessFooter, language: languageSettings.uiLocale))
        }

        persistenceSection

        Section {
          VStack(spacing: 12) {
            DirectionalText(
              text: L10n.string(.sampleEnglishContent, language: .english),
              language: .english,
              identifier: "preview.english"
            )

            Divider()

            DirectionalText(
              text: L10n.string(.sampleArabicContent, language: .arabic),
              language: .arabic,
              identifier: "preview.arabic"
            )
          }
          .accessibilityElement(children: .contain)
        } header: {
          Text(L10n.string(.mixedContentPreview, language: languageSettings.uiLocale))
        } footer: {
          Text(L10n.string(.mixedContentFooter, language: languageSettings.uiLocale))
        }
      }
      .navigationTitle(AppSection.settings.title(language: languageSettings.uiLocale))
      .accessibilityIdentifier(AppSection.settings.screenIdentifier)
    }
  }

  @ViewBuilder
  private var persistenceSection: some View {
    Section {
      switch persistenceController.state {
      case .idle, .preparing:
        Label(
          L10n.string(.persistencePreparing, language: languageSettings.uiLocale),
          systemImage: "hourglass"
        )
      case .failed:
        Label(
          L10n.string(.persistenceUnavailable, language: languageSettings.uiLocale),
          systemImage: "exclamationmark.triangle"
        )
        .foregroundStyle(.red)
        .accessibilityIdentifier("settings.persistenceUnavailable")
      case .ready:
        Label(
          String(
            format: L10n.string(.persistenceReady, language: languageSettings.uiLocale),
            persistenceController.schemaVersion ?? 0
          ),
          systemImage: "externaldrive.fill.badge.checkmark"
        )
        .accessibilityIdentifier("settings.persistenceReady")

        if let token = persistenceController.checkpointToken,
          let checkpoint = persistenceController.checkpoint
        {
          Text(
            String(
              format: L10n.string(.persistenceCheckpoint, language: languageSettings.uiLocale),
              token,
              checkpoint.checkpointSequence
            )
          )
          .textSelection(.enabled)
          .accessibilityIdentifier("settings.persistenceToken")
        } else {
          Text(L10n.string(.persistenceNoCheckpoint, language: languageSettings.uiLocale))
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("settings.persistenceNoCheckpoint")
        }

        Text(
          String(
            format: L10n.string(.persistenceGeneration, language: languageSettings.uiLocale),
            persistenceController.writeGeneration
          )
        )
        .font(.footnote.monospacedDigit())
        .foregroundStyle(.secondary)

        Button {
          Task {
            await persistenceController.saveSyntheticCheckpoint(
              languageSettings: languageSettings,
              securitySettings: securitySettings
            )
          }
        } label: {
          Label(
            L10n.string(.persistenceSave, language: languageSettings.uiLocale),
            systemImage: "square.and.arrow.down"
          )
        }
        .accessibilityIdentifier("settings.persistenceSave")

        Button {
          Task {
            await persistenceController.exportSyntheticSnapshot()
          }
        } label: {
          Label(
            L10n.string(.persistenceExport, language: languageSettings.uiLocale),
            systemImage: SemanticIcon.exportAction.systemName
          )
        }
        .disabled(persistenceController.checkpoint == nil)
        .accessibilityIdentifier("settings.persistenceExport")

        if let snapshotFilename = persistenceController.snapshotFilename {
          Text(
            String(
              format: L10n.string(.persistenceSnapshot, language: languageSettings.uiLocale),
              snapshotFilename
            )
          )
          .font(.footnote)
          .foregroundStyle(.secondary)
          .accessibilityIdentifier("settings.persistenceSnapshot")
        }

        if persistenceController.checkpoint != nil {
          Button(role: .destructive) {
            Task {
              await persistenceController.resetSyntheticCheckpoint()
            }
          } label: {
            Label(
              L10n.string(.persistenceReset, language: languageSettings.uiLocale),
              systemImage: "trash"
            )
          }
          .accessibilityIdentifier("settings.persistenceReset")
        }
      }
    } header: {
      Text(L10n.string(.persistenceSection, language: languageSettings.uiLocale))
    } footer: {
      Text(L10n.string(.persistenceFooter, language: languageSettings.uiLocale))
    }
  }

  private func languagePicker(
    title: LocalizedCopy,
    selection: Binding<AppLanguage>,
    identifier: String
  ) -> some View {
    Picker(
      L10n.string(title, language: languageSettings.uiLocale),
      selection: selection
    ) {
      ForEach(AppLanguage.allCases) { language in
        Text(language.displayName(uiLanguage: languageSettings.uiLocale))
          .tag(language)
      }
    }
    .accessibilityIdentifier(identifier)
  }
}
