import Foundation

final class LanguageSettings: ObservableObject {
  enum StorageKey: String, CaseIterable {
    case uiLocale = "language.uiLocale"
    case contentLanguage = "language.contentLanguage"
    case answerLanguage = "language.answerLanguage"
    case feedbackLanguage = "language.feedbackLanguage"
  }

  @Published var uiLocale: AppLanguage {
    didSet { persist(uiLocale, for: .uiLocale) }
  }

  @Published var contentLanguage: LearningLanguagePreference {
    didSet { persist(contentLanguage, for: .contentLanguage) }
  }

  @Published var answerLanguage: LearningLanguagePreference {
    didSet { persist(answerLanguage, for: .answerLanguage) }
  }

  @Published var feedbackLanguage: LearningLanguagePreference {
    didSet { persist(feedbackLanguage, for: .feedbackLanguage) }
  }

  private let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults

    if ProcessInfo.processInfo.arguments.contains("--reset-language-settings") {
      Self.reset(defaults: defaults)
    }

    uiLocale = Self.restoreInterfaceLanguage(defaults: defaults)
    contentLanguage = Self.restoreLearningLanguage(.contentLanguage, defaults: defaults)
    answerLanguage = Self.restoreLearningLanguage(.answerLanguage, defaults: defaults)
    feedbackLanguage = Self.restoreLearningLanguage(.feedbackLanguage, defaults: defaults)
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

  private static func restoreInterfaceLanguage(defaults: UserDefaults) -> AppLanguage {
    guard
      let storedValue = defaults.string(forKey: StorageKey.uiLocale.rawValue),
      let language = AppLanguage(rawValue: storedValue)
    else {
      return .english
    }

    return language
  }

  private static func restoreLearningLanguage(
    _ key: StorageKey,
    defaults: UserDefaults
  ) -> LearningLanguagePreference {
    guard
      let storedValue = defaults.string(forKey: key.rawValue),
      let language = LearningLanguagePreference(rawValue: storedValue)
    else {
      return .english
    }

    return language
  }

  private func persist(_ language: AppLanguage, for key: StorageKey) {
    defaults.set(language.rawValue, forKey: key.rawValue)
  }

  private func persist(_ language: LearningLanguagePreference, for key: StorageKey) {
    defaults.set(language.rawValue, forKey: key.rawValue)
  }
}
