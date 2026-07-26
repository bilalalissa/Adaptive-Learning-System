import CryptoKit
import Foundation

enum PortableArchiveScope: String, Codable, CaseIterable, Identifiable, Sendable {
  case all
  case learningContent
  case learningHistory
  case settings

  var id: Self { self }
}

enum LocalDataDeletionScope: String, CaseIterable, Identifiable, Sendable {
  case learningHistory
  case learningContentAndHistory
  case allLearningData

  var id: Self { self }
}

struct LocalDataSummary: Equatable, Sendable {
  var userProfileCount = 0
  var learningPackCount = 0
  var learningUnitCount = 0
  var memoryItemCount = 0
  var sessionCount = 0
  var practiceEventCount = 0
  var reviewStateCount = 0
  var inkArtifactCount = 0
  var appSettingsCount = 0
  var sessionCheckpointCount = 0
  var approximateStoreBytes = 0

  var totalRecordCount: Int {
    userProfileCount
      + learningPackCount
      + learningUnitCount
      + memoryItemCount
      + sessionCount
      + practiceEventCount
      + reviewStateCount
      + inkArtifactCount
      + appSettingsCount
      + sessionCheckpointCount
  }

  static let empty = LocalDataSummary()
}

struct PortableLearningArchivePayload: Codable, Equatable, Sendable {
  var userProfiles: [UserProfile]
  var learningPacks: [LearningPack]
  var learningUnits: [LearningUnit]
  var memoryItems: [MemoryItem]
  var sessionRecords: [SessionRecord]
  var practiceEvents: [PracticeEvent]
  var reviewStates: [ReviewState]
  var inkArtifacts: [InkArtifact]
  var appSettings: [AppSettings]
  var sessionCheckpoints: [SessionRecord]

  static let empty = PortableLearningArchivePayload(
    userProfiles: [],
    learningPacks: [],
    learningUnits: [],
    memoryItems: [],
    sessionRecords: [],
    practiceEvents: [],
    reviewStates: [],
    inkArtifacts: [],
    appSettings: [],
    sessionCheckpoints: []
  )

  var recordCount: Int {
    userProfiles.count
      + learningPacks.count
      + learningUnits.count
      + memoryItems.count
      + sessionRecords.count
      + practiceEvents.count
      + reviewStates.count
      + inkArtifacts.count
      + appSettings.count
      + sessionCheckpoints.count
  }
}

struct PortableLearningArchive: Codable, Equatable, Sendable {
  static let formatIdentifier = "com.bilalalissa.adaptive-learning.portable-archive"
  static let currentFormatVersion = 1
  static let maximumRecordCount = 200_000
  static let maximumFileByteCount = 64 * 1_024 * 1_024
  static let maximumPreflightStoreByteCount = maximumFileByteCount * 2

  let format: String
  let formatVersion: Int
  let sourceSchemaVersion: Int
  let exportedAt: Date
  let scope: PortableArchiveScope
  let payload: PortableLearningArchivePayload
  let payloadSHA256: String

  init(
    sourceSchemaVersion: Int,
    exportedAt: Date = Date(),
    scope: PortableArchiveScope,
    payload: PortableLearningArchivePayload
  ) throws {
    format = Self.formatIdentifier
    formatVersion = Self.currentFormatVersion
    self.sourceSchemaVersion = sourceSchemaVersion
    self.exportedAt = exportedAt
    self.scope = scope
    self.payload = payload
    guard payload.recordCount <= Self.maximumRecordCount else {
      throw PortableArchiveError.tooManyRecords
    }
    payloadSHA256 = try Self.checksum(for: payload)
    try validate()
  }

  func validate() throws {
    guard format == Self.formatIdentifier else {
      throw PortableArchiveError.unsupportedFormat
    }
    guard formatVersion == Self.currentFormatVersion else {
      throw PortableArchiveError.unsupportedVersion(formatVersion)
    }
    guard sourceSchemaVersion > 0, sourceSchemaVersion <= SQLiteSchema.currentVersion else {
      throw PortableArchiveError.unsupportedSchema(sourceSchemaVersion)
    }
    guard payload.recordCount <= Self.maximumRecordCount else {
      throw PortableArchiveError.tooManyRecords
    }
    guard payloadSHA256 == (try Self.checksum(for: payload)) else {
      throw PortableArchiveError.checksumMismatch
    }

    for profile in payload.userProfiles {
      guard !profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw PortableArchiveError.invalidRecord
      }
    }
    for pack in payload.learningPacks {
      try pack.validate()
    }
    for unit in payload.learningUnits {
      try unit.validate()
    }
    for item in payload.memoryItems {
      try item.validate()
    }
    for session in payload.sessionRecords {
      try session.validate()
    }
    for event in payload.practiceEvents {
      try event.validate()
    }
    for reviewState in payload.reviewStates {
      try reviewState.validate()
    }
    for artifact in payload.inkArtifacts {
      try artifact.validate()
      if let previewData = artifact.previewData,
        !InkPreviewImagePolicy.accepts(previewData)
      {
        throw PortableArchiveError.invalidRecord
      }
    }
    for settings in payload.appSettings {
      try settings.validate()
    }
    for checkpoint in payload.sessionCheckpoints {
      try checkpoint.validate()
    }

    guard payload.appSettings.allSatisfy({ $0.id == "current" }),
      payload.learningPacks.allSatisfy({ Self.isSafeIdentifier($0.packID) }),
      payload.learningUnits.allSatisfy({
        Self.isSafeIdentifier($0.packID) && Self.isSafeIdentifier($0.id.uuidString)
      })
    else {
      throw PortableArchiveError.invalidRecord
    }

    guard Self.hasUniqueKeys(payload.userProfiles.map(\.id)),
      Self.hasUniqueKeys(payload.learningPacks.map(\.id)),
      Self.hasUniqueKeys(payload.learningUnits.map(\.id)),
      Self.hasUniqueKeys(payload.memoryItems.map(\.id)),
      Self.hasUniqueKeys(payload.sessionRecords.map(\.id)),
      Self.hasUniqueKeys(payload.practiceEvents.map(\.id)),
      Self.hasUniqueKeys(payload.reviewStates.map(\.id)),
      Self.hasUniqueKeys(payload.inkArtifacts.map(\.id)),
      Self.hasUniqueKeys(payload.appSettings.map(\.id)),
      Self.hasUniqueKeys(payload.sessionCheckpoints.map(\.id))
    else {
      throw PortableArchiveError.duplicateRecord
    }

    let packKeys = Set(payload.learningPacks.map(\.id))
    guard
      payload.learningUnits.allSatisfy({
        packKeys.contains(LearningPackRevisionID(packID: $0.packID, revision: $0.packRevision))
      })
    else {
      throw PortableArchiveError.invalidRelationship
    }

    let unitIDs = Set(payload.learningUnits.map(\.id))
    guard payload.memoryItems.allSatisfy({ unitIDs.contains($0.unitID) }) else {
      throw PortableArchiveError.invalidRelationship
    }

    let unitsByID = Dictionary(uniqueKeysWithValues: payload.learningUnits.map { ($0.id, $0) })
    let itemsByID = Dictionary(uniqueKeysWithValues: payload.memoryItems.map { ($0.id, $0) })
    let itemPackKeys = Dictionary(
      uniqueKeysWithValues: payload.memoryItems.compactMap {
        item -> (UUID, LearningPackRevisionID)? in
        guard let unit = unitsByID[item.unitID] else { return nil }
        return (
          item.id,
          LearningPackRevisionID(packID: unit.packID, revision: unit.packRevision)
        )
      }
    )
    let profileIDs = Set(payload.userProfiles.map(\.id))
    let sessionsByID = Dictionary(
      uniqueKeysWithValues: payload.sessionRecords.map { ($0.id, $0) }
    )
    let sessionIDs = Set(sessionsByID.keys)
    let itemIDs = Set(payload.memoryItems.map(\.id))
    let sessionPlansByID = Dictionary(
      uniqueKeysWithValues: payload.sessionRecords.map {
        ($0.id, Set($0.plannedItemIDs))
      }
    )
    let eventsByID = Dictionary(uniqueKeysWithValues: payload.practiceEvents.map { ($0.id, $0) })
    let artifactsByID = Dictionary(uniqueKeysWithValues: payload.inkArtifacts.map { ($0.id, $0) })

    guard
      payload.sessionRecords.allSatisfy({ session in
        let plannedItems = sessionPlansByID[session.id] ?? []
        guard profileIDs.contains(session.profileID),
          plannedItems.count == session.plannedItemIDs.count,
          plannedItems.allSatisfy({ itemsByID[$0] != nil })
        else {
          return false
        }
        guard let packID = session.packID, let packRevision = session.packRevision else {
          return true
        }
        let packKey = LearningPackRevisionID(packID: packID, revision: packRevision)
        return packKeys.contains(packKey)
          && plannedItems.allSatisfy({ itemPackKeys[$0] == packKey })
      }),
      payload.practiceEvents.allSatisfy({ event in
        sessionIDs.contains(event.sessionID) && itemIDs.contains(event.memoryItemID)
          && sessionPlansByID[event.sessionID]?.contains(event.memoryItemID) == true
          && (event.inkArtifactID == nil
            || artifactsByID[event.inkArtifactID!].map { artifact in
              artifact.sessionID == event.sessionID
                && artifact.memoryItemID == event.memoryItemID
                && artifact.practiceEventID == event.id
            } == true)
      }),
      payload.reviewStates.allSatisfy({ reviewState in
        itemIDs.contains(reviewState.memoryItemID)
          && (reviewState.lastPracticeEventID == nil
            || eventsByID[reviewState.lastPracticeEventID!]?.memoryItemID
              == reviewState.memoryItemID)
      }),
      payload.inkArtifacts.allSatisfy({ artifact in
        sessionIDs.contains(artifact.sessionID)
          && itemIDs.contains(artifact.memoryItemID)
          && (artifact.practiceEventID == nil
            || eventsByID[artifact.practiceEventID!].map { event in
              event.sessionID == artifact.sessionID
                && event.memoryItemID == artifact.memoryItemID
                && event.inkArtifactID == artifact.id
            } == true)
      }),
      payload.sessionCheckpoints.allSatisfy({ checkpoint in
        (checkpoint.status == .active || checkpoint.status == .paused)
          && sessionsByID[checkpoint.id] == checkpoint
      })
    else {
      throw PortableArchiveError.invalidRelationship
    }
  }

  static func encoder() -> JSONEncoder {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return encoder
  }

  static func decoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return decoder
  }

  private static func checksum(for payload: PortableLearningArchivePayload) throws -> String {
    let encoder = encoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    let digest = SHA256.hash(data: try encoder.encode(payload))
    return digest.map { String(format: "%02x", $0) }.joined()
  }

  private static func hasUniqueKeys<Key: Hashable>(_ keys: [Key]) -> Bool {
    Set(keys).count == keys.count
  }

  private static func isSafeIdentifier(_ value: String) -> Bool {
    !value.isEmpty
      && value.unicodeScalars.allSatisfy {
        !CharacterSet.controlCharacters.contains($0)
      }
  }
}

enum PortableArchiveError: Error, Equatable {
  case unsupportedFormat
  case unsupportedVersion(Int)
  case unsupportedSchema(Int)
  case fileTooLarge
  case tooManyRecords
  case checksumMismatch
  case duplicateRecord
  case invalidRecord
  case invalidRelationship
  case fullRestoreRequiresCompleteArchive
  case unreadableFile
}
