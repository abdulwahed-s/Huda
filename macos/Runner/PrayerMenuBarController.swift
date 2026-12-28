import Cocoa
import CoreFoundation
import FlutterMacOS
import SwiftUI

private enum PrayerMenuStyle: String, CaseIterable {
  case iconOnly
  case iconNameCountdown
  case iconNameClock

  static func fromStorage(_ value: String?) -> Self {
    switch value {
    case "iconOnly": return .iconOnly
    case "iconNameClock", "nextPrayerClock": return .iconNameClock
    default: return .iconNameCountdown
    }
  }
}

struct PrayerMenuSnapshot {
  static let iqamahDefaults = ["fajr": 25, "dhuhr": 20, "asr": 20, "maghrib": 5, "isha": 20]

  static func iqamahMinutes(_ raw: Any?) -> [String: Int] {
    let values = raw as? [String: Any] ?? [:]
    return iqamahDefaults.merging(values.compactMapValues { value -> Int? in
      guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
        number.doubleValue.isFinite else { return nil }
      return Int(min(60, max(0, number.doubleValue)))
    }.filter { iqamahDefaults[$0.key] != nil }) { _, value in value }
  }

  static func storedIqamahMinutes() -> [String: Int] {
    let defaults = UserDefaults(suiteName: "group.hudaHomeApp")
    for key in ["prayer_widget_display_v1", "prayer_widget_settings_v2"] {
      if let raw = defaults?.string(forKey: key), let data = raw.data(using: .utf8),
        let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
        return iqamahMinutes(value["iqamahMinutes"])
      }
    }
    return iqamahDefaults
  }
  static let displayPrayers = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]
  static let obligatoryPrayers = ["fajr", "dhuhr", "asr", "maghrib", "isha"]

  let timeZone: TimeZone
  let location: String
  let method: String
  let provisional: Bool
  let days: [String: [String: Date]]
  var iqamahMinutes = iqamahDefaults
  var countryCode = ""

  /// Many calculation methods are named after a country ("Oman", "Kuwait").
  /// Beside a place in that country the name reads as the country twice, so
  /// the footer leaves it out.
  func methodNamesPlace(localeCode: String) -> Bool {
    func fold(_ text: String) -> String {
      text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    let method = fold(self.method)
    guard !method.isEmpty else { return false }
    var names = location.components(separatedBy: CharacterSet(charactersIn: ",،")).map(fold)
    if !countryCode.isEmpty {
      for identifier in [localeCode, "en"] {
        if let name = Locale(identifier: identifier).localizedString(forRegionCode: countryCode) { names.append(fold(name)) }
      }
    }
    return names.contains(method)
  }

  static func parse(_ raw: String) -> PrayerMenuSnapshot? {
    guard let data = raw.data(using: .utf8),
      let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      (value["version"] as? NSNumber)?.intValue == 4,
      let revision = (value["revision"] as? NSNumber)?.int64Value,
      revision > 0,
      let zoneId = value["timeZoneId"] as? String,
      let zone = TimeZone(identifier: zoneId),
      let rawDays = value["precomputedDays"] as? [String: [String: Any]]
    else { return nil }

    var days: [String: [String: Date]] = [:]
    for (day, entries) in rawDays {
      guard day.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil else {
        continue
      }
      var times: [String: Date] = [:]
      for name in displayPrayers {
        guard let number = entries[name] as? NSNumber else { continue }
        let milliseconds = number.doubleValue
        guard milliseconds.isFinite, milliseconds > 0 else { continue }
        times[name] = Date(timeIntervalSince1970: milliseconds / 1000)
      }
      if !times.isEmpty { days[day] = times }
    }
    guard !days.isEmpty else { return nil }

    let locality = (value["locality"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
    let country = (value["countryName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
    let place = [locality, country].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: ", ")
    let method = (value["methodLabel"] as? String)
      ?? (value["calculationMethod"] as? String) ?? ""
    return PrayerMenuSnapshot(
      timeZone: zone,
      location: place.isEmpty ? zoneId : place,
      method: method,
      provisional: (value["provisional"] as? Bool) ?? false,
      days: days,
      iqamahMinutes: iqamahMinutes(value["iqamahMinutes"]),
      countryCode: (value["countryCode"] as? String)?.uppercased() ?? ""
    )
  }

  func dayKey(for instant: Date) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let parts = calendar.dateComponents([.year, .month, .day], from: instant)
    return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
  }

  func today(at now: Date) -> [String: Date]? { days[dayKey(for: now)] }

  func nextPrayer(after now: Date) -> (name: String, time: Date)? {
    guard today(at: now) != nil else { return nil }
    return days.values.flatMap { day in
      Self.obligatoryPrayers.compactMap { name -> (name: String, time: Date)? in
        guard let time = day[name], time > now else { return nil }
        return (name, time)
      }
    }.min { $0.time < $1.time }
  }

  func moment(at now: Date) -> (name: String, time: Date, isElapsed: Bool, stateEnd: Date)? {
    guard today(at: now) != nil else { return nil }
    if let previous = previousPrayer(before: now) {
      let end = previous.time.addingTimeInterval(TimeInterval(iqamahMinutes[previous.name] ?? 0) * 60)
      if now < end { return (previous.name, previous.time, true, end) }
    }
    guard let next = nextPrayer(after: now) else { return nil }
    return (next.name, next.time, false, next.time)
  }

  func previousPrayer(before now: Date) -> (name: String, time: Date)? {
    days.values.flatMap { day in
      Self.obligatoryPrayers.compactMap { name -> (name: String, time: Date)? in
        guard let time = day[name], time <= now else { return nil }
        return (name, time)
      }
    }.max { $0.time < $1.time }
  }

  private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return calendar
  }

  /// 1 = Sunday … 7 = Saturday, in the prayer location's time zone.
  func weekday(at now: Date) -> Int { calendar.component(.weekday, from: now) }

  /// The corner engraving for the day, as the app's `HudaPattern.forDay`.
  func pattern(at now: Date) -> String { Self.pattern(weekday: weekday(at: now)) }

  static func pattern(weekday: Int) -> String {
    switch weekday {
    case 7: return "bone"
    case 1: return "bird"
    case 2: return "tooth"
    case 3: return "ceiling"
    case 4: return "circles"
    case 5: return "sebka"
    default: return "hexafoil"
    }
  }

  private func day(_ offset: Int, from now: Date) -> [String: Date]? {
    calendar.date(byAdding: .day, value: offset, to: now).flatMap { days[dayKey(for: $0)] }
  }

  /// The line from the Qur'an or Sunnah for this moment of the day (owner,
  /// 2026-12-08: only the Qur'an and authentic hadith, each with its
  /// reference). Nil while the sun is rising, and when times are missing.
  func lineKey(at now: Date) -> String? {
    guard let today = today(at: now), let moment = moment(at: now) else { return nil }
    let friday = weekday(at: now) == 6
    if !moment.isElapsed && moment.time.timeIntervalSince(now) <= 10 * 60 { return "wudu" }
    if moment.isElapsed && now.timeIntervalSince(moment.time) < 4 * 60 { return "adhan" }
    if moment.isElapsed { return moment.name == "fajr" ? "fajrSunnah" : "iqamah" }
    guard let fajr = today["fajr"], let sunrise = today["sunrise"], let dhuhr = today["dhuhr"],
      let asr = today["asr"], let maghrib = today["maghrib"], let isha = today["isha"] else { return nil }
    func iqamahEnd(_ name: String, _ time: Date) -> Date {
      time.addingTimeInterval(TimeInterval(iqamahMinutes[name] ?? 0) * 60)
    }
    func within(_ start: Date, _ end: Date) -> Bool { now >= start && now < end }
    let minute: TimeInterval = 60
    if within(iqamahEnd("fajr", fajr), sunrise) { return "morning" }
    // The sun is rising: no prayer is due, so nothing is suggested.
    if within(sunrise, sunrise + 20 * minute) { return nil }
    if within(sunrise + 20 * minute, dhuhr - 45 * minute) { return friday ? "kahf" : "duha" }
    if within(dhuhr - 45 * minute, dhuhr) { return friday ? "salawat" : "beforeDhuhr" }
    if within(iqamahEnd("dhuhr", dhuhr), asr - 45 * minute) { return friday ? "salawat" : "middle" }
    if within(asr - 45 * minute, asr) { return "beforeAsr" }
    if within(iqamahEnd("asr", asr), maghrib) { return friday ? "fridayHour" : "evening" }
    if within(iqamahEnd("maghrib", maghrib), isha) { return "afterMaghrib" }
    let ishaEnd = iqamahEnd("isha", isha)
    if within(ishaEnd, ishaEnd + 120 * minute) { return "witr" }
    // The night runs from Maghrib to Fajr; its last third is for duʿa.
    let night: (start: Date, end: Date)
    if now < fajr {
      night = (day(-1, from: now)?["maghrib"] ?? maghrib.addingTimeInterval(-86_400), fajr)
    } else if now >= ishaEnd {
      night = (maghrib, day(1, from: now)?["fajr"] ?? fajr.addingTimeInterval(86_400))
    } else {
      return nil
    }
    let lastThird = night.end.addingTimeInterval(-night.end.timeIntervalSince(night.start) / 3)
    return now >= lastThird ? "lastThird" : "kursi"
  }
}

/// The Lantern tokens the popover is drawn with, sent by Flutter for the
/// user's palette (light, and dark or pure black).
struct PrayerMenuTokens {
  struct RGBA {
    var red, green, blue, alpha: Double
    init(argb: UInt32) {
      red = Double((argb >> 16) & 0xFF) / 255
      green = Double((argb >> 8) & 0xFF) / 255
      blue = Double(argb & 0xFF) / 255
      alpha = Double((argb >> 24) & 0xFF) / 255
    }
    init(red: Double, green: Double, blue: Double, alpha: Double) {
      self.red = red; self.green = green; self.blue = blue; self.alpha = alpha
    }
    var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha) }
    /// `color-mix(in srgb, other amount, self)`.
    func mixed(with other: RGBA, _ amount: Double) -> RGBA {
      RGBA(red: red + (other.red - red) * amount, green: green + (other.green - green) * amount,
           blue: blue + (other.blue - blue) * amount, alpha: alpha + (other.alpha - alpha) * amount)
    }
  }

  var chrome, chromeEnd, onChrome, lit, gilt, ornament, primary: RGBA
  var surfaceLow, onSurface, onSurfaceVariant, outlineVariant, error: RGBA
  var pureBlack = false

  static func parse(_ raw: Any?) -> PrayerMenuTokens? {
    guard let map = raw as? [String: Any] else { return nil }
    func value(_ key: String) -> RGBA? {
      PrayerMenuBarController.parsedPrimaryColor(map[key]).map(RGBA.init(argb:))
    }
    guard let chrome = value("chrome"), let chromeEnd = value("chromeEnd"), let onChrome = value("onChrome"),
      let lit = value("lit"), let gilt = value("gilt"), let ornament = value("ornament"),
      let primary = value("primary"), let surfaceLow = value("surfaceLow"),
      let onSurface = value("onSurface"), let onSurfaceVariant = value("onSurfaceVariant"),
      let outlineVariant = value("outlineVariant"), let error = value("error") else { return nil }
    return PrayerMenuTokens(
      chrome: chrome, chromeEnd: chromeEnd, onChrome: onChrome, lit: lit, gilt: gilt,
      ornament: ornament, primary: primary, surfaceLow: surfaceLow, onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant, outlineVariant: outlineVariant, error: error,
      pureBlack: map["pureBlack"] as? Bool ?? false
    )
  }

  /// Teal, until Flutter has sent the user's palette.
  static let fallbackLight = PrayerMenuTokens(
    chrome: .init(argb: 0xFF0E3936), chromeEnd: .init(argb: 0xFF165A56), onChrome: .init(argb: 0xFFF7F3EA),
    lit: .init(argb: 0xFF165A56), gilt: .init(argb: 0xFFDECB7C), ornament: .init(argb: 0xFF806C1E),
    primary: .init(argb: 0xFF003633), surfaceLow: .init(argb: 0xFFF4F3F2), onSurface: .init(argb: 0xFF1A1C1B),
    onSurfaceVariant: .init(argb: 0xFF464746), outlineVariant: .init(argb: 0xFFE1E5E4), error: .init(argb: 0xFFBA1A1A)
  )
  static let fallbackDark = PrayerMenuTokens(
    chrome: .init(argb: 0xFF0B2D2B), chromeEnd: .init(argb: 0xFF114642), onChrome: .init(argb: 0xFFF7F3EA),
    lit: .init(argb: 0xFF1A6B65), gilt: .init(argb: 0xFFDECB7C), ornament: .init(argb: 0xFFDECB7C),
    primary: .init(argb: 0xFF9AD1CB), surfaceLow: .init(argb: 0xFF1A1C1B), onSurface: .init(argb: 0xFFE3E2E1),
    onSurfaceVariant: .init(argb: 0xFFC7C6C5), outlineVariant: .init(argb: 0xFF283230), error: .init(argb: 0xFFFFB4AB)
  )
}

private final class PrayerMenuPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }

  /// Closes it like Escape (VoiceOver's own Escape gesture included).
  var onCancel: (() -> Void)?
  override func cancelOperation(_ sender: Any?) { onCancel?() }

  // A borderless panel has no title bar for VoiceOver to name or class it
  // by: it says what it is itself.
  override func isAccessibilityElement() -> Bool { true }
  override func accessibilityRole() -> NSAccessibility.Role? { .window }
  override func accessibilitySubrole() -> NSAccessibility.Subrole? { .dialog }
  override func accessibilityPerformCancel() -> Bool {
    onCancel?()
    return onCancel != nil
  }
}

private struct PrayerMenuBackground: NSViewRepresentable {
  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = .popover
    view.blendingMode = .behindWindow
    view.state = .active
    view.wantsLayer = true
    view.layer?.cornerRadius = PrayerMenuBarController.cornerRadius
    view.layer?.masksToBounds = true
    return view
  }

  func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

final class PrayerMenuBarController: NSObject, ObservableObject {
  static let appGroupId = "group.hudaHomeApp"
  private static let preferencesKey = "prayer_menu_bar_preferences_v1"
  private static let presentationKey = "prayer_menu_bar_presentation_v1"
  static let panelWidth: CGFloat = 320
  static let cornerRadius: CGFloat = 14

  static func usesRightToLeftLayout(for localeCode: String) -> Bool {
    let language = Locale(identifier: localeCode).languageCode ?? localeCode
    return ["ar", "ur"].contains(language)
  }

  /// The logo always sits on the right of the text, in every language
  /// (owner, 2026-12-08). The button is held left-to-right so the text's
  /// direction never mirrors it.
  static func imagePosition(for localeCode: String, showsText: Bool) -> NSControl.ImagePosition {
    showsText ? .imageRight : .imageOnly
  }

  static func parsedPrimaryColor(_ raw: Any?) -> UInt32? {
    guard let number = raw as? NSNumber else { return nil }
    let value = number.int64Value
    guard value >= 0, value <= Int64(UInt32.max), (value & 0xFF000000) == 0xFF000000 else {
      return nil
    }
    return UInt32(value)
  }

  @Published private(set) var snapshot: PrayerMenuSnapshot?
  @Published private(set) var now = Date()
  @Published private(set) var strings: [String: String] = [:]
  @Published private(set) var localeCode = "en"
  @Published private(set) var primaryColorARGB: UInt32 = 0xFF134E4A
  @Published private(set) var prayerAudioSession: String?
  @Published private(set) var prayerFocusSession: String?
  @Published private(set) var prayerFocusCanDismiss = true
  @Published private(set) var prayerServiceError: String?
  @Published private(set) var lightTokens = PrayerMenuTokens.fallbackLight
  @Published private(set) var darkTokens = PrayerMenuTokens.fallbackDark
  @Published private(set) var engravings: [String: NSImage] = [:]
  /// Bumped each time the popover opens, so it can set its page again.
  @Published private(set) var openCount = 0
  /// A video being made (or just made): a row at the popover's top
  /// (HudaVideoMacSurfaces.swift).
  @Published private(set) var video: PrayerMenuVideoRow?
  /// Engravings lived in shared defaults (loaded by every widget process);
  /// they are files now. The old key is cleared on start.
  private static let legacyEngravingsKey = "prayer_menu_bar_engravings_v1"
  private static let engravingsFolder = "PrayerMenuEngravings"

  private let defaults = UserDefaults(suiteName: appGroupId) ?? .standard
  private var statusItem: NSStatusItem?
  private var panel: PrayerMenuPanel?
  private var host: NSHostingController<AnyView>?
  private var globalClickMonitor: Any?
  private var localEventMonitor: Any?
  /// Observers that close the popover like a menu while it's open.
  private var openObservers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
  /// When the popover last closed: a click on the status item that closed
  /// it (by taking focus) mustn't open it again straight away.
  private var closedAt = Date.distantPast
  private var timer: Timer?
  private var observers: [NSObjectProtocol] = []
  private var channel: FlutterMethodChannel?
  private var flutterReady = false
  private var pendingSettingsAction = false
  private var started = false
  private(set) var enabled = true
  private var style: PrayerMenuStyle = .iconNameCountdown

  func start(channel: FlutterMethodChannel) {
    self.channel = channel
    if started { return }; started = true
    let stored = defaults.dictionary(forKey: Self.preferencesKey) ?? [:]
    enabled = stored["enabled"] as? Bool ?? true
    style = PrayerMenuStyle.fromStorage(stored["style"] as? String)
    let presentation = defaults.dictionary(forKey: Self.presentationKey) ?? [:]
    localeCode = presentation["locale"] as? String ?? "en"
    strings = presentation["strings"] as? [String: String] ?? [:]
    primaryColorARGB = Self.parsedPrimaryColor(presentation["primaryColor"]) ?? primaryColorARGB
    applyPalette(presentation["palette"])
    loadEngravings()
    PrayerMenuFont.register()
    let menuPanel = PrayerMenuPanel(
      contentRect: NSRect(x: 0, y: 0, width: Self.panelWidth, height: 180),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: false
    )
    menuPanel.isFloatingPanel = true
    menuPanel.hidesOnDeactivate = false
    // Above the menu bar and full-screen apps, like a menu; below system alerts.
    menuPanel.level = .popUpMenu
    menuPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    if #available(macOS 13.0, *) {
      menuPanel.collectionBehavior.insert(.canJoinAllApplications)
    }
    menuPanel.isOpaque = false
    menuPanel.backgroundColor = .clear
    menuPanel.hasShadow = true
    menuPanel.isReleasedWhenClosed = false
    let host = NSHostingController(
      rootView: AnyView(PrayerMenuPopover(controller: self).background(PrayerMenuBackground()))
    )
    menuPanel.onCancel = { [weak self] in self?.closePanel() }
    // Height is fitted manually so the panel stays anchored under the status item.
    if #available(macOS 13.0, *) { host.sizingOptions = [] }
    menuPanel.contentViewController = host
    self.host = host
    panel = menuPanel
    reloadSnapshot()
    updateStatusItem()
    updateTimer()
    let center = NotificationCenter.default
    for name in [NSNotification.Name.NSSystemClockDidChange,
                 NSNotification.Name.NSSystemTimeZoneDidChange,
                 NSNotification.Name.NSCalendarDayChanged] {
      observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        self?.reloadSnapshot()
      })
    }
    observers.append(NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.reloadSnapshot() })
  }

  deinit {
    timer?.invalidate()
    if let globalClickMonitor { NSEvent.removeMonitor(globalClickMonitor) }
    if let localEventMonitor { NSEvent.removeMonitor(localEventMonitor) }
    for (center, token) in openObservers { center.removeObserver(token) }
    for observer in observers {
      NotificationCenter.default.removeObserver(observer)
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
  }

  func preferences() -> [String: Any] {
    ["enabled": enabled, "style": style.rawValue, "confirmQuit": Self.confirmsQuit]
  }

  /// "Ask before quitting" (on unless the user turned it off, in the app or
  /// with the dialog's "Don't ask again").
  static var confirmsQuit: Bool {
    !UserDefaults.standard.bool(forKey: AppDelegate.quitConfirmationSuppressedKey)
  }

  func setPreferences(_ arguments: [String: Any]) -> Bool {
    guard let newEnabled = arguments["enabled"] as? Bool,
      let rawStyle = arguments["style"] as? String,
      let newStyle = PrayerMenuStyle(rawValue: rawStyle) else { return false }
    enabled = newEnabled
    style = newStyle
    if let confirmQuit = arguments["confirmQuit"] as? Bool {
      UserDefaults.standard.set(!confirmQuit, forKey: AppDelegate.quitConfirmationSuppressedKey)
    }
    defaults.set(["enabled": enabled, "style": style.rawValue], forKey: Self.preferencesKey)
    updateTimer()
    updateStatusItem()
    return true
  }

  func setPresentation(_ arguments: [String: Any]) -> Bool {
    guard let locale = arguments["locale"] as? String,
      let nextStrings = arguments["strings"] as? [String: String],
      let nextPrimaryColor = Self.parsedPrimaryColor(arguments["primaryColor"]),
      !locale.isEmpty else { return false }
    localeCode = locale
    strings = nextStrings
    primaryColorARGB = nextPrimaryColor
    var stored: [String: Any] = ["locale": locale, "strings": nextStrings, "primaryColor": Int(nextPrimaryColor)]
    if let palette = arguments["palette"] as? [String: Any], applyPalette(palette) {
      stored["palette"] = palette
    }
    defaults.set(stored, forKey: Self.presentationKey)
    updateStatusItem()
    fitPanelToContent()
    return true
  }

  @discardableResult private func applyPalette(_ raw: Any?) -> Bool {
    guard let map = raw as? [String: Any], let light = PrayerMenuTokens.parse(map["light"]),
      let dark = PrayerMenuTokens.parse(map["dark"]) else { return false }
    lightTokens = light
    darkTokens = dark
    return true
  }

  /// The weekday engravings, rendered by Flutter as white masks.
  func setEngravings(_ arguments: [String: Any]) -> Bool {
    guard let version = (arguments["version"] as? NSNumber)?.intValue,
      let images = arguments["images"] as? [String: Any] else { return false }
    let data = images.compactMapValues { ($0 as? FlutterStandardTypedData)?.data }
    guard !data.isEmpty, version > 0 else { return false }
    engravings = Self.images(from: data)
    // Kept on disk so the menu has them before Flutter starts.
    guard let folder = Self.engravingsDirectory() else { return true }
    let fresh = folder.appendingPathComponent("v\(version)", isDirectory: true)
    do {
      let manager = FileManager.default
      try? manager.removeItem(at: folder)
      try manager.createDirectory(at: fresh, withIntermediateDirectories: true)
      for (key, bytes) in data where Self.isSafeEngravingKey(key) {
        try bytes.write(to: fresh.appendingPathComponent("\(key).png"), options: .atomic)
      }
    } catch { HudaDiagnostics.shared.recordHandled("mac_prayer_menu_engravings_failed", error) }
    return true
  }

  private func loadEngravings() {
    defaults.removeObject(forKey: Self.legacyEngravingsKey)
    guard let folder = Self.engravingsDirectory(),
      let version = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first,
      let files = try? FileManager.default.contentsOfDirectory(at: version, includingPropertiesForKeys: nil) else { return }
    var data: [String: Data] = [:]
    for file in files where file.pathExtension == "png" {
      let key = file.deletingPathExtension().lastPathComponent
      if Self.isSafeEngravingKey(key), let bytes = try? Data(contentsOf: file) { data[key] = bytes }
    }
    engravings = Self.images(from: data)
  }

  private static func engravingsDirectory() -> URL? {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
      .appendingPathComponent(engravingsFolder, isDirectory: true)
  }

  /// `pattern@reach`, as Flutter names them; nothing that could be a path.
  private static func isSafeEngravingKey(_ key: String) -> Bool {
    !key.isEmpty && key.count <= 40 && key.allSatisfy { $0.isLetter || $0.isNumber || $0 == "@" }
  }

  /// Masks are keyed `pattern@reach`; each is `2 × reach + 4` points square.
  private static func images(from data: [String: Data]) -> [String: NSImage] {
    var images: [String: NSImage] = [:]
    for (key, bytes) in data {
      guard let image = NSImage(data: bytes) else { continue }
      let reach = key.split(separator: "@").last.flatMap { Double($0) } ?? 58
      image.size = NSSize(width: reach * 2 + 4, height: reach * 2 + 4)
      image.isTemplate = true
      images[key] = image
    }
    return images
  }

  /// The day's engraving mask at [reach] points, once Flutter has sent it.
  func engraving(_ pattern: String, reach: Int) -> NSImage? { engravings["\(pattern)@\(reach)"] }

  /// Asks Flutter what quitting would stop beyond prayers: the audio that's
  /// playing (`quran`, `radio`, `audiobook`, `other`) and downloads. Answers
  /// "nothing" if Flutter isn't running or doesn't reply within a second.
  func requestQuitState(_ completion: @escaping (_ audio: String?, _ downloads: Bool) -> Void) {
    guard flutterReady, let channel else { completion(nil, false); return }
    var answered = false
    let finish = { (audio: String?, downloads: Bool) in
      guard !answered else { return }
      answered = true
      completion(audio, downloads)
    }
    channel.invokeMethod("quitState", arguments: nil) { value in
      let state = value as? [String: Any]
      DispatchQueue.main.async { finish(state?["audio"] as? String, state?["downloads"] as? Bool ?? false) }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { finish(nil, false) }
  }

  func markFlutterReady() {
    flutterReady = true
    if pendingSettingsAction {
      pendingSettingsAction = false
      channel?.invokeMethod("openPrayerSettings", arguments: nil)
    }
  }

  func reloadSnapshot() {
    if let theme = (NSApp.delegate as? AppDelegate)?.prayerService.configuration.themeMode {
      panel?.appearance = theme == "system" ? nil : NSAppearance(named: theme == "dark" ? .darkAqua : .aqua)
    }
    let raw = defaults.string(forKey: "prayer_widget_display_v1")
    snapshot = (NSApp.delegate as? AppDelegate)?.prayerService.menuSnapshot() ?? raw.flatMap(PrayerMenuSnapshot.parse)
    tick()
    fitPanelToContent()
    // SwiftUI applies published changes on the next pass; refit once it has.
    DispatchQueue.main.async { [weak self] in self?.fitPanelToContent() }
  }

  /// Measures the popover; skipped while it's hidden (status updates run
  /// often), and done when it opens.
  fileprivate func fitPanelToContent(opening: Bool = false) {
    guard let panel, let host, opening || panel.isVisible else { return }
    let fitted = host.sizeThatFits(
      in: NSSize(width: Self.panelWidth, height: CGFloat.greatestFiniteMagnitude)
    )
    let size = NSSize(width: Self.panelWidth, height: ceil(fitted.height))
    guard size.height.isFinite, size.height > 0 else { return }
    if panel.frame.size != size {
      panel.setContentSize(size)
      panel.invalidateShadow()
    }
    if panel.isVisible, let button = statusItem?.button {
      positionPanel(below: button)
    }
  }

  private func tick() {
    let lineBefore = snapshot?.lineKey(at: now)
    now = Date()
    if !enabled && panel?.isVisible != true { return }
    updateStatusItem()
    updateTimer()
    // The line under the headline can change length; keep the panel fitted.
    if panel?.isVisible == true, snapshot?.lineKey(at: now) != lineBefore {
      DispatchQueue.main.async { [weak self] in self?.fitPanelToContent() }
    }
  }

  private func updateTimer() {
    timer?.invalidate(); timer = nil
    guard enabled else { return }
    let minute = floor(now.timeIntervalSince1970 / 60) * 60 + 60
    var boundary = min(snapshot?.moment(at: now)?.stateEnd.timeIntervalSince1970 ?? minute,
                       snapshot?.nextPrayer(after: now)?.time.timeIntervalSince1970 ?? minute)
    // In the last ten minutes the open popover counts seconds.
    if panel?.isVisible == true, let moment = snapshot?.moment(at: now), !moment.isElapsed,
      moment.time.timeIntervalSince(now) <= 10 * 60 {
      boundary = min(boundary, floor(now.timeIntervalSince1970) + 1)
    }
    timer = Timer(timeInterval: max(0.05, min(minute, boundary) - now.timeIntervalSince1970), repeats: false) {
      [weak self] _ in self?.tick()
    }
    if let timer { RunLoop.main.add(timer, forMode: .common) }
  }

  func refreshServiceState() {
    guard let service = (NSApp.delegate as? AppDelegate)?.prayerService else { return }
    prayerAudioSession = service.audio.session
    prayerFocusSession = service.panels.session
    prayerFocusCanDismiss = service.panels.canDismiss
    prayerServiceError = service.status()["error"] as? String
    reloadSnapshot()
  }
  func stopAdhan() { (NSApp.delegate as? AppDelegate)?.prayerService.audio.stop() }

  func setVideo(_ row: PrayerMenuVideoRow?) {
    guard row != video else { return }
    video = row
  }

  /// The video row's links. Cancel stays in the popover; Share… and the row
  /// itself bring Huda's window forward (as Settings does) on the result.
  func videoAction(_ action: String) {
    guard let job = video?.job else { return }
    if action != "cancel" {
      closePanel()
      (NSApp.delegate as? AppDelegate)?.revealMainWindow()
    }
    HudaVideoMacSurfaces.shared.perform(job: job, action: action)
  }
  func dismissFocus() { (NSApp.delegate as? AppDelegate)?.prayerService.panels.dismiss() }

  private func updateStatusItem() {
    guard enabled else {
      if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
      statusItem = nil
      closePanel()
      return
    }
    if statusItem == nil {
      statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
      // Remembers where the user placed it in the menu bar.
      statusItem?.autosaveName = "HudaPrayerTimes"
      statusItem?.button?.target = self
      statusItem?.button?.action = #selector(togglePanel(_:))
      // Opens on press, as system menu extras do.
      statusItem?.button?.sendAction(on: [.leftMouseDown])
    }
    guard let button = statusItem?.button else { return }
    let next = snapshot?.moment(at: now)
    if button.image == nil {
      let image = NSImage(named: NSImage.Name("HudaMenuIcon"))?.copy() as? NSImage
      image?.isTemplate = true
      image?.size = NSSize(width: 20, height: 11)
      button.image = image
    }
    button.userInterfaceLayoutDirection = .leftToRight
    button.imagePosition = Self.imagePosition(
      for: localeCode, showsText: next != nil && style != .iconOnly
    )
    guard let next else {
      button.title = ""
      button.toolTip = localized("prayerTimes", fallback: "Prayer Times")
      button.setAccessibilityLabel(button.toolTip)
      return
    }
    let name = prayerName(next.name, at: next.time)
    switch style {
    case .iconOnly:
      button.title = ""
    case .iconNameCountdown:
      let pattern = next.isElapsed
        ? (strings["nameElapsed"] ?? "{prayer} {time}")
        : (strings["nameCountdown"] ?? "{prayer} in {time}")
      let counter = next.isElapsed
        ? elapsedText(now.timeIntervalSince(next.time))
        : countdownText(next.time.timeIntervalSince(now))
      button.title = pattern.replacingOccurrences(of: "{prayer}", with: name)
        .replacingOccurrences(of: "{time}", with: "\u{2068}\(counter)\u{2069}") + "  "
    case .iconNameClock:
      button.title = "\(name) \(clockText(next.time))  "
    }
    button.toolTip = "\(name) \(clockText(next.time))"
    // Icon-only mode has no title for VoiceOver to read.
    button.setAccessibilityLabel("\(localized("prayerTimes", fallback: "Prayer Times")), \(button.toolTip ?? "")")
  }

  func localized(_ key: String, fallback: String) -> String { strings[key] ?? fallback }

  /// The app's Numerals and Time format settings and its AM/PM words, from
  /// the prayer service's presentation; the language is this menu's.
  var format: MacPrayerFormat {
    let configuration = (NSApp.delegate as? AppDelegate)?.prayerService.configuration
    return MacPrayerFormat(locale: localeCode, numerals: configuration?.numerals,
                           use24HourClock: configuration?.use24HourClock ?? false,
                           strings: configuration?.strings ?? [:])
  }
  private var zone: TimeZone { snapshot?.timeZone ?? .current }

  /// A time split into its digits and its AM/PM mark, so rows can set the
  /// mark small. The mark is nil on a 24-hour clock.
  func clockParts(_ date: Date) -> (time: String, period: String?) { format.clockParts(date, zone: zone) }

  /// "Tuesday 8 December", in the app's language.
  func dayText(_ date: Date) -> String { format.date(date, zone: zone, template: "EEEEdMMMM") }

  /// A number in the app's numerals, at least [digits] long, set on its own.
  func numeral(_ value: Int, digits: Int = 1) -> String {
    format.number(value, minimumDigits: digits, marked: false)
  }

  func clockText(_ date: Date) -> String { format.clock(date, zone: zone) }

  /// The prayer's name on [date]'s day: Jumu'ah for a Friday Dhuhr.
  func prayerName(_ prayer: String, at date: Date? = nil) -> String {
    let key = MacPrayerFormat.prayerKey(prayer, at: date ?? now, zone: zone)
    return strings[key] ?? strings[prayer] ?? prayer.capitalized
  }

  func elapsedText(_ interval: TimeInterval) -> String {
    "+" + countdownText(floor(max(0, interval) / 60) * 60)
  }

  func countdownText(_ interval: TimeInterval) -> String {
    let minutes = max(0, Int(ceil(interval / 60)))
    let hours = minutes / 60
    let hourText = format.number(hours)
    let minuteText = format.number(minutes % 60)
    let hourUnit = localized("hourUnit", fallback: "h")
    let minuteUnit = localized("minuteUnit", fallback: "m")
    return hours > 0
      ? "\(hourText)\(hourUnit) \(minuteText)\(minuteUnit)"
      : "\(minuteText)\(minuteUnit)"
  }

  var isRightToLeft: Bool { Self.usesRightToLeftLayout(for: localeCode) }



  @objc private func togglePanel(_ sender: Any?) {
    guard let button = statusItem?.button, let panel else { return }
    if panel.isVisible {
      closePanel()
      return
    }
    // This press already closed it (the panel lost focus to the click).
    if Date().timeIntervalSince(closedAt) < 0.3 { return }
    // The panel is nonactivating and joins every Space and full-screen app,
    // so it opens over whatever the user is in. Huda is never activated and
    // its activation policy never changes here: switching it would hand focus
    // to another app and move the user to that app's Space.
    reloadSnapshot()
    fitPanelToContent(opening: true)
    positionPanel(below: button)
    openCount += 1
    panel.setAccessibilityTitle(localized("prayerTimes", fallback: "Prayer Times"))
    panel.orderFrontRegardless()
    panel.makeKey()
    button.highlight(true)
    // Huda stays in the background, so VoiceOver isn't told by an app switch
    // that the keyboard is now in here.
    NSAccessibility.post(element: panel, notification: .focusedWindowChanged)
    // The button clears its highlight when the press it's tracking ends;
    // set it again once that tracking is over (the run loop is back in its
    // default mode).
    RunLoop.main.perform(inModes: [.default]) { [weak self, weak button] in
      if self?.panel?.isVisible == true { button?.highlight(true) }
    }
    installDismissMonitors()
    updateTimer()
  }

  private func positionPanel(below button: NSStatusBarButton) {
    guard let panel, let statusWindow = button.window else { return }
    let buttonFrame = statusWindow.convertToScreen(button.convert(button.bounds, to: nil))
    let visibleFrame = (statusWindow.screen ?? NSScreen.main)?.visibleFrame ?? buttonFrame
    let margin: CGFloat = 8
    let x = min(
      max(buttonFrame.maxX - panel.frame.width, visibleFrame.minX + margin),
      visibleFrame.maxX - panel.frame.width - margin
    )
    let y = max(
      min(buttonFrame.minY - panel.frame.height - 4, visibleFrame.maxY - panel.frame.height - margin),
      visibleFrame.minY + margin
    )
    panel.setFrameOrigin(NSPoint(x: x, y: y))
  }

  private func installDismissMonitors() {
    globalClickMonitor = NSEvent.addGlobalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown]
    ) { [weak self] _ in
      let point = NSEvent.mouseLocation
      DispatchQueue.main.async {
        guard let self, !self.isInsideMenuOrStatusItem(at: point) else { return }
        self.closePanel()
      }
    }
    localEventMonitor = NSEvent.addLocalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown, .keyDown]
    ) { [weak self] event in
      guard let self else { return event }
      if event.type == .keyDown {
        if event.keyCode == 53 {
          self.closePanel()
          return nil
        }
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command {
          switch event.charactersIgnoringModifiers {
          case ",": self.requestSettings(); return nil
          case "q": self.quit(); return nil
          default: break
          }
        }
      } else if !self.isInsideMenuOrStatusItem(at: NSEvent.mouseLocation) {
        self.closePanel()
      }
      return event
    }
    // Close like a menu when the user moves on: another app, another Space,
    // or focus leaving the panel (e.g. ⌘-Tab, a keyboard Space switch).
    let workspace = NSWorkspace.shared.notificationCenter
    for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
      openObservers.append((workspace, workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        self?.closePanel()
      }))
    }
    let local = NotificationCenter.default
    openObservers.append((local, local.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) {
      [weak self] _ in self?.closePanel()
    }))
  }

  private func isInsideMenuOrStatusItem(at point: NSPoint) -> Bool {
    if panel?.frame.contains(point) == true { return true }
    guard let button = statusItem?.button, let window = button.window else { return false }
    let buttonFrame = window.convertToScreen(button.convert(button.bounds, to: nil))
    return buttonFrame.insetBy(dx: -3, dy: -3).contains(point)
  }

  private func closePanel() {
    guard let panel else { return }
    if panel.isVisible { closedAt = Date() }
    panel.orderOut(nil)
    statusItem?.button?.highlight(false)
    for (center, token) in openObservers { center.removeObserver(token) }
    openObservers.removeAll()
    if let globalClickMonitor {
      NSEvent.removeMonitor(globalClickMonitor)
      self.globalClickMonitor = nil
    }
    if let localEventMonitor {
      NSEvent.removeMonitor(localEventMonitor)
      self.localEventMonitor = nil
    }
  }

  func requestSettings() {
    closePanel()
    (NSApp.delegate as? AppDelegate)?.revealMainWindow()
    if flutterReady { channel?.invokeMethod("openPrayerSettings", arguments: nil) }
    else { pendingSettingsAction = true }
  }

  func quit() { NSApp.terminate(nil) }
}

/// Amiri, the app's face, registered from the Flutter bundle.
enum PrayerMenuFont {
  private static var registered = false

  static func register() {
    guard !registered, let frameworks = Bundle.main.privateFrameworksURL else { return }
    registered = true
    for face in ["Regular", "Bold", "Italic"] {
      let url = frameworks.appendingPathComponent(
        "App.framework/Resources/flutter_assets/assets/fonts/Amiri-\(face).ttf"
      )
      if FileManager.default.fileExists(atPath: url.path) {
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
      }
    }
  }

  static func amiri(_ size: CGFloat, bold: Bool = false, italic: Bool = false) -> Font {
    .custom(bold ? "Amiri-Bold" : italic ? "Amiri-Italic" : "Amiri-Regular", size: size)
  }
}

extension View {
  /// Amiri's line box is 1.76 em (room for Arabic marks); this sets one line
  /// at [lineHeight] em, as the design does.
  func amiriLine(_ size: CGFloat, _ lineHeight: CGFloat) -> some View {
    padding(.vertical, -(1.758 - lineHeight) * size / 2)
  }

  /// The opening: each part of the page rises into place in turn.
  func rise(_ on: Bool, _ delay: Double) -> some View {
    opacity(on ? 1 : 0)
      .offset(y: on ? 0 : 5)
      .animation(on ? .easeOut(duration: 0.45).delay(delay) : nil, value: on)
  }
}

/// The almanac (owner-approved 2026-12-08): the countdown is the headline,
/// the day is set like a book's contents page, and one line from the Qur'an
/// or Sunnah fits the moment. Drawn in the user's palette ("Tinted").
private struct PrayerMenuPopover: View {
  static let engravingSize: CGFloat = 120

  @ObservedObject var controller: PrayerMenuBarController
  @Environment(\.colorScheme) private var colorScheme
  @State private var opened = true
  @State private var zeroed = false
  @State private var peek: String?
  @State private var shine: CGFloat = 1

  private var rtl: Bool { controller.isRightToLeft }
  private var dark: Bool { colorScheme == .dark }
  private var tokens: PrayerMenuTokens { dark ? controller.darkTokens : controller.lightTokens }
  /// How much of the palette's chrome the surface and its glow take.
  private var tint: (surface: Double, glow: Double) {
    !dark ? (0.11, 0.40) : tokens.pureBlack ? (0.20, 0.50) : (0.30, 0.60)
  }
  private var surface: Color { tokens.surfaceLow.mixed(with: tokens.chromeEnd, tint.surface).color }
  private var outline: Color { tokens.outlineVariant.mixed(with: tokens.chromeEnd, 0.20).color }
  private var strongTone: PrayerMenuTokens.RGBA { dark ? tokens.primary : tokens.lit }
  private var strong: Color { strongTone.color }
  private var ink: Color { tokens.onSurface.color }
  private var soft: Color { tokens.onSurfaceVariant.color }
  private var ornament: Color { tokens.ornament.color }
  private var shineTone: PrayerMenuTokens.RGBA { dark ? tokens.gilt : tokens.ornament }

  private func text(_ key: String, _ fallback: String) -> String { controller.localized(key, fallback: fallback) }
  private func prayerName(_ prayer: String, at date: Date? = nil) -> String { controller.prayerName(prayer, at: date) }
  private func amiri(_ size: CGFloat, bold: Bool = false, italic: Bool = false) -> Font {
    PrayerMenuFont.amiri(size, bold: bold, italic: italic && !rtl)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let video = controller.video {
        PrayerMenuVideoLine(
          row: video, strong: strong, soft: soft, ornament: ornament, outline: outline,
          font: { amiri($0, bold: $1) }, action: controller.videoAction)
      }
      statusLines
      if let snapshot = controller.snapshot, let today = snapshot.today(at: controller.now),
        let moment = snapshot.moment(at: controller.now) {
        page(snapshot, today: today, moment: moment)
      } else {
        setup
      }
      actions
    }
    .padding(.horizontal, 16)
    .padding(.top, 16)
    .padding(.bottom, 10)
    .frame(width: PrayerMenuBarController.panelWidth, alignment: .topLeading)
    .fixedSize(horizontal: false, vertical: true)
    .foregroundColor(ink)
    .background(background)
    .background(GeometryReader { geometry in
      Color.clear.onChangeCompat(of: geometry.size.height) { _ in
        // Wait for the new SwiftUI layout, including row removal.
        DispatchQueue.main.async { controller.fitPanelToContent() }
      }
    })
    .clipShape(RoundedRectangle(cornerRadius: PrayerMenuBarController.cornerRadius, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: PrayerMenuBarController.cornerRadius, style: .continuous)
        .strokeBorder(outline, lineWidth: 1)
    )
    .environment(\.locale, Locale(identifier: controller.localeCode))
    .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    .onChangeCompat(of: controller.openCount) { _ in setPage() }
    .onChangeCompat(of: arrivalName) { name in if name != nil { runShine() } }
  }

  // MARK: The opening

  /// Sets the page each time it opens: the headline rolls up from zero, the
  /// rows are set one by one as their leaders run out, and the day's
  /// engraving etches into the corner.
  private func setPage() {
    var reset = Transaction()
    reset.disablesAnimations = true
    withTransaction(reset) {
      opened = false
      zeroed = true
      peek = nil
    }
    DispatchQueue.main.async {
      opened = true
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { zeroed = false }
      if arrivalName != nil { runShine() }
    }
  }

  /// At the prayer time light passes across its name, twice, then rests.
  private func runShine() {
    var reset = Transaction()
    reset.disablesAnimations = true
    withTransaction(reset) { shine = 0 }
    DispatchQueue.main.async {
      withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 2.2).delay(0.15).repeatCount(2, autoreverses: false)) {
        shine = 1
      }
    }
  }

  // MARK: Background

  private var background: some View {
    ZStack {
      surface.opacity(0.97)
      // A lantern glow of the palette behind the headline.
      EllipticalGlow(
        colors: [tokens.chromeEnd.color.opacity(tint.glow), .clear],
        center: UnitPoint(x: rtl ? 0.12 : 0.88, y: -0.06),
        startRadiusFraction: 0,
        endRadiusFraction: 0.85
      )
      engraving
    }
  }

  @ViewBuilder private var engraving: some View {
    if let snapshot = controller.snapshot,
      let image = controller.engraving(snapshot.pattern(at: controller.now), reach: 58) {
      Image(nsImage: image)
        .renderingMode(.template)
        .resizable()
        .foregroundColor(ornament)
        .opacity(dark ? 0.27 : 0.32)
        .frame(width: Self.engravingSize, height: Self.engravingSize)
        .mask(
          Circle()
            .scaleEffect(opened ? 1.45 : 0.01)
            .animation(opened ? .timingCurve(0.3, 0.6, 0.2, 1, duration: 1.6).delay(0.5) : nil, value: opened)
        )
        // Only the top half of this frame shows inside the panel; fade it
        // where it runs under the Settings/Quit row, so the text stays clear.
        .mask(
          LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.18),
                                 .init(color: .black.opacity(0.18), location: 0.36)],
                         startPoint: .top, endPoint: .bottom)
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, -(Self.engravingSize / 2 - 4))
        .padding(.bottom, -(Self.engravingSize / 2 - 4))
        .accessibilityHidden(true)
    }
  }

  // MARK: Status

  @ViewBuilder private var statusLines: some View {
    let playing = controller.prayerAudioSession != nil
    let focus = controller.prayerFocusSession != nil && controller.prayerFocusCanDismiss
    let error = controller.prayerServiceError != nil
    let provisional = controller.snapshot?.provisional == true
    if playing || focus || error || provisional {
      VStack(alignment: .leading, spacing: 8) {
        if playing || focus {
          let current = controller.snapshot?.moment(at: controller.now)?.name
          statusLine(
            dot: ornament, pulsing: true,
            text: current.map { name in
              playing
                ? text("adhanPlaying", "Adhan for {prayer}").replacingOccurrences(of: "{prayer}", with: prayerName(name))
                : "\(text("now", "Now")) · \(prayerName(name))"
            } ?? text("prayerTimes", "Prayer Times")
          ) {
            if playing { link(text("stop", "Stop"), action: controller.stopAdhan) }
            if focus { link(text("dismissFocus", "Dismiss"), action: controller.dismissFocus) }
          }
        }
        if error {
          statusLine(dot: tokens.error.color, pulsing: false,
                     text: text("attention", "Prayer reminders need attention")) {
            link(text("openSettings", "Open Settings"), action: controller.requestSettings)
          }
        } else if provisional {
          statusLine(dot: ornament, pulsing: false,
                     text: text("verifyLocation", "Verify location in Huda")) {
            link(text("openSettings", "Open Settings"), action: controller.requestSettings)
          }
        }
      }
      .padding(.bottom, 10)
      .overlayCompat(alignment: .bottom) { Rectangle().fill(outline).frame(height: 1) }
      .padding(.top, -2)
      .padding(.bottom, 12)
    }
  }

  private func statusLine<Links: View>(
    dot color: Color, pulsing: Bool, text: String, @ViewBuilder links: () -> Links
  ) -> some View {
    HStack(spacing: 8) {
      ZStack {
        if pulsing {
          // A slow breath, as long as the adhan plays.
          PulseLoop(animation: .easeInOut(duration: 0.8)) { out in
            Circle().fill(color.opacity(out ? 0 : 0.22)).frame(width: out ? 19 : 13, height: out ? 19 : 13)
          }
        } else {
          Circle().fill(color.opacity(0.22)).frame(width: 13, height: 13)
        }
        Circle().fill(color).frame(width: 7, height: 7)
      }
      .frame(width: 13, height: 13)
      Text(text).font(amiri(14)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 6)
      HStack(spacing: 10) { links() }
    }
  }

  private func link(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Text(title).font(amiri(14, bold: true)).underline().foregroundColor(strong)
    }
    .buttonStyle(.plain)
  }

  // MARK: The page

  private var arrivalName: String? {
    guard let moment = controller.snapshot?.moment(at: controller.now), moment.isElapsed,
      controller.now.timeIntervalSince(moment.time) < 120 else { return nil }
    return moment.name
  }

  private func page(
    _ snapshot: PrayerMenuSnapshot, today: [String: Date],
    moment: (name: String, time: Date, isElapsed: Bool, stateEnd: Date)
  ) -> some View {
    let now = controller.now
    let peekTime = peek.flatMap { today[$0] }
    let label = peek.map { prayerName($0, at: peekTime) } ?? (moment.isElapsed ? text("now", "Now") : text("nextPrayer", "Next prayer"))
    let previous = snapshot.previousPrayer(before: now)?.time
    let progress: Double = moment.isElapsed ? 1 : previous.map { previous in
      let span = moment.time.timeIntervalSince(previous)
      return span > 0 ? min(max(now.timeIntervalSince(previous) / span, 0), 1) : 1
    } ?? 0
    let approaching = !moment.isElapsed && moment.time.timeIntervalSince(now) <= 10 * 60
    let method = snapshot.methodNamesPlace(localeCode: controller.localeCode) ? "" : snapshot.method
    let place = [snapshot.location, method].filter { !$0.isEmpty }.joined(separator: " · ")
    return VStack(alignment: .leading, spacing: 0) {
      Text(rtl ? "\(label) · \(controller.dayText(now))"
           : "\(label) · \(controller.dayText(now))".uppercased(with: Locale(identifier: controller.localeCode)))
        .font(amiri(rtl ? 13 : 10.5, bold: true))
        .tracking(rtl ? 0 : 1.9)
        .foregroundColor(ornament)
        .lineLimit(1)
        .amiriLine(rtl ? 13 : 10.5, 1.3)
        .rise(opened, 0.08)
      headline(moment: moment, peekTime: peekTime, now: now)
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
      subline(moment: moment, peekTime: peekTime, now: now)
        .font(amiri(16))
        .foregroundColor(soft)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 6)
        .rise(opened, 0.32)
      quote(snapshot.lineKey(at: now))
        .rise(opened, 0.5)
      VStack(spacing: 0) {
        ForEach(Array(PrayerMenuSnapshot.displayPrayers.enumerated()), id: \.element) { index, prayer in
          row(prayer, index: index, time: today[prayer], moment: moment, progress: progress,
              approaching: approaching, now: now)
        }
      }
      .padding(.top, 10)
      if !place.isEmpty {
        Text(place)
          .font(amiri(12.5))
          .foregroundColor(soft)
          .lineLimit(1)
          .truncationMode(.tail)
          .amiriLine(12.5, 1.4)
          .padding(.top, 8)
          .rise(opened, 0.9)
      }
    }
  }

  /// The headline: what's left until the next prayer (minutes and seconds in
  /// the last ten), the prayer's name as it comes in, or, while a row is
  /// hovered, the time until or since that prayer.
  @ViewBuilder private func headline(
    moment: (name: String, time: Date, isElapsed: Bool, stateEnd: Date), peekTime: Date?, now: Date
  ) -> some View {
    let size: CGFloat = 56
    if peekTime == nil, let name = arrivalName {
      let font = amiri(58)
      Text(prayerName(name))
        .font(font)
        .foregroundColor(strong)
        .overlayCompat {
          GeometryReader { proxy in
            let band = proxy.size.width * 0.7
            let travel = rtl ? 1 - shine : shine
            LinearGradient(
              colors: [.clear, shineTone.color, shineTone.mixed(with: .init(argb: 0xFFFFFFFF), 0.45).color,
                       shineTone.color, .clear],
              startPoint: .leading, endPoint: .trailing
            )
            .frame(width: band)
            .offset(x: -band + (proxy.size.width + band) * travel)
          }
          .mask(Text(prayerName(name)).font(font))
          .allowsHitTesting(false)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .amiriLine(58, 1.1)
    } else {
      let pieces = headPieces(moment: moment, peekTime: peekTime, now: now)
      let unitColor = strongTone.mixed(with: tokens.onSurfaceVariant, 0.4).color
      pieces.reduce(Text("")) { result, piece in
        if piece.unit {
          return result + Text("\u{2009}\(piece.text)\u{2002}")
            .font(amiri(piece.small ? 18 : 22).monospacedDigit()).foregroundColor(unitColor)
        }
        let digits = zeroed ? String(repeating: controller.numeral(0), count: piece.text.count) : piece.text
        return result + Text(digits).font(amiri(size).monospacedDigit()).foregroundColor(strong)
      }
      .lineLimit(1)
      .numericTransition(countsDown: peekTime == nil)
      .animation(.spring(response: 0.7, dampingFraction: 0.72), value: pieces.map(\.text).joined() + "\(zeroed)")
      .amiriLine(size, 1.05)
    }
  }

  private struct HeadPiece { let text: String; let unit: Bool; var small = false }

  private func headPieces(
    moment: (name: String, time: Date, isElapsed: Bool, stateEnd: Date), peekTime: Date?, now: Date
  ) -> [HeadPiece] {
    func hoursMinutes(_ interval: TimeInterval) -> [HeadPiece] {
      let minutes = max(0, Int(ceil(interval / 60 - 1e-6)))
      let hours = minutes / 60
      let rest = [HeadPiece(text: controller.numeral(minutes % 60), unit: false),
                  HeadPiece(text: text("minuteUnit", "m"), unit: true)]
      return hours > 0
        ? [HeadPiece(text: controller.numeral(hours), unit: false),
           HeadPiece(text: text("hourUnit", "h"), unit: true)] + rest
        : rest
    }
    if let peekTime { return hoursMinutes(abs(peekTime.timeIntervalSince(now))) }
    let left = (moment.isElapsed ? moment.stateEnd : moment.time).timeIntervalSince(now)
    if !moment.isElapsed && left <= 10 * 60 {
      let seconds = max(0, Int(ceil(left)))
      return [HeadPiece(text: controller.numeral(seconds / 60), unit: false),
              HeadPiece(text: text("minuteUnit", "m"), unit: true),
              HeadPiece(text: controller.numeral(seconds % 60, digits: 2), unit: false),
              HeadPiece(text: text("secondUnit", "s"), unit: true, small: true)]
    }
    return hoursMinutes(left)
  }

  private func subline(
    moment: (name: String, time: Date, isElapsed: Bool, stateEnd: Date), peekTime: Date?, now: Date
  ) -> Text {
    if let peek, let peekTime {
      let template = peekTime > now ? text("until", "until {prayer} at {time}") : text("since", "since {prayer} at {time}")
      return rich(template, prayer: prayerName(peek, at: peekTime), time: controller.clockText(peekTime))
    }
    if moment.isElapsed {
      if arrivalName != nil {
        return rich(text("arrived", "It’s time for {prayer} · iqamah in {time}"), prayer: prayerName(moment.name, at: moment.time),
                    time: controller.countdownText(moment.stateEnd.timeIntervalSince(now)))
      }
      let began = floor(max(0, now.timeIntervalSince(moment.time)) / 60) * 60
      return rich(text("untilIqamah", "until iqamah · {prayer} began {time} ago"), prayer: prayerName(moment.name, at: moment.time),
                  time: controller.countdownText(began))
    }
    return rich(text("until", "until {prayer} at {time}"), prayer: prayerName(moment.name, at: moment.time),
                time: controller.clockText(moment.time))
  }

  /// Fills a "{prayer} … {time}" template, the prayer set bold.
  private func rich(_ template: String, prayer: String, time: String) -> Text {
    var result = Text("")
    var rest = Substring(template)
    while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
      result = result + Text(String(rest[..<open]))
      switch rest[rest.index(after: open)..<close] {
      case "prayer": result = result + Text(prayer).font(amiri(16, bold: true)).foregroundColor(strong)
      case "time": result = result + Text("\u{2068}\(time)\u{2069}")
      default: result = result + Text(String(rest[open...close]))
      }
      rest = rest[rest.index(after: close)...]
    }
    return result + Text(String(rest))
  }

  /// One verse or authentic hadith for the moment, always with its source.
  @ViewBuilder private func quote(_ key: String?) -> some View {
    ZStack(alignment: .topLeading) {
      if let key, let line = controller.strings["line.\(key)"] {
        VStack(alignment: .leading, spacing: 1) {
          Text(line)
            .font(amiri(rtl ? 15.5 : 14.5, italic: true))
            .foregroundColor(ornament)
            .fixedSize(horizontal: false, vertical: true)
          if let source = controller.strings["source.\(key)"] {
            Text(source)
              .font(amiri(rtl ? 12 : 11))
              .tracking(rtl ? 0 : 0.44)
              .foregroundColor(soft)
              .amiriLine(rtl ? 12 : 11, 1.5)
          }
        }
        .padding(.top, 6)
        .id(key)
        .transition(.opacity.combined(with: .offset(y: 4)))
      }
    }
    .animation(.easeOut(duration: 0.35), value: key)
  }

  private func row(
    _ prayer: String, index: Int, time: Date?,
    moment: (name: String, time: Date, isElapsed: Bool, stateEnd: Date),
    progress: Double, approaching: Bool, now: Date
  ) -> some View {
    let isNext = prayer == moment.name && time == moment.time
    let isPast = !isNext && (time.map { $0 < now } ?? false)
    let sunrise = prayer == "sunrise"
    let parts = time.map(controller.clockParts) ?? (time: "--:--", period: nil)
    let size: CGFloat = sunrise ? 14 : 15.5
    let color = peek == prayer ? strong : isNext ? strong : sunrise || isPast ? soft : ink
    return HStack(alignment: .firstTextBaseline, spacing: 6) {
      Text("◆").font(.system(size: 7)).foregroundColor(ornament).opacity(isNext ? 1 : 0).frame(width: 10)
      Text(prayerName(prayer, at: time)).font(amiri(size, bold: isNext, italic: sunrise)).opacity(isPast ? 0.55 : 1)
      PrayerLeader(
        progress: isNext ? progress : nil, revealed: opened, delay: 0.42 + Double(index) * 0.07,
        dots: peek == prayer ? strong : soft.opacity(0.45), gilt: ornament, beating: isNext && approaching, rtl: rtl
      )
      .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[.bottom] + 5 }
      Text(parts.time).font(amiri(size, bold: isNext, italic: sunrise).monospacedDigit())
        .opacity(isPast ? 0.55 : 1)
      if let period = parts.period {
        Text(period).font(amiri(12, italic: sunrise)).foregroundColor(soft).opacity(isPast ? 0.55 : 1)
      }
    }
    .foregroundColor(color)
    .frame(height: 30)
    .contentShape(Rectangle())
    // One stop per prayer, without the diamond and the leader.
    // The time is in the label: AppKit drops the value of a plain element.
    .accessibilityElement(children: .ignore)
    .accessibilityAddTraits(.isStaticText)
    .accessibilityLabel(Text(
      (isNext && !moment.isElapsed
        ? "\(text("nextPrayer", "Next prayer")): \(prayerName(prayer, at: time))"
        : prayerName(prayer, at: time))
        + ", " + [parts.time, parts.period].compactMap { $0 }.joined(separator: " ")))
    .onHover { inside in
      withAnimation(.easeOut(duration: 0.2)) {
        if inside { peek = prayer } else if peek == prayer { peek = nil }
      }
    }
    .rise(opened, 0.38 + Double(index) * 0.07)
  }

  // MARK: Setup and actions

  private var setup: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(rtl ? text("prayerTimes", "Prayer Times")
           : text("prayerTimes", "Prayer Times").uppercased(with: Locale(identifier: controller.localeCode)))
        .font(amiri(rtl ? 13 : 10.5, bold: true))
        .tracking(rtl ? 0 : 1.9)
        .foregroundColor(ornament)
      Text(text("needsSetup", "Open Huda Prayer Times to set your location."))
        .font(amiri(16))
        .foregroundColor(soft)
        .fixedSize(horizontal: false, vertical: true)
      link(text("prayerSettings", "Prayer Settings…"), action: controller.requestSettings)
    }
    .padding(.bottom, 6)
  }

  private var actions: some View {
    HStack {
      Button(action: controller.requestSettings) {
        actionLabel(text("prayerSettings", "Prayer Settings…"), shortcut: "⌘,")
      }
      Spacer(minLength: 8)
      Button(action: controller.quit) {
        actionLabel(text("quitHuda", "Quit Huda"), shortcut: "⌘Q")
      }
    }
    .buttonStyle(PrayerMenuQuietButtonStyle(rest: soft, hover: ink))
    .padding(.top, 8)
    .overlayCompat(alignment: .top) { Rectangle().fill(outline).frame(height: 1) }
    .padding(.top, 10)
  }

  private func actionLabel(_ title: String, shortcut: String) -> some View {
    HStack(spacing: 6) {
      Text(title).font(amiri(13)).amiriLine(13, 1.5)
      Text(shortcut).font(.system(size: 10, weight: .medium)).opacity(0.7)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
  }
}

/// A contents-page leader. The next prayer's leader is its progress: a gilt
/// rule with a diamond travelling toward the time, beating in the last ten
/// minutes. The others are dotted.
struct PrayerLeader: View {
  let progress: Double?
  let revealed: Bool
  let delay: Double
  let dots: Color
  let gilt: Color
  let beating: Bool
  let rtl: Bool

  var body: some View {
    GeometryReader { proxy in
      if let progress {
        let width = proxy.size.width * CGFloat(revealed ? min(max(progress, 0), 1) : 0)
        HStack(spacing: 0) {
          Rectangle().fill(gilt).frame(width: width, height: 1.5)
          diamond.padding(.leading, -3.5)
          Spacer(minLength: 0)
        }
        .frame(height: 2)
        .animation(.timingCurve(0.3, 0.7, 0.2, 1, duration: 0.9).delay(revealed ? delay : 0), value: width)
      } else {
        Path { path in
          path.move(to: CGPoint(x: 0, y: 1))
          path.addLine(to: CGPoint(x: proxy.size.width, y: 1))
        }
        .stroke(dots, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0, 3]))
        .scaleEffect(x: revealed ? 1 : 0.001, anchor: rtl ? .trailing : .leading)
        .animation(revealed ? .timingCurve(0.3, 0.7, 0.2, 1, duration: 0.5).delay(delay) : nil, value: revealed)
      }
    }
    .frame(height: 2)
  }

  @ViewBuilder private var diamond: some View {
    let shape = Rectangle().fill(gilt).frame(width: 5, height: 5).rotationEffect(.degrees(45))
    if beating {
      PulseLoop(animation: .easeInOut(duration: 0.5)) { lit in
        shape.background(
          Circle().fill(gilt.opacity(lit ? 0.25 : 0)).frame(width: lit ? 15 : 7, height: lit ? 15 : 7)
        )
      }
      .frame(width: 7, height: 7)
    } else {
      shape.frame(width: 7, height: 7)
    }
  }
}

/// Text actions at the foot: quiet until hovered.
struct PrayerMenuQuietButtonStyle: ButtonStyle {
  let rest: Color
  let hover: Color

  func makeBody(configuration: Configuration) -> some View {
    Label(configuration: configuration, rest: rest, hover: hover)
  }

  private struct Label: View {
    let configuration: ButtonStyleConfiguration
    let rest: Color
    let hover: Color
    @State private var hovering = false

    var body: some View {
      configuration.label
        .foregroundColor(hovering ? hover : rest)
        .opacity(configuration.isPressed ? 0.7 : 1)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
  }
}

// MARK: macOS 11 compatibility
//
// Huda ships to macOS 11, but the prayer surfaces use newer SwiftUI. These
// keep the macOS 14 look and give older systems a still version of it.

/// `EllipticalGradient` (macOS 12): a radial gradient stretched to the frame.
struct EllipticalGlow: View {
  let colors: [Color]
  let center: UnitPoint
  var startRadiusFraction: CGFloat = 0
  let endRadiusFraction: CGFloat

  var body: some View {
    if #available(macOS 12.0, *) {
      EllipticalGradient(colors: colors, center: center,
                         startRadiusFraction: startRadiusFraction, endRadiusFraction: endRadiusFraction)
    } else {
      GeometryReader { proxy in
        let base = max(1, min(proxy.size.width, proxy.size.height))
        RadialGradient(gradient: Gradient(colors: colors), center: center,
                       startRadius: startRadiusFraction * base, endRadius: endRadiusFraction * base)
          .frame(width: base, height: base)
          .scaleEffect(x: proxy.size.width / base, y: proxy.size.height / base)
          .frame(width: proxy.size.width, height: proxy.size.height)
      }
    }
  }
}

/// `PhaseAnimator([false, true])` (macOS 14); before it, the same two
/// phases as a repeating, reversing animation.
struct PulseLoop<Content: View>: View {
  let animation: Animation
  @ViewBuilder let content: (Bool) -> Content
  @State private var on = false

  var body: some View {
    if #available(macOS 14.0, *) {
      PhaseAnimator([false, true], content: content) { _ in animation }
    } else {
      content(on).onAppear {
        withAnimation(animation.repeatForever(autoreverses: true)) { on = true }
      }
    }
  }
}

/// `ViewThatFits(in: .vertical)` (macOS 13) between [content] and a scrolling
/// copy; before it, always the scrolling copy.
struct FitsOrScrolls<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    if #available(macOS 13.0, *) {
      ViewThatFits(in: .vertical) {
        content
        ScrollView { content }
      }
    } else {
      ScrollView { content }
    }
  }
}

extension View {
  /// `overlay(alignment:content:)` (macOS 12) through the macOS 10.15 form.
  func overlayCompat<V: View>(alignment: Alignment = .center, @ViewBuilder _ content: () -> V) -> some View {
    overlay(content(), alignment: alignment)
  }

  /// Rolling digits (macOS 13); earlier systems swap the text in place.
  @ViewBuilder func numericTransition(countsDown: Bool) -> some View {
    if #available(macOS 13.0, *) {
      contentTransition(.numericText(countsDown: countsDown))
    } else {
      self
    }
  }

  /// The two-value `onChange` (macOS 14), falling back to the macOS 11 form.
  @ViewBuilder func onChangeCompat<V: Equatable>(of value: V, perform action: @escaping (V) -> Void) -> some View {
    if #available(macOS 14.0, *) {
      onChange(of: value) { _, new in action(new) }
    } else {
      onChange(of: value, perform: action)
    }
  }
}

extension NSApplication {
  /// `activate()` (macOS 14) or the older forced activation.
  func activateCompat() {
    if #available(macOS 14.0, *) {
      activate()
    } else {
      activate(ignoringOtherApps: true)
    }
  }
}
