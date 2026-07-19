import SwiftUI

struct LibraryView: View {
  var body: some View {
    FeaturePlaceholderView(
      section: .library,
      systemImage: AppSection.library.systemImage,
      messageKey: .libraryPlaceholder
    )
  }
}
