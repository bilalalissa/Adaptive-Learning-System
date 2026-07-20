import Foundation

enum SemanticIcon: String, CaseIterable {
  case today
  case session
  case library
  case progress
  case settings
  case lock
  case handwriting
  case importAction
  case exportAction

  var systemName: String {
    switch self {
    case .today: "sun.max"
    case .session: "square.and.pencil"
    case .library: "books.vertical"
    case .progress: "chart.line.uptrend.xyaxis"
    case .settings: "gearshape"
    case .lock: "lock.shield.fill"
    case .handwriting: "pencil.tip"
    case .importAction: "square.and.arrow.down"
    case .exportAction: "square.and.arrow.up"
    }
  }

  var labelKey: LocalizedCopy {
    switch self {
    case .today: .tabToday
    case .session: .tabSession
    case .library: .tabLibrary
    case .progress: .tabProgress
    case .settings: .tabSettings
    case .lock: .lockNowAction
    case .handwriting: .iconHandwriting
    case .importAction: .iconImport
    case .exportAction: .iconExport
    }
  }

  func accessibilityLabel(language: AppLanguage) -> String {
    L10n.string(labelKey, language: language)
  }
}
