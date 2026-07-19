import XCTest

@testable import AdaptiveLearning

final class LanguageSettingsTests: XCTestCase {
  private var defaults: UserDefaults!
  private var suiteName: String!

  override func setUp() {
    super.setUp()
    suiteName = "LanguageSettingsTests.\(UUID().uuidString)"
    defaults = UserDefaults(suiteName: suiteName)
  }

  override func tearDown() {
    defaults.removePersistentDomain(forName: suiteName)
    defaults = nil
    suiteName = nil
    super.tearDown()
  }

  func testDefaultsAreEnglishAndFieldsAreIndependent() {
    let settings = LanguageSettings(defaults: defaults)

    XCTAssertEqual(settings.uiLocale, .english)
    XCTAssertEqual(settings.contentLanguage, .english)
    XCTAssertEqual(settings.answerLanguage, .english)
    XCTAssertEqual(settings.feedbackLanguage, .english)

    settings.uiLocale = .arabic

    XCTAssertEqual(settings.uiLocale, .arabic)
    XCTAssertEqual(settings.contentLanguage, .english)
    XCTAssertEqual(settings.answerLanguage, .english)
    XCTAssertEqual(settings.feedbackLanguage, .english)
  }

  func testAllLanguageChoicesPersistAndRestore() {
    var settings: LanguageSettings? = LanguageSettings(defaults: defaults)
    settings?.uiLocale = .arabic
    settings?.contentLanguage = .english
    settings?.answerLanguage = .arabic
    settings?.feedbackLanguage = .arabic
    settings = nil

    let restored = LanguageSettings(defaults: defaults)

    XCTAssertEqual(restored.uiLocale, .arabic)
    XCTAssertEqual(restored.contentLanguage, .english)
    XCTAssertEqual(restored.answerLanguage, .arabic)
    XCTAssertEqual(restored.feedbackLanguage, .arabic)
  }

  func testInvalidStoredValuesFallBackToEnglish() {
    for key in LanguageSettings.StorageKey.allCases {
      defaults.set("unsupported", forKey: key.rawValue)
    }

    let settings = LanguageSettings(defaults: defaults)

    XCTAssertEqual(settings.uiLocale, .english)
    XCTAssertEqual(settings.contentLanguage, .english)
    XCTAssertEqual(settings.answerLanguage, .english)
    XCTAssertEqual(settings.feedbackLanguage, .english)
  }

  func testResetRemovesOnlyLanguagePreferences() {
    defaults.set("keep", forKey: "unrelated.preference")
    defaults.set(AppLanguage.arabic.rawValue, forKey: LanguageSettings.StorageKey.uiLocale.rawValue)

    LanguageSettings.reset(defaults: defaults)

    XCTAssertNil(defaults.string(forKey: LanguageSettings.StorageKey.uiLocale.rawValue))
    XCTAssertEqual(defaults.string(forKey: "unrelated.preference"), "keep")
  }
}
