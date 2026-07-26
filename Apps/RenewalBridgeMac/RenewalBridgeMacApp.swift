import AppKit
import ServiceManagement
import SwiftUI

@main
struct RenewalBridgeMacApp: App {
  @NSApplicationDelegateAdaptor(RenewalBridgeAppDelegate.self) private var appDelegate
  @StateObject private var controller: MacRenewalController

  init() {
    let controller = MacRenewalController()
    RenewalBridgeAppDelegate.controller = controller
    _controller = StateObject(wrappedValue: controller)
  }

  var body: some Scene {
    MenuBarExtra("Adaptive Learning Renewal", systemImage: "arrow.triangle.2.circlepath") {
      RenewalBridgeMenu(controller: controller)
    }
    .menuBarExtraStyle(.window)

    Window("Adaptive Learning Renewal Bridge", id: "renewal-bridge") {
      RenewalBridgeMacView(controller: controller)
        .frame(minWidth: 620, minHeight: 720)
        .onAppear { controller.start() }
    }
    .defaultSize(width: 680, height: 780)
  }
}

@MainActor
final class RenewalBridgeAppDelegate: NSObject, NSApplicationDelegate {
  private static weak var shared: RenewalBridgeAppDelegate?
  static var controller: MacRenewalController? {
    didSet { shared?.showPairingWindowIfReady() }
  }

  private var pairingWindowController: NSWindowController?
  private var didFinishLaunching = false

  override init() {
    super.init()
    Self.shared = self
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    didFinishLaunching = true
    showPairingWindowIfReady()
  }

  private func showPairingWindowIfReady() {
    guard didFinishLaunching, pairingWindowController == nil else { return }
    guard let controller = Self.controller, controller.pairedDevice == nil else { return }

    let content = RenewalBridgeMacView(controller: controller)
      .frame(minWidth: 620, minHeight: 720)
    let window = NSWindow(contentViewController: NSHostingController(rootView: content))
    window.title = "Adaptive Learning Renewal Bridge"
    window.setContentSize(NSSize(width: 680, height: 780))
    window.center()

    let windowController = NSWindowController(window: window)
    pairingWindowController = windowController
    windowController.showWindow(nil)
    NSApplication.shared.activate(ignoringOtherApps: true)
  }
}

private struct RenewalBridgeMenu: View {
  @ObservedObject var controller: MacRenewalController
  @Environment(\.openWindow) private var openWindow

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Label(statusText, systemImage: statusSymbol)
      Divider()
      Button("Open Renewal Bridge") { openWindow(id: "renewal-bridge") }
      Button("Renew over cable") { controller.runCableRenewal() }
        .disabled(controller.state == .renewing)
      Divider()
      Button("Quit") { NSApplication.shared.terminate(nil) }
    }
    .padding(12)
    .frame(width: 260)
    .onAppear { controller.start() }
  }

  private var statusText: String {
    switch controller.state {
    case .idle: "Stopped"
    case .advertising: "Available to the paired iPad"
    case .awaitingPairingApproval: "Pairing approval required"
    case .renewing: "Renewal in progress"
    case .succeeded: "Last renewal succeeded"
    case .failed(let result): "Last operation: \(result.rawValue)"
    }
  }

  private var statusSymbol: String {
    switch controller.state {
    case .succeeded: "checkmark.shield"
    case .failed: "exclamationmark.triangle"
    case .renewing: "arrow.triangle.2.circlepath"
    default: "lock.shield"
    }
  }
}

private struct RenewalBridgeMacView: View {
  @ObservedObject var controller: MacRenewalController
  @State private var configurationMessage = ""
  @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

  var body: some View {
    NavigationStack {
      Form {
        Section("Trust and pairing") {
          LabeledContent("Pairing code") {
            Text(controller.pairingCode)
              .font(.title2.monospacedDigit().weight(.bold))
              .textSelection(.enabled)
          }
          LabeledContent("Code expires") {
            Text(controller.pairingCodeExpiresAt, style: .timer)
              .monospacedDigit()
          }
          LabeledContent("Mac key fingerprint", value: controller.helperFingerprint)
            .font(.caption.monospaced())
          Button("Generate a new pairing code") { controller.refreshPairingCode() }

          if let pending = controller.pendingPairing {
            VStack(alignment: .leading, spacing: 6) {
              Text("Confirm this iPad")
                .font(.headline)
              Text(pending.peerName)
              Text("iPad key fingerprint: \(pending.deviceFingerprint)")
                .font(.caption.monospaced())
                .textSelection(.enabled)
              Text("Approve only if this fingerprint exactly matches the iPad Settings screen.")
                .font(.caption)
                .foregroundStyle(.secondary)
              HStack {
                Button("Approve pairing") { controller.approvePendingPairing() }
                  .buttonStyle(.borderedProminent)
                Button("Reject", role: .destructive) { controller.rejectPendingPairing() }
              }
            }
          } else if let paired = controller.pairedDevice {
            LabeledContent("Paired iPad", value: paired.name)
            Button("Remove iPad pairing", role: .destructive) {
              controller.removePairing()
            }
          } else {
            Text("Enter this code on the iPad, then compare the key fingerprint before approval.")
              .foregroundStyle(.secondary)
          }
        }

        Section("Fixed renewal allowlist") {
          HStack {
            TextField("Repository folder", text: $controller.configuration.repositoryPath)
            Button("Choose…") { chooseRepository() }
          }
          SecureField("Personal Team identifier", text: $controller.configuration.teamIdentifier)
          SecureField(
            "Registered iPad identifier", text: $controller.configuration.deviceIdentifier)
          LabeledContent("Scheme", value: RenewalBridgeConstants.expectedScheme)
          LabeledContent("Bundle ID", value: RenewalBridgeConstants.expectedBundleIdentifier)
          Button("Save allowlist in Keychain") {
            configurationMessage =
              controller.saveConfiguration()
              ? "Saved securely in this Mac's Keychain."
              : "Configuration is incomplete or invalid."
          }
          if !configurationMessage.isEmpty {
            Text(configurationMessage)
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }

        Section("Operation") {
          Toggle("Open helper at login", isOn: $launchAtLogin)
            .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
          Button("Safe early renewal over cable") { controller.runCableRenewal() }
            .disabled(controller.state == .renewing)
          Text(statusText)
            .foregroundStyle(statusColor)
          Text(
            "The helper runs only a fixed Xcode build, signature check, install, inventory check, and relaunch. It never uninstalls the app and accepts no command or path from the iPad."
          )
          .font(.caption)
          .foregroundStyle(.secondary)
        }

        Section("Local audit history") {
          if controller.auditEntries.isEmpty {
            Text("No renewal attempts yet.")
              .foregroundStyle(.secondary)
          } else {
            ForEach(controller.auditEntries.suffix(10).reversed()) { entry in
              VStack(alignment: .leading, spacing: 3) {
                Text(entry.resultCode.rawValue)
                  .font(.headline)
                Text(entry.completedAt.formatted(date: .abbreviated, time: .standard))
                  .font(.caption)
                if let buildID = entry.buildID {
                  Text("Installed build \(buildID)")
                    .font(.caption.monospacedDigit())
                }
              }
            }
          }
        }
      }
      .formStyle(.grouped)
      .navigationTitle("Personal Team Renewal Bridge")
    }
  }

  private var statusText: String {
    switch controller.state {
    case .idle: "Helper is stopped."
    case .advertising: "Helper is ready and advertising locally."
    case .awaitingPairingApproval: "A pairing request needs your approval."
    case .renewing: "Building, verifying, installing, and relaunching…"
    case .succeeded: "The last renewal completed and verified successfully."
    case .failed(let result): "The last operation failed safely: \(result.rawValue)."
    }
  }

  private var statusColor: Color {
    switch controller.state {
    case .succeeded: .green
    case .failed: .red
    default: .secondary
    }
  }

  private func chooseRepository() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = false
    if panel.runModal() == .OK, let url = panel.url {
      controller.configuration.repositoryPath = url.path
    }
  }

  private func setLaunchAtLogin(_ enabled: Bool) {
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
    } catch {
      launchAtLogin = SMAppService.mainApp.status == .enabled
    }
  }
}
