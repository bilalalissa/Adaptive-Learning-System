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
}
