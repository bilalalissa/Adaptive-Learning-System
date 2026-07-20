import Foundation

struct ProtectedDataDirectory {
  private let fileManager: FileManager
  private let rootURL: URL?

  init(fileManager: FileManager = .default, rootURL: URL? = nil) {
    self.fileManager = fileManager
    self.rootURL = rootURL
  }

  func prepare() throws -> URL {
    let directoryURL: URL
    if let rootURL {
      directoryURL = rootURL
    } else {
      let applicationSupport = try fileManager.url(
        for: .applicationSupportDirectory,
        in: .userDomainMask,
        appropriateFor: nil,
        create: true
      )
      directoryURL =
        applicationSupport
        .appendingPathComponent("AdaptiveLearningSystem", isDirectory: true)
        .appendingPathComponent("ProtectedData", isDirectory: true)
    }

    try fileManager.createDirectory(
      at: directoryURL,
      withIntermediateDirectories: true
    )
    try fileManager.setAttributes(
      [.protectionKey: FileProtectionType.complete],
      ofItemAtPath: directoryURL.path
    )

    let attributes = try fileManager.attributesOfItem(atPath: directoryURL.path)
    let appliedProtection = attributes[.protectionKey] as? FileProtectionType
    #if targetEnvironment(simulator)
      // The Simulator accepts the attribute but can omit it when reading metadata back.
      if let appliedProtection, appliedProtection != .complete {
        throw ProtectedDataDirectoryError.protectionNotApplied
      }
    #else
      guard appliedProtection == .complete else {
        throw ProtectedDataDirectoryError.protectionNotApplied
      }
    #endif

    return directoryURL
  }
}

enum ProtectedDataDirectoryError: Error, Equatable {
  case protectionNotApplied
}
