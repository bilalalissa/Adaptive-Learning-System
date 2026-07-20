import SwiftUI

enum AppLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
  case english = "en"
  case arabic = "ar"

  var id: Self { self }

  var locale: Locale {
    Locale(identifier: rawValue)
  }

  var layoutDirection: LayoutDirection {
    switch self {
    case .english: .leftToRight
    case .arabic: .rightToLeft
    }
  }

  var textAlignment: TextAlignment {
    .leading
  }

  func displayName(uiLanguage: AppLanguage) -> String {
    switch self {
    case .english: L10n.string(.languageEnglish, language: uiLanguage)
    case .arabic: L10n.string(.languageArabic, language: uiLanguage)
    }
  }
}
