import Foundation
import XCTest

@testable import AdaptiveLearning

final class RenewalBridgeTests: XCTestCase {
  func testPairingCodeBufferAcceptsOnlySixDigitsWithoutUsingSystemKeyboard() {
    XCTAssertEqual(FixedLengthNumericCode.sanitized("1a2-٣٤567", length: 6), "12٣٤56")

    var code = ""
    for digit in [1, 2, 3, 4, 5, 6] {
      code = FixedLengthNumericCode.appending(digit, to: code, length: 6)
    }
    XCTAssertEqual(code, "123456")
    code = FixedLengthNumericCode.appending(7, to: code, length: 6)
    XCTAssertEqual(code, "7", "A new digit replaces a stale completed code")
    XCTAssertEqual(
      FixedLengthNumericCode.deletingLastDigit(from: code, length: 6),
      ""
    )
  }

  func testShortLivedSignedRenewalRequestValidatesAndTamperingFails() throws {
    let identity = RenewalSigningIdentity()
    let helper = RenewalSigningIdentity()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let pairingID = RenewalBridgeSecurity.pairingID(
      devicePublicKey: identity.publicKeyData,
      helperPublicKey: helper.publicKeyData
    )
    let payload = RenewalRequestPayload(
      protocolVersion: RenewalBridgeConstants.protocolVersion,
      requestID: UUID(),
      issuedAt: now,
      expiresAt: now.addingTimeInterval(120),
      nonce: Data(repeating: 0x42, count: 32),
      pairingID: pairingID,
      bundleIdentifier: RenewalBridgeConstants.expectedBundleIdentifier,
      installedBuildID: "1",
      authorization: .oneTap,
      currentProfileExpirationDate: now.addingTimeInterval(48 * 3_600),
      currentProfileFingerprint: Data(repeating: 0x24, count: 32)
    )
    let request = SignedRenewalRequest(
      payload: payload,
      signature: try identity.signature(for: payload)
    )

    XCTAssertNoThrow(
      try RenewalBridgeSecurity.validate(
        request,
        expectedPairingID: pairingID,
        pairedDevicePublicKey: identity.publicKeyData,
        now: now
      )
    )

    let tamperedPayload = RenewalRequestPayload(
      protocolVersion: payload.protocolVersion,
      requestID: payload.requestID,
      issuedAt: payload.issuedAt,
      expiresAt: payload.expiresAt,
      nonce: payload.nonce,
      pairingID: payload.pairingID,
      bundleIdentifier: payload.bundleIdentifier,
      installedBuildID: "forged",
      authorization: payload.authorization,
      currentProfileExpirationDate: payload.currentProfileExpirationDate,
      currentProfileFingerprint: payload.currentProfileFingerprint
    )
    XCTAssertThrowsError(
      try RenewalBridgeSecurity.validate(
        SignedRenewalRequest(payload: tamperedPayload, signature: request.signature),
        expectedPairingID: pairingID,
        pairedDevicePublicKey: identity.publicKeyData,
        now: now
      )
    ) { error in
      XCTAssertEqual(error as? RenewalBridgeError, .invalidSignature)
    }
  }

  func testRequestWindowRejectsExpiredFutureAndOverlongRequests() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    XCTAssertThrowsError(
      try RenewalBridgeSecurity.validateWindow(
        issuedAt: now.addingTimeInterval(-200),
        expiresAt: now.addingTimeInterval(-60),
        now: now
      )
    ) { error in
      XCTAssertEqual(error as? RenewalBridgeError, .expired)
    }
    XCTAssertThrowsError(
      try RenewalBridgeSecurity.validateWindow(
        issuedAt: now.addingTimeInterval(60),
        expiresAt: now.addingTimeInterval(120),
        now: now
      )
    ) { error in
      XCTAssertEqual(error as? RenewalBridgeError, .futureDated)
    }
    XCTAssertThrowsError(
      try RenewalBridgeSecurity.validateWindow(
        issuedAt: now,
        expiresAt: now.addingTimeInterval(301),
        now: now
      )
    ) { error in
      XCTAssertEqual(error as? RenewalBridgeError, .invalidLifetime)
    }
  }

  func testReplayLedgerRejectsASecondUseAndPrunesExpiredEntries() throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let requestID = UUID()
    var ledger = RenewalReplayLedger()
    try ledger.consume(requestID: requestID, expiresAt: now.addingTimeInterval(60), now: now)
    XCTAssertThrowsError(
      try ledger.consume(requestID: requestID, expiresAt: now.addingTimeInterval(60), now: now)
    ) { error in
      XCTAssertEqual(error as? RenewalBridgeError, .replayedRequest)
    }
    XCTAssertNoThrow(
      try ledger.consume(
        requestID: requestID,
        expiresAt: now.addingTimeInterval(180),
        now: now.addingTimeInterval(120)
      )
    )
  }

  func testReplayLedgerStillRejectsRequestAfterSecureStateRoundTrip() throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let requestID = UUID()
    var original = RenewalReplayLedger()
    try original.consume(requestID: requestID, expiresAt: now.addingTimeInterval(60), now: now)

    var restored = try RenewalCanonicalCoding.decode(
      RenewalReplayLedger.self,
      from: RenewalCanonicalCoding.encode(original)
    )

    XCTAssertThrowsError(
      try restored.consume(
        requestID: requestID,
        expiresAt: now.addingTimeInterval(60),
        now: now
      )
    ) { error in
      XCTAssertEqual(error as? RenewalBridgeError, .replayedRequest)
    }
  }

  func testPairingResponseBindsBothDeviceKeysAndRequest() throws {
    let device = RenewalSigningIdentity()
    let helper = RenewalSigningIdentity()
    let helperEncryption = RenewalEncryptionIdentity()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let requestID = UUID()
    let payload = RenewalPairingResponsePayload(
      protocolVersion: RenewalBridgeConstants.protocolVersion,
      requestID: requestID,
      accepted: true,
      issuedAt: now,
      expiresAt: now.addingTimeInterval(120),
      pairingID: RenewalBridgeSecurity.pairingID(
        devicePublicKey: device.publicKeyData,
        helperPublicKey: helper.publicKeyData
      ),
      helperName: "Adaptive Learning Mac",
      helperPublicKey: helper.publicKeyData,
      helperEncryptionPublicKey: helperEncryption.publicKeyData,
      devicePublicKeyFingerprint: RenewalBridgeSecurity.fingerprint(
        publicKey: device.publicKeyData
      ),
      resultCode: .success
    )
    let response = SignedRenewalPairingResponse(
      payload: payload,
      signature: try helper.signature(for: payload)
    )
    XCTAssertNoThrow(
      try RenewalBridgeSecurity.validate(
        response,
        requestID: requestID,
        devicePublicKey: device.publicKeyData,
        now: now
      )
    )
    XCTAssertThrowsError(
      try RenewalBridgeSecurity.validate(
        response,
        requestID: UUID(),
        devicePublicKey: device.publicKeyData,
        now: now
      )
    )
  }

  func testSignedPairingRejectionValidatesEnvelopeButCannotBecomePairing() throws {
    let device = RenewalSigningIdentity()
    let helper = RenewalSigningIdentity()
    let helperEncryption = RenewalEncryptionIdentity()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let requestID = UUID()
    let payload = RenewalPairingResponsePayload(
      protocolVersion: RenewalBridgeConstants.protocolVersion,
      requestID: requestID,
      accepted: false,
      issuedAt: now,
      expiresAt: now.addingTimeInterval(120),
      pairingID: nil,
      helperName: "Adaptive Learning Mac",
      helperPublicKey: helper.publicKeyData,
      helperEncryptionPublicKey: helperEncryption.publicKeyData,
      devicePublicKeyFingerprint: RenewalBridgeSecurity.fingerprint(
        publicKey: device.publicKeyData
      ),
      resultCode: .pairingRejected
    )
    let response = SignedRenewalPairingResponse(
      payload: payload,
      signature: try helper.signature(for: payload)
    )

    XCTAssertNoThrow(
      try RenewalBridgeSecurity.validatePairingResponseEnvelope(
        response,
        requestID: requestID,
        devicePublicKey: device.publicKeyData,
        now: now
      )
    )
    XCTAssertThrowsError(
      try RenewalBridgeSecurity.validate(
        response,
        requestID: requestID,
        devicePublicKey: device.publicKeyData,
        now: now
      )
    )
  }

  func testTrustedHelperChallengeAndEncryptedRenewalBindToPairedKeys() throws {
    let device = RenewalSigningIdentity()
    let helper = RenewalSigningIdentity()
    let helperEncryption = RenewalEncryptionIdentity()
    let wrongHelperEncryption = RenewalEncryptionIdentity()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let pairingID = RenewalBridgeSecurity.pairingID(
      devicePublicKey: device.publicKeyData,
      helperPublicKey: helper.publicKeyData
    )
    let challengePayload = RenewalHelperChallengePayload(
      protocolVersion: RenewalBridgeConstants.protocolVersion,
      requestID: UUID(),
      issuedAt: now,
      expiresAt: now.addingTimeInterval(120),
      nonce: Data(repeating: 0x31, count: 32),
      pairingID: pairingID
    )
    let challenge = SignedRenewalHelperChallenge(
      payload: challengePayload,
      signature: try device.signature(for: challengePayload)
    )
    XCTAssertNoThrow(
      try RenewalBridgeSecurity.validate(
        challenge,
        expectedPairingID: pairingID,
        pairedDevicePublicKey: device.publicKeyData,
        now: now
      )
    )
    let challengeResponse = SignedRenewalHelperChallengeResponse(
      payload: challengePayload,
      signature: try helper.signature(for: challengePayload)
    )
    XCTAssertNoThrow(
      try RenewalBridgeSecurity.validate(
        challengeResponse,
        expectedChallenge: challengePayload,
        helperPublicKey: helper.publicKeyData,
        now: now
      )
    )

    let requestPayload = RenewalRequestPayload(
      protocolVersion: RenewalBridgeConstants.protocolVersion,
      requestID: challengePayload.requestID,
      issuedAt: now,
      expiresAt: now.addingTimeInterval(120),
      nonce: Data(repeating: 0x42, count: 32),
      pairingID: pairingID,
      bundleIdentifier: RenewalBridgeConstants.expectedBundleIdentifier,
      installedBuildID: "15",
      authorization: .oneTap
    )
    let signedRequest = SignedRenewalRequest(
      payload: requestPayload,
      signature: try device.signature(for: requestPayload)
    )
    let encryptedRequest = try RenewalEncryptionIdentity.seal(
      signedRequest,
      to: helperEncryption.publicKeyData
    )
    XCTAssertEqual(
      try helperEncryption.open(SignedRenewalRequest.self, from: encryptedRequest),
      signedRequest
    )
    XCTAssertThrowsError(
      try wrongHelperEncryption.open(SignedRenewalRequest.self, from: encryptedRequest)
    )
  }

  func testStandingAuthorizationDoesNotLoopAfterRenewalRelaunch() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    XCTAssertTrue(
      RenewalStandingAuthorizationGate.shouldAttempt(
        enabled: true,
        warningLevel: .withinSixHours,
        lastAttemptAt: nil,
        now: now
      )
    )
    XCTAssertFalse(
      RenewalStandingAuthorizationGate.shouldAttempt(
        enabled: true,
        warningLevel: .withinSixHours,
        lastAttemptAt: now.addingTimeInterval(-60),
        now: now
      )
    )
    XCTAssertTrue(
      RenewalStandingAuthorizationGate.shouldAttempt(
        enabled: true,
        warningLevel: .withinSixHours,
        lastAttemptAt: now.addingTimeInterval(-24 * 3_600),
        now: now
      )
    )
    XCTAssertFalse(
      RenewalStandingAuthorizationGate.shouldAttempt(
        enabled: true,
        warningLevel: .healthy,
        lastAttemptAt: nil,
        now: now
      )
    )
  }

  func testExpiryWarningBoundariesAreExactlySeventyTwoTwentyFourAndSixHours() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    XCTAssertEqual(RenewalWarningLevel.level(expirationDate: nil, now: now), .unavailable)
    XCTAssertEqual(RenewalWarningLevel.level(expirationDate: now, now: now), .expired)
    XCTAssertEqual(
      RenewalWarningLevel.level(expirationDate: now.addingTimeInterval(6 * 3_600), now: now),
      .withinSixHours
    )
    XCTAssertEqual(
      RenewalWarningLevel.level(expirationDate: now.addingTimeInterval(24 * 3_600), now: now),
      .withinTwentyFourHours
    )
    XCTAssertEqual(
      RenewalWarningLevel.level(expirationDate: now.addingTimeInterval(72 * 3_600), now: now),
      .withinSeventyTwoHours
    )
    XCTAssertEqual(
      RenewalWarningLevel.level(
        expirationDate: now.addingTimeInterval(72 * 3_600 + 1),
        now: now
      ),
      .healthy
    )
  }

  func testProvisioningParserExtractsRealExpiryAndRejectsMalformedData() throws {
    let expiry = Date(timeIntervalSince1970: 1_900_000_000)
    let plist = try PropertyListSerialization.data(
      fromPropertyList: [
        "ExpirationDate": expiry,
        "IsXcodeManaged": true,
        "Entitlements": [
          "application-identifier": "TEAMID.\(RenewalBridgeConstants.expectedBundleIdentifier)"
        ],
      ],
      format: .xml,
      options: 0
    )
    var profile = Data("CMS-PREFIX".utf8)
    profile.append(plist)
    profile.append(Data("CMS-SUFFIX".utf8))

    let parsed = try ProvisioningProfileParser.parse(profile)
    XCTAssertEqual(parsed.expirationDate, expiry)
    XCTAssertEqual(
      parsed.applicationIdentifier,
      "TEAMID.\(RenewalBridgeConstants.expectedBundleIdentifier)"
    )
    XCTAssertEqual(parsed.profileFingerprint.count, 32)
    XCTAssertTrue(parsed.isXcodeManaged)
    XCTAssertEqual(parsed, try ProvisioningProfileParser.parse(profile))
    XCTAssertThrowsError(try ProvisioningProfileParser.parse(Data("invalid".utf8)))
  }

  func testUnpairedOfflineAndLockedAvailabilityFailClosed() {
    XCTAssertEqual(
      RenewalAvailabilityGate.rejection(
        hasPairing: false,
        helperOnline: true,
        helperUnlocked: true
      ),
      .pairingRequired
    )
    XCTAssertEqual(
      RenewalAvailabilityGate.rejection(
        hasPairing: true,
        helperOnline: false,
        helperUnlocked: true
      ),
      .helperOffline
    )
    XCTAssertEqual(
      RenewalAvailabilityGate.rejection(
        hasPairing: true,
        helperOnline: true,
        helperUnlocked: false
      ),
      .helperLocked
    )
    XCTAssertNil(
      RenewalAvailabilityGate.rejection(
        hasPairing: true,
        helperOnline: true,
        helperUnlocked: true
      )
    )
  }

  func testRenewalAuditContainsNoPairingSigningOrDeviceIdentifierFields() throws {
    let event = RenewalAuditEvent(
      requestedAt: Date(timeIntervalSince1970: 1_800_000_000),
      completedAt: Date(timeIntervalSince1970: 1_800_000_001),
      resultCode: .success,
      authorization: .oneTap,
      previousBuildID: "1",
      installedBuildID: "2",
      signatureExpirationDate: Date(timeIntervalSince1970: 1_900_000_000)
    )
    let text = try XCTUnwrap(
      String(data: RenewalCanonicalCoding.encode(event), encoding: .utf8)
    )
    XCTAssertFalse(text.contains("deviceIdentifier"))
    XCTAssertFalse(text.contains("teamIdentifier"))
    XCTAssertFalse(text.contains("publicKey"))
    XCTAssertFalse(text.contains("repositoryPath"))
  }
}
