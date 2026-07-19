import SwiftUI

struct FeaturePlaceholderView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings

  let section: AppSection
  let systemImage: String
  let messageKey: LocalizedCopy

  var body: some View {
    NavigationStack {
      ContentUnavailableView(
        section.title(language: languageSettings.uiLocale),
        systemImage: systemImage,
        description: Text(L10n.string(messageKey, language: languageSettings.uiLocale))
      )
      .accessibilityIdentifier(section.screenIdentifier)
      .navigationTitle(section.title(language: languageSettings.uiLocale))
    }
  }
}
