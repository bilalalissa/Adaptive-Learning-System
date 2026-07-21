import UIKit
import XCTest

@testable import AdaptiveLearning

final class BrandAssetTests: XCTestCase {
  func testBrandLockIsLoadableFromTheCompiledAssetCatalog() {
    let image = UIImage(named: "BrandLock", in: .main, compatibleWith: nil)

    XCTAssertNotNil(image)
    XCTAssertEqual(image?.size, CGSize(width: 128, height: 128))
  }

  func testMemoryMosaicAccentColorIsLoadableFromTheCompiledAssetCatalog() {
    XCTAssertNotNil(UIColor(named: "AccentColor", in: .main, compatibleWith: nil))
  }

  func testCompiledBundleDeclaresTheNamedIPadAppIcon() throws {
    let icons = try XCTUnwrap(
      Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons~ipad") as? [String: Any]
    )
    let primaryIcon = try XCTUnwrap(icons["CFBundlePrimaryIcon"] as? [String: Any])

    XCTAssertEqual(primaryIcon["CFBundleIconName"] as? String, "AppIcon")
    XCTAssertEqual(
      primaryIcon["CFBundleIconFiles"] as? [String],
      ["AppIcon60x60", "AppIcon76x76"]
    )
  }
}
