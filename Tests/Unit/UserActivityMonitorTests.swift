import UIKit
import XCTest

@testable import AdaptiveLearning

@MainActor
final class UserActivityMonitorTests: XCTestCase {
  func testSoftwareKeyboardTextViewChangesCountAsActivity() {
    var activityCount = 0
    let attachment = ActivityAttachmentView {
      activityCount += 1
    }
    let textView = UITextView()

    NotificationCenter.default.post(
      name: UITextView.textDidChangeNotification,
      object: textView
    )

    XCTAssertEqual(activityCount, 1)
    withExtendedLifetime(attachment) {}
  }

  func testSoftwareKeyboardTextFieldChangesCountAsActivity() {
    var activityCount = 0
    let attachment = ActivityAttachmentView {
      activityCount += 1
    }
    let textField = UITextField()

    NotificationCenter.default.post(
      name: UITextField.textDidChangeNotification,
      object: textField
    )

    XCTAssertEqual(activityCount, 1)
    withExtendedLifetime(attachment) {}
  }
}
