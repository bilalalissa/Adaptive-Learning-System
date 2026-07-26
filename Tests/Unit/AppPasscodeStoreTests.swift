import XCTest

@testable import AdaptiveLearning

final class AppPasscodeStoreTests: XCTestCase {
  func testPBKDF2SHA256MatchesPublishedSingleIterationVector() {
    let derived = AppPasscodeDerivation.derive(
      passcode: "password",
      salt: Data("salt".utf8),
      iterations: 1
    )

    XCTAssertEqual(
      derived.map { String(format: "%02x", $0) }.joined(),
      "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b"
    )
  }

  func testPasscodeValidationRequiresExactlySixASCIIDigits() {
    XCTAssertTrue(AppPasscodeStore.isValid("123456"))
    XCTAssertFalse(AppPasscodeStore.isValid("12345"))
    XCTAssertFalse(AppPasscodeStore.isValid("1234567"))
    XCTAssertFalse(AppPasscodeStore.isValid("12٣456"))
    XCTAssertFalse(AppPasscodeStore.isValid("abcdef"))
  }

  func testDigestComparisonRejectsDifferentValuesAndLengths() {
    let digest = Data(repeating: 0x42, count: 32)
    XCTAssertTrue(AppPasscodeDerivation.constantTimeEquals(digest, digest))
    XCTAssertFalse(
      AppPasscodeDerivation.constantTimeEquals(
        digest,
        Data(repeating: 0x43, count: 32)
      )
    )
    XCTAssertFalse(
      AppPasscodeDerivation.constantTimeEquals(
        digest,
        Data(repeating: 0x42, count: 31)
      )
    )
  }
}
