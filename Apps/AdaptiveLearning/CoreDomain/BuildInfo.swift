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

  var displayText: String {
    "Version \(version) • Build \(build)"
  }

  static let offlineStatus = "Offline status: no network required"
}
