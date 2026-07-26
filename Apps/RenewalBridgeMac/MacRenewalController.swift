import AppKit
import CoreGraphics
import Foundation
import MultipeerConnectivity

enum MacRenewalState: Equatable {
  case idle
  case advertising
  case awaitingPairingApproval
  case renewing
  case succeeded
  case failed(RenewalResultCode)
}

struct PendingMacPairing: Equatable {
  let peerName: String
  let deviceFingerprint: String
}

@MainActor
final class MacRenewalController: NSObject, ObservableObject {
  @Published var configuration: MacRenewalConfiguration
  @Published private(set) var state: MacRenewalState = .idle
  @Published private(set) var pairingCode = ""
  @Published private(set) var pairingCodeExpiresAt = Date()
  @Published private(set) var helperFingerprint = ""
  @Published private(set) var pairedDevice: MacPairedDevice?
  @Published private(set) var pendingPairing: PendingMacPairing?
  @Published private(set) var auditEntries: [MacRenewalAuditEntry] = []

  private struct PendingPairingContext {
    let peer: MCPeerID
    let request: SignedRenewalPairingRequest
  }

  private let keychain: MacRenewalKeychain
  private let identity: RenewalSigningIdentity
  private let localPeer = MCPeerID(displayName: "Adaptive Learning Mac")
  private let session: MCSession
  private let advertiser: MCNearbyServiceAdvertiser
  private let pipeline: FixedRenewalPipeline
  private let auditStore: MacRenewalAuditStore?
  private var expectedOperations: [MCPeerID: RenewalInvitationOperation] = [:]
  private var pendingPairingContext: PendingPairingContext?
  private var replayLedger = RenewalReplayLedger()
  private var isStarted = false

  override init() {
    let keychain = MacRenewalKeychain()
    let identity: RenewalSigningIdentity
    if let stored = try? keychain.data(for: "helper-signing-key"),
      let loaded = try? RenewalSigningIdentity(rawRepresentation: stored)
    {
      identity = loaded
    } else {
      identity = RenewalSigningIdentity()
      try? keychain.set(identity.privateKeyData, for: "helper-signing-key")
    }
    let configuration: MacRenewalConfiguration
    if let data = try? keychain.data(for: "allowlist"),
      let stored = try? RenewalCanonicalCoding.decode(MacRenewalConfiguration.self, from: data)
    {
      configuration = stored
    } else {
      configuration = MacRenewalConfiguration(
        repositoryPath: "",
        teamIdentifier: "",
        deviceIdentifier: ""
      )
    }
    let pairedDevice: MacPairedDevice?
    if let data = try? keychain.data(for: "paired-device") {
      pairedDevice = try? RenewalCanonicalCoding.decode(MacPairedDevice.self, from: data)
    } else {
      pairedDevice = nil
    }
    self.keychain = keychain
    self.identity = identity
    self.configuration = configuration
    self.pairedDevice = pairedDevice
    session = MCSession(
      peer: localPeer,
      securityIdentity: nil,
      encryptionPreference: .required
    )
    advertiser = MCNearbyServiceAdvertiser(
      peer: localPeer,
      discoveryInfo: ["protocol": "\(RenewalBridgeConstants.protocolVersion)"],
      serviceType: RenewalBridgeConstants.serviceType
    )
    pipeline = FixedRenewalPipeline()
    auditStore = try? MacRenewalAuditStore()
    auditEntries = auditStore?.load() ?? []
    helperFingerprint = RenewalBridgeSecurity.fingerprint(publicKey: identity.publicKeyData)
    if let data = try? keychain.data(for: "replay-ledger"),
      let storedLedger = try? RenewalCanonicalCoding.decode(RenewalReplayLedger.self, from: data)
    {
      replayLedger = storedLedger
    }
    super.init()
    session.delegate = self
    advertiser.delegate = self
    refreshPairingCode()
    start()
  }

  deinit {
    advertiser.stopAdvertisingPeer()
    session.disconnect()
  }

  func start() {
    guard !isStarted else { return }
    isStarted = true
    NSLog("Renewal Bridge advertiser start requested.")
    advertiser.startAdvertisingPeer()
    state = .advertising
  }

  func stop() {
    advertiser.stopAdvertisingPeer()
    session.disconnect()
    isStarted = false
    state = .idle
  }

  func refreshPairingCode(now: Date = Date()) {
    pairingCode = String(format: "%06d", Int.random(in: 0...999_999))
    pairingCodeExpiresAt = now.addingTimeInterval(5 * 60)
    pendingPairing = nil
    pendingPairingContext = nil
  }

  func saveConfiguration() -> Bool {
    do {
      _ = try configuration.validated()
      try keychain.set(try RenewalCanonicalCoding.encode(configuration), for: "allowlist")
      return true
    } catch {
      state = .failed(.configurationRequired)
      return false
    }
  }

  func removePairing() {
    try? keychain.delete("paired-device")
    pairedDevice = nil
    pendingPairing = nil
    pendingPairingContext = nil
  }

  func approvePendingPairing() {
    guard let pending = pendingPairingContext else { return }
    let pairingID = RenewalBridgeSecurity.pairingID(
      devicePublicKey: pending.request.payload.devicePublicKey,
      helperPublicKey: identity.publicKeyData
    )
    let paired = MacPairedDevice(
      name: pending.peer.displayName,
      pairingID: pairingID,
      publicKey: pending.request.payload.devicePublicKey
    )
    do {
      try keychain.set(try RenewalCanonicalCoding.encode(paired), for: "paired-device")
      pairedDevice = paired
      try sendPairingResponse(
        to: pending.peer,
        request: pending.request,
        accepted: true,
        resultCode: .success,
        pairingID: pairingID
      )
      pendingPairing = nil
      pendingPairingContext = nil
      state = .advertising
      refreshPairingCode()
    } catch {
      state = .failed(.pairingRejected)
    }
  }

  func rejectPendingPairing() {
    guard let pending = pendingPairingContext else { return }
    try? sendPairingResponse(
      to: pending.peer,
      request: pending.request,
      accepted: false,
      resultCode: .pairingRejected,
      pairingID: nil
    )
    pendingPairing = nil
    pendingPairingContext = nil
    state = .advertising
  }

  func runCableRenewal() {
    guard state != .renewing else { return }
    let startedAt = Date()
    state = .renewing
    Task {
      let result = await pipeline.renew(configuration: configuration)
      let completedAt = Date()
      appendAudit(
        MacRenewalAuditEntry(
          requestedAt: startedAt,
          completedAt: completedAt,
          source: .oneTap,
          resultCode: result.resultCode,
          buildID: result.buildID,
          signatureExpirationDate: result.signatureExpirationDate
        )
      )
      state = result.resultCode == .success ? .succeeded : .failed(result.resultCode)
    }
  }

  private var screenIsLocked: Bool {
    guard let dictionary = CGSessionCopyCurrentDictionary() as? [String: Any] else {
      return true
    }
    return dictionary["CGSSessionScreenIsLocked"] as? Bool ?? false
  }

  private func receive(_ data: Data, from peer: MCPeerID) {
    guard data.count <= RenewalBridgeConstants.maximumMessageBytes else {
      state = .failed(.invalidRequest)
      return
    }
    do {
      let message = try RenewalCanonicalCoding.decode(RenewalWireMessage.self, from: data)
      switch message.kind {
      case .pairingRequest:
        let request = try RenewalCanonicalCoding.decode(
          SignedRenewalPairingRequest.self,
          from: message.payload
        )
        try RenewalBridgeSecurity.validate(request)
        guard expectedOperations[peer] == .pair,
          request.payload.pairingCode == pairingCode,
          Date() <= pairingCodeExpiresAt,
          !screenIsLocked
        else {
          try? sendPairingResponse(
            to: peer,
            request: request,
            accepted: false,
            resultCode: .pairingRejected,
            pairingID: nil
          )
          return
        }
        pendingPairingContext = PendingPairingContext(peer: peer, request: request)
        pendingPairing = PendingMacPairing(
          peerName: peer.displayName,
          deviceFingerprint: RenewalBridgeSecurity.fingerprint(
            publicKey: request.payload.devicePublicKey
          )
        )
        state = .awaitingPairingApproval
      case .renewalRequest:
        let request = try RenewalCanonicalCoding.decode(
          SignedRenewalRequest.self,
          from: message.payload
        )
        processRenewal(request, from: peer)
      case .pairingResponse, .renewalResponse:
        state = .failed(.invalidRequest)
      }
    } catch {
      state = .failed(.invalidRequest)
    }
  }

  private func processRenewal(_ request: SignedRenewalRequest, from peer: MCPeerID) {
    guard expectedOperations[peer] == .renew else {
      state = .failed(.invalidRequest)
      return
    }
    guard let pairedDevice else {
      sendRenewalResponse(
        to: peer,
        request: request,
        startedAt: Date(),
        result: RenewalPipelineResult(
          resultCode: .pairingRequired,
          buildID: nil,
          signatureExpirationDate: nil
        )
      )
      state = .failed(.pairingRequired)
      return
    }
    do {
      try RenewalBridgeSecurity.validate(
        request,
        expectedPairingID: pairedDevice.pairingID,
        pairedDevicePublicKey: pairedDevice.publicKey
      )
      do {
        try replayLedger.consume(
          requestID: request.payload.requestID,
          expiresAt: request.payload.expiresAt
        )
        try keychain.set(
          try RenewalCanonicalCoding.encode(replayLedger),
          for: "replay-ledger"
        )
      } catch {
        sendRenewalResponse(
          to: peer,
          request: request,
          startedAt: Date(),
          result: RenewalPipelineResult(
            resultCode: .replayRejected,
            buildID: nil,
            signatureExpirationDate: nil
          )
        )
        return
      }
      guard !screenIsLocked else {
        sendRenewalResponse(
          to: peer,
          request: request,
          startedAt: Date(),
          result: RenewalPipelineResult(
            resultCode: .helperLocked,
            buildID: nil,
            signatureExpirationDate: nil
          )
        )
        return
      }
      guard state != .renewing else {
        sendRenewalResponse(
          to: peer,
          request: request,
          startedAt: Date(),
          result: RenewalPipelineResult(
            resultCode: .cancelled,
            buildID: nil,
            signatureExpirationDate: nil
          )
        )
        return
      }
      let startedAt = Date()
      state = .renewing
      Task {
        let baselineProfile: ProvisioningProfileSummary?
        if let expirationDate = request.payload.currentProfileExpirationDate,
          let fingerprint = request.payload.currentProfileFingerprint
        {
          baselineProfile = ProvisioningProfileSummary(
            expirationDate: expirationDate,
            applicationIdentifier: request.payload.bundleIdentifier,
            profileFingerprint: fingerprint
          )
        } else {
          baselineProfile = nil
        }
        let result = await pipeline.renew(
          configuration: configuration,
          baselineProfile: baselineProfile
        )
        sendRenewalResponse(to: peer, request: request, startedAt: startedAt, result: result)
      }
    } catch let error as RenewalBridgeError where error == .replayedRequest {
      state = .failed(.replayRejected)
    } catch {
      state = .failed(.invalidRequest)
    }
  }

  private func sendPairingResponse(
    to peer: MCPeerID,
    request: SignedRenewalPairingRequest,
    accepted: Bool,
    resultCode: RenewalResultCode,
    pairingID: String?
  ) throws {
    let now = Date()
    let payload = RenewalPairingResponsePayload(
      protocolVersion: RenewalBridgeConstants.protocolVersion,
      requestID: request.payload.requestID,
      accepted: accepted,
      issuedAt: now,
      expiresAt: now.addingTimeInterval(RenewalBridgeConstants.maximumRequestLifetime),
      pairingID: pairingID,
      helperName: localPeer.displayName,
      helperPublicKey: identity.publicKeyData,
      devicePublicKeyFingerprint: RenewalBridgeSecurity.fingerprint(
        publicKey: request.payload.devicePublicKey
      ),
      resultCode: resultCode
    )
    let response = SignedRenewalPairingResponse(
      payload: payload,
      signature: try identity.signature(for: payload)
    )
    try send(
      RenewalWireMessage(
        kind: .pairingResponse,
        payload: try RenewalCanonicalCoding.encode(response)
      ),
      to: peer
    )
  }

  private func sendRenewalResponse(
    to peer: MCPeerID,
    request: SignedRenewalRequest,
    startedAt: Date,
    result: RenewalPipelineResult
  ) {
    let completedAt = Date()
    let payload = RenewalResponsePayload(
      protocolVersion: RenewalBridgeConstants.protocolVersion,
      requestID: request.payload.requestID,
      pairingID: request.payload.pairingID,
      resultCode: result.resultCode,
      startedAt: startedAt,
      completedAt: completedAt,
      installedBuildID: result.buildID,
      signatureExpirationDate: result.signatureExpirationDate
    )
    do {
      let response = SignedRenewalResponse(
        payload: payload,
        signature: try identity.signature(for: payload)
      )
      try send(
        RenewalWireMessage(
          kind: .renewalResponse,
          payload: try RenewalCanonicalCoding.encode(response)
        ),
        to: peer
      )
    } catch {
      state = .failed(.invalidRequest)
    }
    appendAudit(
      MacRenewalAuditEntry(
        requestedAt: request.payload.issuedAt,
        completedAt: completedAt,
        source: request.payload.authorization,
        resultCode: result.resultCode,
        buildID: result.buildID,
        signatureExpirationDate: result.signatureExpirationDate
      )
    )
    state = result.resultCode == .success ? .succeeded : .failed(result.resultCode)
  }

  private func send(_ message: RenewalWireMessage, to peer: MCPeerID) throws {
    let data = try RenewalCanonicalCoding.encode(message)
    guard data.count <= RenewalBridgeConstants.maximumMessageBytes else {
      throw RenewalBridgeError.oversizedMessage
    }
    try session.send(data, toPeers: [peer], with: .reliable)
  }

  private func appendAudit(_ event: MacRenewalAuditEntry) {
    if let updated = try? auditStore?.append(event) {
      auditEntries = updated
    } else {
      auditEntries.append(event)
    }
  }
}

extension MacRenewalController: MCNearbyServiceAdvertiserDelegate {
  nonisolated func advertiser(
    _ advertiser: MCNearbyServiceAdvertiser,
    didReceiveInvitationFromPeer peerID: MCPeerID,
    withContext context: Data?,
    invitationHandler: @escaping (Bool, MCSession?) -> Void
  ) {
    guard let context,
      let intent = try? RenewalCanonicalCoding.decode(RenewalInvitationIntent.self, from: context),
      intent.protocolVersion == RenewalBridgeConstants.protocolVersion
    else {
      invitationHandler(false, nil)
      return
    }
    Task { @MainActor in
      guard !screenIsLocked else {
        invitationHandler(false, nil)
        return
      }
      expectedOperations[peerID] = intent.operation
      invitationHandler(true, session)
    }
  }

  nonisolated func advertiser(
    _ advertiser: MCNearbyServiceAdvertiser,
    didNotStartAdvertisingPeer error: Error
  ) {
    let nsError = error as NSError
    NSLog(
      "Renewal Bridge advertiser failed to start (%@:%ld).",
      nsError.domain,
      nsError.code
    )
    Task { @MainActor in state = .failed(.helperOffline) }
  }
}

extension MacRenewalController: MCSessionDelegate {
  nonisolated func session(
    _ session: MCSession,
    peer peerID: MCPeerID,
    didChange state: MCSessionState
  ) {
    if state == .notConnected {
      Task { @MainActor in expectedOperations[peerID] = nil }
    }
  }

  nonisolated func session(
    _ session: MCSession,
    didReceive data: Data,
    fromPeer peerID: MCPeerID
  ) {
    Task { @MainActor in receive(data, from: peerID) }
  }

  nonisolated func session(
    _ session: MCSession,
    didReceive stream: InputStream,
    withName streamName: String,
    fromPeer peerID: MCPeerID
  ) {}

  nonisolated func session(
    _ session: MCSession,
    didStartReceivingResourceWithName resourceName: String,
    fromPeer peerID: MCPeerID,
    with progress: Progress
  ) {}

  nonisolated func session(
    _ session: MCSession,
    didFinishReceivingResourceWithName resourceName: String,
    fromPeer peerID: MCPeerID,
    at localURL: URL?,
    withError error: Error?
  ) {}
}
