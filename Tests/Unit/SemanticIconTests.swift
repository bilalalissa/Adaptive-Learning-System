import UIKit
import XCTest

@testable import AdaptiveLearning

final class SemanticIconTests: XCTestCase {
  func testRegistryContainsTheApprovedStableSemanticSet() {
    XCTAssertEqual(
      SemanticIcon.allCases.map(\.rawValue),
      [
        "today", "session", "library", "progress", "settings",
        "lock", "handwriting", "importAction", "exportAction",
      ]
    )
    XCTAssertEqual(Set(SemanticIcon.allCases.map(\.systemName)).count, SemanticIcon.allCases.count)
  }

  func testEverySemanticIconResolvesToAnAvailableSystemSymbol() {
    for icon in SemanticIcon.allCases {
      XCTAssertNotNil(UIImage(systemName: icon.systemName), icon.rawValue)
    }
  }

  func testEverySemanticIconHasEnglishAndArabicAccessibilityCopy() {
    for icon in SemanticIcon.allCases {
      XCTAssertFalse(icon.accessibilityLabel(language: .english).isEmpty, icon.rawValue)
      XCTAssertFalse(icon.accessibilityLabel(language: .arabic).isEmpty, icon.rawValue)
    }
  }

  func testNavigationUsesTheSemanticRegistry() {
    XCTAssertEqual(AppSection.allCases.map(\.semanticIcon), Array(SemanticIcon.allCases.prefix(5)))
  }
}
