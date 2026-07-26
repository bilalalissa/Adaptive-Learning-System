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

  func testLanguageChoicesAreNotMirroredIntoPlaintextDefaults() {
    var settings: LanguageSettings? = LanguageSettings(defaults: defaults)
    settings?.uiLocale = .arabic
    settings?.contentLanguage = .automatic
    settings?.answerLanguage = .automatic
    settings?.feedbackLanguage = .automatic
    settings = nil

    let restored = LanguageSettings(defaults: defaults)

    XCTAssertEqual(restored.uiLocale, .english)
    XCTAssertEqual(restored.contentLanguage, .english)
    XCTAssertEqual(restored.answerLanguage, .english)
    XCTAssertEqual(restored.feedbackLanguage, .english)
    for key in LanguageSettings.StorageKey.allCases {
      XCTAssertNil(defaults.object(forKey: key.rawValue))
    }
  }

  func testAutomaticPreferencesResolveTextDirectionFeedbackAndRecognitionLocally() {
    let settings = LanguageSettings(defaults: defaults)
    settings.contentLanguage = .automatic
    settings.answerLanguage = .automatic
    settings.feedbackLanguage = .automatic

    XCTAssertEqual(settings.resolvedContentLanguage(for: "English first"), .english)
    XCTAssertEqual(settings.resolvedContentLanguage(for: "العربية أولًا"), .arabic)
    XCTAssertEqual(
      settings.resolvedAnswerLanguage(for: "", contentText: "سؤال عربي"),
      .arabic
    )
    XCTAssertEqual(
      settings.resolvedAnswerLanguage(for: "English answer", contentText: "سؤال عربي"),
      .english
    )
    XCTAssertEqual(
      settings.resolvedFeedbackLanguage(answerText: "إجابة", contentText: "Question"),
      .arabic
    )
    XCTAssertEqual(settings.recognitionLanguages, [.english, .arabic])

    settings.contentLanguage = .english
    XCTAssertEqual(
      settings.resolvedContentLanguage(for: "محتوى عربي داخل حزمة مختلطة"),
      .arabic,
      "Explicit learning preference must not reverse an imported mixed-language block"
    )

    settings.contentLanguage = .arabic
    XCTAssertEqual(settings.recognitionLanguages, [.arabic, .english])
  }

  func testLegacyPlaintextPreferenceValuesAreRemovedAndIgnored() {
    defaults.set("ar", forKey: LanguageSettings.StorageKey.contentLanguage.rawValue)
    defaults.set("en", forKey: LanguageSettings.StorageKey.answerLanguage.rawValue)

    let settings = LanguageSettings(defaults: defaults)

    XCTAssertEqual(settings.contentLanguage, .english)
    XCTAssertEqual(settings.answerLanguage, .english)
    XCTAssertNil(
      defaults.object(forKey: LanguageSettings.StorageKey.contentLanguage.rawValue)
    )
    XCTAssertNil(
      defaults.object(forKey: LanguageSettings.StorageKey.answerLanguage.rawValue)
    )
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
