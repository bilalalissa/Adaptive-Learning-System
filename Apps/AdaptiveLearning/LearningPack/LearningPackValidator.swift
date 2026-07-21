import Foundation

enum LearningPackContractValidator {
  static let maximumByteCount = 5_000_000

  static func makePreview(from data: Data, now: Date = Date()) throws -> LearningPackImportPreview {
    guard data.count <= maximumByteCount else {
      throw LearningPackImportIssue(
        code: .fileTooLarge,
        path: "$",
        detail: "LearningPack files are limited to 5 MB."
      )
    }

    let rawObject: Any
    do {
      rawObject = try JSONSerialization.jsonObject(with: data)
    } catch {
      throw LearningPackImportIssue(
        code: .invalidJSON,
        path: "$",
        detail: "The file is not valid UTF-8 JSON."
      )
    }

    try validateStrictKeys(in: rawObject)

    let document: LearningPackDocument
    do {
      document = try JSONDecoder().decode(LearningPackDocument.self, from: data)
    } catch let error as DecodingError {
      throw decodingIssue(error)
    } catch {
      throw LearningPackImportIssue(
        code: .invalidJSON,
        path: "$",
        detail: "The file does not match the LearningPack v1 structure."
      )
    }

    try validate(document, sourceData: data)
    return makePreview(document: document, now: now)
  }

  private static func validate(_ document: LearningPackDocument, sourceData: Data) throws {
    guard document.schemaVersion == LearningPackDocument.currentSchemaVersion else {
      throw issue(
        .unsupportedSchema,
        "$.schemaVersion",
        "Only LearningPack schema version 1 is supported."
      )
    }
    try validateIdentifier(document.packID, path: "$.packId")
    guard document.revision > 0 else {
      throw issue(.invalidValue, "$.revision", "Revision must be a positive integer.")
    }
    try validateText(document.title, path: "$.title", maximumLength: 500)
    try validateText(document.learningGoal, path: "$.learningGoal", maximumLength: 2_000)
    guard !document.languages.isEmpty,
      document.languages.count == Set(document.languages.map(\.rawValue)).count
    else {
      throw issue(
        .invalidValue,
        "$.languages",
        "Include at least one unique supported language."
      )
    }
    guard document.sources.count <= 200,
      document.evidence.count <= 2_000,
      document.units.count <= 500,
      document.relationships.count <= 5_000,
      document.misconceptions.count <= 2_000
    else {
      throw issue(.invalidValue, "$", "The pack exceeds the supported collection limits.")
    }
    guard !document.sources.isEmpty else {
      throw issue(.brokenEvidence, "$.sources", "At least one source is required.")
    }
    guard !document.evidence.isEmpty else {
      throw issue(.brokenEvidence, "$.evidence", "At least one evidence record is required.")
    }
    guard !document.units.isEmpty else {
      throw issue(.invalidValue, "$.units", "At least one learning unit is required.")
    }

    let sourceIDs = try uniqueIdentifiers(document.sources.map(\.id), path: "$.sources")
    for (index, source) in document.sources.enumerated() {
      try validateText(source.title, path: "$.sources[\(index)].title", maximumLength: 500)
      if let locator = source.locator {
        try validateText(locator, path: "$.sources[\(index)].locator", maximumLength: 1_000)
      }
      if let url = source.url {
        guard url.count <= 2_048,
          url.hasPrefix("http://") || url.hasPrefix("https://"),
          let components = URLComponents(string: url),
          let host = components.host,
          !host.isEmpty
        else {
          throw issue(
            .invalidValue,
            "$.sources[\(index)].url",
            "Evidence links must use an http or https URL."
          )
        }
      }
    }

    let evidenceIDs = try uniqueIdentifiers(document.evidence.map(\.id), path: "$.evidence")
    for (index, evidence) in document.evidence.enumerated() {
      guard sourceIDs.contains(evidence.sourceID) else {
        throw issue(
          .brokenEvidence,
          "$.evidence[\(index)].sourceId",
          "The referenced source does not exist."
        )
      }
      try validateText(
        evidence.locator,
        path: "$.evidence[\(index)].locator",
        maximumLength: 1_000
      )
      if let excerpt = evidence.excerpt {
        try validateText(
          excerpt,
          path: "$.evidence[\(index)].excerpt",
          maximumLength: 4_000
        )
      }
    }

    _ = try uniqueIdentifiers(document.units.map(\.id), path: "$.units")
    var unitOrders: Set<Int> = []
    var itemIDs: Set<String> = []
    for (unitIndex, unit) in document.units.enumerated() {
      let unitPath = "$.units[\(unitIndex)]"
      guard unit.order >= 0, unitOrders.insert(unit.order).inserted else {
        throw issue(
          .duplicateIdentifier,
          "\(unitPath).order",
          "Unit order values must be unique non-negative integers."
        )
      }
      try validateText(unit.title, path: "\(unitPath).title", maximumLength: 500)
      try validateText(unit.summary, path: "\(unitPath).summary", maximumLength: 8_000)
      try validateEvidenceReferences(
        unit.evidenceIDs,
        knownEvidenceIDs: evidenceIDs,
        path: "\(unitPath).evidenceIds"
      )
      guard !unit.items.isEmpty, unit.items.count <= 1_000 else {
        throw issue(
          .invalidValue,
          "\(unitPath).items",
          "Each unit needs between 1 and 1,000 items."
        )
      }
      for (itemIndex, item) in unit.items.enumerated() {
        let itemPath = "\(unitPath).items[\(itemIndex)]"
        try validateIdentifier(item.id, path: "\(itemPath).id")
        guard itemIDs.insert(item.id).inserted else {
          throw issue(
            .duplicateIdentifier,
            "\(itemPath).id",
            "Item identifiers must be unique across the pack."
          )
        }
        try validateText(item.prompt, path: "\(itemPath).prompt", maximumLength: 12_000)
        try validateText(item.answer, path: "\(itemPath).answer", maximumLength: 12_000)
        guard (0...1).contains(item.importance) else {
          throw issue(
            .invalidValue,
            "\(itemPath).importance",
            "Importance must be between 0 and 1."
          )
        }
        try validateEvidenceReferences(
          item.evidenceIDs,
          knownEvidenceIDs: evidenceIDs,
          path: "\(itemPath).evidenceIds"
        )
      }
    }

    for (index, relationship) in document.relationships.enumerated() {
      guard itemIDs.contains(relationship.fromItemID),
        itemIDs.contains(relationship.toItemID),
        relationship.fromItemID != relationship.toItemID
      else {
        throw issue(
          .invalidValue,
          "$.relationships[\(index)]",
          "Relationship endpoints must reference two different existing items."
        )
      }
    }

    _ = try uniqueIdentifiers(document.misconceptions.map(\.id), path: "$.misconceptions")
    for (index, misconception) in document.misconceptions.enumerated() {
      let path = "$.misconceptions[\(index)]"
      guard itemIDs.contains(misconception.itemID) else {
        throw issue(
          .invalidValue,
          "\(path).itemId",
          "The misconception must reference an existing item."
        )
      }
      try validateText(misconception.claim, path: "\(path).claim", maximumLength: 4_000)
      try validateText(
        misconception.correction,
        path: "\(path).correction",
        maximumLength: 4_000
      )
      try validateEvidenceReferences(
        misconception.evidenceIDs,
        knownEvidenceIDs: evidenceIDs,
        path: "\(path).evidenceIds"
      )
    }

    guard document.checksum.algorithm == "sha256" else {
      throw issue(
        .invalidValue,
        "$.checksum.algorithm",
        "The checksum algorithm must be sha256."
      )
    }
    let expectedChecksum = try LearningPackChecksumComputer.checksumValue(for: sourceData)
    guard document.checksum.value == expectedChecksum else {
      throw issue(
        .checksumMismatch,
        "$.checksum.value",
        "The checksum does not match the canonical pack payload."
      )
    }
  }

  private static func makePreview(
    document: LearningPackDocument,
    now: Date
  ) -> LearningPackImportPreview {
    let pack = LearningPack(
      packID: document.packID,
      revision: document.revision,
      title: document.title,
      learningGoal: document.learningGoal,
      languages: document.languages,
      sourceReferences: document.sources.compactMap { $0.url ?? $0.locator },
      importedDocument: document,
      libraryState: .new,
      createdAt: now,
      updatedAt: now
    )

    let units = document.units.map { unit in
      LearningUnit(
        id: LearningPackStableIdentifier.uuid(
          packID: document.packID,
          revision: document.revision,
          kind: "unit",
          externalID: unit.id
        ),
        packID: document.packID,
        packRevision: document.revision,
        order: unit.order,
        title: unit.title,
        summary: unit.summary,
        updatedAt: now
      )
    }
    let items = document.units.flatMap { unit in
      unit.items.map { item in
        MemoryItem(
          id: LearningPackStableIdentifier.uuid(
            packID: document.packID,
            revision: document.revision,
            kind: "item",
            externalID: item.id
          ),
          unitID: LearningPackStableIdentifier.uuid(
            packID: document.packID,
            revision: document.revision,
            kind: "unit",
            externalID: unit.id
          ),
          prompt: item.prompt,
          answer: item.answer,
          importance: item.importance,
          updatedAt: now
        )
      }
    }

    return LearningPackImportPreview(
      document: document,
      aggregate: LearningPackImportAggregate(pack: pack, units: units, items: items),
      unitCount: units.count,
      itemCount: items.count,
      evidenceCount: document.evidence.count,
      sourceCount: document.sources.count
    )
  }

  private static func validateStrictKeys(in rawObject: Any) throws {
    let root = try strictObject(
      rawObject,
      path: "$",
      allowed: [
        "schemaVersion", "packId", "revision", "title", "languages", "learningGoal",
        "sources", "evidence", "units", "relationships", "misconceptions", "checksum",
      ],
      required: [
        "schemaVersion", "packId", "revision", "title", "languages", "learningGoal",
        "sources", "evidence", "units", "relationships", "misconceptions", "checksum",
      ]
    )
    for (index, value) in try strictArray(root["sources"], path: "$.sources").enumerated() {
      _ = try strictObject(
        value,
        path: "$.sources[\(index)]",
        allowed: ["id", "title", "locator", "url"],
        required: ["id", "title"]
      )
    }
    for (index, value) in try strictArray(root["evidence"], path: "$.evidence").enumerated() {
      _ = try strictObject(
        value,
        path: "$.evidence[\(index)]",
        allowed: ["id", "sourceId", "locator", "excerpt"],
        required: ["id", "sourceId", "locator"]
      )
    }
    for (unitIndex, value) in try strictArray(root["units"], path: "$.units").enumerated() {
      let unit = try strictObject(
        value,
        path: "$.units[\(unitIndex)]",
        allowed: ["id", "order", "title", "summary", "evidenceIds", "items"],
        required: ["id", "order", "title", "summary", "evidenceIds", "items"]
      )
      for (itemIndex, itemValue) in try strictArray(
        unit["items"], path: "$.units[\(unitIndex)].items"
      ).enumerated() {
        _ = try strictObject(
          itemValue,
          path: "$.units[\(unitIndex)].items[\(itemIndex)]",
          allowed: ["id", "kind", "prompt", "answer", "importance", "evidenceIds"],
          required: ["id", "kind", "prompt", "answer", "importance", "evidenceIds"]
        )
      }
    }
    for (index, value) in try strictArray(root["relationships"], path: "$.relationships")
      .enumerated()
    {
      _ = try strictObject(
        value,
        path: "$.relationships[\(index)]",
        allowed: ["fromItemId", "toItemId", "kind"],
        required: ["fromItemId", "toItemId", "kind"]
      )
    }
    for (index, value) in try strictArray(root["misconceptions"], path: "$.misconceptions")
      .enumerated()
    {
      _ = try strictObject(
        value,
        path: "$.misconceptions[\(index)]",
        allowed: ["id", "itemId", "claim", "correction", "evidenceIds"],
        required: ["id", "itemId", "claim", "correction", "evidenceIds"]
      )
    }
    guard let checksum = root["checksum"] else {
      throw issue(.missingField, "$.checksum", "A required field is missing.")
    }
    _ = try strictObject(
      checksum,
      path: "$.checksum",
      allowed: ["algorithm", "value"],
      required: ["algorithm", "value"]
    )
  }

  private static func strictObject(
    _ value: Any,
    path: String,
    allowed: Set<String>,
    required: Set<String>
  ) throws -> [String: Any] {
    guard let object = value as? [String: Any] else {
      throw issue(.invalidJSON, path, "Expected a JSON object.")
    }
    if let missing = required.subtracting(object.keys).sorted().first {
      throw issue(.missingField, "\(path).\(missing)", "A required field is missing.")
    }
    if let unknown = Set(object.keys).subtracting(allowed).sorted().first {
      throw issue(.unknownField, "\(path).\(unknown)", "This field is not part of v1.")
    }
    return object
  }

  private static func strictArray(_ value: Any?, path: String) throws -> [Any] {
    guard let array = value as? [Any] else {
      throw issue(.invalidJSON, path, "Expected a JSON array.")
    }
    return array
  }

  private static func uniqueIdentifiers(_ identifiers: [String], path: String) throws -> Set<String>
  {
    var values: Set<String> = []
    for (index, identifier) in identifiers.enumerated() {
      try validateIdentifier(identifier, path: "\(path)[\(index)].id")
      guard values.insert(identifier).inserted else {
        throw issue(
          .duplicateIdentifier,
          "\(path)[\(index)].id",
          "Identifiers must be unique."
        )
      }
    }
    return values
  }

  private static func validateIdentifier(_ value: String, path: String) throws {
    let allowed = CharacterSet(
      charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._:-")
    guard !value.isEmpty,
      value.count <= 128,
      value.unicodeScalars.allSatisfy(allowed.contains)
    else {
      throw issue(
        .invalidValue,
        path,
        "Use 1–128 letters, numbers, periods, underscores, colons, or hyphens."
      )
    }
  }

  private static func validateText(_ value: String, path: String, maximumLength: Int) throws {
    guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      value.count <= maximumLength
    else {
      throw issue(.invalidValue, path, "This text is empty or exceeds its size limit.")
    }
  }

  private static func validateEvidenceReferences(
    _ references: [String],
    knownEvidenceIDs: Set<String>,
    path: String
  ) throws {
    guard !references.isEmpty, references.count <= 200 else {
      throw issue(
        .brokenEvidence,
        path,
        "Include between 1 and 200 evidence references."
      )
    }
    guard references.count == Set(references).count,
      references.allSatisfy(knownEvidenceIDs.contains)
    else {
      throw issue(
        .brokenEvidence,
        path,
        "Evidence references must be unique and point to existing evidence."
      )
    }
  }

  private static func decodingIssue(_ error: DecodingError) -> LearningPackImportIssue {
    let path: String
    let detail: String
    switch error {
    case .keyNotFound(let key, let context):
      path = jsonPath(context.codingPath + [key])
      detail = "A required field is missing."
    case .typeMismatch(_, let context), .valueNotFound(_, let context):
      path = jsonPath(context.codingPath)
      detail = "A field has the wrong JSON type."
    case .dataCorrupted(let context):
      path = jsonPath(context.codingPath)
      detail = context.debugDescription
    @unknown default:
      path = "$"
      detail = "The file does not match the LearningPack v1 structure."
    }
    return LearningPackImportIssue(code: .invalidJSON, path: path, detail: detail)
  }

  private static func jsonPath(_ codingPath: [any CodingKey]) -> String {
    codingPath.reduce("$") { result, key in
      if let index = key.intValue {
        return "\(result)[\(index)]"
      }
      return "\(result).\(key.stringValue)"
    }
  }

  private static func issue(
    _ code: LearningPackImportIssueCode,
    _ path: String,
    _ detail: String
  ) -> LearningPackImportIssue {
    LearningPackImportIssue(code: code, path: path, detail: detail)
  }
}
