import SwiftUI
import UIKit

struct UserActivityMonitor: UIViewRepresentable {
  let onActivity: () -> Void

  func makeUIView(context: Context) -> ActivityAttachmentView {
    ActivityAttachmentView(onActivity: onActivity)
  }

  func updateUIView(_ uiView: ActivityAttachmentView, context: Context) {
    uiView.onActivity = onActivity
  }

  static func dismantleUIView(_ uiView: ActivityAttachmentView, coordinator: ()) {
    uiView.detach()
  }
}

final class ActivityAttachmentView: UIView {
  var onActivity: () -> Void {
    didSet { activityRecognizer.onActivity = onActivity }
  }

  private let activityRecognizer: ActivityGestureRecognizer
  private weak var installedWindow: UIWindow?
  private var textInputObservers: [NSObjectProtocol] = []

  init(onActivity: @escaping () -> Void) {
    self.onActivity = onActivity
    activityRecognizer = ActivityGestureRecognizer(onActivity: onActivity)
    super.init(frame: .zero)
    isUserInteractionEnabled = false
    observeTextInputActivity()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    guard installedWindow !== window else { return }
    detach()
    window?.addGestureRecognizer(activityRecognizer)
    installedWindow = window
  }

  func detach() {
    installedWindow?.removeGestureRecognizer(activityRecognizer)
    installedWindow = nil
  }

  deinit {
    for observer in textInputObservers {
      NotificationCenter.default.removeObserver(observer)
    }
  }

  private func observeTextInputActivity() {
    let center = NotificationCenter.default
    textInputObservers = [
      center.addObserver(
        forName: UITextView.textDidChangeNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.onActivity()
      },
      center.addObserver(
        forName: UITextField.textDidChangeNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.onActivity()
      },
    ]
  }
}

final class ActivityGestureRecognizer: UIGestureRecognizer {
  var onActivity: () -> Void

  init(onActivity: @escaping () -> Void) {
    self.onActivity = onActivity
    super.init(target: nil, action: nil)
    cancelsTouchesInView = false
    delaysTouchesBegan = false
    delaysTouchesEnded = false
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
    onActivity()
    state = .failed
  }

  override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent) {
    onActivity()
    state = .failed
  }
}
