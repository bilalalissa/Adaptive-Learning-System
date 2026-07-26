import Foundation
import UIKit
import XCTest

@testable import AdaptiveLearning

final class HandwritingRecognitionTests: XCTestCase {
  func testPreprocessorMakesTransparentShallowInkOpaqueAndVisionSized() throws {
    let source = transparentTextImage("retrieval practice")

    let images = HandwritingRecognitionImagePreprocessor.preparedImages(from: source)

    XCTAssertEqual(images.count, 2)
    for image in images {
      XCTAssertGreaterThanOrEqual(image.width, 512)
      XCTAssertGreaterThanOrEqual(image.height, 512)
      XCTAssertLessThanOrEqual(image.width, 2_048)
      XCTAssertLessThanOrEqual(image.height, 2_048)
      XCTAssertTrue(
        [.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo),
        "Expected an opaque recognition image; alpha info was \(image.alphaInfo)"
      )
    }
  }

  func testVisionRecognizesEnglishFromTransparentShallowPreview() async throws {
    let source = transparentTextImage("retrieval practice")
    let previewData = try XCTUnwrap(source.pngData())

    let result = try await VisionHandwritingRecognizer().recognize(
      HandwritingRecognitionInput(
        previewData: previewData,
        preferredLanguages: [.english],
        contentKind: .text
      )
    )

    let recognized = result.candidates.map(\.text).joined(separator: " ").lowercased()
    XCTAssertTrue(recognized.contains("retrieval"), recognized)
    XCTAssertTrue(recognized.contains("practice"), recognized)
  }

  func testVisionLanguageSelectionHandlesEnglishArabicAndMixedPreferences() {
    let supported = ["en-US", "ar-SA", "fr-FR"]

    XCTAssertEqual(
      VisionHandwritingRecognizer.recognitionLanguageCodes(
        for: [.english], supported: supported
      ),
      ["en-US"]
    )
    XCTAssertEqual(
      VisionHandwritingRecognizer.recognitionLanguageCodes(
        for: [.arabic], supported: supported
      ),
      ["ar-SA"]
    )
    XCTAssertEqual(
      VisionHandwritingRecognizer.recognitionLanguageCodes(
        for: [.arabic, .english], supported: supported
      ),
      ["ar-SA", "en-US"]
    )
  }

  func testEquationSuggestionIsConservativeAndDoesNotClassifyOrdinaryText() {
    XCTAssertTrue(VisionHandwritingRecognizer.looksLikeEquation("2x + 4 = 10"))
    XCTAssertFalse(VisionHandwritingRecognizer.looksLikeEquation("retrieval practice"))
    XCTAssertFalse(VisionHandwritingRecognizer.looksLikeEquation("التعلم المتباعد"))
  }

  func testLocalFirstRecognizerPreservesArabicEnglishAndMixedCandidates() async throws {
    let candidates = [
      InkRecognitionCandidate(text: "retrieval الاسترجاع", confidence: 0.91),
      InkRecognitionCandidate(text: "retrieval الاستدعاء", confidence: 0.68),
    ]
    let recognizer = LocalFirstHandwritingRecognizer(
      local: StubHandwritingRecognizer(
        providerID: "stub-local",
        outcome: .success(
          HandwritingRecognitionResult(
            providerID: "stub-local",
            candidates: candidates,
            suggestedContentKind: .text,
            failure: nil
          )
        )
      )
    )

    let result = try await recognizer.recognize(
      HandwritingRecognitionInput(
        previewData: Data([1]),
        preferredLanguages: [.arabic, .english],
        contentKind: .unknown
      )
    )

    XCTAssertEqual(result.providerID, "stub-local")
    XCTAssertEqual(result.candidates, candidates)
    XCTAssertEqual(result.bestCandidate?.text, "retrieval الاسترجاع")
    XCTAssertFalse(result.requiresManualFallback)
  }

  func testLocalFailureUsesPermanentManualFallbackWithoutInventingText() async throws {
    for failure in [
      HandwritingRecognitionFailure.noTextFound,
      .unsupportedLanguage,
      .providerUnavailable,
      .nonTextContent,
    ] {
      let recognizer = LocalFirstHandwritingRecognizer(
        local: StubHandwritingRecognizer(
          providerID: "stub-local",
          outcome: .failure(failure)
        )
      )
      let result = try await recognizer.recognize(
        HandwritingRecognitionInput(
          previewData: Data([1]),
          preferredLanguages: [.english],
          contentKind: failure == .nonTextContent ? .drawing : .text
        )
      )

      XCTAssertEqual(result.providerID, "manual-self-assessment")
      XCTAssertEqual(result.failure, failure)
      XCTAssertTrue(result.candidates.isEmpty)
      XCTAssertTrue(result.requiresManualFallback)
    }
  }

  @MainActor
  func testReviewModelRequiresEditableExplicitApproval() async throws {
    let candidate = InkRecognitionCandidate(text: "machine memory", confidence: 0.57)
    let model = HandwritingRecognitionModel(
      artifact: nil,
      recognizer: StubHandwritingRecognizer(
        providerID: "stub-local",
        outcome: .success(
          HandwritingRecognitionResult(
            providerID: "stub-local",
            candidates: [candidate],
            suggestedContentKind: .text,
            failure: nil
          )
        )
      )
    )

    XCTAssertFalse(model.canApproveText)
    await model.recognize(previewData: Data([1]), languages: [.english])
    XCTAssertEqual(model.reviewStatus, .candidate)
    XCTAssertEqual(model.editedText, candidate.text)
    XCTAssertEqual(model.selectedConfidence, 0.57)

    model.editedText = "corrected intended text"
    XCTAssertTrue(model.approveText(at: Date(timeIntervalSince1970: 12)))
    XCTAssertEqual(model.reviewStatus, .approved)
    XCTAssertEqual(model.editedText, "corrected intended text")
    XCTAssertEqual(model.approvedAt, Date(timeIntervalSince1970: 12))
  }

  @MainActor
  func testReviewModelRestoresEncryptedCandidateDraftAndCanInvalidateIt() {
    let artifact = InkArtifact(
      memoryItemID: UUID(),
      sessionID: UUID(),
      inkData: Data([1]),
      recognitionCandidates: ["مرحبا"],
      recognitionCandidateDetails: [
        InkRecognitionCandidate(text: "مرحبا", confidence: 0.73)
      ],
      selectedText: "مرحبا بالعالم",
      recognitionConfidence: 0.73,
      contentKind: .text,
      recognitionProvider: "apple-vision-local-v3",
      recognitionReviewStatus: .candidate,
      languages: [.arabic]
    )
    let model = HandwritingRecognitionModel(artifact: artifact)

    XCTAssertEqual(model.candidates.first?.text, "مرحبا")
    XCTAssertEqual(model.editedText, "مرحبا بالعالم")
    XCTAssertEqual(model.reviewStatus, .candidate)

    model.invalidateForInkChange()
    XCTAssertTrue(model.candidates.isEmpty)
    XCTAssertTrue(model.editedText.isEmpty)
    XCTAssertNil(model.reviewStatus)
  }

  @MainActor
  func testInkChangeRejectsAnInFlightRecognitionResult() async {
    let candidate = InkRecognitionCandidate(text: "stale result", confidence: 0.91)
    let model = HandwritingRecognitionModel(
      artifact: nil,
      recognizer: DelayedHandwritingRecognizer(
        result: HandwritingRecognitionResult(
          providerID: "delayed-local",
          candidates: [candidate],
          suggestedContentKind: .text,
          failure: nil
        )
      )
    )

    let task = Task {
      await model.recognize(previewData: Data([1]), languages: [.english])
    }
    try? await Task.sleep(nanoseconds: 20_000_000)
    model.invalidateForInkChange()

    let accepted = await task.value
    XCTAssertFalse(accepted)
    XCTAssertTrue(model.candidates.isEmpty)
    XCTAssertTrue(model.editedText.isEmpty)
    XCTAssertNil(model.reviewStatus)
  }
}

private func transparentTextImage(_ text: String) -> UIImage {
  let format = UIGraphicsImageRendererFormat()
  format.scale = 1
  format.opaque = false
  return UIGraphicsImageRenderer(
    size: CGSize(width: 720, height: 96),
    format: format
  ).image { _ in
    (text as NSString).draw(
      at: CGPoint(x: 12, y: 10),
      withAttributes: [
        .font: UIFont.italicSystemFont(ofSize: 56),
        .foregroundColor: UIColor.black,
      ]
    )
  }
}

private struct StubHandwritingRecognizer: HandwritingRecognizer {
  enum Outcome: Sendable {
    case success(HandwritingRecognitionResult)
    case failure(HandwritingRecognitionFailure)
  }

  let providerID: String
  let outcome: Outcome

  func recognize(_ input: HandwritingRecognitionInput) async throws
    -> HandwritingRecognitionResult
  {
    switch outcome {
    case .success(let result): return result
    case .failure(let failure): throw failure
    }
  }
}

private struct DelayedHandwritingRecognizer: HandwritingRecognizer {
  let providerID = "delayed-local"
  let result: HandwritingRecognitionResult

  func recognize(_ input: HandwritingRecognitionInput) async throws
    -> HandwritingRecognitionResult
  {
    try await Task.sleep(nanoseconds: 100_000_000)
    return result
  }
}
