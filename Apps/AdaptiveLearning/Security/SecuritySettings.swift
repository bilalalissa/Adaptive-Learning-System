import Foundation

final class SecuritySettings: ObservableObject {
  static let storageKey = "security.autoLockInterval"

  @Published var autoLockInterval: AutoLockInterval {
    didSet {
      defaults.set(autoLockInterval.rawValue, forKey: Self.storageKey)
    }
  }

  private let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults

    if ProcessInfo.processInfo.arguments.contains("--reset-security-settings") {
      Self.reset(defaults: defaults)
    }

    let storedValue = defaults.integer(forKey: Self.storageKey)
    autoLockInterval = AutoLockInterval(rawValue: storedValue) ?? .oneMinute
  }

  static func reset(defaults: UserDefaults = .standard) {
    defaults.removeObject(forKey: storageKey)
  }

  func apply(_ settings: AppSettings) {
    autoLockInterval = settings.autoLockInterval
  }
}
