import SwiftUI

struct SettingsView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var securitySettings: SecuritySettings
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
