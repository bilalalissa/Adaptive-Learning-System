import Foundation

enum AppSection: String, CaseIterable, Identifiable {
  case today
  case session
  case library
  case progress
  case settings

  var id: Self { self }

  var titleKey: LocalizedCopy {
    switch self {
    case .today: .tabToday
    case .session: .tabSession
    case .library: .tabLibrary
    case .progress: .tabProgress
    case .settings: .tabSettings
    }
  }

  func title(language: AppLanguage) -> String {
    L10n.string(titleKey, language: language)
  }

  var systemImage: String {
    switch self {
    case .today: "sun.max"
    case .session: "square.and.pencil"
    case .library: "books.vertical"
    case .progress: "chart.line.uptrend.xyaxis"
    case .settings: "gearshape"
    }
  }

  var tabIdentifier: String {
    "tab.\(rawValue)"
  }

  var screenIdentifier: String {
    "screen.\(rawValue)"
  }
}
