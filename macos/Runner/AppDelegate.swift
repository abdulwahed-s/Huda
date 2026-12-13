import Cocoa
import FlutterMacOS
import app_links

@main
class AppDelegate: FlutterAppDelegate {
  weak var widgetChannel: FlutterMethodChannel?
  lazy var prayerMenuBar = PrayerMenuBarController()
  lazy var prayerService = MacPrayerService()
  private var pendingWidgetURL: String?
  private var initialLinkRequested = false
  private let prayerURLHandler = MacPrayerURLHandler()
  #if DEBUG
  private var deviceVerification: MacPrayerDeviceVerification?
  #endif

  override func applicationWillFinishLaunching(_ notification: Notification) {
    HudaDiagnostics.shared.start()
    super.applicationWillFinishLaunching(notification)
    let classifier = MacPrayerLaunchClassifier.shared
    classifier.onClassified = { [weak self] context in
      guard let self else { return }
      self.prayerService.hiddenLaunch = context == .login
      if context == .login {
        NSApp.setActivationPolicy(.accessory)
        if !self.prayerService.backgroundEnabled { NSApp.terminate(nil) }
      } else { self.revealMainWindow() }
    }
    classifier.install()
    prayerService.onChanged = { [weak self] in self?.prayerMenuBar.refreshServiceState() }
    prayerService.start()
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    // Flutter forwards plugin lifecycle notifications through its registrar;
    // FlutterAppDelegate does not implement this optional delegate selector.
    MacPrayerLaunchClassifier.shared.finishIfNoOpenEvent()
    // Install after plugin launch observers have registered their URL handler.
    prayerURLHandler.onOpenURL = { [weak self] url in
      guard url.scheme == "huda", let self else { return }
      self.revealMainWindow()
      self.forwardWidgetURL(url)
    }
    prayerURLHandler.install()
    #if DEBUG
    deviceVerification = MacPrayerDeviceVerification(delegate: self)
    #endif
  }

  override func applicationWillTerminate(_ notification: Notification) {
    // A normal quit, not a kill (the unclean-exit heuristic).
    HudaDiagnostics.shared.markCleanExit()
    prayerURLHandler.restoreHandler()
    prayerService.stop()
  }

  override func application(_ application: NSApplication, open urls: [URL]) {
    revealMainWindow()
    for url in urls where url.scheme == "huda" {
      forwardWidgetURL(url)
    }
    super.application(application, open: urls)
  }

  private func forwardWidgetURL(_ url: URL) {
    if initialLinkRequested {
      widgetChannel?.invokeMethod("widgetClicked", arguments: url.absoluteString)
    } else {
      pendingWidgetURL = url.absoluteString
    }
  }

  func takeInitialWidgetURL() -> String? {
    guard !initialLinkRequested else { return nil }
    initialLinkRequested = true
    defer { pendingWidgetURL = nil }
    if let pendingWidgetURL { return pendingWidgetURL }
    // A cold-launch URL can arrive before our forwarding handler is installed.
    // app_links retains that event; its public initial-link method replies synchronously.
    var initialURL: String?
    AppLinks.shared.handle(FlutterMethodCall(methodName: "getInitialLink", arguments: nil)) { value in
      if let text = value as? String, URL(string: text)?.scheme == "huda" { initialURL = text }
    }
    return initialURL
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return !prayerService.backgroundEnabled
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    revealMainWindow()
    return true
  }

  func revealMainWindow() {
    guard let window = NSApp.windows.first(where: { $0 is MainFlutterWindow }) else { return }
    (window as? MainFlutterWindow)?.allowPresentation = true
    // A window left open on another Space would pull the user there; bring
    // it to the Space they're on instead (a full-screen window keeps its own).
    if window.isVisible, !window.isOnActiveSpace, !window.styleMask.contains(.fullScreen) {
      window.orderOut(nil)
    }
    NSApp.setActivationPolicy(.regular)
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    // If macOS declines the activation, the window still comes forward.
    if !NSApp.isActive { window.orderFrontRegardless() }
  }

  // MARK: Quitting

  /// Set once the user confirmed (or nothing needed asking); Flutter's own
  /// exit request then re-enters `applicationShouldTerminate`.
  private var quitConfirmed = false
  /// The open quit question. A second quit request (⌘Q again, the Dock)
  /// brings it forward instead of stacking another modal behind it.
  private var quitAlertWindow: NSWindow?
  private var quitPending = false
  static let quitConfirmationSuppressedKey = "huda_quit_confirmation_suppressed_v1"

  /// Asks before a quit that would stop something the user relies on: the
  /// companion's prayer effects, audio that's playing, or downloads. Never
  /// asks when macOS logs out, restarts or shuts down.
  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if quitConfirmed || Self.isSystemQuit ||
      UserDefaults.standard.bool(forKey: Self.quitConfirmationSuppressedKey) {
      // FlutterAppDelegate asks the Dart side before exiting; keep that step.
      return super.applicationShouldTerminate(sender)
    }
    if quitPending {
      quitAlertWindow?.orderFrontRegardless()
      return .terminateCancel
    }
    quitPending = true
    prayerMenuBar.requestQuitState { [weak self] audio, downloads in
      guard let self else { return }
      let lines = self.quitLines(audio: audio, downloads: downloads)
      let quit = lines.isEmpty || self.confirmQuit(lines)
      self.quitPending = false
      if quit {
        self.quitConfirmed = true
        NSApp.terminate(nil)
        // If Flutter declines the exit, ask again next time.
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in self?.quitConfirmed = false }
      }
    }
    return .terminateCancel
  }

  /// Logout, restart and shutdown send the quit event with a reason.
  private static var isSystemQuit: Bool {
    let reason: AEKeyword = 0x7768_793F  // 'why?', keyAEQuitReason
    return NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: reason) != nil
  }

  /// What quitting would stop, in the app's language; empty if nothing.
  func quitLines(audio: String?, downloads: Bool) -> [String] {
    MacQuitConfirmation.lines(configuration: prayerService.configuration,
      companionRunning: prayerService.backgroundEnabled, coverage: prayerService.coverageEnd,
      audio: audio, downloads: downloads)
  }

  private func confirmQuit(_ lines: [String]) -> Bool {
    let strings = prayerService.configuration.strings
    let alert = NSAlert()
    alert.messageText = strings["quitTitle"] ?? "Quit Huda?"
    alert.informativeText = lines.map { "• \($0)" }.joined(separator: "\n")
    alert.addButton(withTitle: strings["quitConfirm"] ?? "Quit Huda")
    let cancel = alert.addButton(withTitle: strings["quitCancel"] ?? "Cancel")
    cancel.keyEquivalent = "\u{1b}"
    alert.showsSuppressionButton = true
    alert.suppressionButton?.title = strings["quitDontAsk"] ?? "Don't ask again"
    alert.layout()
    // Huda may be running from the menu bar only, and macOS may decline to
    // activate it: keep the question in front, on the Space the user is on.
    alert.window.level = .modalPanel
    alert.window.collectionBehavior.insert([.moveToActiveSpace, .fullScreenAuxiliary])
    quitAlertWindow = alert.window
    defer { quitAlertWindow = nil }
    NSApp.activate()
    let quit = alert.runModal() == .alertFirstButtonReturn
    if quit && alert.suppressionButton?.state == .on {
      UserDefaults.standard.set(true, forKey: Self.quitConfirmationSuppressedKey)
    }
    return quit
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  func application(_ app: NSApplication, shouldRestoreApplicationState coder: NSCoder) -> Bool { false }
}

/// The lines of the quit confirmation. Prayer lines only while the companion
/// runs in the background (otherwise the user chose the app-only mode).
enum MacQuitConfirmation {
  static func lines(configuration: MacPrayerConfiguration, companionRunning: Bool, coverage: Date?,
    audio: String?, downloads: Bool) -> [String] {
    let strings = configuration.strings
    var lines: [String] = []
    let experience = configuration.experience
    if companionRunning && experience.enabled {
      let prayers = experience.effectivePrayers.filter(\.enabled)
      if !experience.quiet {
        if prayers.contains(where: { $0.mode == .focus }) {
          lines.append(strings["quitFocus"] ?? "Focus won't appear at prayer time until you open Huda again.")
        }
        if prayers.contains(where: \.playerAudio) {
          lines.append(strings["quitAdhan"] ?? "The full adhan won't play until you open Huda again.")
        }
      }
      if let coverage, !prayers.isEmpty {
        let formatter = DateFormatter()
        let numerals = configuration.numerals == "eastern" ? "arab" : "latn"
        formatter.locale = Locale(identifier: "\(configuration.locale)@numbers=\(numerals)")
        formatter.timeZone = configuration.schedule?.location.zone ?? .current
        formatter.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        lines.append((strings["quitNotifications"] ?? "Prayer notifications continue until {date}. Open Huda before then to extend them.")
          .replacingOccurrences(of: "{date}", with: formatter.string(from: coverage)))
      }
      lines.append(strings["quitMenu"] ?? "Prayer times leave the menu bar.")
    }
    switch audio {
    case "quran": lines.append(strings["quitQuran"] ?? "The Quran recitation that's playing will stop.")
    case "radio": lines.append(strings["quitRadio"] ?? "Quran radio will stop.")
    case "audiobook": lines.append(strings["quitAudiobook"] ?? "The audiobook that's playing will stop.")
    case .some: lines.append(strings["quitAudio"] ?? "The audio that's playing will stop.")
    case .none: break
    }
    if downloads { lines.append(strings["quitDownloads"] ?? "Downloads in progress will stop.") }
    return lines
  }
}
