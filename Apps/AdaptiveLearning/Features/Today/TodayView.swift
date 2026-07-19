import SwiftUI

struct TodayView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let buildInfo: BuildInfo

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 24) {
          Image(systemName: "brain.head.profile")
            .font(.system(size: 64, weight: .medium))
            .foregroundStyle(.tint)
            .accessibilityHidden(true)

          VStack(spacing: 8) {
            Text(L10n.string(.appName, language: languageSettings.uiLocale))
              .font(.largeTitle.bold())
              .multilineTextAlignment(.center)
              .accessibilityIdentifier("app.name")

            Text(buildInfo.displayText(language: languageSettings.uiLocale))
              .font(.subheadline.monospacedDigit())
              .foregroundStyle(.secondary)
              .accessibilityIdentifier("app.build")
          }

          Label(
            BuildInfo.offlineStatus(language: languageSettings.uiLocale),
            systemImage: "wifi.slash"
          )
          .font(.headline)
          .foregroundStyle(.green)
          .padding(.horizontal, 18)
          .padding(.vertical, 12)
          .background(.green.opacity(0.12), in: Capsule())
          .accessibilityIdentifier("app.offlineStatus")

          VStack(spacing: 8) {
            Text(AppSection.today.title(language: languageSettings.uiLocale))
              .font(.title2.bold())
            Text(L10n.string(.todayPlaceholder, language: languageSettings.uiLocale))
              .foregroundStyle(.secondary)
              .multilineTextAlignment(.center)
          }
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("screen.today")
        }
        .frame(maxWidth: 640)
        .padding(32)
        .frame(maxWidth: .infinity)
      }
      .navigationTitle(AppSection.today.title(language: languageSettings.uiLocale))
    }
  }
}
