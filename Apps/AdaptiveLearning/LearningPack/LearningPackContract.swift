import CryptoKit
import Foundation

enum LibraryLearningState: String, Codable, CaseIterable, Identifiable, Sendable {
  case new
  case learning
  case fragile
  case stable
  case transferNeeded = "transfer-needed"
  case paused
  case temporarilyComplete = "temporarily-complete"

  var id: Self { self }
}

enum LearningPackItemKind: String, Codable, CaseIterable, Sendable {
  case fact
  case concept
  case procedure
  case causalRelationship = "causal-relationship"
  case comparison
  case misconception
  case appliedSkill = "applied-skill"
  case synthesis
}

enum LearningPackRelationshipKind: String, Codable, CaseIterable, Sendable {
  case prerequisite
  case supports
  case contrasts
  case causes
  case applies
}

struct LearningPackChecksum: Codable, Equatable, Sendable {
  let algorithm: String
  let value: String
}

struct LearningPackSourceDocument: Codable, Equatable, Identifiable, Sendable {
  let id: String
  let title: String
  let locator: String?
  let url: String?
}

struct LearningPackEvidenceDocument: Codable, Equatable, Identifiable, Sendable {
  let id: String
  let sourceID: String
  let locator: String
  let excerpt: String?

  enum CodingKeys: String, CodingKey {
    case id
    case sourceID = "sourceId"
    case locator
    case excerpt
  }
}

struct LearningPackItemDocument: Codable, Equatable, Identifiable, Sendable {
  let id: String
  let kind: LearningPackItemKind
  let prompt: String
  let answer: String
  let importance: Double
  let evidenceIDs: [String]

  enum CodingKeys: String, CodingKey {
    case id
    case kind
    case prompt
    case answer
    case importance
    case evidenceIDs = "evidenceIds"
  }
}

struct LearningPackUnitDocument: Codable, Equatable, Identifiable, Sendable {
  let id: String
  let order: Int
  let title: String
  let summary: String
  let evidenceIDs: [String]
  let items: [LearningPackItemDocument]

  enum CodingKeys: String, CodingKey {
    case id
    case order
    case title
    case summary
    case evidenceIDs = "evidenceIds"
    case items
  }
}

struct LearningPackRelationshipDocument: Codable, Equatable, Sendable {
  let fromItemID: String
  let toItemID: String
  let kind: LearningPackRelationshipKind

  enum CodingKeys: String, CodingKey {
    case fromItemID = "fromItemId"
    case toItemID = "toItemId"
    case kind
  }
}

struct LearningPackMisconceptionDocument: Codable, Equatable, Identifiable, Sendable {
  let id: String
  let itemID: String
  let claim: String
  let correction: String
  let evidenceIDs: [String]

  enum CodingKeys: String, CodingKey {
    case id
    case itemID = "itemId"
    case claim
    case correction
    case evidenceIDs = "evidenceIds"
  }
}

enum LearningPackDocumentRedactionError: Error, Equatable {
  case unitNotFound
}

struct LearningPackDocument: Codable, Equatable, Sendable {
  static let currentSchemaVersion = 1

  let schemaVersion: Int
  let packID: String
  let revision: Int
  let title: String
  let languages: [AppLanguage]
  let learningGoal: String
  let sources: [LearningPackSourceDocument]
  let evidence: [LearningPackEvidenceDocument]
  let units: [LearningPackUnitDocument]
  let relationships: [LearningPackRelationshipDocument]
  let misconceptions: [LearningPackMisconceptionDocument]
  let checksum: LearningPackChecksum

  enum CodingKeys: String, CodingKey {
    case schemaVersion
    case packID = "packId"
    case revision
    case title
    case languages
    case learningGoal
    case sources
    case evidence
    case units
    case relationships
    case misconceptions
    case checksum
  }

  func encodedWithComputedChecksum(prettyPrinted: Bool = false) throws -> Data {
    let placeholder = LearningPackDocument(
      schemaVersion: schemaVersion,
      packID: packID,
      revision: revision,
      title: title,
      languages: languages,
      learningGoal: learningGoal,
      sources: sources,
      evidence: evidence,
      units: units,
      relationships: relationships,
      misconceptions: misconceptions,
      checksum: LearningPackChecksum(algorithm: "sha256", value: "")
    )
    let placeholderData = try Self.encoder(prettyPrinted: false).encode(placeholder)
    let value = try LearningPackChecksumComputer.checksumValue(for: placeholderData)
    let finalized = LearningPackDocument(
      schemaVersion: schemaVersion,
      packID: packID,
      revision: revision,
      title: title,
      languages: languages,
      learningGoal: learningGoal,
      sources: sources,
      evidence: evidence,
      units: units,
      relationships: relationships,
      misconceptions: misconceptions,
      checksum: LearningPackChecksum(algorithm: "sha256", value: value)
    )
    return try Self.encoder(prettyPrinted: prettyPrinted).encode(finalized)
  }

  func removingUnit(withID removedUnitID: String) throws -> LearningPackDocument {
    let retainedUnits = units.filter { $0.id != removedUnitID }
    guard retainedUnits.count + 1 == units.count else {
      throw LearningPackDocumentRedactionError.unitNotFound
    }

    let retainedItemIDs = Set(retainedUnits.flatMap(\.items).map(\.id))
    let retainedRelationships = relationships.filter {
      retainedItemIDs.contains($0.fromItemID) && retainedItemIDs.contains($0.toItemID)
    }
    let retainedMisconceptions = misconceptions.filter {
      retainedItemIDs.contains($0.itemID)
    }
    let retainedEvidenceIDs = Set(
      retainedUnits.flatMap { unit in
        unit.evidenceIDs + unit.items.flatMap(\.evidenceIDs)
      } + retainedMisconceptions.flatMap(\.evidenceIDs)
    )
    let retainedEvidence = evidence.filter { retainedEvidenceIDs.contains($0.id) }
    let retainedSourceIDs = Set(retainedEvidence.map(\.sourceID))
    let retainedSources = sources.filter { retainedSourceIDs.contains($0.id) }

    let redacted = LearningPackDocument(
      schemaVersion: schemaVersion,
      packID: packID,
      revision: revision,
      title: title,
      languages: languages,
      learningGoal: learningGoal,
      sources: retainedSources,
      evidence: retainedEvidence,
      units: retainedUnits,
      relationships: retainedRelationships,
      misconceptions: retainedMisconceptions,
      checksum: LearningPackChecksum(algorithm: "sha256", value: "")
    )
    let encoded = try redacted.encodedWithComputedChecksum()
    return try JSONDecoder().decode(LearningPackDocument.self, from: encoded)
  }

  private static func encoder(prettyPrinted: Bool) -> JSONEncoder {
    let encoder = JSONEncoder()
    encoder.outputFormatting = prettyPrinted ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
    return encoder
  }
}

enum LearningPackChecksumComputer {
  static func checksumValue(for data: Data) throws -> String {
    guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      throw LearningPackImportIssue(
        code: .invalidJSON,
        path: "$",
        detail: "The top-level JSON value must be an object."
      )
    }
    object.removeValue(forKey: "checksum")
    let canonical = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    return SHA256.hash(data: canonical).map { String(format: "%02x", $0) }.joined()
  }
}

struct LearningPackImportAggregate: Equatable, Sendable {
  let pack: LearningPack
  let units: [LearningUnit]
  let items: [MemoryItem]
}

struct LearningPackImportPreview: Equatable, Identifiable, Sendable {
  var id: String { aggregate.pack.id.persistenceKey }

  let document: LearningPackDocument
  let aggregate: LearningPackImportAggregate
  let unitCount: Int
  let itemCount: Int
  let evidenceCount: Int
  let sourceCount: Int
}

enum LearningPackStoredImportOutcome: Equatable, Sendable {
  case imported
  case duplicate
}

enum LearningPackImportIssueCode: String, Codable, Sendable {
  case cannotReadFile
  case fileTooLarge
  case invalidJSON
  case missingField
  case unknownField
  case unsupportedSchema
  case invalidValue
  case duplicateIdentifier
  case brokenEvidence
  case checksumMismatch
  case revisionConflict
}

struct LearningPackImportIssue: Error, Equatable, Sendable {
  let code: LearningPackImportIssueCode
  let path: String
  let detail: String
}

enum LearningPackStableIdentifier {
  static func uuid(packID: String, revision: Int, kind: String, externalID: String) -> UUID {
    let input = "LearningPack|\(packID)|\(revision)|\(kind)|\(externalID)"
    let digest = Array(SHA256.hash(data: Data(input.utf8)).prefix(16))
    var bytes = digest
    bytes[6] = (bytes[6] & 0x0F) | 0x50
    bytes[8] = (bytes[8] & 0x3F) | 0x80
    return UUID(
      uuid: (
        bytes[0], bytes[1], bytes[2], bytes[3],
        bytes[4], bytes[5], bytes[6], bytes[7],
        bytes[8], bytes[9], bytes[10], bytes[11],
        bytes[12], bytes[13], bytes[14], bytes[15]
      )
    )
  }
}
