import SwiftUI

struct RootTabView: View {
  @State private var selection: AppSection = .today

  var body: some View {
    TabView(selection: $selection) {
      TodayView(buildInfo: .current)
        .tabItem {
          Label(AppSection.today.title, systemImage: AppSection.today.systemImage)
        }
        .tag(AppSection.today)
        .accessibilityIdentifier(AppSection.today.tabIdentifier)

      SessionView()
        .tabItem {
          Label(AppSection.session.title, systemImage: AppSection.session.systemImage)
        }
        .tag(AppSection.session)
        .accessibilityIdentifier(AppSection.session.tabIdentifier)

      LibraryView()
        .tabItem {
          Label(AppSection.library.title, systemImage: AppSection.library.systemImage)
        }
        .tag(AppSection.library)
        .accessibilityIdentifier(AppSection.library.tabIdentifier)

      ProgressView()
        .tabItem {
          Label(AppSection.progress.title, systemImage: AppSection.progress.systemImage)
        }
        .tag(AppSection.progress)
        .accessibilityIdentifier(AppSection.progress.tabIdentifier)

      SettingsView()
        .tabItem {
          Label(AppSection.settings.title, systemImage: AppSection.settings.systemImage)
        }
        .tag(AppSection.settings)
        .accessibilityIdentifier(AppSection.settings.tabIdentifier)
    }
  }
}
