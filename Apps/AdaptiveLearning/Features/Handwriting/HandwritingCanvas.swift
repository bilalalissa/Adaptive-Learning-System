import PencilKit
import SwiftUI

enum HandwritingTool: String, CaseIterable, Identifiable {
  case pen
  case eraser
  case lasso

  var id: Self { self }
}

struct HandwritingSnapshot: Equatable, Sendable {
  let inkData: Data
  let previewData: Data?
  let isEmpty: Bool
}

@MainActor
final class HandwritingCanvasModel: ObservableObject {
  @Published private(set) var hasInk = false
  @Published private(set) var canUndo = false
  @Published private(set) var canRedo = false
  @Published private(set) var selectedTool: HandwritingTool = .pen

  var onChange: ((HandwritingSnapshot) -> Void)?

  private weak var canvasView: PKCanvasView?
  private let initialDrawing: PKDrawing

  init(inkData: Data?) {
    initialDrawing = inkData.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
    hasInk = !initialDrawing.strokes.isEmpty
  }

  func attach(_ canvasView: PKCanvasView) {
    guard self.canvasView !== canvasView else { return }
    self.canvasView = canvasView
    canvasView.drawing = initialDrawing
    applyTool(to: canvasView)
    refreshState()
  }

  func select(_ tool: HandwritingTool) {
    selectedTool = tool
    if let canvasView {
      applyTool(to: canvasView)
    }
  }

  func undo() {
    canvasView?.undoManager?.undo()
    captureChange()
  }

  func redo() {
    canvasView?.undoManager?.redo()
    captureChange()
  }

  func clear() {
    canvasView?.drawing = PKDrawing()
    captureChange()
  }

  func snapshot() -> HandwritingSnapshot {
    guard let drawing = canvasView?.drawing else {
      return HandwritingSnapshot(
        inkData: initialDrawing.dataRepresentation(),
        previewData: Self.previewData(for: initialDrawing),
        isEmpty: initialDrawing.strokes.isEmpty
      )
    }
    return HandwritingSnapshot(
      inkData: drawing.dataRepresentation(),
      previewData: Self.previewData(for: drawing),
      isEmpty: drawing.strokes.isEmpty
    )
  }

  func captureChange() {
    let snapshot = snapshot()
    hasInk = !snapshot.isEmpty
    refreshState()
    onChange?(snapshot)
  }

  private func refreshState() {
    canUndo = canvasView?.undoManager?.canUndo ?? false
    canRedo = canvasView?.undoManager?.canRedo ?? false
  }

  private func applyTool(to canvasView: PKCanvasView) {
    switch selectedTool {
    case .pen:
      canvasView.tool = PKInkingTool(.pen, color: .label, width: 4)
    case .eraser:
      canvasView.tool = PKEraserTool(.vector)
    case .lasso:
      canvasView.tool = PKLassoTool()
    }
  }

  private static func previewData(for drawing: PKDrawing) -> Data? {
    guard let data = previewImage(for: drawing)?.pngData(),
      data.count <= InkArtifactStorageLimits.maximumPreviewByteCount
    else {
      return nil
    }
    return data
  }

  static func previewImage(for drawing: PKDrawing) -> UIImage? {
    guard !drawing.strokes.isEmpty else { return nil }
    let bounds = drawing.bounds.insetBy(dx: -32, dy: -32)
    guard bounds.width.isFinite, bounds.height.isFinite,
      bounds.width > 0, bounds.height > 0
    else {
      return nil
    }
    let maximumDimension: CGFloat = 2_048
    let scale = min(4, maximumDimension / max(bounds.width, bounds.height))
    guard scale.isFinite, scale > 0 else { return nil }
    return drawing.image(from: bounds, scale: scale)
  }
}

struct HandwritingCanvas: UIViewRepresentable {
  @ObservedObject var model: HandwritingCanvasModel

  func makeCoordinator() -> Coordinator {
    Coordinator(model: model)
  }

  func makeUIView(context: Context) -> PKCanvasView {
    let canvasView = PKCanvasView()
    canvasView.drawingPolicy = .anyInput
    canvasView.backgroundColor = .secondarySystemBackground
    canvasView.isOpaque = true
    canvasView.alwaysBounceVertical = false
    canvasView.accessibilityIdentifier = "session.handwriting.canvas"
    model.attach(canvasView)
    canvasView.delegate = context.coordinator
    return canvasView
  }

  func updateUIView(_ canvasView: PKCanvasView, context: Context) {
    model.attach(canvasView)
  }

  final class Coordinator: NSObject, PKCanvasViewDelegate {
    private let model: HandwritingCanvasModel

    init(model: HandwritingCanvasModel) {
      self.model = model
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
      Task { @MainActor in
        model.captureChange()
      }
    }
  }
}

struct HandwritingPreview: View {
  let artifact: InkArtifact

  var body: some View {
    Group {
      if let previewData = artifact.previewData,
        let image = UIImage(data: previewData)
      {
        Image(uiImage: image)
          .resizable()
          .scaledToFit()
      } else if let drawing = try? PKDrawing(data: artifact.inkData),
        let image = HandwritingCanvasModel.previewImage(for: drawing)
      {
        Image(uiImage: image)
          .resizable()
          .scaledToFit()
      }
    }
    .frame(maxWidth: .infinity, minHeight: 120, maxHeight: 280)
    .padding(12)
    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
    .accessibilityIdentifier("session.handwriting.preview")
  }
}
