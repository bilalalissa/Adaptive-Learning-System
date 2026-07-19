import Foundation

struct BuildInfo: Equatable {
  let version: String
  let build: String

  static var current: BuildInfo {
    BuildInfo(
      version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        ?? "Unknown",
      build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"
    )
  }

  func displayText(language: AppLanguage) -> String {
    String(
      format: L10n.string(.buildInformation, language: language),
      locale: language.locale,
      version,
      build
    )
  }

  static func offlineStatus(language: AppLanguage) -> String {
    L10n.string(.offlineStatus, language: language)
  }
}
