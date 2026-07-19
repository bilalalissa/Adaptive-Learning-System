import Foundation

enum LocalizedCopy: String, CaseIterable {
  case appName = "app.name"
  case buildInformation = "app.build_information"
  case offlineStatus = "app.offline_status"
  case tabToday = "tab.today"
  case tabSession = "tab.session"
  case tabLibrary = "tab.library"
  case tabProgress = "tab.progress"
  case tabSettings = "tab.settings"
  case todayPlaceholder = "placeholder.today"
  case sessionPlaceholder = "placeholder.session"
  case libraryPlaceholder = "placeholder.library"
  case progressPlaceholder = "placeholder.progress"
  case interfaceSection = "settings.interface.section"
  case interfaceFooter = "settings.interface.footer"
  case uiLanguage = "settings.ui_language"
  case learningLanguagesSection = "settings.learning_languages.section"
  case learningLanguagesFooter = "settings.learning_languages.footer"
  case contentLanguage = "settings.content_language"
  case answerLanguage = "settings.answer_language"
  case feedbackLanguage = "settings.feedback_language"
  case languageEnglish = "language.english"
  case languageArabic = "language.arabic"
  case mixedContentPreview = "settings.mixed_content_preview"
  case mixedContentFooter = "settings.mixed_content_footer"
  case sampleEnglishContent = "sample.content.english"
  case sampleArabicContent = "sample.content.arabic"
}

enum L10n {
  static func string(
    _ key: LocalizedCopy,
    language: AppLanguage,
    bundle: Bundle = .main
  ) -> String {
    guard
      let localizationPath = bundle.path(forResource: language.rawValue, ofType: "lproj"),
      let localizationBundle = Bundle(path: localizationPath)
    else {
      return bundle.localizedString(
        forKey: key.rawValue,
        value: key.rawValue,
        table: "Localizable"
      )
    }

    return localizationBundle.localizedString(
      forKey: key.rawValue,
      value: key.rawValue,
      table: "Localizable"
    )
  }
}
