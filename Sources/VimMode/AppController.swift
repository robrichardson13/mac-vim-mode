import AppKit
import ApplicationServices
import VimCore

/// Owns the app's lifetime: launching means active, as soon as Accessibility allows it.
@MainActor
final class AppController: NSObject {
  private let state: AppState
  private let session: VimSession
  private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
  private var settingsWindow: SettingsWindow?
  private var grantTimer: Timer?
  private var standingTimer: Timer?

  override init() {
    state = AppState()
    session = VimSession(state: state)
  }

  func start() {
    installStatusMenu()
    showInactive(.permissionLost)
    session.onModeChange = { [weak self] mode in
      // Changing the opt-ins resets the engine even while no tap is running.
      guard let self, self.state.isActive else { return }
      self.show(mode)
    }
    KeyboardTap.shared.session = session
    KeyboardTap.shared.onLoss = { [weak self] loss in self?.stopVim(loss) }
    state.onOptInsChange = { [weak self] in
      self?.session.resetEngine()
      self?.followFrontmostApp()
    }
    followFrontmostApp()
    NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        if self?.settingsWindow?.isVisible == true { self?.state.refreshAppsToAdd() }
        self?.followFrontmostApp()
      }
    }
    if startVimIfAllowed() { return }
    // Not activating: this also runs when an agent rebuilds, and must not take focus.
    showSettings(activating: false)
    waitForGrant()
  }

  private func waitForGrant() {
    grantTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.retryAfterGrant() }
    }
  }

  private func installStatusMenu() {
    let menu = NSMenu()
    statusLine.isEnabled = false
    menu.addItem(statusLine)
    menu.addItem(.separator())
    let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
    settings.target = self
    menu.addItem(settings)
    menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    statusItem.menu = menu
  }

  @objc private func openSettings() {
    showSettings(activating: true)
  }

  private func showSettings(activating: Bool) {
    state.refreshAppsToAdd()
    let window = settingsWindow ?? SettingsWindow(state: state)
    settingsWindow = window
    window.show(activating: activating)
  }

  private func retryAfterGrant() {
    guard startVimIfAllowed() else { return }
    grantTimer?.invalidate()
    grantTimer = nil
  }

  private func startVimIfAllowed() -> Bool {
    guard AXIsProcessTrusted(), KeyboardTap.shared.start() else { return false }
    session.startOverlayUpdates()
    followFrontmostApp()
    state.isActive = true
    state.tapLoss = nil
    show(.insert)
    standingTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.checkStanding() }
    }
    Log.write("Running. Press Escape in a text field of an opted-in app for normal mode.")
    return true
  }

  private func checkStanding() {
    guard let loss = ProcessStanding.current().loss else { return }
    stopVim(loss)
  }

  private func stopVim(_ loss: TapLoss) {
    guard state.isActive else { return }
    KeyboardTap.shared.stop()
    standingTimer?.invalidate()
    standingTimer = nil
    state.isActive = false
    state.tapLoss = loss
    session.stop()
    showInactive(loss)
    Log.write("Off: \(loss.explanation)")
    if loss == .permissionLost { waitForGrant() }
  }

  private func followFrontmostApp() {
    // First: the Accessibility calls can block for seconds on a hung app, with the tap still on.
    KeyboardTap.shared.setOptedInAppFrontmost(session.isOptedInAppFrontmost)
    session.enableElectronAccessibility()
  }

  private func showInactive(_ loss: TapLoss) {
    statusItem.button?.title = "vim: off"
    statusLine.title = loss.explanation
  }

  private func show(_ mode: VimEngine.Mode) {
    switch mode {
    case .insert:
      statusItem.button?.title = "vim: I"
      statusLine.title = "Insert mode"
    case .normal:
      statusItem.button?.title = "vim: N"
      statusLine.title = "Normal mode"
    case .visual:
      statusItem.button?.title = "vim: V"
      statusLine.title = "Visual mode"
    case .visualLine:
      statusItem.button?.title = "vim: VL"
      statusLine.title = "Visual line mode"
    }
  }
}
