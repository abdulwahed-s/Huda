import Cocoa
import CoreText
import SwiftUI

private final class MacPrayerPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
  var emergencyExit: (() -> Void)?
  /// Return / keypad Enter: the Dismiss action (it refuses while committed).
  var confirm: (() -> Void)?
  /// Focus takes the keyboard at prayer time, possibly mid-typing. Return and
  /// Escape meant for the user's own app are ignored until then.
  var acceptsKeysAfter = Date.distantPast
  private var settling: Bool { Date() < acceptsKeysAfter }
  override func cancelOperation(_ sender: Any?) { if !settling { emergencyExit?() } }
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if event.type == .keyDown && [36, 53, 76].contains(event.keyCode) && settling { return true }
    if event.type == .keyDown && event.keyCode == 53 { emergencyExit?(); return true }
    if event.type == .keyDown && [36, 76].contains(event.keyCode), let confirm { confirm(); return true }
    return super.performKeyEquivalent(with: event)
  }
  override func sendEvent(_ event: NSEvent) {
    // The earliest point: before key equivalents and SwiftUI shortcuts.
    if event.type == .keyDown && [36, 53, 76].contains(event.keyCode) && settling { return }
    super.sendEvent(event)
  }
}

final class MacPrayerPanelController: ObservableObject {
  @Published private(set) var remaining: TimeInterval = 0
  @Published private(set) var audioPlaying = false
  private(set) var session: String?
  private(set) var deadline: Date?
  private(set) var policy = MacPrayerExperience()
  private var configuration = MacPrayerConfiguration()
  private var prayer = "fajr"
  private var prayerTime = Date()
  private var zone = TimeZone.current
  private var total: TimeInterval = 600
  private var panels: [MacPrayerPanel] = []
  private var timer: Timer?
  private var screenObserver: NSObjectProtocol?
  private var activity: NSObjectProtocol?
  private static var registeredFonts: [String: String] = [:]
  var stopAudio: (() -> Void)?
  var onDismiss: ((String) -> Void)?
  var onChanged: (() -> Void)?
  var canDismiss: Bool { !policy.focusCommitment || remaining <= 0 }

  init() {
    screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
      object: nil, queue: .main) { [weak self] _ in self?.screensChanged() }
  }
  deinit { if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) } }
  func show(session: String, prayer: String, time: Date, zone: TimeZone,
    configuration: MacPrayerConfiguration, preview: Bool) {
    dismiss(force: true)
    self.session = session; self.prayer = prayer; prayerTime = time; self.zone = zone
    self.configuration = configuration; policy = configuration.experience
    registerFont()
    PrayerMenuFont.register()
    total = preview ? 15 : TimeInterval(policy.focusDurationSeconds)
    deadline = Date().addingTimeInterval(total); remaining = total
    activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Showing prayer Focus timer")
    rebuildPanels()
    let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
      guard let self, let deadline = self.deadline else { return }
      self.remaining = max(0, deadline.timeIntervalSinceNow)
      if self.remaining <= 0 { self.dismiss(force: true) }
    }
    RunLoop.main.add(timer, forMode: .common); self.timer = timer
    onChanged?()
  }
  func setAudioPlaying(_ value: Bool) { audioPlaying = value }
  func dismiss(session: String? = nil, force: Bool = false) {
    if let session, self.session != session { return }
    guard force || canDismiss else { return }
    let old = self.session
    timer?.invalidate(); timer = nil
    panels.forEach { $0.orderOut(nil); $0.close() }; panels.removeAll()
    self.session = nil; deadline = nil; remaining = 0
    if let activity { ProcessInfo.processInfo.endActivity(activity) }; activity = nil
    if let old { onDismiss?(old) }
    onChanged?()
  }
  private func selectedScreens() -> [NSScreen] {
    let screens = NSScreen.screens
    if policy.focusDisplay == "all" { return screens }
    if policy.focusDisplay.hasPrefix("display:"),
      let id = UInt32(policy.focusDisplay.dropFirst(8)),
      let screen = screens.first(where: { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id }) {
      return [screen]
    }
    return [screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main].compactMap { $0 }
  }
  private func frame(on screen: NSScreen) -> NSRect {
    let visible = screen.visibleFrame
    return policy.focusStyle == .immersive ? screen.frame
      : NSRect(x: visible.maxX - 436, y: visible.maxY - 496, width: 420, height: 480)
  }
  /// Displays were added, removed or rearranged. Existing panels only move,
  /// without taking the keyboard again or replaying their opening.
  private func screensChanged() {
    guard session != nil else { return }
    let selected = selectedScreens()
    guard selected.count == panels.count else { rebuildPanels(takingKeyboard: false); return }
    for (panel, screen) in zip(panels, selected) { panel.setFrame(frame(on: screen), display: true) }
  }
  private func rebuildPanels(takingKeyboard: Bool = true) {
    guard session != nil else { return }
    panels.forEach { $0.orderOut(nil); $0.close() }; panels.removeAll()
    for screen in selectedScreens() {
      let immersive = policy.focusStyle == .immersive
      let frame = frame(on: screen)
      let panel = MacPrayerPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
      panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
      if #available(macOS 13.0, *) { panel.collectionBehavior.insert(.canJoinAllApplications) }
      panel.hidesOnDeactivate = false; panel.isFloatingPanel = true
      // isFloatingPanel resets the level to floating; apply our level last.
      // Above the menu bar, Dock and full-screen apps; below system alerts and
      // the screen saver, so macOS can still surface what it needs to.
      panel.level = .statusBar
      panel.isReleasedWhenClosed = false
      // The Focus page draws its own shape: a rounded card, or the whole screen.
      panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = !immersive
      panel.emergencyExit = { [weak self] in self?.dismiss(force: true) }
      panel.confirm = { [weak self] in self?.dismiss() }
      if configuration.themeMode != "system" {
        panel.appearance = NSAppearance(named: configuration.themeMode == "dark" ? .darkAqua : .aqua)
      }
      // The page follows the window's size, so a display change only resizes.
      let host = NSHostingController(rootView: MacPrayerFocusView(controller: self)
        .environment(\.layoutDirection, PrayerMenuBarController.usesRightToLeftLayout(for: configuration.locale) ? .rightToLeft : .leftToRight)
        .frame(maxWidth: .infinity, maxHeight: .infinity))
      // A flexible ScrollView has no intrinsic height. The screen selection
      // owns sizing, so SwiftUI must not resize the window to that ideal size.
      if #available(macOS 13.0, *) { host.sizingOptions = [] }
      panel.contentViewController = host
      panel.setFrame(frame, display: false)
      panel.orderFrontRegardless()
      // Nonactivating panels can receive keyboard input without activating the
      // app, including over another app's Space. Escape works once the panel
      // has settled (acceptsKeysAfter).
      if takingKeyboard || panels.isEmpty && NSApp.keyWindow == nil {
        panel.acceptsKeysAfter = Date().addingTimeInterval(1.5)
        panel.makeKey()
      }
      panels.append(panel)
    }
  }
  func text(_ key: String, _ fallback: String) -> String { configuration.strings[key] ?? fallback }
  private func registerFont() {
    let family = configuration.fontFamily ?? "Amiri"
    guard Self.registeredFonts[family] == nil,
      let filename = ["Amiri": "Amiri-Regular.ttf", "IndoPak": "Indopak.ttf", "uthmanic": "hafs-uthmanic-v14-full-org.ttf"][family],
      let frameworks = Bundle.main.privateFrameworksURL else { return }
    let url = frameworks.appendingPathComponent("App.framework/Resources/flutter_assets/assets/fonts/\(filename)")
    if FileManager.default.fileExists(atPath: url.path) {
      CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
      let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
      let nativeFamily = descriptors?.first.flatMap { CTFontDescriptorCopyAttribute($0, kCTFontFamilyNameAttribute) as? String }
      Self.registeredFonts[family] = nativeFamily ?? family
    }
  }
  func font(_ size: Double) -> Font {
    let family = configuration.fontFamily ?? "Amiri"
    return .custom(Self.registeredFonts[family] ?? family, size: size * textScale)
  }
  var textScale: Double { configuration.textScale ?? 1 }
  private var presentationLocale: Locale {
    Locale(identifier: "\(configuration.locale)@numbers=\(configuration.numerals == "eastern" ? "arab" : "latn")")
  }
  var prayerName: String { text(prayer, prayer.capitalized) }
  var clock: String {
    let f = DateFormatter(); f.locale = presentationLocale; f.timeZone = zone
    if configuration.use24HourClock { f.dateFormat = "HH:mm" } else { f.timeStyle = .short }
    return f.string(from: prayerTime)
  }
  var countdown: String {
    let seconds = max(0, Int(ceil(remaining)))
    let f = NumberFormatter(); f.locale = presentationLocale
    func number(_ n: Int) -> String { f.minimumIntegerDigits = 2; return f.string(from: NSNumber(value: n)) ?? "\(n)" }
    return "\(number(seconds / 60)):\(number(seconds % 60))"
  }
  var progress: Double { min(1, max(0, 1 - remaining / total)) }
  var isRightToLeft: Bool { PrayerMenuBarController.usesRightToLeftLayout(for: configuration.locale) }
  /// "Tuesday 8 December", in the app's language.
  var dayText: String {
    let f = DateFormatter(); f.locale = presentationLocale; f.timeZone = zone
    f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    return f.string(from: prayerTime)
  }
  /// The day's engraving, as in the menu bar.
  var pattern: String {
    var calendar = Calendar(identifier: .gregorian); calendar.timeZone = zone
    return PrayerMenuSnapshot.pattern(weekday: calendar.component(.weekday, from: prayerTime))
  }
}

/// Focus at prayer time, in the menu almanac's language (owner-approved
/// 2026-12-08): the prayer's name is the headline, the verse is set like the
/// menu's line, and the time left is a contents-page leader. Compact is a
/// Tinted card; immersive covers the screen in the palette's chrome.
private struct MacPrayerFocusView: View {
  @ObservedObject var controller: MacPrayerPanelController
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var opened = false
  @State private var shine: CGFloat = 1
  @State private var breathing = false

  private var immersive: Bool { controller.policy.focusStyle == .immersive }
  private var rtl: Bool { controller.isRightToLeft }
  private var scale: CGFloat { CGFloat(controller.textScale) }
  private var dark: Bool { colorScheme == .dark }
  private var menu: PrayerMenuBarController? { (NSApp.delegate as? AppDelegate)?.prayerMenuBar }
  private var tokens: PrayerMenuTokens {
    dark ? (menu?.darkTokens ?? .fallbackDark) : (menu?.lightTokens ?? .fallbackLight)
  }
  private var tint: (surface: Double, glow: Double) {
    !dark ? (0.11, 0.40) : tokens.pureBlack ? (0.20, 0.50) : (0.30, 0.60)
  }
  // Compact is Tinted; immersive is Deep (chrome, its cream text and gilt).
  private var ink: Color { immersive ? tokens.onChrome.color : tokens.onSurface.color }
  private var soft: Color { immersive ? tokens.onChrome.color.opacity(0.68) : tokens.onSurfaceVariant.color }
  private var ornament: Color { immersive ? tokens.gilt.color : tokens.ornament.color }
  private var strongTone: PrayerMenuTokens.RGBA { immersive ? tokens.onChrome : dark ? tokens.primary : tokens.lit }
  private var strong: Color { strongTone.color }
  private var outline: Color {
    immersive ? tokens.onChrome.color.opacity(0.15) : tokens.outlineVariant.mixed(with: tokens.chromeEnd, 0.20).color
  }
  private var shineTone: PrayerMenuTokens.RGBA { immersive || dark ? tokens.gilt : tokens.ornament }
  private var locked: Bool { !controller.canDismiss }

  private func amiri(_ size: CGFloat, bold: Bool = false, italic: Bool = false) -> Font {
    PrayerMenuFont.amiri(size * scale, bold: bold, italic: italic && !rtl)
  }

  var body: some View {
    ZStack {
      background
      column
        .padding(.horizontal, immersive ? 40 : 30)
        .padding(.top, immersive ? 40 : 28)
        .padding(.bottom, immersive ? 40 : 20)
        .frame(maxWidth: immersive ? 620 * max(1, scale) + 80 : .infinity,
               maxHeight: immersive ? 820 : .infinity)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .foregroundColor(ink)
    .clipShape(RoundedRectangle(cornerRadius: immersive ? 0 : 16, style: .continuous))
    .overlay {
      if !immersive {
        RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(outline, lineWidth: 1)
      }
    }
    .onAppear(perform: open)
  }

  // MARK: The opening

  private func open() {
    guard !reduceMotion else { opened = true; return }
    DispatchQueue.main.async {
      opened = true
      breathing = true
      var reset = Transaction()
      reset.disablesAnimations = true
      withTransaction(reset) { shine = 0 }
      DispatchQueue.main.async {
        withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 2.2).delay(0.4).repeatCount(2, autoreverses: false)) {
          shine = 1
        }
      }
    }
  }

  // MARK: Background

  @ViewBuilder private var background: some View {
    if immersive {
      ZStack {
        LinearGradient(colors: [tokens.chromeEnd.color, tokens.chrome.color],
                       startPoint: UnitPoint(x: 0.4, y: 0), endPoint: UnitPoint(x: 0.6, y: 1))
        EllipticalGradient(colors: [tokens.gilt.color.opacity(0.16), .clear],
                           center: UnitPoint(x: 0.5, y: -0.1), startRadiusFraction: 0, endRadiusFraction: 0.7)
        // The lantern glow breathes slowly while Focus lasts.
        EllipticalGradient(colors: [tokens.gilt.color.opacity(0.12), .clear],
                           center: UnitPoint(x: 0.5, y: 0), startRadiusFraction: 0, endRadiusFraction: 0.4)
          .opacity(breathing ? 0.35 : 1)
          .animation(reduceMotion ? nil : .easeInOut(duration: 3).repeatForever(autoreverses: true), value: breathing)
        engraving(reach: 150, corner: .topLeading, inset: 60)
        engraving(reach: 150, corner: .bottomTrailing, inset: 60)
      }
      .ignoresSafeArea()
    } else {
      ZStack {
        tokens.surfaceLow.mixed(with: tokens.chromeEnd, tint.surface).color
        EllipticalGradient(colors: [tokens.chromeEnd.color.opacity(tint.glow), .clear],
                           center: UnitPoint(x: rtl ? 0.12 : 0.88, y: -0.06),
                           startRadiusFraction: 0, endRadiusFraction: 0.85)
        engraving(reach: 90, corner: .bottomTrailing, inset: 6)
      }
    }
  }

  /// The day's engraving centred [inset] points in from [corner].
  @ViewBuilder private func engraving(reach: Int, corner: Alignment, inset: CGFloat) -> some View {
    if let image = menu?.engraving(controller.pattern, reach: reach) {
      let size = CGFloat(reach * 2 + 4)
      let pull = size / 2 - inset
      Image(nsImage: image)
        .renderingMode(.template)
        .resizable()
        .foregroundColor(ornament)
        .opacity(dark || immersive ? 0.27 : 0.32)
        .frame(width: size, height: size)
        .opacity(opened ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 2).delay(0.5), value: opened)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: corner)
        .padding(corner == .topLeading ? .leading : .trailing, -pull)
        .padding(corner == .topLeading ? .top : .bottom, -pull)
        .accessibilityHidden(true)
    }
  }

  // MARK: The page

  private var column: some View {
    VStack(alignment: .leading, spacing: 0) {
      // Large text scrolls; the timer and the exits always stay in view.
      ViewThatFits(in: .vertical) {
        content
        ScrollView { content }
      }
      if !immersive { Spacer(minLength: 12) } else { Spacer().frame(height: 56) }
      timer.rise(opened, 0.8)
      status.rise(opened, 1.05)
      actions.rise(opened, 1.3)
    }
  }

  private var content: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(rtl ? "\(controller.text("now", "Now")) · \(controller.dayText)"
           : "\(controller.text("now", "Now")) · \(controller.dayText)".uppercased())
        .font(amiri(immersive ? (rtl ? 17 : 13) : (rtl ? 13 : 10.5), bold: true))
        .tracking(rtl ? 0 : immersive ? 3.1 : 1.9)
        .foregroundColor(ornament)
        .rise(opened, 0.1)
      HStack(alignment: .firstTextBaseline, spacing: 12) {
        name
        Spacer(minLength: 8)
        Text(controller.clock).font(amiri(immersive ? 28 : 20)).foregroundColor(soft)
      }
      .rise(opened, 0.25)
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
      Text(controller.text("focusMessage", "It is time to pray. Take a break."))
        .font(amiri(immersive ? 24 : 17))
        .foregroundColor(soft)
        .fixedSize(horizontal: false, vertical: true)
        .rise(opened, 0.25)
      verse
        .padding(.top, immersive ? 30 : 16)
        .overlay(alignment: .top) { Rectangle().fill(outline).frame(height: 1) }
        .padding(.top, immersive ? 34 : 18)
        .rise(opened, 0.55)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// The prayer's name; light passes across it twice as Focus opens.
  private var name: some View {
    let font = amiri(immersive ? 132 : 64)
    let title = controller.prayerName
    return Text(title)
      .font(font)
      .foregroundColor(strong)
      .lineLimit(1)
      .minimumScaleFactor(0.5)
      .overlay {
        GeometryReader { proxy in
          let band = proxy.size.width * 0.7
          let travel = rtl ? 1 - shine : shine
          // Positioned in left-to-right space so the sweep ends off the text.
          LinearGradient(
            colors: [.clear, shineTone.color, shineTone.mixed(with: .init(argb: 0xFFFFFFFF), 0.45).color,
                     shineTone.color, .clear],
            startPoint: .leading, endPoint: .trailing
          )
          .frame(width: band)
          .offset(x: -band + (proxy.size.width + band) * travel)
        }
        .environment(\.layoutDirection, .leftToRight)
        .mask(Text(title).font(font).lineLimit(1).minimumScaleFactor(0.5))
        .allowsHitTesting(false)
      }
  }

  /// An-Nisa 4:103 in the original, in the reader's Quran font.
  private var verse: some View {
    // The verse is always Arabic, so it and its reference sit on the right.
    VStack(alignment: rtl ? .leading : .trailing, spacing: 4) {
      Text(controller.text("verse", "Indeed, prayer has been decreed upon the believers at specified times."))
        .font(controller.font(immersive ? 34 : 22))
        .foregroundColor(ornament)
        .multilineTextAlignment(.trailing)
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.layoutDirection, .rightToLeft)
      Text(Self.separated(controller.text("verseReference", "An-Nisa · 4:103")))
        .font(amiri(immersive ? 15 : 11.5))
        .tracking(rtl ? 0 : 0.7)
        .foregroundColor(soft)
    }
    .frame(maxWidth: .infinity, alignment: rtl ? .leading : .trailing)
  }

  /// "Time remaining", a leader, and the time: the gilt rule and its diamond
  /// travel toward the numbers as Focus passes; the diamond beats while
  /// Focus is committed.
  private var timer: some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Text(controller.text("remaining", "Time remaining"))
        .font(amiri(immersive ? 19 : 15))
        .foregroundColor(soft)
        .lineLimit(1)
      ZStack {
        PrayerLeader(progress: nil, revealed: opened, delay: 0.8,
                     dots: soft.opacity(0.45), gilt: ornament, beating: false, rtl: rtl)
        PrayerLeader(progress: controller.progress, revealed: opened, delay: 0.8,
                     dots: soft.opacity(0.45), gilt: ornament, beating: locked && !reduceMotion, rtl: rtl)
      }
        .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[.bottom] + 7 }
      Text(controller.countdown)
        .font(amiri(immersive ? 56 : 40))
        .foregroundColor(strong)
        .monospacedDigit()
        .contentTransition(.numericText(countsDown: true))
        .animation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.75), value: controller.countdown)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(controller.text("remaining", "Time remaining"))
        .accessibilityValue(controller.countdown)
    }
  }

  /// One action at a time: Dismiss also stops the adhan (onDismiss), so the
  /// adhan's Stop only appears while Focus can't be closed yet.
  @ViewBuilder private var status: some View {
    if locked {
      HStack(spacing: 8) {
        dot(pulsing: controller.audioPlaying)
        if controller.audioPlaying {
          Text(controller.text("adhanPlaying", "Adhan for {prayer}")
            .replacingOccurrences(of: "{prayer}", with: controller.prayerName))
          Button { controller.stopAudio?() } label: {
            Text(controller.text("stopShort", controller.text("stop", "Stop")))
              .font(amiri(immersive ? 19 : 15, bold: true)).underline().foregroundColor(strong)
          }
          .buttonStyle(.plain)
          .padding(.leading, immersive ? 0 : 4)
        } else {
          Text(controller.text("lockedHint", "Focus ends when the timer reaches zero.")).foregroundColor(soft)
        }
        if !immersive { Spacer(minLength: 0) }
      }
      .font(amiri(immersive ? 19 : 15))
      .frame(maxWidth: .infinity, alignment: immersive ? .center : .leading)
      .padding(.top, immersive ? 24 : 14)
    }
  }

  private func dot(pulsing: Bool) -> some View {
    ZStack {
      if pulsing && !reduceMotion {
        PhaseAnimator([false, true]) { out in
          Circle().fill(ornament.opacity(out ? 0 : 0.22)).frame(width: out ? 19 : 13, height: out ? 19 : 13)
        } animation: { _ in .easeInOut(duration: 0.8) }
      } else {
        Circle().fill(ornament.opacity(0.22)).frame(width: 13, height: 13)
      }
      Circle().fill(ornament).frame(width: 7, height: 7).opacity(pulsing ? 1 : 0.7)
    }
    .frame(width: 13, height: 13)
  }

  private var actions: some View {
    HStack(spacing: immersive ? 40 : 12) {
      if controller.canDismiss {
        Button { controller.dismiss() } label: {
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(controller.text("dismiss", "Dismiss")).font(amiri(immersive ? 26 : 19, bold: true)).underline()
            key("⏎")
          }
          .foregroundColor(strong)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.defaultAction)
      }
      if !immersive { Spacer(minLength: 8) }
      Button { controller.dismiss(force: true) } label: {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(controller.text("emergencyExit", "Emergency exit")).font(amiri(immersive ? 17 : 14))
          key("esc")
        }
      }
      .buttonStyle(PrayerMenuQuietButtonStyle(rest: soft, hover: ink))
      .keyboardShortcut(.escape, modifiers: [])
    }
    .frame(maxWidth: .infinity, alignment: immersive ? .center : .leading)
    .padding(.top, immersive ? 30 : 12)
    .overlay(alignment: .top) {
      if !immersive { Rectangle().fill(outline).frame(height: 1) }
    }
    .padding(.top, immersive ? 0 : 14)
  }

  /// Amiri's middle dot reads as an Arabic-Indic zero beside those digits.
  static func separated(_ text: String) -> String {
    text.unicodeScalars.contains { (0x0660...0x0669).contains($0.value) }
      ? text.replacingOccurrences(of: " · ", with: "، ") : text
  }

  private func key(_ label: String) -> some View {
    Text(label)
      .font(.system(size: 10, weight: .medium))
      .padding(.horizontal, 4)
      .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(outline, lineWidth: 1))
      .opacity(0.8)
      .environment(\.layoutDirection, .leftToRight)
  }
}
