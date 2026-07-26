import CryptoKit
import Foundation

enum RenewalBridgeConstants {
  static let protocolVersion = 3
  static let serviceType = "als-renewal"
  static let expectedBundleIdentifier = "com.bilalalissa.AdaptiveLearningSystem"
  static let expectedScheme = "AdaptiveLearning"
  static let maximumMessageBytes = 128 * 1_024
  static let maximumRequestLifetime: TimeInterval = 5 * 60
  static let maximumClockSkew: TimeInterval = 30
}

enum RenewalBridgeError: Error, Equatable {
  case invalidEncoding
  case oversizedMessage
  case unsupportedProtocol
  case invalidPublicKey
  case invalidSignature
  case invalidLifetime
  case expired
  case futureDated
  case invalidBundleIdentifier
  case invalidPairing
  case replayedRequest
  case malformedProvisioningProfile
}

enum RenewalRequestAuthorization: String, Codable, Equatable, Sendable {
  case oneTap
  case standing
}

enum RenewalResultCode: String, Codable, Equatable, Sendable {
  case success
  case pairingRequired
  case pairingRejected
  case invalidRequest
  case replayRejected
  case helperLocked
  case helperOffline
  case configurationRequired
  case profileRefreshFailed
  case buildFailed
  case signatureVerificationFailed
  case installFailed
  case installedBuildMismatch
  case relaunchFailed
  case cancelled
}

enum RenewalWarningLevel: String, Codable, Equatable, Sendable {
  case unavailable
  case expired
  case withinSixHours
  case withinTwentyFourHours
  case withinSeventyTwoHours
  case healthy

  static func level(expirationDate: Date?, now: Date = Date()) -> RenewalWarningLevel {
    guard let expirationDate else { return .unavailable }
    let remaining = expirationDate.timeIntervalSince(now)
    if remaining <= 0 { return .expired }
    if remaining <= 6 * 3_600 { return .withinSixHours }
    if remaining <= 24 * 3_600 { return .withinTwentyFourHours }
    if remaining <= 72 * 3_600 { return .withinSeventyTwoHours }
    return .healthy
  }
}

struct RenewalPairingRequestPayload: Codable, Equatable, Sendable {
  let protocolVersion: Int
  let requestID: UUID
  let issuedAt: Date
  let expiresAt: Date
  let pairingCode: String
  let deviceName: String
  let devicePublicKey: Data
}

struct SignedRenewalPairingRequest: Codable, Equatable, Sendable {
  let payload: RenewalPairingRequestPayload
  let signature: Data
}

struct RenewalPairingResponsePayload: Codable, Equatable, Sendable {
  let protocolVersion: Int
  let requestID: UUID
  let accepted: Bool
  let issuedAt: Date
  let expiresAt: Date
  let pairingID: String?
  let helperName: String
  let helperPublicKey: Data
  let helperEncryptionPublicKey: Data
  let devicePublicKeyFingerprint: String
  let resultCode: RenewalResultCode
}

struct SignedRenewalPairingResponse: Codable, Equatable, Sendable {
  let payload: RenewalPairingResponsePayload
  let signature: Data
}

struct RenewalHelperChallengePayload: Codable, Equatable, Sendable {
  let protocolVersion: Int
  let requestID: UUID
  let issuedAt: Date
  let expiresAt: Date
  let nonce: Data
  let pairingID: String
}

struct SignedRenewalHelperChallenge: Codable, Equatable, Sendable {
  let payload: RenewalHelperChallengePayload
  let signature: Data
}

struct SignedRenewalHelperChallengeResponse: Codable, Equatable, Sendable {
  let payload: RenewalHelperChallengePayload
  let signature: Data
}

struct RenewalEncryptedMessage: Codable, Equatable, Sendable {
  let ephemeralPublicKey: Data
  let sealedPayload: Data
}

struct RenewalRequestPayload: Codable, Equatable, Sendable {
  let protocolVersion: Int
  let requestID: UUID
  let issuedAt: Date
  let expiresAt: Date
  let nonce: Data
  let pairingID: String
  let bundleIdentifier: String
  let installedBuildID: String
  let authorization: RenewalRequestAuthorization
  let currentProfileExpirationDate: Date?
  let currentProfileFingerprint: Data?

  init(
    protocolVersion: Int,
    requestID: UUID,
    issuedAt: Date,
    expiresAt: Date,
    nonce: Data,
    pairingID: String,
    bundleIdentifier: String,
    installedBuildID: String,
    authorization: RenewalRequestAuthorization,
    currentProfileExpirationDate: Date? = nil,
    currentProfileFingerprint: Data? = nil
  ) {
    self.protocolVersion = protocolVersion
    self.requestID = requestID
    self.issuedAt = issuedAt
    self.expiresAt = expiresAt
    self.nonce = nonce
    self.pairingID = pairingID
    self.bundleIdentifier = bundleIdentifier
    self.installedBuildID = installedBuildID
    self.authorization = authorization
    self.currentProfileExpirationDate = currentProfileExpirationDate
    self.currentProfileFingerprint = currentProfileFingerprint
  }
}

struct SignedRenewalRequest: Codable, Equatable, Sendable {
  let payload: RenewalRequestPayload
  let signature: Data
}

struct RenewalResponsePayload: Codable, Equatable, Sendable {
  let protocolVersion: Int
  let requestID: UUID
  let pairingID: String
  let resultCode: RenewalResultCode
  let startedAt: Date
  let completedAt: Date
  let installedBuildID: String?
  let signatureExpirationDate: Date?
}

struct SignedRenewalResponse: Codable, Equatable, Sendable {
  let payload: RenewalResponsePayload
  let signature: Data
}

enum RenewalWireMessageKind: String, Codable, Equatable, Sendable {
  case pairingRequest
  case pairingResponse
  case helperChallenge
  case helperChallengeResponse
  case renewalRequest
  case renewalResponse
}

enum RenewalInvitationOperation: String, Codable, Equatable, Sendable {
  case pair
  case renew
}

struct RenewalInvitationIntent: Codable, Equatable, Sendable {
  let protocolVersion: Int
  let operation: RenewalInvitationOperation
}

struct RenewalWireMessage: Codable, Equatable, Sendable {
  let kind: RenewalWireMessageKind
  let payload: Data
}

struct RenewalAuditEvent: Codable, Equatable, Identifiable, Sendable {
  let id: UUID
  let requestedAt: Date
  let completedAt: Date
  let resultCode: RenewalResultCode
  let authorization: RenewalRequestAuthorization
  let previousBuildID: String
  let installedBuildID: String?
  let signatureExpirationDate: Date?

  init(
    id: UUID = UUID(),
    requestedAt: Date,
    completedAt: Date,
    resultCode: RenewalResultCode,
    authorization: RenewalRequestAuthorization,
    previousBuildID: String,
    installedBuildID: String? = nil,
    signatureExpirationDate: Date? = nil
  ) {
    self.id = id
    self.requestedAt = requestedAt
    self.completedAt = completedAt
    self.resultCode = resultCode
    self.authorization = authorization
    self.previousBuildID = previousBuildID
    self.installedBuildID = installedBuildID
    self.signatureExpirationDate = signatureExpirationDate
  }
}

enum RenewalCanonicalCoding {
  static func encode<T: Encodable>(_ value: T) throws -> Data {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .millisecondsSince1970
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(value)
  }

  static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
    guard data.count <= RenewalBridgeConstants.maximumMessageBytes else {
      throw RenewalBridgeError.oversizedMessage
    }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .millisecondsSince1970
    do {
      return try decoder.decode(type, from: data)
    } catch {
      throw RenewalBridgeError.invalidEncoding
    }
  }
}

struct RenewalSigningIdentity: Sendable {
  private let privateKey: Curve25519.Signing.PrivateKey

  init() {
    privateKey = Curve25519.Signing.PrivateKey()
  }

  init(rawRepresentation: Data) throws {
    do {
      privateKey = try Curve25519.Signing.PrivateKey(rawRepresentation: rawRepresentation)
    } catch {
      throw RenewalBridgeError.invalidPublicKey
    }
  }

  var privateKeyData: Data { privateKey.rawRepresentation }
  var publicKeyData: Data { privateKey.publicKey.rawRepresentation }

  func signature<T: Encodable>(for value: T) throws -> Data {
    try privateKey.signature(for: RenewalCanonicalCoding.encode(value))
  }

  static func verify<T: Encodable>(
    signature: Data,
    value: T,
    publicKeyData: Data
  ) throws {
    let publicKey: Curve25519.Signing.PublicKey
    do {
      publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: publicKeyData)
    } catch {
      throw RenewalBridgeError.invalidPublicKey
    }
    guard publicKey.isValidSignature(signature, for: try RenewalCanonicalCoding.encode(value))
    else {
      throw RenewalBridgeError.invalidSignature
    }
  }
}

struct RenewalEncryptionIdentity: Sendable {
  private let privateKey: Curve25519.KeyAgreement.PrivateKey

  init() {
    privateKey = Curve25519.KeyAgreement.PrivateKey()
  }

  init(rawRepresentation: Data) throws {
    do {
      privateKey = try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: rawRepresentation)
    } catch {
      throw RenewalBridgeError.invalidPublicKey
    }
  }

  var privateKeyData: Data { privateKey.rawRepresentation }
  var publicKeyData: Data { privateKey.publicKey.rawRepresentation }

  func open<T: Decodable>(
    _ type: T.Type,
    from message: RenewalEncryptedMessage
  ) throws -> T {
    let ephemeralPublicKey: Curve25519.KeyAgreement.PublicKey
    do {
      ephemeralPublicKey = try Curve25519.KeyAgreement.PublicKey(
        rawRepresentation: message.ephemeralPublicKey
      )
    } catch {
      throw RenewalBridgeError.invalidPublicKey
    }
    let key = try Self.symmetricKey(
      privateKey: privateKey,
      publicKey: ephemeralPublicKey,
      ephemeralPublicKeyData: message.ephemeralPublicKey,
      recipientPublicKeyData: publicKeyData
    )
    do {
      let sealedBox = try ChaChaPoly.SealedBox(combined: message.sealedPayload)
      return try RenewalCanonicalCoding.decode(
        type,
        from: ChaChaPoly.open(sealedBox, using: key)
      )
    } catch let error as RenewalBridgeError {
      throw error
    } catch {
      throw RenewalBridgeError.invalidEncoding
    }
  }

  static func seal<T: Encodable>(
    _ value: T,
    to recipientPublicKeyData: Data
  ) throws -> RenewalEncryptedMessage {
    let recipientPublicKey: Curve25519.KeyAgreement.PublicKey
    do {
      recipientPublicKey = try Curve25519.KeyAgreement.PublicKey(
        rawRepresentation: recipientPublicKeyData
      )
    } catch {
      throw RenewalBridgeError.invalidPublicKey
    }
    let ephemeralPrivateKey = Curve25519.KeyAgreement.PrivateKey()
    let ephemeralPublicKeyData = ephemeralPrivateKey.publicKey.rawRepresentation
    let key = try symmetricKey(
      privateKey: ephemeralPrivateKey,
      publicKey: recipientPublicKey,
      ephemeralPublicKeyData: ephemeralPublicKeyData,
      recipientPublicKeyData: recipientPublicKeyData
    )
    let plaintext = try RenewalCanonicalCoding.encode(value)
    let sealedBox = try ChaChaPoly.seal(plaintext, using: key)
    return RenewalEncryptedMessage(
      ephemeralPublicKey: ephemeralPublicKeyData,
      sealedPayload: sealedBox.combined
    )
  }

  private static func symmetricKey(
    privateKey: Curve25519.KeyAgreement.PrivateKey,
    publicKey: Curve25519.KeyAgreement.PublicKey,
    ephemeralPublicKeyData: Data,
    recipientPublicKeyData: Data
  ) throws -> SymmetricKey {
    let sharedSecret: SharedSecret
    do {
      sharedSecret = try privateKey.sharedSecretFromKeyAgreement(with: publicKey)
    } catch {
      throw RenewalBridgeError.invalidPublicKey
    }
    var sharedInfo = Data("als-renewal-request-v1".utf8)
    sharedInfo.append(ephemeralPublicKeyData)
    sharedInfo.append(recipientPublicKeyData)
    return sharedSecret.hkdfDerivedSymmetricKey(
      using: SHA256.self,
      salt: Data("als-renewal-bridge".utf8),
      sharedInfo: sharedInfo,
      outputByteCount: 32
    )
  }
}

enum RenewalBridgeSecurity {
  static func validateWindow(
    issuedAt: Date,
    expiresAt: Date,
    now: Date = Date()
  ) throws {
    let lifetime = expiresAt.timeIntervalSince(issuedAt)
    guard lifetime > 0, lifetime <= RenewalBridgeConstants.maximumRequestLifetime else {
      throw RenewalBridgeError.invalidLifetime
    }
    guard issuedAt <= now.addingTimeInterval(RenewalBridgeConstants.maximumClockSkew) else {
      throw RenewalBridgeError.futureDated
    }
    guard expiresAt >= now.addingTimeInterval(-RenewalBridgeConstants.maximumClockSkew) else {
      throw RenewalBridgeError.expired
    }
  }

  static func pairingID(devicePublicKey: Data, helperPublicKey: Data) -> String {
    var input = Data("als-renewal-pair-v1".utf8)
    input.append(devicePublicKey)
    input.append(helperPublicKey)
    return SHA256.hash(data: input).prefix(12).map { String(format: "%02x", $0) }.joined()
  }

  static func fingerprint(publicKey: Data) -> String {
    let digest = SHA256.hash(data: publicKey).prefix(6)
    return digest.map { String(format: "%02X", $0) }.joined(separator: ":")
  }

  static func randomNonce(byteCount: Int = 32) -> Data {
    Data((0..<byteCount).map { _ in UInt8.random(in: .min ... .max) })
  }

  static func validate(_ request: SignedRenewalPairingRequest, now: Date = Date()) throws {
    guard request.payload.protocolVersion == RenewalBridgeConstants.protocolVersion else {
      throw RenewalBridgeError.unsupportedProtocol
    }
    try validateWindow(
      issuedAt: request.payload.issuedAt,
      expiresAt: request.payload.expiresAt,
      now: now
    )
    guard request.payload.pairingCode.range(of: #"^[0-9]{6}$"#, options: .regularExpression) != nil,
      !request.payload.deviceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      request.payload.deviceName.count <= 80
    else {
      throw RenewalBridgeError.invalidPairing
    }
    try RenewalSigningIdentity.verify(
      signature: request.signature,
      value: request.payload,
      publicKeyData: request.payload.devicePublicKey
    )
  }

  static func validate(
    _ response: SignedRenewalPairingResponse,
    requestID: UUID,
    devicePublicKey: Data,
    now: Date = Date()
  ) throws {
    try validatePairingResponseEnvelope(
      response,
      requestID: requestID,
      devicePublicKey: devicePublicKey,
      now: now
    )
    guard
      response.payload.accepted,
      response.payload.resultCode == .success,
      let pairingID = response.payload.pairingID,
      pairingID
        == self.pairingID(
          devicePublicKey: devicePublicKey,
          helperPublicKey: response.payload.helperPublicKey
        )
    else {
      throw RenewalBridgeError.invalidPairing
    }
  }

  static func validatePairingResponseEnvelope(
    _ response: SignedRenewalPairingResponse,
    requestID: UUID,
    devicePublicKey: Data,
    now: Date = Date()
  ) throws {
    guard response.payload.protocolVersion == RenewalBridgeConstants.protocolVersion,
      response.payload.requestID == requestID,
      response.payload.devicePublicKeyFingerprint == fingerprint(publicKey: devicePublicKey)
    else {
      throw RenewalBridgeError.invalidPairing
    }
    try validateWindow(
      issuedAt: response.payload.issuedAt,
      expiresAt: response.payload.expiresAt,
      now: now
    )
    try RenewalSigningIdentity.verify(
      signature: response.signature,
      value: response.payload,
      publicKeyData: response.payload.helperPublicKey
    )
    do {
      _ = try Curve25519.KeyAgreement.PublicKey(
        rawRepresentation: response.payload.helperEncryptionPublicKey
      )
    } catch {
      throw RenewalBridgeError.invalidPublicKey
    }
  }

  static func validate(
    _ challenge: SignedRenewalHelperChallenge,
    expectedPairingID: String,
    pairedDevicePublicKey: Data,
    now: Date = Date()
  ) throws {
    guard challenge.payload.protocolVersion == RenewalBridgeConstants.protocolVersion,
      challenge.payload.pairingID == expectedPairingID,
      (16...64).contains(challenge.payload.nonce.count)
    else {
      throw RenewalBridgeError.invalidPairing
    }
    try validateWindow(
      issuedAt: challenge.payload.issuedAt,
      expiresAt: challenge.payload.expiresAt,
      now: now
    )
    try RenewalSigningIdentity.verify(
      signature: challenge.signature,
      value: challenge.payload,
      publicKeyData: pairedDevicePublicKey
    )
  }

  static func validate(
    _ response: SignedRenewalHelperChallengeResponse,
    expectedChallenge: RenewalHelperChallengePayload,
    helperPublicKey: Data,
    now: Date = Date()
  ) throws {
    guard response.payload == expectedChallenge else {
      throw RenewalBridgeError.invalidPairing
    }
    try validateWindow(
      issuedAt: response.payload.issuedAt,
      expiresAt: response.payload.expiresAt,
      now: now
    )
    try RenewalSigningIdentity.verify(
      signature: response.signature,
      value: response.payload,
      publicKeyData: helperPublicKey
    )
  }

  static func validate(
    _ request: SignedRenewalRequest,
    expectedPairingID: String,
    pairedDevicePublicKey: Data,
    now: Date = Date()
  ) throws {
    guard request.payload.protocolVersion == RenewalBridgeConstants.protocolVersion else {
      throw RenewalBridgeError.unsupportedProtocol
    }
    try validateWindow(
      issuedAt: request.payload.issuedAt,
      expiresAt: request.payload.expiresAt,
      now: now
    )
    guard request.payload.pairingID == expectedPairingID else {
      throw RenewalBridgeError.invalidPairing
    }
    guard request.payload.bundleIdentifier == RenewalBridgeConstants.expectedBundleIdentifier else {
      throw RenewalBridgeError.invalidBundleIdentifier
    }
    guard request.payload.nonce.count >= 16, request.payload.nonce.count <= 64 else {
      throw RenewalBridgeError.invalidEncoding
    }
    switch (
      request.payload.currentProfileExpirationDate,
      request.payload.currentProfileFingerprint
    ) {
    case (nil, nil):
      break
    case (.some, .some(let fingerprint)) where fingerprint.count == 32:
      break
    default:
      throw RenewalBridgeError.invalidEncoding
    }
    try RenewalSigningIdentity.verify(
      signature: request.signature,
      value: request.payload,
      publicKeyData: pairedDevicePublicKey
    )
  }

  static func validate(
    _ response: SignedRenewalResponse,
    requestID: UUID,
    expectedPairingID: String,
    helperPublicKey: Data,
    now: Date = Date()
  ) throws {
    guard response.payload.protocolVersion == RenewalBridgeConstants.protocolVersion,
      response.payload.requestID == requestID,
      response.payload.pairingID == expectedPairingID,
      response.payload.completedAt >= response.payload.startedAt,
      response.payload.completedAt <= now.addingTimeInterval(maximumResponseClockAllowance)
    else {
      throw RenewalBridgeError.invalidEncoding
    }
    try RenewalSigningIdentity.verify(
      signature: response.signature,
      value: response.payload,
      publicKeyData: helperPublicKey
    )
  }

  private static let maximumResponseClockAllowance: TimeInterval = 30
}

struct RenewalReplayLedger: Codable, Equatable, Sendable {
  private(set) var requestExpirations: [UUID: Date] = [:]

  mutating func consume(requestID: UUID, expiresAt: Date, now: Date = Date()) throws {
    requestExpirations = requestExpirations.filter { $0.value >= now }
    guard requestExpirations[requestID] == nil else {
      throw RenewalBridgeError.replayedRequest
    }
    requestExpirations[requestID] = expiresAt
  }
}

enum RenewalAvailabilityGate {
  static func rejection(
    hasPairing: Bool,
    helperOnline: Bool,
    helperUnlocked: Bool
  ) -> RenewalResultCode? {
    guard hasPairing else { return .pairingRequired }
    guard helperOnline else { return .helperOffline }
    guard helperUnlocked else { return .helperLocked }
    return nil
  }
}

enum RenewalStandingAuthorizationGate {
  static let minimumRetryInterval: TimeInterval = 24 * 3_600

  static func shouldAttempt(
    enabled: Bool,
    warningLevel: RenewalWarningLevel,
    lastAttemptAt: Date?,
    now: Date = Date()
  ) -> Bool {
    guard enabled, warningLevel != .healthy, warningLevel != .unavailable else { return false }
    guard let lastAttemptAt else { return true }
    return now.timeIntervalSince(lastAttemptAt) >= minimumRetryInterval
  }
}

struct ProvisioningProfileSummary: Equatable, Sendable {
  let expirationDate: Date
  let applicationIdentifier: String?
  let profileFingerprint: Data
  let isXcodeManaged: Bool

  init(
    expirationDate: Date,
    applicationIdentifier: String?,
    profileFingerprint: Data = Data(),
    isXcodeManaged: Bool = false
  ) {
    self.expirationDate = expirationDate
    self.applicationIdentifier = applicationIdentifier
    self.profileFingerprint = profileFingerprint
    self.isXcodeManaged = isXcodeManaged
  }
}

enum ProvisioningProfileParser {
  static func parse(_ data: Data) throws -> ProvisioningProfileSummary {
    let openingCandidates = [Data("<?xml".utf8), Data("<plist".utf8)]
    guard
      let opening = openingCandidates.compactMap({ data.range(of: $0) }).min(by: {
        $0.lowerBound < $1.lowerBound
      }),
      let closing = data.range(of: Data("</plist>".utf8), options: .backwards),
      opening.lowerBound < closing.upperBound
    else {
      throw RenewalBridgeError.malformedProvisioningProfile
    }
    let plistData = data.subdata(in: opening.lowerBound..<closing.upperBound)
    guard
      let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil)
        as? [String: Any],
      let expirationDate = plist["ExpirationDate"] as? Date
    else {
      throw RenewalBridgeError.malformedProvisioningProfile
    }
    let entitlements = plist["Entitlements"] as? [String: Any]
    return ProvisioningProfileSummary(
      expirationDate: expirationDate,
      applicationIdentifier: entitlements?["application-identifier"] as? String,
      profileFingerprint: Data(SHA256.hash(data: data)),
      isXcodeManaged: plist["IsXcodeManaged"] as? Bool ?? false
    )
  }
}
