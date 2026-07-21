import Foundation
import XCTest

@testable import AdaptiveLearning

final class LearningPackContractTests: XCTestCase {
  func testValidEnglishArabicAndMixedPacksProduceStablePreviews() throws {
    let english = try preview(.english)
    let arabic = try preview(.arabic)
    let mixed = try preview(.mixed)
    let repeatedMixed = try preview(.mixed)

    XCTAssertEqual(english.document.languages, [.english])
    XCTAssertEqual(english.itemCount, 2)
    XCTAssertEqual(arabic.document.languages, [.arabic])
    XCTAssertEqual(arabic.document.units[0].items[0].prompt, "ما المقصود بالاسترجاع النشط؟")
    XCTAssertEqual(mixed.document.languages, [.english, .arabic])
    XCTAssertEqual(mixed.itemCount, 2)
    XCTAssertEqual(mixed.aggregate.units.map(\.id), repeatedMixed.aggregate.units.map(\.id))
    XCTAssertEqual(mixed.aggregate.items.map(\.id), repeatedMixed.aggregate.items.map(\.id))
  }

  func testNewRevisionUsesDistinctRecordIDsWhileKeepingStablePackID() throws {
    let first = try preview(.mixed)
    let second = try preview(.mixedRevision2)

    XCTAssertEqual(first.document.packID, second.document.packID)
    XCTAssertEqual(first.document.revision, 1)
    XCTAssertEqual(second.document.revision, 2)
    XCTAssertNotEqual(first.aggregate.units[0].id, second.aggregate.units[0].id)
    XCTAssertNotEqual(first.aggregate.items[0].id, second.aggregate.items[0].id)
    XCTAssertEqual(second.itemCount, 3)
  }

  func testCorruptedChecksumIsRejectedWithRepairablePath() throws {
    XCTAssertThrowsError(
      try LearningPackContractValidator.makePreview(from: Data(try sample(.corrupted).utf8))
    ) { error in
      XCTAssertEqual(
        error as? LearningPackImportIssue,
        LearningPackImportIssue(
          code: .checksumMismatch,
          path: "$.checksum.value",
          detail: "The checksum does not match the canonical pack payload."
        )
      )
    }
  }

  func testBrokenEvidenceIsRejectedEvenWithAValidChecksum() throws {
    let data = try mutatedValidData(.english) { root in
      var units = root["units"] as! [[String: Any]]
      var unit = units[0]
      var items = unit["items"] as! [[String: Any]]
      var item = items[0]
      item["evidenceIds"] = ["evidence.missing"]
      items[0] = item
      unit["items"] = items
      units[0] = unit
      root["units"] = units
    }

    XCTAssertThrowsError(try LearningPackContractValidator.makePreview(from: data)) { error in
      let issue = error as? LearningPackImportIssue
      XCTAssertEqual(issue?.code, .brokenEvidence)
      XCTAssertEqual(issue?.path, "$.units[0].items[0].evidenceIds")
    }
  }

  func testUnknownFieldsAndOversizedInputAreRejectedBeforePersistence() throws {
    let unknownFieldData = try mutatedValidData(.english) { root in
      root["unexpected"] = true
    }
    XCTAssertThrowsError(
      try LearningPackContractValidator.makePreview(from: unknownFieldData)
    ) { error in
      XCTAssertEqual((error as? LearningPackImportIssue)?.code, .unknownField)
      XCTAssertEqual((error as? LearningPackImportIssue)?.path, "$.unexpected")
    }

    let oversized = Data(repeating: 0x20, count: LearningPackContractValidator.maximumByteCount + 1)
    XCTAssertThrowsError(try LearningPackContractValidator.makePreview(from: oversized)) { error in
      XCTAssertEqual((error as? LearningPackImportIssue)?.code, .fileTooLarge)
    }
  }

  func testEvidenceLinksCannotUseLocalOrExecutableSchemes() throws {
    for unsafeURL in ["file:///private/user-note.txt", "javascript:alert(1)"] {
      let data = try mutatedValidData(.english) { root in
        var sources = root["sources"] as! [[String: Any]]
        sources[0]["url"] = unsafeURL
        root["sources"] = sources
      }

      XCTAssertThrowsError(try LearningPackContractValidator.makePreview(from: data)) { error in
        let issue = error as? LearningPackImportIssue
        XCTAssertEqual(issue?.code, .invalidValue)
        XCTAssertEqual(issue?.path, "$.sources[0].url")
      }
    }
  }

  func testCommittedJSONSchemaIsStrictVersionOneContract() throws {
    let testsDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    let repositoryRoot = testsDirectory.deletingLastPathComponent().deletingLastPathComponent()
    let schemaURL = repositoryRoot.appendingPathComponent("Contracts/LearningPack/v1.schema.json")
    let data = try Data(contentsOf: schemaURL)
    let schema = try XCTUnwrap(
      JSONSerialization.jsonObject(with: data) as? [String: Any]
    )
    let properties = try XCTUnwrap(schema["properties"] as? [String: Any])

    XCTAssertEqual(schema["$schema"] as? String, "https://json-schema.org/draft/2020-12/schema")
    XCTAssertEqual(schema["additionalProperties"] as? Bool, false)
    XCTAssertNotNil(properties["checksum"])
    XCTAssertNotNil(properties["evidence"])
    XCTAssertNotNil(properties["relationships"])
    XCTAssertNotNil(properties["misconceptions"])
  }

  func testCommittedFilesImportExamplePassesRuntimeValidation() throws {
    let testsDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    let repositoryRoot = testsDirectory.deletingLastPathComponent().deletingLastPathComponent()
    let exampleURL = repositoryRoot.appendingPathComponent(
      "Contracts/LearningPack/examples/phase06-english-v1.json"
    )

    let preview = try LearningPackContractValidator.makePreview(
      from: Data(contentsOf: exampleURL)
    )

    XCTAssertEqual(preview.document.packID, "phase06.english")
    XCTAssertEqual(preview.document.revision, 1)
    XCTAssertEqual(preview.itemCount, 2)
  }

  func testAppBundleRegistersJSONDocumentsForFilesAndShareOpening() throws {
    let documentTypes = try XCTUnwrap(
      Bundle.main.object(forInfoDictionaryKey: "CFBundleDocumentTypes") as? [[String: Any]]
    )
    let jsonType = try XCTUnwrap(documentTypes.first)

    XCTAssertEqual(jsonType["CFBundleTypeRole"] as? String, "Viewer")
    XCTAssertEqual(jsonType["LSHandlerRank"] as? String, "Alternate")
    XCTAssertEqual(jsonType["LSItemContentTypes"] as? [String], ["public.json"])
    XCTAssertEqual(
      Bundle.main.object(forInfoDictionaryKey: "LSSupportsOpeningDocumentsInPlace") as? Bool,
      true
    )
  }

  private func preview(_ sample: Phase06SyntheticLearningPack) throws -> LearningPackImportPreview {
    try LearningPackContractValidator.makePreview(from: Data(try self.sample(sample).utf8))
  }

  private func sample(_ sample: Phase06SyntheticLearningPack) throws -> String {
    try sample.json()
  }

  private func mutatedValidData(
    _ sample: Phase06SyntheticLearningPack,
    mutation: (inout [String: Any]) -> Void
  ) throws -> Data {
    let valid = Data(try self.sample(sample).utf8)
    var root = try XCTUnwrap(
      JSONSerialization.jsonObject(with: valid) as? [String: Any]
    )
    mutation(&root)
    root["checksum"] = ["algorithm": "sha256", "value": ""]
    let placeholder = try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    let checksum = try LearningPackChecksumComputer.checksumValue(for: placeholder)
    root["checksum"] = ["algorithm": "sha256", "value": checksum]
    return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
  }
}
