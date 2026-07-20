import XCTest

@testable import AdaptiveLearning

final class SecuritySettingsTests: XCTestCase {
  func testDefaultAutoLockIsOneMinute() {
    let defaults = makeDefaults()

    XCTAssertEqual(SecuritySettings(defaults: defaults).autoLockInterval, .oneMinute)
  }

  func testAutoLockChoicePersists() {
    let defaults = makeDefaults()
    let settings = SecuritySettings(defaults: defaults)

    settings.autoLockInterval = .fifteenMinutes

    XCTAssertEqual(SecuritySettings(defaults: defaults).autoLockInterval, .fifteenMinutes)
  }

  func testInvalidStoredValueFallsBackToSecureDefault() {
    let defaults = makeDefaults()
    defaults.set(99_999, forKey: SecuritySettings.storageKey)

    XCTAssertEqual(SecuritySettings(defaults: defaults).autoLockInterval, .oneMinute)
  }

  func testAllIntervalsAreBoundedAndPositive() {
    XCTAssertEqual(AutoLockInterval.allCases.map(\.duration), [30, 60, 300, 900])
  }

  private func makeDefaults() -> UserDefaults {
    let suiteName = "SecuritySettingsTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
  }
}
