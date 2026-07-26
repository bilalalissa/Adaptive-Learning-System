import Foundation
import XCTest

final class RenewalPipelineTests: XCTestCase {
  func testAllowlistRejectsMissingRepositoryTeamAndDevice() throws {
    let root = try makeRepository()
    XCTAssertThrowsError(
      try MacRenewalConfiguration(
        repositoryPath: root.path,
        teamIdentifier: "bad",
        deviceIdentifier: "valid-device"
      ).validated()
    )
    XCTAssertThrowsError(
      try MacRenewalConfiguration(
        repositoryPath: root.path,
        teamIdentifier: "ABCDEFGHIJ",
        deviceIdentifier: "bad device"
      ).validated()
    )
  }

  func testFixedPipelineBuildsVerifiesInstallsInventoriesAndRelaunchesWithoutUninstall()
    async throws
  {
    let root = try makeRepository()
    let runner = FakeRenewalToolRunner()
    let profileCache = FakeRenewalProfileCache()
    let pipeline = FixedRenewalPipeline(
      toolRunner: runner,
      profileCache: profileCache
    )
    let result = await pipeline.renew(configuration: configuration(root: root))

    XCTAssertEqual(result.resultCode, .success)
    XCTAssertEqual(result.buildID, "14")
    XCTAssertTrue(profileCache.didCommit)
    XCTAssertFalse(profileCache.didRestore)
    let invocationKinds = await runner.invocationKinds()
    XCTAssertEqual(
      invocationKinds,
      ["build", "verifySignature", "install", "inventory", "launch"]
    )
  }

  func testBuildFailureStopsBeforeInstallAndRestoresCachedProfile() async throws {
    let root = try makeRepository()
    let runner = FakeRenewalToolRunner(failingKind: "build")
    let profileCache = FakeRenewalProfileCache()
    let result = await FixedRenewalPipeline(
      toolRunner: runner,
      profileCache: profileCache
    ).renew(
      configuration: configuration(root: root)
    )

    XCTAssertEqual(result.resultCode, .buildFailed)
    XCTAssertTrue(profileCache.didRestore)
    XCTAssertFalse(profileCache.didCommit)
    let invocationKinds = await runner.invocationKinds()
    XCTAssertEqual(invocationKinds, ["build"])
  }

  func testInstallFailureNeverRunsInventoryOrLaunch() async throws {
    let root = try makeRepository()
    let runner = FakeRenewalToolRunner(failingKind: "install")
    let profileCache = FakeRenewalProfileCache()
    let result = await FixedRenewalPipeline(
      toolRunner: runner,
      profileCache: profileCache
    ).renew(
      configuration: configuration(root: root)
    )

    XCTAssertEqual(result.resultCode, .installFailed)
    XCTAssertTrue(profileCache.didCommit)
    XCTAssertFalse(profileCache.didRestore)
    let invocationKinds = await runner.invocationKinds()
    XCTAssertEqual(
      invocationKinds,
      ["build", "verifySignature", "install"]
    )
  }

  func testUnchangedOrEarlierProfileIsRejectedBeforeSignatureOrInstall() async throws {
    let root = try makeRepository()
    let runner = FakeRenewalToolRunner()
    let profileCache = FakeRenewalProfileCache(
      baselineExpirationDate: Date().addingTimeInterval(8 * 24 * 3_600)
    )
    let result = await FixedRenewalPipeline(
      toolRunner: runner,
      profileCache: profileCache
    ).renew(
      configuration: configuration(root: root)
    )

    XCTAssertEqual(result.resultCode, .profileRefreshFailed)
    XCTAssertTrue(profileCache.didRestore)
    XCTAssertFalse(profileCache.didCommit)
    let invocationKinds = await runner.invocationKinds()
    XCTAssertEqual(invocationKinds, ["build"])
  }

  func testProfileCacheStagesOnlyMatchingXcodeManagedProfileAndRestoresIt() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(
      "renewal-profile-cache-test-\(UUID().uuidString)",
      isDirectory: true
    )
    let profiles = root.appendingPathComponent("Profiles", isDirectory: true)
    let recovery = root.appendingPathComponent("Recovery", isDirectory: true)
    try FileManager.default.createDirectory(at: profiles, withIntermediateDirectories: true)
    let matching = profiles.appendingPathComponent("matching.mobileprovision")
    let manual = profiles.appendingPathComponent("manual.mobileprovision")
    try makeProfileData(
      expirationDate: Date().addingTimeInterval(2 * 24 * 3_600),
      applicationIdentifier:
        "ABCDEFGHIJ.\(RenewalBridgeConstants.expectedBundleIdentifier)",
      isXcodeManaged: true
    ).write(to: matching)
    try makeProfileData(
      expirationDate: Date().addingTimeInterval(2 * 24 * 3_600),
      applicationIdentifier:
        "ABCDEFGHIJ.\(RenewalBridgeConstants.expectedBundleIdentifier)",
      isXcodeManaged: false
    ).write(to: manual)
    addTeardownBlock { try? FileManager.default.removeItem(at: root) }

    let cache = XcodeManagedProvisioningProfileCache(
      searchDirectories: [profiles],
      recoveryRoot: recovery
    )
    let repository = try makeRepository()
    let staging = try cache.stageMatchingProfiles(
      for: try configuration(root: repository).validated()
    )

    XCTAssertEqual(staging.baselineProfiles.count, 1)
    XCTAssertFalse(FileManager.default.fileExists(atPath: matching.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: manual.path))

    try cache.restore(staging)
    XCTAssertTrue(FileManager.default.fileExists(atPath: matching.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: manual.path))
    XCTAssertFalse(FileManager.default.fileExists(atPath: staging.sessionURL.path))
  }

  private func configuration(root: URL) -> MacRenewalConfiguration {
    MacRenewalConfiguration(
      repositoryPath: root.path,
      teamIdentifier: "ABCDEFGHIJ",
      deviceIdentifier: "test-device"
    )
  }

  private func makeRepository() throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(
      "renewal-pipeline-test-\(UUID().uuidString)",
      isDirectory: true
    )
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    try Data().write(to: root.appendingPathComponent("project.yml"))
    try FileManager.default.createDirectory(
      at: root.appendingPathComponent("AdaptiveLearningSystem.xcodeproj", isDirectory: true),
      withIntermediateDirectories: true
    )
    addTeardownBlock { try? FileManager.default.removeItem(at: root) }
    return root
  }
}

private final class FakeRenewalProfileCache: RenewalProfileCacheManaging {
  private let baselineExpirationDate: Date
  private(set) var didRestore = false
  private(set) var didCommit = false

  init(
    baselineExpirationDate: Date = Date().addingTimeInterval(24 * 3_600)
  ) {
    self.baselineExpirationDate = baselineExpirationDate
  }

  func stageMatchingProfiles(
    for allowlist: ValidatedRenewalAllowlist
  ) throws -> RenewalProfileStaging {
    RenewalProfileStaging(
      sessionURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
      baselineProfiles: [
        ProvisioningProfileSummary(
          expirationDate: baselineExpirationDate,
          applicationIdentifier:
            "\(allowlist.teamIdentifier).\(allowlist.bundleIdentifier)",
          profileFingerprint: Data(repeating: 0x11, count: 32),
          isXcodeManaged: true
        )
      ]
    )
  }

  func restore(_ staging: RenewalProfileStaging) throws {
    didRestore = true
  }

  func commit(_ staging: RenewalProfileStaging) throws {
    didCommit = true
  }
}

private actor FakeRenewalToolRunner: RenewalToolRunning {
  private let failingKind: String?
  private var kinds: [String] = []

  init(failingKind: String? = nil) {
    self.failingKind = failingKind
  }

  func run(_ invocation: RenewalToolInvocation) async throws -> Int32 {
    let kind: String
    switch invocation {
    case .build(_, let derivedDataURL):
      kind = "build"
      if failingKind != kind { try makeBuiltApplication(derivedDataURL: derivedDataURL) }
    case .verifySignature:
      kind = "verifySignature"
    case .install(_, _, let jsonURL):
      kind = "install"
      if failingKind != kind { try Data("{}".utf8).write(to: jsonURL) }
    case .inventory(_, let bundleIdentifier, let jsonURL):
      kind = "inventory"
      if failingKind != kind {
        let inventory = ["result": [["bundleIdentifier": bundleIdentifier, "bundleVersion": "14"]]]
        try JSONSerialization.data(withJSONObject: inventory).write(to: jsonURL)
      }
    case .launch(_, _, let jsonURL):
      kind = "launch"
      if failingKind != kind { try Data("{}".utf8).write(to: jsonURL) }
    }
    kinds.append(kind)
    return failingKind == kind ? 1 : 0
  }

  func invocationKinds() -> [String] { kinds }

  private func makeBuiltApplication(derivedDataURL: URL) throws {
    let appURL = derivedDataURL.appendingPathComponent(
      "Build/Products/Debug-iphoneos/AdaptiveLearning.app",
      isDirectory: true
    )
    try FileManager.default.createDirectory(at: appURL, withIntermediateDirectories: true)
    let info: [String: Any] = [
      "CFBundleIdentifier": RenewalBridgeConstants.expectedBundleIdentifier,
      "CFBundleVersion": "14",
      "CFBundleShortVersionString": "0.1.0",
    ]
    try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
      .write(to: appURL.appendingPathComponent("Info.plist"))
    let profileData = try makeProfileData(
      expirationDate: Date().addingTimeInterval(7 * 24 * 3_600),
      applicationIdentifier:
        "ABCDEFGHIJ.\(RenewalBridgeConstants.expectedBundleIdentifier)",
      isXcodeManaged: true
    )
    try profileData.write(to: appURL.appendingPathComponent("embedded.mobileprovision"))
  }
}

private func makeProfileData(
  expirationDate: Date,
  applicationIdentifier: String,
  isXcodeManaged: Bool
) throws -> Data {
  let profile: [String: Any] = [
    "ExpirationDate": expirationDate,
    "IsXcodeManaged": isXcodeManaged,
    "Entitlements": ["application-identifier": applicationIdentifier],
  ]
  var data = Data("CMS".utf8)
  data.append(
    try PropertyListSerialization.data(fromPropertyList: profile, format: .xml, options: 0)
  )
  return data
}
