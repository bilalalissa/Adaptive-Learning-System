import SwiftUI

@main
struct AdaptiveLearningApp: App {
  @StateObject private var languageSettings = LanguageSettings()
  @State private var selectedSection: AppSection = .today

  var body: some Scene {
    WindowGroup {
      RootTabView(selection: $selectedSection)
        .id(languageSettings.uiLocale)
        .environmentObject(languageSettings)
        .environment(\.locale, languageSettings.uiLocale.locale)
        .environment(\.layoutDirection, languageSettings.uiLocale.layoutDirection)
    }
  }
}
