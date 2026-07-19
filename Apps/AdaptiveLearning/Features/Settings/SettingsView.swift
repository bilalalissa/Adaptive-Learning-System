import SwiftUI

struct SettingsView: View {
  var body: some View {
    FeaturePlaceholderView(
      title: AppSection.settings.title,
      systemImage: AppSection.settings.systemImage,
      message: "Language, privacy, and study preferences arrive in later approved phases."
    )
  }
}
