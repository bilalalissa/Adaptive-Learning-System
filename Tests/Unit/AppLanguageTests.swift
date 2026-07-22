import SwiftUI
import XCTest

@testable import AdaptiveLearning

final class AppLanguageTests: XCTestCase {
  func testEachLanguageProvidesItsExpectedDirection() {
    XCTAssertEqual(AppLanguage.english.layoutDirection, .leftToRight)
    XCTAssertEqual(AppLanguage.arabic.layoutDirection, .rightToLeft)
  }

  func testTextUsesItsOwnSemanticLeadingEdge() {
    XCTAssertEqual(AppLanguage.english.textAlignment, .leading)
    XCTAssertEqual(AppLanguage.arabic.textAlignment, .leading)
  }

  func testContentDirectionUsesTheFirstStrongScriptInsteadOfInterfaceLanguage() {
    XCTAssertEqual(
      AppLanguage.inferredContentLanguage(for: "Evidence • دليل", fallback: .arabic),
      .english
    )
    XCTAssertEqual(
      AppLanguage.inferredContentLanguage(for: "دليل • Evidence", fallback: .english),
      .arabic
    )
    XCTAssertEqual(
      AppLanguage.inferredContentLanguage(for: "123", fallback: .arabic),
      .arabic
    )
  }

  func testAutomaticPreferenceDetectsEachTextWhileExplicitChoicesRemainStable() {
    XCTAssertEqual(
      LearningLanguagePreference.automatic.resolvedLanguage(for: "retrieval practice"),
      .english
    )
    XCTAssertEqual(
      LearningLanguagePreference.automatic.resolvedLanguage(for: "ممارسة الاسترجاع"),
      .arabic
    )
    XCTAssertEqual(
      LearningLanguagePreference.english.resolvedLanguage(for: "ممارسة الاسترجاع"),
      .english
    )
    XCTAssertEqual(
      LearningLanguagePreference.arabic.resolvedLanguage(for: "retrieval practice"),
      .arabic
    )
  }

  func testAutomaticRecognitionRequestsBothSupportedLearningLanguages() {
    XCTAssertEqual(
      LearningLanguagePreference.automatic.recognitionLanguages,
      [.english, .arabic]
    )
    XCTAssertEqual(LearningLanguagePreference.english.recognitionLanguages, [.english])
    XCTAssertEqual(LearningLanguagePreference.arabic.recognitionLanguages, [.arabic])
  }
}
