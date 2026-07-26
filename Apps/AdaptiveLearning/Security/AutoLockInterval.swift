import Foundation

enum AutoLockInterval: Int, CaseIterable, Codable, Identifiable, Sendable {
  case thirtySeconds = 30
  case oneMinute = 60
  case fiveMinutes = 300
  case fifteenMinutes = 900

  var id: Self { self }

  var duration: TimeInterval {
    TimeInterval(rawValue)
  }

  func title(language: AppLanguage) -> String {
    switch self {
    case .thirtySeconds:
      L10n.string(.autoLockThirtySeconds, language: language)
    case .oneMinute:
      L10n.string(.autoLockOneMinute, language: language)
    case .fiveMinutes:
      L10n.string(.autoLockFiveMinutes, language: language)
    case .fifteenMinutes:
      L10n.string(.autoLockFifteenMinutes, language: language)
    }
  }
}
