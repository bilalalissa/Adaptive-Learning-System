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

  @Published var contentLanguage: AppLanguage {
    didSet { persist(contentLanguage, for: .contentLanguage) }
  }

  @Published var answerLanguage: AppLanguage {
    didSet { persist(answerLanguage, for: .answerLanguage) }
  }

  @Published var feedbackLanguage: AppLanguage {
    didSet { persist(feedbackLanguage, for: .feedbackLanguage) }
  }

  private let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults

    if ProcessInfo.processInfo.arguments.contains("--reset-language-settings") {
      Self.reset(defaults: defaults)
    }

    uiLocale = Self.restore(.uiLocale, defaults: defaults)
    contentLanguage = Self.restore(.contentLanguage, defaults: defaults)
    answerLanguage = Self.restore(.answerLanguage, defaults: defaults)
    feedbackLanguage = Self.restore(.feedbackLanguage, defaults: defaults)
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

  private static func restore(_ key: StorageKey, defaults: UserDefaults) -> AppLanguage {
    guard
      let storedValue = defaults.string(forKey: key.rawValue),
      let language = AppLanguage(rawValue: storedValue)
    else {
      return .english
    }

    return language
  }

  private func persist(_ language: AppLanguage, for key: StorageKey) {
    defaults.set(language.rawValue, forKey: key.rawValue)
  }
}
