import SwiftUI

struct PrivacyShieldView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings

  var body: some View {
    VStack(spacing: 16) {
      Image(systemName: "eye.slash.fill")
        .font(.system(size: 48, weight: .medium))
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)

      Text(L10n.string(.privacyShieldMessage, language: languageSettings.uiLocale))
        .font(.headline)
        .multilineTextAlignment(.center)
    }
    .padding(32)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(.regularMaterial)
    .background(Color(.systemBackground))
    .ignoresSafeArea()
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("privacy.shield")
  }
}
