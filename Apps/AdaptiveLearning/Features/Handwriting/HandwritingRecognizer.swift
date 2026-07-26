import Combine
import CoreImage
import Foundation
import UIKit
import Vision

struct HandwritingRecognitionInput: Equatable, Sendable {
  let previewData: Data
  let preferredLanguages: [AppLanguage]
  let contentKind: InkContentKind
}

struct HandwritingRecognitionResult: Equatable, Sendable {
  let providerID: String
  let candidates: [InkRecognitionCandidate]
  let suggestedContentKind: InkContentKind
  let failure: HandwritingRecognitionFailure?

  var bestCandidate: InkRecognitionCandidate? { candidates.first }
  var requiresManualFallback: Bool { candidates.isEmpty }
}

enum HandwritingRecognitionFailure: String, Error, Equatable, Sendable {
  case invalidImage
  case noTextFound
  case unsupportedLanguage
  case nonTextContent
  case providerUnavailable
}

protocol HandwritingRecognizer: Sendable {
  var providerID: String { get }
  func recognize(_ input: HandwritingRecognitionInput) async throws
    -> HandwritingRecognitionResult
}

actor VisionHandwritingRecognizer: HandwritingRecognizer {
  nonisolated let providerID = "apple-vision-local-v3"

  func recognize(_ input: HandwritingRecognitionInput) async throws
    -> HandwritingRecognitionResult
  {
    guard input.contentKind != .drawing, input.contentKind != .equation else {
      throw HandwritingRecognitionFailure.nonTextContent
    }
    guard InkPreviewImagePolicy.accepts(input.previewData),
      let image = UIImage(data: input.previewData)
    else {
      throw HandwritingRecognitionFailure.invalidImage
    }

    let languageProbe = Self.makeRequest()
    let supportedLanguages = try languageProbe.supportedRecognitionLanguages()
    let requestedLanguages = Self.recognitionLanguageCodes(
      for: input.preferredLanguages,
      supported: supportedLanguages
    )
    guard !requestedLanguages.isEmpty else {
      throw HandwritingRecognitionFailure.unsupportedLanguage
    }

    for cgImage in HandwritingRecognitionImagePreprocessor.preparedImages(from: image) {
      let request = Self.makeRequest()
      request.recognitionLanguages = requestedLanguages
      let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
      try handler.perform([request])
      let observations = (request.results ?? []).sorted(by: Self.readingOrder)
      let candidates = Self.documentCandidates(from: observations)
      guard !candidates.isEmpty else { continue }

      return HandwritingRecognitionResult(
        providerID: providerID,
        candidates: candidates,
        suggestedContentKind: Self.looksLikeEquation(candidates[0].text) ? .equation : .text,
        failure: nil
      )
    }
    throw HandwritingRecognitionFailure.noTextFound
  }

  private static func makeRequest() -> VNRecognizeTextRequest {
    let request = VNRecognizeTextRequest()
    request.revision = VNRecognizeTextRequestRevision3
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.automaticallyDetectsLanguage = true
    request.minimumTextHeight = 0
    return request
  }

  static func recognitionLanguageCodes(
    for languages: [AppLanguage],
    supported: [String]
  ) -> [String] {
    let preferences = languages.isEmpty ? AppLanguage.allCases : languages
    let requested = preferences.flatMap { language -> [String] in
      switch language {
      case .english: ["en-US", "en-GB", "en"]
      case .arabic: ["ar-SA", "ar"]
      }
    }
    let supportedByLanguage = Dictionary(grouping: supported) {
      Locale(identifier: $0).language.languageCode?.identifier ?? $0
    }
    var result: [String] = []
    for code in requested {
      let languageCode = Locale(identifier: code).language.languageCode?.identifier ?? code
      guard
        let match = supported.first(where: { $0 == code })
          ?? supportedByLanguage[languageCode]?.first,
        !result.contains(match)
      else {
        continue
      }
      result.append(match)
    }
    return result
  }

  private static func readingOrder(
    _ lhs: VNRecognizedTextObservation,
    _ rhs: VNRecognizedTextObservation
  ) -> Bool {
    let verticalTolerance = min(lhs.boundingBox.height, rhs.boundingBox.height) * 0.5
    if abs(lhs.boundingBox.midY - rhs.boundingBox.midY) > verticalTolerance {
      return lhs.boundingBox.midY > rhs.boundingBox.midY
    }
    return lhs.boundingBox.minX < rhs.boundingBox.minX
  }

  private static func documentCandidates(
    from observations: [VNRecognizedTextObservation]
  ) -> [InkRecognitionCandidate] {
    guard !observations.isEmpty else { return [] }
    let lineCandidates = observations.map {
      $0.topCandidates(InkArtifactStorageLimits.maximumRecognitionCandidateCount)
    }
    var results: [InkRecognitionCandidate] = []
    for rank in 0..<InkArtifactStorageLimits.maximumRecognitionCandidateCount {
      var lines: [String] = []
      var confidences: [Double] = []
      for candidates in lineCandidates {
        guard
          let recognized = candidates.indices.contains(rank)
            ? candidates[rank]
            : candidates.first
        else {
          continue
        }
        let text = recognized.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { continue }
        lines.append(text)
        confidences.append(Double(recognized.confidence))
      }
      let text = String(
        lines.joined(separator: "\n")
          .prefix(InkArtifactStorageLimits.maximumRecognitionTextLength)
      )
      guard !text.isEmpty, !results.contains(where: { $0.text == text }) else { continue }
      let confidence =
        confidences.isEmpty
        ? 0
        : confidences.reduce(0, +) / Double(confidences.count)
      results.append(InkRecognitionCandidate(text: text, confidence: confidence))
    }
    return results
  }

  static func looksLikeEquation(_ text: String) -> Bool {
    let mathSymbols = CharacterSet(charactersIn: "=+−-×÷*/^√∑∫≈≠<>≤≥")
    let scalars = text.unicodeScalars
    let symbolCount = scalars.filter { mathSymbols.contains($0) }.count
    let digitCount = scalars.filter { CharacterSet.decimalDigits.contains($0) }.count
    let letterCount = scalars.filter { CharacterSet.letters.contains($0) }.count
    return symbolCount > 0 && digitCount + symbolCount >= max(2, letterCount)
  }
}

enum HandwritingRecognitionImagePreprocessor {
  private static let maximumDimension: CGFloat = 2_048
  private static let minimumDimension: CGFloat = 512
  private static let padding: CGFloat = 64

  static func preparedImages(from image: UIImage) -> [CGImage] {
    guard let source = image.cgImage else { return [] }
    let availableDimension = maximumDimension - (padding * 2)
    let scale = min(
      4,
      availableDimension / max(CGFloat(source.width), CGFloat(source.height))
    )
    guard scale.isFinite, scale > 0 else { return [] }

    let contentSize = CGSize(
      width: CGFloat(source.width) * scale,
      height: CGFloat(source.height) * scale
    )
    let canvasSize = CGSize(
      width: min(max(contentSize.width + (padding * 2), minimumDimension), maximumDimension),
      height: min(max(contentSize.height + (padding * 2), minimumDimension), maximumDimension)
    )
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let renderer = UIGraphicsImageRenderer(size: canvasSize, format: format)
    let opaqueImage = renderer.image { context in
      UIColor.white.setFill()
      context.fill(CGRect(origin: .zero, size: canvasSize))
      context.cgContext.interpolationQuality = .high
      image.draw(
        in: CGRect(
          x: (canvasSize.width - contentSize.width) / 2,
          y: (canvasSize.height - contentSize.height) / 2,
          width: contentSize.width,
          height: contentSize.height
        )
      )
    }
    guard let opaqueCGImage = opaqueImage.cgImage else { return [] }

    var images = [opaqueCGImage]
    let controls = CIFilter(name: "CIColorControls")
    controls?.setValue(CIImage(cgImage: opaqueCGImage), forKey: kCIInputImageKey)
    controls?.setValue(0, forKey: kCIInputSaturationKey)
    controls?.setValue(1.8, forKey: kCIInputContrastKey)
    if let output = controls?.outputImage,
      let enhanced = CIContext(options: [.cacheIntermediates: false]).createCGImage(
        output,
        from: output.extent
      )
    {
      images.append(enhanced)
    }
    return images
  }
}

struct ManualFallbackHandwritingRecognizer: HandwritingRecognizer {
  let providerID = "manual-self-assessment"

  func recognize(_ input: HandwritingRecognitionInput) async throws
    -> HandwritingRecognitionResult
  {
    HandwritingRecognitionResult(
      providerID: providerID,
      candidates: [],
      suggestedContentKind: input.contentKind,
      failure: .providerUnavailable
    )
  }
}

struct LocalFirstHandwritingRecognizer: HandwritingRecognizer {
  let providerID = "local-first"
  private let local: any HandwritingRecognizer
  private let fallback: any HandwritingRecognizer

  init(
    local: any HandwritingRecognizer = VisionHandwritingRecognizer(),
    fallback: any HandwritingRecognizer = ManualFallbackHandwritingRecognizer()
  ) {
    self.local = local
    self.fallback = fallback
  }

  func recognize(_ input: HandwritingRecognitionInput) async throws
    -> HandwritingRecognitionResult
  {
    do {
      return try await local.recognize(input)
    } catch let failure as HandwritingRecognitionFailure {
      let result = try await fallback.recognize(input)
      return HandwritingRecognitionResult(
        providerID: result.providerID,
        candidates: result.candidates,
        suggestedContentKind: result.suggestedContentKind,
        failure: failure
      )
    } catch {
      let result = try await fallback.recognize(input)
      return HandwritingRecognitionResult(
        providerID: result.providerID,
        candidates: result.candidates,
        suggestedContentKind: result.suggestedContentKind,
        failure: .providerUnavailable
      )
    }
  }
}

@MainActor
final class HandwritingRecognitionModel: ObservableObject {
  @Published var contentKind: InkContentKind
  @Published private(set) var candidates: [InkRecognitionCandidate]
  @Published var editedText: String
  @Published private(set) var providerID: String?
  @Published private(set) var failure: HandwritingRecognitionFailure?
  @Published private(set) var reviewStatus: InkRecognitionReviewStatus?
  @Published private(set) var approvedAt: Date?
  @Published private(set) var isRecognizing = false

  private let recognizer: any HandwritingRecognizer
  private var recognitionGeneration = 0

  init(
    artifact: InkArtifact?,
    recognizer: any HandwritingRecognizer = LocalFirstHandwritingRecognizer()
  ) {
    contentKind = artifact?.contentKind ?? .unknown
    let restoredCandidates =
      artifact?.recognitionCandidateDetails
      ?? artifact?.recognitionCandidates.map {
        InkRecognitionCandidate(
          text: $0,
          confidence: artifact?.recognitionConfidence ?? 0
        )
      }
      ?? []
    candidates = restoredCandidates
    editedText = artifact?.selectedText ?? restoredCandidates.first?.text ?? ""
    providerID = artifact?.recognitionProvider
    reviewStatus = artifact?.recognitionReviewStatus
    approvedAt = artifact?.recognitionApprovedAt
    self.recognizer = recognizer
  }

  var selectedConfidence: Double? {
    candidates.first(where: {
      $0.text == editedText.trimmingCharacters(in: .whitespacesAndNewlines)
    })?.confidence
  }

  var canApproveText: Bool {
    contentKind == .text
      && !editedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && editedText.count <= InkArtifactStorageLimits.maximumRecognitionTextLength
      && !isRecognizing
  }

  func invalidateForInkChange() {
    recognitionGeneration += 1
    isRecognizing = false
    candidates = []
    editedText = ""
    providerID = nil
    failure = nil
    reviewStatus = nil
    approvedAt = nil
  }

  func changeContentKind(_ kind: InkContentKind) {
    guard contentKind != kind else { return }
    recognitionGeneration += 1
    isRecognizing = false
    contentKind = kind
    candidates = []
    editedText = ""
    providerID = nil
    failure = nil
    reviewStatus = nil
    approvedAt = nil
  }

  @discardableResult
  func recognize(previewData: Data?, languages: [AppLanguage]) async -> Bool {
    recognitionGeneration += 1
    let requestGeneration = recognitionGeneration
    guard let previewData else {
      failure = .invalidImage
      candidates = []
      reviewStatus = nil
      return false
    }
    isRecognizing = true
    do {
      let result = try await recognizer.recognize(
        HandwritingRecognitionInput(
          previewData: previewData,
          preferredLanguages: languages,
          contentKind: contentKind
        )
      )
      guard requestGeneration == recognitionGeneration else {
        return false
      }
      providerID = result.providerID
      candidates = result.candidates
      failure = result.failure
      if !result.candidates.isEmpty {
        contentKind = result.suggestedContentKind
        editedText = result.candidates[0].text
        reviewStatus = .candidate
      } else {
        reviewStatus = nil
      }
      approvedAt = nil
      isRecognizing = false
      return true
    } catch let recognitionFailure as HandwritingRecognitionFailure {
      guard requestGeneration == recognitionGeneration else {
        return false
      }
      candidates = []
      editedText = ""
      failure = recognitionFailure
      reviewStatus = nil
      approvedAt = nil
      isRecognizing = false
      return true
    } catch {
      guard requestGeneration == recognitionGeneration else {
        return false
      }
      candidates = []
      editedText = ""
      failure = .providerUnavailable
      reviewStatus = nil
      approvedAt = nil
      isRecognizing = false
      return true
    }
  }

  func selectCandidate(_ candidate: InkRecognitionCandidate) {
    editedText = candidate.text
    reviewStatus = .candidate
    approvedAt = nil
  }

  func approveText(at date: Date = Date()) -> Bool {
    let text = editedText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard contentKind == .text, !text.isEmpty,
      text.count <= InkArtifactStorageLimits.maximumRecognitionTextLength
    else {
      return false
    }
    editedText = text
    reviewStatus = .approved
    approvedAt = date
    return true
  }

  func chooseManualFallback(at date: Date = Date()) {
    providerID = ManualFallbackHandwritingRecognizer().providerID
    editedText = ""
    reviewStatus = .manualFallback
    approvedAt = date
  }
}
