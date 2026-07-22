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

  static func inferredContentLanguage(
    for text: String,
    fallback: AppLanguage
  ) -> AppLanguage {
    for scalar in text.unicodeScalars {
      switch scalar.value {
      case 0x0600...0x06FF, 0x0750...0x077F, 0x08A0...0x08FF,
        0xFB50...0xFDFF, 0xFE70...0xFEFF:
        return .arabic
      default:
        if CharacterSet.letters.contains(scalar) {
          return .english
        }
      }
    }
    return fallback
  }
}

enum LearningLanguagePreference: String, CaseIterable, Codable, Identifiable, Sendable {
  case automatic = "auto"
  case english = "en"
  case arabic = "ar"

  var id: Self { self }

  var explicitLanguage: AppLanguage? {
    switch self {
    case .automatic: nil
    case .english: .english
    case .arabic: .arabic
    }
  }

  var recognitionLanguages: [AppLanguage] {
    explicitLanguage.map { [$0] } ?? AppLanguage.allCases
  }

  func displayName(uiLanguage: AppLanguage) -> String {
    switch self {
    case .automatic: L10n.string(.languageAutomatic, language: uiLanguage)
    case .english: AppLanguage.english.displayName(uiLanguage: uiLanguage)
    case .arabic: AppLanguage.arabic.displayName(uiLanguage: uiLanguage)
    }
  }

  func resolvedLanguage(
    for text: String,
    fallback: AppLanguage = .english
  ) -> AppLanguage {
    explicitLanguage
      ?? AppLanguage.inferredContentLanguage(for: text, fallback: fallback)
  }
}
