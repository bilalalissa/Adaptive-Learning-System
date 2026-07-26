#if RENEWAL_BRIDGE_ENABLED
  import Foundation

  enum ProvisioningProfileReader {
    static func current(bundle: Bundle = .main) -> ProvisioningProfileSummary? {
      #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--ui-testing-renewal-expiry-six-hours") {
          return ProvisioningProfileSummary(
            expirationDate: Date().addingTimeInterval(5 * 3_600),
            applicationIdentifier: RenewalBridgeConstants.expectedBundleIdentifier
          )
        }
      #endif
      guard let url = bundle.url(forResource: "embedded", withExtension: "mobileprovision"),
        let data = try? Data(contentsOf: url)
      else {
        return nil
      }
      return try? ProvisioningProfileParser.parse(data)
    }
  }
#endif
