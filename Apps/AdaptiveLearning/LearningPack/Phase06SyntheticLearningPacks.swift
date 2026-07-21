import Foundation

enum Phase06SyntheticLearningPack: String, CaseIterable, Identifiable, Sendable {
  case english
  case arabic
  case mixed
  case mixedRevision2
  case corrupted

  var id: Self { self }

  func json() throws -> String {
    switch self {
    case .corrupted:
      let validData = try Self.document(kind: .english).encodedWithComputedChecksum(
        prettyPrinted: true
      )
      guard var object = try JSONSerialization.jsonObject(with: validData) as? [String: Any],
        var checksum = object["checksum"] as? [String: Any]
      else {
        throw LearningPackImportIssue(
          code: .invalidJSON,
          path: "$",
          detail: "The synthetic fixture could not be encoded."
        )
      }
      checksum["value"] = String(repeating: "0", count: 64)
      object["checksum"] = checksum
      let data = try JSONSerialization.data(
        withJSONObject: object,
        options: [.prettyPrinted, .sortedKeys]
      )
      return String(decoding: data, as: UTF8.self)
    default:
      let data = try Self.document(kind: self).encodedWithComputedChecksum(prettyPrinted: true)
      return String(decoding: data, as: UTF8.self)
    }
  }

  static func conflictingMixedRevisionOneJSON() throws -> String {
    let original = document(kind: .mixed)
    let changed = LearningPackDocument(
      schemaVersion: original.schemaVersion,
      packID: original.packID,
      revision: original.revision,
      title: "Changed content with a reused revision",
      languages: original.languages,
      learningGoal: original.learningGoal,
      sources: original.sources,
      evidence: original.evidence,
      units: original.units,
      relationships: original.relationships,
      misconceptions: original.misconceptions,
      checksum: original.checksum
    )
    return String(
      decoding: try changed.encodedWithComputedChecksum(prettyPrinted: true),
      as: UTF8.self
    )
  }

  private static func document(kind: Phase06SyntheticLearningPack) -> LearningPackDocument {
    switch kind {
    case .english, .corrupted:
      return LearningPackDocument(
        schemaVersion: 1,
        packID: "phase06.english",
        revision: 1,
        title: "Evidence-Based Recall",
        languages: [.english],
        learningGoal: "Explain why retrieval strengthens durable learning.",
        sources: [
          LearningPackSourceDocument(
            id: "source.retrieval",
            title: "Synthetic retrieval practice source",
            locator: "Section 1",
            url: "https://example.invalid/phase06/retrieval"
          )
        ],
        evidence: [
          LearningPackEvidenceDocument(
            id: "evidence.retrieval",
            sourceID: "source.retrieval",
            locator: "Section 1, paragraph 2",
            excerpt: "Synthetic evidence: effortful recall reinforces later access."
          )
        ],
        units: [
          LearningPackUnitDocument(
            id: "unit.retrieval",
            order: 0,
            title: "Retrieval practice",
            summary: "Recall from memory before reviewing the reference answer.",
            evidenceIDs: ["evidence.retrieval"],
            items: [
              LearningPackItemDocument(
                id: "item.retrieval.definition",
                kind: .concept,
                prompt: "What is retrieval practice?",
                answer: "Attempting to recall knowledge before looking at the answer.",
                importance: 0.9,
                evidenceIDs: ["evidence.retrieval"]
              ),
              LearningPackItemDocument(
                id: "item.retrieval.application",
                kind: .appliedSkill,
                prompt: "Give one example of retrieval practice.",
                answer: "Answering a question from memory before checking notes.",
                importance: 0.7,
                evidenceIDs: ["evidence.retrieval"]
              ),
            ]
          )
        ],
        relationships: [
          LearningPackRelationshipDocument(
            fromItemID: "item.retrieval.definition",
            toItemID: "item.retrieval.application",
            kind: .supports
          )
        ],
        misconceptions: [
          LearningPackMisconceptionDocument(
            id: "misconception.rereading",
            itemID: "item.retrieval.definition",
            claim: "Rereading is the same as retrieval practice.",
            correction: "Retrieval requires producing knowledge before reviewing it.",
            evidenceIDs: ["evidence.retrieval"]
          )
        ],
        checksum: LearningPackChecksum(algorithm: "sha256", value: "")
      )
    case .arabic:
      return LearningPackDocument(
        schemaVersion: 1,
        packID: "phase06.arabic",
        revision: 1,
        title: "الاسترجاع النشط",
        languages: [.arabic],
        learningGoal: "شرح فائدة محاولة الاسترجاع قبل مراجعة الإجابة.",
        sources: [
          LearningPackSourceDocument(
            id: "source.arabic",
            title: "مصدر اصطناعي عن الاسترجاع",
            locator: "القسم الأول",
            url: "https://example.invalid/phase06/arabic"
          )
        ],
        evidence: [
          LearningPackEvidenceDocument(
            id: "evidence.arabic",
            sourceID: "source.arabic",
            locator: "القسم الأول، الفقرة الثانية",
            excerpt: "دليل اصطناعي: تساعد محاولة الاسترجاع على تثبيت التعلم."
          )
        ],
        units: [
          LearningPackUnitDocument(
            id: "unit.arabic",
            order: 0,
            title: "مبدأ الاسترجاع",
            summary: "حاول التذكر أولًا، ثم راجع المرجع.",
            evidenceIDs: ["evidence.arabic"],
            items: [
              LearningPackItemDocument(
                id: "item.arabic.definition",
                kind: .concept,
                prompt: "ما المقصود بالاسترجاع النشط؟",
                answer: "استحضار المعرفة من الذاكرة قبل قراءة الإجابة.",
                importance: 0.9,
                evidenceIDs: ["evidence.arabic"]
              )
            ]
          )
        ],
        relationships: [],
        misconceptions: [],
        checksum: LearningPackChecksum(algorithm: "sha256", value: "")
      )
    case .mixed, .mixedRevision2:
      let revision = kind == .mixedRevision2 ? 2 : 1
      var items = [
        LearningPackItemDocument(
          id: "item.mixed.english",
          kind: .comparison,
          prompt: "Contrast recall with rereading.",
          answer: "Recall produces an answer from memory; rereading exposes the answer again.",
          importance: 0.8,
          evidenceIDs: ["evidence.mixed.english"]
        ),
        LearningPackItemDocument(
          id: "item.mixed.arabic",
          kind: .comparison,
          prompt: "قارن بين الاسترجاع وإعادة القراءة.",
          answer: "الاسترجاع ينتج الإجابة من الذاكرة، أما إعادة القراءة فتعرضها مجددًا.",
          importance: 0.8,
          evidenceIDs: ["evidence.mixed.arabic"]
        ),
      ]
      if revision == 2 {
        items.append(
          LearningPackItemDocument(
            id: "item.mixed.transfer",
            kind: .appliedSkill,
            prompt: "Design a one-minute bilingual recall check.",
            answer: "Ask one question in each language before showing either answer.",
            importance: 0.7,
            evidenceIDs: ["evidence.mixed.english", "evidence.mixed.arabic"]
          )
        )
      }
      return LearningPackDocument(
        schemaVersion: 1,
        packID: "phase06.mixed",
        revision: revision,
        title: "Recall • الاسترجاع",
        languages: [.english, .arabic],
        learningGoal: "Compare retrieval and rereading in English and Arabic.",
        sources: [
          LearningPackSourceDocument(
            id: "source.mixed",
            title: "Synthetic bilingual source • مصدر اصطناعي ثنائي اللغة",
            locator: "Sections A–B",
            url: "https://example.invalid/phase06/mixed"
          )
        ],
        evidence: [
          LearningPackEvidenceDocument(
            id: "evidence.mixed.english",
            sourceID: "source.mixed",
            locator: "Section A",
            excerpt: "Synthetic evidence in English."
          ),
          LearningPackEvidenceDocument(
            id: "evidence.mixed.arabic",
            sourceID: "source.mixed",
            locator: "القسم ب",
            excerpt: "دليل اصطناعي باللغة العربية."
          ),
        ],
        units: [
          LearningPackUnitDocument(
            id: "unit.mixed",
            order: 0,
            title: "Bilingual comparison • مقارنة ثنائية اللغة",
            summary: "Keep each content block in its authored language and direction.",
            evidenceIDs: ["evidence.mixed.english", "evidence.mixed.arabic"],
            items: items
          )
        ],
        relationships: [],
        misconceptions: [],
        checksum: LearningPackChecksum(algorithm: "sha256", value: "")
      )
    }
  }
}
