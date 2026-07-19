import Foundation

enum AppSection: String, CaseIterable, Identifiable {
  case today
  case session
  case library
  case progress
  case settings

  var id: Self { self }

  var title: String {
    switch self {
    case .today: "Today"
    case .session: "Session"
    case .library: "Library"
    case .progress: "Progress"
    case .settings: "Settings"
    }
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
}
