import SwiftUI

struct DirectionalText: View {
  let text: String
  let language: AppLanguage
  let identifier: String

  var body: some View {
    HStack(spacing: 0) {
      if language == .arabic {
        Spacer(minLength: 0)
      }

      Text(text)
        .multilineTextAlignment(language.textAlignment)
        .environment(\.locale, language.locale)
        .environment(\.layoutDirection, language.layoutDirection)
        .accessibilityIdentifier(identifier)

      if language == .english {
        Spacer(minLength: 0)
      }
    }
    .environment(\.layoutDirection, .leftToRight)
  }
}
