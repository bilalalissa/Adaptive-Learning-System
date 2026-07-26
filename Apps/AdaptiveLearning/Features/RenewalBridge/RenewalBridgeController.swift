#if RENEWAL_BRIDGE_ENABLED
  import Foundation
  import MultipeerConnectivity

  struct RenewalTrustedHelper: Codable, Equatable, Sendable {
    let name: String
    let pairingID: String
    let publicKey: Data
    let encryptionPublicKey: Data
  }

  enum RenewalBridgeConnectionState: Equatable {
    case idle
    case searching
    case helperAvailable
    case pairing
    case paired
    case renewing
    case succeeded
    case failed(RenewalResultCode)
  }

  @MainActor
  final class RenewalBridgeController: NSObject, ObservableObject {
    private struct PendingRenewalEvidence: Codable {
      let requestedAt: Date
      let previousBuildID: String
      let previousExpirationDate: Date?
      let previousProfileFingerprint: Data?
      let authorization: RenewalRequestAuthorization
    }

    @Published private(set) var state: RenewalBridgeConnectionState = .idle
    @Published private(set) var availableHelperNames: [String] = []
    @Published private(set) var trustedHelper: RenewalTrustedHelper?
    @Published private(set) var pendingTrustedHelper: RenewalTrustedHelper?
    @Published private(set) var deviceFingerprint = ""
    @Published private(set) var lastAuditEvent: RenewalAuditEvent?

    let provisioningSummary: ProvisioningProfileSummary?
    let buildInfo: BuildInfo

    private let keychain: KeychainStore
    private let identity: RenewalSigningIdentity
    private let localPeer: MCPeerID
    private let session: MCSession
    private let browser: MCNearbyServiceBrowser
    private var availablePeers: [MCPeerID] = []
    private var pendingPairingRequest: SignedRenewalPairingRequest?
    private var pendingHelperChallenge: SignedRenewalHelperChallenge?
    private var pendingRenewalRequest: SignedRenewalRequest?
    private var hasStarted = false
    private var hasAttemptedStandingRenewal = false

    override init() {
      let service =
        (Bundle.main.bundleIdentifier ?? RenewalBridgeConstants.expectedBundleIdentifier)
        + ".renewal-bridge"
      let keychain = KeychainStore(service: service)
      let identity: RenewalSigningIdentity
      if let stored = try? keychain.data(for: "device-signing-key") {
        identity =
          (try? RenewalSigningIdentity(rawRepresentation: stored)) ?? RenewalSigningIdentity()
      } else {
        identity = RenewalSigningIdentity()
      }
      try? keychain.set(identity.privateKeyData, for: "device-signing-key")

      let localPeer = MCPeerID(displayName: "Adaptive Learning iPad")
      self.keychain = keychain
      self.identity = identity
      self.localPeer = localPeer
      session = MCSession(
        peer: localPeer,
        securityIdentity: nil,
        encryptionPreference: .required
      )
      browser = MCNearbyServiceBrowser(
        peer: localPeer,
        serviceType: RenewalBridgeConstants.serviceType
      )
      buildInfo = .current
      provisioningSummary = ProvisioningProfileReader.current()
      if let data = try? keychain.data(for: "trusted-helper") {
        trustedHelper = try? RenewalCanonicalCoding.decode(RenewalTrustedHelper.self, from: data)
      } else {
        trustedHelper = nil
      }
      deviceFingerprint = RenewalBridgeSecurity.fingerprint(publicKey: identity.publicKeyData)
      super.init()
      session.delegate = self
      browser.delegate = self
      recoverPendingAuditIfPossible()
    }

    deinit {
      browser.stopBrowsingForPeers()
      session.disconnect()
    }

    func start() {
      guard !hasStarted else { return }
      hasStarted = true
      if ProcessInfo.processInfo.arguments.contains("--ui-testing-renewal-bridge") {
        state = trustedHelper == nil ? .searching : .paired
        return
      }
      state = trustedHelper == nil ? .searching : .paired
      browser.startBrowsingForPeers()
    }

    func stop() {
      browser.stopBrowsingForPeers()
      session.disconnect()
      hasStarted = false
      state = trustedHelper == nil ? .idle : .paired
    }

    func pair(code: String) {
      guard let peer = availablePeers.first else {
        state = .failed(.helperOffline)
        return
      }
      let now = Date()
      let payload = RenewalPairingRequestPayload(
        protocolVersion: RenewalBridgeConstants.protocolVersion,
        requestID: UUID(),
        issuedAt: now,
        expiresAt: now.addingTimeInterval(RenewalBridgeConstants.maximumRequestLifetime),
        pairingCode: code,
        deviceName: localPeer.displayName,
        devicePublicKey: identity.publicKeyData
      )
      do {
        pendingPairingRequest = SignedRenewalPairingRequest(
          payload: payload,
          signature: try identity.signature(for: payload)
        )
        pendingHelperChallenge = nil
        pendingRenewalRequest = nil
        state = .pairing
        let intent = RenewalInvitationIntent(
          protocolVersion: RenewalBridgeConstants.protocolVersion,
          operation: .pair
        )
        browser.invitePeer(
          peer,
          to: session,
          withContext: try RenewalCanonicalCoding.encode(intent),
          timeout: 30
        )
        schedulePairingTimeout(requestID: payload.requestID)
      } catch {
        state = .failed(.invalidRequest)
      }
    }

    func requestRenewal(standingAuthorization: Bool = false) {
      guard let trustedHelper, let peer = matchingPeer(named: trustedHelper.name) else {
        state = .failed(.helperOffline)
        recordLocalFailure(
          .helperOffline,
          authorization: standingAuthorization ? .standing : .oneTap
        )
        return
      }
      let now = Date()
      let payload = RenewalRequestPayload(
        protocolVersion: RenewalBridgeConstants.protocolVersion,
        requestID: UUID(),
        issuedAt: now,
        expiresAt: now.addingTimeInterval(RenewalBridgeConstants.maximumRequestLifetime),
        nonce: RenewalBridgeSecurity.randomNonce(),
        pairingID: trustedHelper.pairingID,
        bundleIdentifier: RenewalBridgeConstants.expectedBundleIdentifier,
        installedBuildID: buildInfo.build,
        authorization: standingAuthorization ? .standing : .oneTap,
        currentProfileExpirationDate: provisioningSummary?.expirationDate,
        currentProfileFingerprint: provisioningSummary?.profileFingerprint
      )
      do {
        pendingRenewalRequest = SignedRenewalRequest(
          payload: payload,
          signature: try identity.signature(for: payload)
        )
        let challengePayload = RenewalHelperChallengePayload(
          protocolVersion: RenewalBridgeConstants.protocolVersion,
          requestID: payload.requestID,
          issuedAt: now,
          expiresAt: payload.expiresAt,
          nonce: RenewalBridgeSecurity.randomNonce(),
          pairingID: trustedHelper.pairingID
        )
        pendingHelperChallenge = SignedRenewalHelperChallenge(
          payload: challengePayload,
          signature: try identity.signature(for: challengePayload)
        )
        pendingPairingRequest = nil
        try keychain.set(
          try RenewalCanonicalCoding.encode(
            PendingRenewalEvidence(
              requestedAt: now,
              previousBuildID: buildInfo.build,
              previousExpirationDate: provisioningSummary?.expirationDate,
              previousProfileFingerprint: provisioningSummary?.profileFingerprint,
              authorization: payload.authorization
            )
          ),
          for: "pending-renewal"
        )
        state = .renewing
        let intent = RenewalInvitationIntent(
          protocolVersion: RenewalBridgeConstants.protocolVersion,
          operation: .renew
        )
        browser.invitePeer(
          peer,
          to: session,
          withContext: try RenewalCanonicalCoding.encode(intent),
          timeout: 30
        )
        scheduleRenewalTimeout(
          requestID: payload.requestID,
          authorization: payload.authorization
        )
      } catch {
        pendingHelperChallenge = nil
        pendingRenewalRequest = nil
        state = .failed(.invalidRequest)
        recordLocalFailure(
          .invalidRequest,
          authorization: standingAuthorization ? .standing : .oneTap
        )
      }
    }

    func considerStandingRenewal(enabled: Bool, lastAttemptAt: Date?) {
      guard !hasAttemptedStandingRenewal,
        RenewalStandingAuthorizationGate.shouldAttempt(
          enabled: enabled,
          warningLevel: RenewalWarningLevel.level(
            expirationDate: provisioningSummary?.expirationDate
          ),
          lastAttemptAt: lastAttemptAt
        )
      else { return }
      hasAttemptedStandingRenewal = true
      requestRenewal(standingAuthorization: true)
    }

    func latestStandingAttemptAt(completedAuditAttemptAt: Date?) -> Date? {
      let pendingAttemptAt: Date? = {
        guard let data = try? keychain.data(for: "pending-renewal"),
          let pending = try? RenewalCanonicalCoding.decode(
            PendingRenewalEvidence.self,
            from: data
          )
        else {
          return nil
        }
        return pending.requestedAt
      }()
      return [completedAuditAttemptAt, pendingAttemptAt].compactMap { $0 }.max()
    }

    func removePairing() {
      try? keychain.delete("trusted-helper")
      trustedHelper = nil
      pendingTrustedHelper = nil
      pendingHelperChallenge = nil
      pendingRenewalRequest = nil
      session.disconnect()
      state = availablePeers.isEmpty ? .searching : .helperAvailable
    }

    func confirmPendingHelper() {
      guard let pendingTrustedHelper else { return }
      do {
        try keychain.set(
          try RenewalCanonicalCoding.encode(pendingTrustedHelper),
          for: "trusted-helper"
        )
        trustedHelper = pendingTrustedHelper
        self.pendingTrustedHelper = nil
        state = .paired
      } catch {
        state = .failed(.pairingRejected)
      }
    }

    func cancelPendingHelper() {
      pendingTrustedHelper = nil
      state = availablePeers.isEmpty ? .searching : .helperAvailable
    }

    func acknowledgeAuditEvent(id: UUID) {
      guard lastAuditEvent?.id == id else { return }
      try? keychain.delete("unrecorded-audit")
    }

    private func matchingPeer(named name: String) -> MCPeerID? {
      availablePeers.first { $0.displayName == name }
    }

    private func schedulePairingTimeout(requestID: UUID) {
      Task { [weak self] in
        try? await Task.sleep(nanoseconds: 35_000_000_000)
        guard let self, pendingPairingRequest?.payload.requestID == requestID else { return }
        pendingPairingRequest = nil
        pendingHelperChallenge = nil
        state = .failed(.helperOffline)
      }
    }

    private func scheduleRenewalTimeout(
      requestID: UUID,
      authorization: RenewalRequestAuthorization
    ) {
      Task { [weak self] in
        try? await Task.sleep(nanoseconds: 35_000_000_000)
        guard let self, pendingRenewalRequest?.payload.requestID == requestID else { return }
        pendingHelperChallenge = nil
        pendingRenewalRequest = nil
        state = .failed(.helperOffline)
        recordLocalFailure(.helperOffline, authorization: authorization)
      }
    }

    private func sendPendingMessage(to peer: MCPeerID) {
      do {
        let message: RenewalWireMessage
        if let pendingPairingRequest {
          message = RenewalWireMessage(
            kind: .pairingRequest,
            payload: try RenewalCanonicalCoding.encode(pendingPairingRequest)
          )
        } else if let pendingHelperChallenge {
          message = RenewalWireMessage(
            kind: .helperChallenge,
            payload: try RenewalCanonicalCoding.encode(pendingHelperChallenge)
          )
        } else if let pendingRenewalRequest, let trustedHelper {
          let encryptedRequest = try RenewalEncryptionIdentity.seal(
            pendingRenewalRequest,
            to: trustedHelper.encryptionPublicKey
          )
          message = RenewalWireMessage(
            kind: .renewalRequest,
            payload: try RenewalCanonicalCoding.encode(encryptedRequest)
          )
        } else {
          return
        }
        let data = try RenewalCanonicalCoding.encode(message)
        guard data.count <= RenewalBridgeConstants.maximumMessageBytes else {
          throw RenewalBridgeError.oversizedMessage
        }
        try session.send(data, toPeers: [peer], with: .reliable)
      } catch {
        state = .failed(.invalidRequest)
      }
    }

    private func receive(_ data: Data, from peer: MCPeerID) {
      do {
        let message = try RenewalCanonicalCoding.decode(RenewalWireMessage.self, from: data)
        switch message.kind {
        case .pairingResponse:
          guard let request = pendingPairingRequest else {
            throw RenewalBridgeError.invalidPairing
          }
          let response = try RenewalCanonicalCoding.decode(
            SignedRenewalPairingResponse.self,
            from: message.payload
          )
          try RenewalBridgeSecurity.validatePairingResponseEnvelope(
            response,
            requestID: request.payload.requestID,
            devicePublicKey: identity.publicKeyData
          )
          guard response.payload.accepted else {
            pendingPairingRequest = nil
            state = .failed(response.payload.resultCode)
            session.disconnect()
            return
          }
          try RenewalBridgeSecurity.validate(
            response,
            requestID: request.payload.requestID,
            devicePublicKey: identity.publicKeyData
          )
          let helper = RenewalTrustedHelper(
            name: peer.displayName,
            pairingID: response.payload.pairingID ?? "",
            publicKey: response.payload.helperPublicKey,
            encryptionPublicKey: response.payload.helperEncryptionPublicKey
          )
          pendingTrustedHelper = helper
          pendingPairingRequest = nil
          state = .pairing
          session.disconnect()
        case .helperChallengeResponse:
          guard let challenge = pendingHelperChallenge, let trustedHelper,
            pendingRenewalRequest?.payload.requestID == challenge.payload.requestID
          else {
            throw RenewalBridgeError.invalidPairing
          }
          let response = try RenewalCanonicalCoding.decode(
            SignedRenewalHelperChallengeResponse.self,
            from: message.payload
          )
          try RenewalBridgeSecurity.validate(
            response,
            expectedChallenge: challenge.payload,
            helperPublicKey: trustedHelper.publicKey
          )
          pendingHelperChallenge = nil
          sendPendingMessage(to: peer)
        case .renewalResponse:
          guard let request = pendingRenewalRequest, let trustedHelper else {
            throw RenewalBridgeError.invalidPairing
          }
          let response = try RenewalCanonicalCoding.decode(
            SignedRenewalResponse.self,
            from: message.payload
          )
          try RenewalBridgeSecurity.validate(
            response,
            requestID: request.payload.requestID,
            expectedPairingID: trustedHelper.pairingID,
            helperPublicKey: trustedHelper.publicKey
          )
          let audit = RenewalAuditEvent(
            requestedAt: request.payload.issuedAt,
            completedAt: response.payload.completedAt,
            resultCode: response.payload.resultCode,
            authorization: request.payload.authorization,
            previousBuildID: request.payload.installedBuildID,
            installedBuildID: response.payload.installedBuildID,
            signatureExpirationDate: response.payload.signatureExpirationDate
          )
          publishAudit(audit)
          pendingHelperChallenge = nil
          pendingRenewalRequest = nil
          state =
            response.payload.resultCode == .success
            ? .succeeded : .failed(response.payload.resultCode)
          session.disconnect()
        case .pairingRequest, .helperChallenge, .renewalRequest:
          throw RenewalBridgeError.invalidEncoding
        }
      } catch {
        if let request = pendingRenewalRequest {
          pendingHelperChallenge = nil
          pendingRenewalRequest = nil
          state = .failed(.invalidRequest)
          recordLocalFailure(
            .invalidRequest,
            authorization: request.payload.authorization
          )
          session.cancelConnectPeer(peer)
        } else {
          state = .failed(.invalidRequest)
        }
      }
    }

    private func recordLocalFailure(
      _ result: RenewalResultCode,
      authorization: RenewalRequestAuthorization
    ) {
      let now = Date()
      publishAudit(
        RenewalAuditEvent(
          requestedAt: now,
          completedAt: now,
          resultCode: result,
          authorization: authorization,
          previousBuildID: buildInfo.build
        )
      )
    }

    private func publishAudit(_ event: RenewalAuditEvent) {
      try? keychain.set(try RenewalCanonicalCoding.encode(event), for: "unrecorded-audit")
      try? keychain.delete("pending-renewal")
      lastAuditEvent = event
    }

    private func recoverPendingAuditIfPossible() {
      if let data = try? keychain.data(for: "unrecorded-audit"),
        let event = try? RenewalCanonicalCoding.decode(RenewalAuditEvent.self, from: data)
      {
        lastAuditEvent = event
        return
      }
      guard let data = try? keychain.data(for: "pending-renewal"),
        let pending = try? RenewalCanonicalCoding.decode(PendingRenewalEvidence.self, from: data),
        let currentProfile = provisioningSummary,
        profileWasRenewed(currentProfile, comparedWith: pending)
      else { return }
      publishAudit(
        RenewalAuditEvent(
          requestedAt: pending.requestedAt,
          completedAt: Date(),
          resultCode: .success,
          authorization: pending.authorization,
          previousBuildID: pending.previousBuildID,
          installedBuildID: buildInfo.build,
          signatureExpirationDate: currentProfile.expirationDate
        )
      )
      state = .succeeded
    }

    private func profileWasRenewed(
      _ current: ProvisioningProfileSummary,
      comparedWith pending: PendingRenewalEvidence
    ) -> Bool {
      if let previousFingerprint = pending.previousProfileFingerprint,
        !previousFingerprint.isEmpty,
        !current.profileFingerprint.isEmpty,
        current.profileFingerprint != previousFingerprint
      {
        return true
      }
      guard let previousExpiration = pending.previousExpirationDate else { return false }
      return current.expirationDate.timeIntervalSince(previousExpiration) > 60
    }
  }

  extension RenewalBridgeController: MCNearbyServiceBrowserDelegate {
    nonisolated func browser(
      _ browser: MCNearbyServiceBrowser,
      foundPeer peerID: MCPeerID,
      withDiscoveryInfo info: [String: String]?
    ) {
      Task { @MainActor in
        guard !availablePeers.contains(peerID) else { return }
        availablePeers.append(peerID)
        availableHelperNames = availablePeers.map(\.displayName).sorted()
        if trustedHelper == nil, state == .searching || state == .idle {
          state = .helperAvailable
        }
      }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
      Task { @MainActor in
        availablePeers.removeAll { $0 == peerID }
        availableHelperNames = availablePeers.map(\.displayName).sorted()
        if trustedHelper == nil {
          state = availablePeers.isEmpty ? .searching : .helperAvailable
        }
      }
    }

    nonisolated func browser(
      _ browser: MCNearbyServiceBrowser,
      didNotStartBrowsingForPeers error: Error
    ) {
      Task { @MainActor in state = .failed(.helperOffline) }
    }
  }

  extension RenewalBridgeController: MCSessionDelegate {
    nonisolated func session(
      _ session: MCSession,
      peer peerID: MCPeerID,
      didChange state: MCSessionState
    ) {
      guard state == .connected else { return }
      Task { @MainActor in sendPendingMessage(to: peerID) }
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
    ) {
      stream.close()
      session.cancelConnectPeer(peerID)
    }

    nonisolated func session(
      _ session: MCSession,
      didStartReceivingResourceWithName resourceName: String,
      fromPeer peerID: MCPeerID,
      with progress: Progress
    ) {
      progress.cancel()
      session.cancelConnectPeer(peerID)
    }

    nonisolated func session(
      _ session: MCSession,
      didFinishReceivingResourceWithName resourceName: String,
      fromPeer peerID: MCPeerID,
      at localURL: URL?,
      withError error: Error?
    ) {
      if let localURL {
        try? FileManager.default.removeItem(at: localURL)
      }
      session.cancelConnectPeer(peerID)
    }
  }
#endif
