import SwiftUI

struct FeaturePlaceholderView: View {
  let title: String
  let systemImage: String
  let message: String

  var body: some View {
    NavigationStack {
      ContentUnavailableView(
        title,
        systemImage: systemImage,
        description: Text(message)
      )
      .accessibilityIdentifier("screen.\(title.lowercased())")
      .navigationTitle(title)
    }
  }
}
