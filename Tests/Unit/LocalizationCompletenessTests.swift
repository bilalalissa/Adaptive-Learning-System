import XCTest

@testable import AdaptiveLearning

final class LocalizationCompletenessTests: XCTestCase {
  func testEveryDeclaredKeyHasEnglishAndArabicValues() {
    for language in AppLanguage.allCases {
      for key in LocalizedCopy.allCases {
        let value = L10n.string(key, language: language)

        XCTAssertFalse(value.isEmpty, "Empty \(language.rawValue) value for \(key.rawValue)")
        XCTAssertNotEqual(
          value,
          key.rawValue,
          "Missing \(language.rawValue) value for \(key.rawValue)"
        )
      }
    }
  }

  func testSyntheticMixedLanguageContentIsInvariantAcrossUILocales() {
    XCTAssertEqual(
      L10n.string(.sampleEnglishContent, language: .english),
      "This is sample learning content in English."
    )
    XCTAssertEqual(
      L10n.string(.sampleArabicContent, language: .arabic),
      "هذا مثال لمحتوى تعليمي باللغة العربية."
    )
  }
}
