import Foundation
import Security

enum MacRenewalError: Error, Equatable {
  case configurationRequired
  case invalidRepository
  case invalidTeam
  case invalidDevice
  case toolFailed(RenewalResultCode)
  case missingBuiltApplication
  case invalidBuiltApplication
  case installedBuildMismatch
}

struct MacPairedDevice: Codable, Equatable, Sendable {
  let name: String
  let pairingID: String
  let publicKey: Data
}

struct MacRenewalConfiguration: Codable, Equatable, Sendable {
  var repositoryPath: String
  var teamIdentifier: String
  var deviceIdentifier: String

  func validated(fileManager: FileManager = .default) throws -> ValidatedRenewalAllowlist {
    guard !repositoryPath.isEmpty, !teamIdentifier.isEmpty, !deviceIdentifier.isEmpty else {
      throw MacRenewalError.configurationRequired
    }
    let repositoryURL = URL(fileURLWithPath: repositoryPath, isDirectory: true)
      .standardizedFileURL.resolvingSymlinksInPath()
    var isDirectory: ObjCBool = false
    guard fileManager.fileExists(atPath: repositoryURL.path, isDirectory: &isDirectory),
      isDirectory.boolValue,
      fileManager.fileExists(
        atPath: repositoryURL.appendingPathComponent("project.yml").path
      ),
      fileManager.fileExists(
        atPath: repositoryURL.appendingPathComponent("AdaptiveLearningSystem.xcodeproj").path
      )
    else {
      throw MacRenewalError.invalidRepository
    }
    guard teamIdentifier.range(of: #"^[A-Z0-9]{10}$"#, options: .regularExpression) != nil else {
      throw MacRenewalError.invalidTeam
    }
    guard
      deviceIdentifier.range(
        of: #"^[A-Za-z0-9._:-]{4,128}$"#,
        options: .regularExpression
      ) != nil
    else {
      throw MacRenewalError.invalidDevice
    }
    return ValidatedRenewalAllowlist(
      repositoryURL: repositoryURL,
      teamIdentifier: teamIdentifier,
      deviceIdentifier: deviceIdentifier
    )
  }
}

struct ValidatedRenewalAllowlist: Equatable, Sendable {
  let repositoryURL: URL
  let teamIdentifier: String
  let deviceIdentifier: String
  let projectFilename = "AdaptiveLearningSystem.xcodeproj"
  let scheme = RenewalBridgeConstants.expectedScheme
  let bundleIdentifier = RenewalBridgeConstants.expectedBundleIdentifier
}

struct MacRenewalKeychain {
  let service: String

  init(service: String = "com.bilalalissa.AdaptiveLearningSystem.RenewalBridgeMac") {
    self.service = service
  }

  func data(for account: String) throws -> Data? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecAttrSynchronizable as String: false,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess else { throw MacRenewalError.configurationRequired }
    return result as? Data
  }

  func set(_ data: Data, for account: String) throws {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecAttrSynchronizable as String: false,
    ]
    let updateStatus = SecItemUpdate(
      query as CFDictionary,
      [kSecValueData as String: data] as CFDictionary
    )
    if updateStatus == errSecSuccess { return }
    guard updateStatus == errSecItemNotFound else {
      throw MacRenewalError.configurationRequired
    }
    var item = query
    item[kSecValueData as String] = data
    item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else {
      throw MacRenewalError.configurationRequired
    }
  }

  func delete(_ account: String) throws {
    let status = SecItemDelete(
      [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: service,
        kSecAttrAccount as String: account,
        kSecAttrSynchronizable as String: false,
      ] as CFDictionary
    )
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw MacRenewalError.configurationRequired
    }
  }
}

struct MacRenewalAuditEntry: Codable, Equatable, Identifiable, Sendable {
  let id: UUID
  let requestedAt: Date
  let completedAt: Date
  let source: RenewalRequestAuthorization
  let resultCode: RenewalResultCode
  let buildID: String?
  let signatureExpirationDate: Date?

  init(
    id: UUID = UUID(),
    requestedAt: Date,
    completedAt: Date,
    source: RenewalRequestAuthorization,
    resultCode: RenewalResultCode,
    buildID: String?,
    signatureExpirationDate: Date?
  ) {
    self.id = id
    self.requestedAt = requestedAt
    self.completedAt = completedAt
    self.source = source
    self.resultCode = resultCode
    self.buildID = buildID
    self.signatureExpirationDate = signatureExpirationDate
  }
}

struct MacRenewalAuditStore {
  let fileURL: URL
  private let fileManager: FileManager

  init(fileManager: FileManager = .default) throws {
    self.fileManager = fileManager
    let root = try fileManager.url(
      for: .applicationSupportDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: true
    ).appendingPathComponent("AdaptiveLearningRenewalBridge", isDirectory: true)
    try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
    fileURL = root.appendingPathComponent("audit.json")
  }

  func load() -> [MacRenewalAuditEntry] {
    guard let data = try? Data(contentsOf: fileURL),
      let events = try? RenewalCanonicalCoding.decode([MacRenewalAuditEntry].self, from: data)
    else { return [] }
    return events
  }

  func append(_ event: MacRenewalAuditEntry) throws -> [MacRenewalAuditEntry] {
    var events = load()
    events.append(event)
    events.sort { $0.completedAt < $1.completedAt }
    if events.count > 100 { events.removeFirst(events.count - 100) }
    let data = try RenewalCanonicalCoding.encode(events)
    try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    try fileManager.setAttributes(
      [.posixPermissions: 0o600],
      ofItemAtPath: fileURL.path
    )
    return events
  }
}

struct RenewalProfileStaging: Equatable, Sendable {
  let sessionURL: URL
  let baselineProfiles: [ProvisioningProfileSummary]
}

protocol RenewalProfileCacheManaging {
  func stageMatchingProfiles(
    for allowlist: ValidatedRenewalAllowlist
  ) throws -> RenewalProfileStaging
  func restore(_ staging: RenewalProfileStaging) throws
  func commit(_ staging: RenewalProfileStaging) throws
}

private struct RenewalProfileManifest: Codable {
  struct Record: Codable {
    let originalPath: String
    let backupFilename: String
  }

  let records: [Record]
}

struct XcodeManagedProvisioningProfileCache: RenewalProfileCacheManaging {
  private let fileManager: FileManager
  private let searchDirectories: [URL]
  private let recoveryRoot: URL

  init(
    fileManager: FileManager = .default,
    searchDirectories: [URL]? = nil,
    recoveryRoot: URL? = nil
  ) {
    self.fileManager = fileManager
    let home = fileManager.homeDirectoryForCurrentUser
    self.searchDirectories =
      searchDirectories
      ?? [
        home.appendingPathComponent(
          "Library/MobileDevice/Provisioning Profiles",
          isDirectory: true
        ),
        home.appendingPathComponent(
          "Library/Developer/Xcode/UserData/Provisioning Profiles",
          isDirectory: true
        ),
      ]
    self.recoveryRoot =
      recoveryRoot
      ?? home.appendingPathComponent(
        "Library/Application Support/AdaptiveLearningRenewalBridge/ProfileRecovery",
        isDirectory: true
      )
  }

  func stageMatchingProfiles(
    for allowlist: ValidatedRenewalAllowlist
  ) throws -> RenewalProfileStaging {
    try recoverInterruptedStaging()
    try fileManager.createDirectory(
      at: recoveryRoot,
      withIntermediateDirectories: true
    )
    try fileManager.setAttributes(
      [.posixPermissions: 0o700],
      ofItemAtPath: recoveryRoot.path
    )
    let sessionURL = recoveryRoot.appendingPathComponent(
      UUID().uuidString,
      isDirectory: true
    )
    try fileManager.createDirectory(at: sessionURL, withIntermediateDirectories: false)
    try fileManager.setAttributes(
      [.posixPermissions: 0o700],
      ofItemAtPath: sessionURL.path
    )

    var matches: [(url: URL, summary: ProvisioningProfileSummary)] = []
    do {
      for directory in searchDirectories where fileManager.fileExists(atPath: directory.path) {
        let candidates = try fileManager.contentsOfDirectory(
          at: directory,
          includingPropertiesForKeys: [.isRegularFileKey],
          options: [.skipsHiddenFiles]
        )
        for candidate in candidates where Self.isProvisioningProfile(candidate) {
          guard let data = try? Data(contentsOf: candidate),
            let summary = try? ProvisioningProfileParser.parse(data),
            summary.isXcodeManaged,
            summary.applicationIdentifier
              == "\(allowlist.teamIdentifier).\(allowlist.bundleIdentifier)"
          else {
            continue
          }
          matches.append((candidate, summary))
        }
      }

      let records = matches.enumerated().map { index, match in
        RenewalProfileManifest.Record(
          originalPath: match.url.path,
          backupFilename: "\(index).\(match.url.pathExtension)"
        )
      }
      let manifest = RenewalProfileManifest(records: records)
      let manifestURL = sessionURL.appendingPathComponent("manifest.json")
      try RenewalCanonicalCoding.encode(manifest).write(
        to: manifestURL,
        options: [.atomic, .completeFileProtection]
      )
      try fileManager.setAttributes(
        [.posixPermissions: 0o600],
        ofItemAtPath: manifestURL.path
      )
      for (index, match) in matches.enumerated() {
        let backupURL = sessionURL.appendingPathComponent(records[index].backupFilename)
        try fileManager.moveItem(at: match.url, to: backupURL)
      }
      return RenewalProfileStaging(
        sessionURL: sessionURL,
        baselineProfiles: matches.map(\.summary)
      )
    } catch {
      let manifestURL = sessionURL.appendingPathComponent("manifest.json")
      if fileManager.fileExists(atPath: manifestURL.path) {
        try? restoreSession(at: sessionURL)
      } else {
        try? fileManager.removeItem(at: sessionURL)
      }
      throw error
    }
  }

  func restore(_ staging: RenewalProfileStaging) throws {
    try restoreSession(at: staging.sessionURL)
  }

  func commit(_ staging: RenewalProfileStaging) throws {
    guard fileManager.fileExists(atPath: staging.sessionURL.path) else { return }
    try fileManager.removeItem(at: staging.sessionURL)
  }

  private func recoverInterruptedStaging() throws {
    guard fileManager.fileExists(atPath: recoveryRoot.path) else { return }
    let sessions = try fileManager.contentsOfDirectory(
      at: recoveryRoot,
      includingPropertiesForKeys: [.isDirectoryKey],
      options: [.skipsHiddenFiles]
    )
    for session in sessions {
      let values = try session.resourceValues(forKeys: [.isDirectoryKey])
      if values.isDirectory == true {
        try restoreSession(at: session)
      }
    }
  }

  private func restoreSession(at sessionURL: URL) throws {
    guard fileManager.fileExists(atPath: sessionURL.path) else { return }
    let manifestURL = sessionURL.appendingPathComponent("manifest.json")
    let manifestData = try Data(contentsOf: manifestURL)
    let manifest = try RenewalCanonicalCoding.decode(
      RenewalProfileManifest.self,
      from: manifestData
    )
    for record in manifest.records {
      let backupURL = sessionURL.appendingPathComponent(record.backupFilename)
      guard fileManager.fileExists(atPath: backupURL.path) else { continue }
      let originalURL = URL(fileURLWithPath: record.originalPath)
      try fileManager.createDirectory(
        at: originalURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      if fileManager.fileExists(atPath: originalURL.path) {
        let originalData = try Data(contentsOf: originalURL)
        let backupData = try Data(contentsOf: backupURL)
        if originalData == backupData {
          try fileManager.removeItem(at: backupURL)
        } else {
          let restoredURL = originalURL.deletingLastPathComponent().appendingPathComponent(
            "restored-\(UUID().uuidString).\(originalURL.pathExtension)"
          )
          try fileManager.moveItem(at: backupURL, to: restoredURL)
        }
      } else {
        try fileManager.moveItem(at: backupURL, to: originalURL)
      }
    }
    try fileManager.removeItem(at: sessionURL)
  }

  private static func isProvisioningProfile(_ url: URL) -> Bool {
    ["mobileprovision", "provisionprofile"].contains(url.pathExtension.lowercased())
  }
}

enum RenewalProfileRefreshProof {
  static let minimumExpiryImprovement: TimeInterval = 60

  static func isFresh(
    _ candidate: ProvisioningProfileSummary,
    comparedWith baselines: [ProvisioningProfileSummary]
  ) -> Bool {
    guard !baselines.isEmpty, candidate.profileFingerprint.count == 32,
      baselines.allSatisfy({ $0.profileFingerprint != candidate.profileFingerprint }),
      let latestBaselineExpiry = baselines.map(\.expirationDate).max()
    else {
      return false
    }
    return candidate.expirationDate.timeIntervalSince(latestBaselineExpiry)
      > minimumExpiryImprovement
  }
}

enum RenewalToolInvocation: Equatable, Sendable {
  case build(ValidatedRenewalAllowlist, derivedDataURL: URL)
  case verifySignature(appURL: URL)
  case install(appURL: URL, deviceIdentifier: String, jsonURL: URL)
  case inventory(deviceIdentifier: String, bundleIdentifier: String, jsonURL: URL)
  case launch(deviceIdentifier: String, bundleIdentifier: String, jsonURL: URL)
}

protocol RenewalToolRunning: Sendable {
  func run(_ invocation: RenewalToolInvocation) async throws -> Int32
}

struct SystemRenewalToolRunner: RenewalToolRunning {
  func run(_ invocation: RenewalToolInvocation) async throws -> Int32 {
    try await Task.detached(priority: .userInitiated) {
      let process = Process()
      switch invocation {
      case .build(let allowlist, let derivedDataURL):
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = [
          "xcodebuild",
          "-project",
          allowlist.repositoryURL.appendingPathComponent(allowlist.projectFilename).path,
          "-scheme",
          allowlist.scheme,
          "-configuration",
          "Debug",
          "-destination",
          "id=\(allowlist.deviceIdentifier)",
          "-derivedDataPath",
          derivedDataURL.path,
          "-allowProvisioningUpdates",
          "DEVELOPMENT_TEAM=\(allowlist.teamIdentifier)",
          "build",
        ]
      case .verifySignature(let appURL):
        process.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        process.arguments = ["--verify", "--deep", "--strict", appURL.path]
      case .install(let appURL, let deviceIdentifier, let jsonURL):
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = [
          "devicectl", "device", "install", "app", "--device", deviceIdentifier,
          appURL.path, "--quiet", "--timeout", "120", "--json-output", jsonURL.path,
        ]
      case .inventory(let deviceIdentifier, let bundleIdentifier, let jsonURL):
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = [
          "devicectl", "device", "info", "apps", "--device", deviceIdentifier,
          "--bundle-id", bundleIdentifier, "--quiet", "--timeout", "60", "--json-output",
          jsonURL.path,
        ]
      case .launch(let deviceIdentifier, let bundleIdentifier, let jsonURL):
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = [
          "devicectl", "device", "process", "launch", "--device", deviceIdentifier,
          bundleIdentifier, "--terminate-existing", "--quiet", "--timeout", "60",
          "--json-output", jsonURL.path,
        ]
      }
      process.standardOutput = FileHandle.nullDevice
      process.standardError = FileHandle.nullDevice
      try process.run()
      process.waitUntilExit()
      return process.terminationStatus
    }.value
  }
}

struct RenewalPipelineResult: Equatable, Sendable {
  let resultCode: RenewalResultCode
  let buildID: String?
  let signatureExpirationDate: Date?
}

struct FixedRenewalPipeline {
  let toolRunner: any RenewalToolRunning
  let fileManager: FileManager
  let profileCache: any RenewalProfileCacheManaging

  init(
    toolRunner: any RenewalToolRunning = SystemRenewalToolRunner(),
    fileManager: FileManager = .default,
    profileCache: (any RenewalProfileCacheManaging)? = nil
  ) {
    self.toolRunner = toolRunner
    self.fileManager = fileManager
    self.profileCache =
      profileCache ?? XcodeManagedProvisioningProfileCache(fileManager: fileManager)
  }

  func renew(
    configuration: MacRenewalConfiguration,
    baselineProfile: ProvisioningProfileSummary? = nil
  ) async -> RenewalPipelineResult {
    let allowlist: ValidatedRenewalAllowlist
    do {
      allowlist = try configuration.validated(fileManager: fileManager)
    } catch {
      return RenewalPipelineResult(
        resultCode: .configurationRequired,
        buildID: nil,
        signatureExpirationDate: nil
      )
    }

    let workingURL = fileManager.temporaryDirectory.appendingPathComponent(
      "als-renewal-\(UUID().uuidString)",
      isDirectory: true
    )
    defer { try? fileManager.removeItem(at: workingURL) }
    do {
      try fileManager.createDirectory(at: workingURL, withIntermediateDirectories: true)
      let staging = try profileCache.stageMatchingProfiles(for: allowlist)
      var didCommitProfileRefresh = false
      defer {
        if !didCommitProfileRefresh {
          try? profileCache.restore(staging)
        }
      }
      let derivedDataURL = workingURL.appendingPathComponent("DerivedData", isDirectory: true)
      guard try await toolRunner.run(.build(allowlist, derivedDataURL: derivedDataURL)) == 0 else {
        return result(.buildFailed)
      }
      let appURL = derivedDataURL.appendingPathComponent(
        "Build/Products/Debug-iphoneos/AdaptiveLearning.app",
        isDirectory: true
      )
      guard fileManager.fileExists(atPath: appURL.path),
        let bundle = Bundle(url: appURL),
        bundle.bundleIdentifier == allowlist.bundleIdentifier,
        let buildID = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
        !buildID.isEmpty
      else {
        return result(.signatureVerificationFailed)
      }
      let profileURL = appURL.appendingPathComponent("embedded.mobileprovision")
      guard let profileData = try? Data(contentsOf: profileURL),
        let profile = try? ProvisioningProfileParser.parse(profileData),
        profile.expirationDate > Date(),
        profile.applicationIdentifier?.hasSuffix(".\(allowlist.bundleIdentifier)") == true
      else {
        return result(.signatureVerificationFailed)
      }
      var baselineProfiles = staging.baselineProfiles
      if let baselineProfile {
        baselineProfiles.append(baselineProfile)
      }
      guard RenewalProfileRefreshProof.isFresh(profile, comparedWith: baselineProfiles) else {
        return result(.profileRefreshFailed)
      }
      try profileCache.commit(staging)
      didCommitProfileRefresh = true
      guard try await toolRunner.run(.verifySignature(appURL: appURL)) == 0 else {
        return result(.signatureVerificationFailed)
      }
      let installJSON = workingURL.appendingPathComponent("install.json")
      guard
        try await toolRunner.run(
          .install(
            appURL: appURL,
            deviceIdentifier: allowlist.deviceIdentifier,
            jsonURL: installJSON
          )
        ) == 0
      else {
        return result(.installFailed)
      }
      let inventoryJSON = workingURL.appendingPathComponent("inventory.json")
      guard
        try await toolRunner.run(
          .inventory(
            deviceIdentifier: allowlist.deviceIdentifier,
            bundleIdentifier: allowlist.bundleIdentifier,
            jsonURL: inventoryJSON
          )
        ) == 0,
        inventoryContains(
          bundleIdentifier: allowlist.bundleIdentifier,
          buildID: buildID,
          at: inventoryJSON
        )
      else {
        return result(.installedBuildMismatch)
      }
      let launchJSON = workingURL.appendingPathComponent("launch.json")
      guard
        try await toolRunner.run(
          .launch(
            deviceIdentifier: allowlist.deviceIdentifier,
            bundleIdentifier: allowlist.bundleIdentifier,
            jsonURL: launchJSON
          )
        ) == 0
      else {
        return result(.relaunchFailed)
      }
      return RenewalPipelineResult(
        resultCode: .success,
        buildID: buildID,
        signatureExpirationDate: profile.expirationDate
      )
    } catch {
      return result(.buildFailed)
    }
  }

  private func result(_ code: RenewalResultCode) -> RenewalPipelineResult {
    RenewalPipelineResult(resultCode: code, buildID: nil, signatureExpirationDate: nil)
  }

  private func inventoryContains(
    bundleIdentifier: String,
    buildID: String,
    at url: URL
  ) -> Bool {
    guard let data = try? Data(contentsOf: url),
      let object = try? JSONSerialization.jsonObject(with: data)
    else { return false }
    return containsApp(object, bundleIdentifier: bundleIdentifier, buildID: buildID)
  }

  private func containsApp(_ value: Any, bundleIdentifier: String, buildID: String) -> Bool {
    if let dictionary = value as? [String: Any] {
      let strings = dictionary.values.compactMap { $0 as? String }
      if strings.contains(bundleIdentifier), strings.contains(buildID) { return true }
      return dictionary.values.contains {
        containsApp($0, bundleIdentifier: bundleIdentifier, buildID: buildID)
      }
    }
    if let array = value as? [Any] {
      return array.contains {
        containsApp($0, bundleIdentifier: bundleIdentifier, buildID: buildID)
      }
    }
    return false
  }
}
