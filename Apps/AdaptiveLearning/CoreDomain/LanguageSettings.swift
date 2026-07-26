import Foundation

final class LanguageSettings: ObservableObject {
  enum StorageKey: String, CaseIterable {
    case uiLocale = "language.uiLocale"
    case contentLanguage = "language.contentLanguage"
    case answerLanguage = "language.answerLanguage"
    case feedbackLanguage = "language.feedbackLanguage"
  }

  @Published var uiLocale: AppLanguage
  @Published var contentLanguage: LearningLanguagePreference
  @Published var answerLanguage: LearningLanguagePreference
  @Published var feedbackLanguage: LearningLanguagePreference

  init(defaults: UserDefaults = .standard) {
    // Phase 15 removes the legacy plaintext preference mirror. Defaults are
    // shown only on the locked launch surface; the authenticated encrypted
    // AppSettings record is applied immediately after protected storage opens.
    Self.reset(defaults: defaults)
    uiLocale = .english
    contentLanguage = .english
    answerLanguage = .english
    feedbackLanguage = .english
  }

  static func reset(defaults: UserDefaults = .standard) {
    for key in StorageKey.allCases {
      defaults.removeObject(forKey: key.rawValue)
    }
  }

  func apply(_ settings: AppSettings) {
    uiLocale = settings.interfaceLanguage
    contentLanguage = settings.contentLanguage
    answerLanguage = settings.answerLanguage
    feedbackLanguage = settings.feedbackLanguage
  }

  var recognitionLanguages: [AppLanguage] {
    var languages: [AppLanguage] = []
    for language in [answerLanguage.explicitLanguage, contentLanguage.explicitLanguage].compactMap({
      $0
    }) where !languages.contains(language) {
      languages.append(language)
    }
    if answerLanguage == .automatic || contentLanguage == .automatic {
      for language in AppLanguage.allCases where !languages.contains(language) {
        languages.append(language)
      }
    }
    return languages
  }

  func resolvedContentLanguage(for text: String) -> AppLanguage {
    AppLanguage.inferredContentLanguage(
      for: text,
      fallback: contentLanguage.explicitLanguage ?? .english
    )
  }

  func resolvedAnswerLanguage(for text: String, contentText: String = "") -> AppLanguage {
    answerLanguage.resolvedLanguage(
      for: text,
      fallback: resolvedContentLanguage(for: contentText)
    )
  }

  func resolvedFeedbackLanguage(answerText: String, contentText: String) -> AppLanguage {
    feedbackLanguage.resolvedLanguage(
      for: answerText,
      fallback: resolvedContentLanguage(for: contentText)
    )
  }

}
