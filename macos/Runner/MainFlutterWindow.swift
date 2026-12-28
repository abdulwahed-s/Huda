import Cocoa
import CoreLocation
import FlutterMacOS
import MapKit
import UserNotifications
import WidgetKit

class MainFlutterWindow: NSWindow {
  var allowPresentation = false
  #if DEBUG
  private(set) var verificationPresentationOrders = 0
  #endif
  private var prayerServiceChannel: FlutterMethodChannel?

  override func order(_ place: NSWindow.OrderingMode, relativeTo otherWindowNumber: Int) {
    if place != .out && !allowPresentation { return }
    #if DEBUG
    if place != .out { verificationPresentationOrders += 1 }
    #endif
    super.order(place, relativeTo: otherWindowNumber)
  }

  override func close() {
    super.close()
    guard let delegate = NSApp.delegate as? AppDelegate else { return }
    if delegate.prayerService.backgroundEnabled {
      // Closed some other way than performClose (e.g. accessibility's close
      // action): leave the Dock the same way, menu bar only.
      NSApp.setActivationPolicy(.accessory)
    } else {
      NSApp.terminate(nil)
    }
  }
  private let prayerLocationResolver = PrayerAppleLocationResolver()
  private var prayerLocationChannel: FlutterMethodChannel?
  private var prayerSystemChannel: FlutterMethodChannel?
  private var widgetChannel: FlutterMethodChannel?
  private var prayerMenuChannel: FlutterMethodChannel?
  private var notificationsChannel: FlutterMethodChannel?
  private var galleryChannel: FlutterMethodChannel?
  private var videoChannel: FlutterMethodChannel?
  private var diagnosticsChannel: FlutterMethodChannel?
  private var prayerSystemObservers: [NSObjectProtocol] = []

  override func awakeFromNib() {
    // The main nib loads before applicationWillFinishLaunching, so crash
    // capture starts here first (start() runs once).
    HudaDiagnostics.shared.start()
    isRestorable = false
    // Load the last valid native configuration before Flutter/plugin readiness.
    (NSApp.delegate as? AppDelegate)?.prayerService.start()
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    diagnosticsChannel = HudaDiagnostics.register(messenger: flutterViewController.engine.binaryMessenger)

    let serviceChannel = FlutterMethodChannel(name: "com.aw.huda/mac_prayer_service",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    serviceChannel.setMethodCallHandler { call, result in
      (NSApp.delegate as? AppDelegate)?.prayerService.handle(call, result: result)
    }
    prayerServiceChannel = serviceChannel
    if let service = (NSApp.delegate as? AppDelegate)?.prayerService {
      service.channel = serviceChannel
      service.router.install()
    }

    let widgets = FlutterMethodChannel(
      name: "com.aw.huda/mac_widgets",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    widgets.setMethodCallHandler { call, result in
      switch call.method {
      case "initialLink":
        result((NSApp.delegate as? AppDelegate)?.takeInitialWidgetURL())
      case "publish":
        guard
          let arguments = call.arguments as? [String: Any],
          let values = arguments["values"] as? [String: Any],
          let kinds = arguments["kinds"] as? [String],
          let defaults = UserDefaults(suiteName: "group.hudaHomeApp")
        else {
          result(FlutterError(code: "invalid_widget_data", message: "Widget App Group or values unavailable.", details: nil))
          return
        }
        for (key, value) in values {
          if value is NSNull {
            defaults.removeObject(forKey: key)
          } else {
            defaults.set(value, forKey: key)
          }
        }
        (NSApp.delegate as? AppDelegate)?.prayerMenuBar.reloadSnapshot()
        if #available(macOS 14.0, *) {
          if !kinds.isEmpty {
            DispatchQueue.main.async {
              for kind in Set(kinds) {
                WidgetCenter.shared.reloadTimelines(ofKind: kind)
              }
            }
          }
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    widgetChannel = widgets
    (NSApp.delegate as? AppDelegate)?.widgetChannel = widgets

    let menuChannel = FlutterMethodChannel(
      name: "com.aw.huda/mac_prayer_menu",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    menuChannel.setMethodCallHandler { call, result in
      guard let menu = (NSApp.delegate as? AppDelegate)?.prayerMenuBar else {
        result(FlutterError(code: "menu_unavailable", message: "Prayer menu is unavailable.", details: nil))
        return
      }
      switch call.method {
      case "getPreferences":
        result(menu.preferences())
      case "setPreferences":
        guard let arguments = call.arguments as? [String: Any], menu.setPreferences(arguments) else {
          result(FlutterError(code: "invalid_preferences", message: "Invalid prayer menu preferences.", details: nil))
          return
        }
        result(nil)
      case "setPresentation":
        guard let arguments = call.arguments as? [String: Any], menu.setPresentation(arguments) else {
          result(FlutterError(code: "invalid_presentation", message: "Invalid prayer menu labels.", details: nil))
          return
        }
        result(nil)
      case "setEngravings":
        guard let arguments = call.arguments as? [String: Any], menu.setEngravings(arguments) else {
          result(FlutterError(code: "invalid_engravings", message: "Invalid prayer menu engravings.", details: nil))
          return
        }
        result(nil)
      case "ready":
        menu.markFlutterReady()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    prayerMenuChannel = menuChannel
    (NSApp.delegate as? AppDelegate)?.prayerMenuBar.start(channel: menuChannel)

    notificationsChannel = ReminderNotificationsChannel.register(
      messenger: flutterViewController.engine.binaryMessenger
    )
    galleryChannel = GalleryImageChannel.register(
      messenger: flutterViewController.engine.binaryMessenger
    )
    videoChannel = HudaVideoChannel.register(
      messenger: flutterViewController.engine.binaryMessenger
    )
    HudaVideoJobs.register(messenger: flutterViewController.engine.binaryMessenger)

    let locationChannel = FlutterMethodChannel(
      name: "com.aw.huda/prayer_location",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    locationChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "resolveTimeZone" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let arguments = call.arguments as? [String: Any],
        let latitude = arguments["latitude"] as? Double,
        let longitude = arguments["longitude"] as? Double,
        latitude.isFinite,
        longitude.isFinite,
        (-90.0...90.0).contains(latitude),
        (-180.0...180.0).contains(longitude)
      else {
        result(
          FlutterError(
            code: "invalid_coordinates",
            message: "Valid latitude and longitude are required.",
            details: nil
          ))
        return
      }
      guard let self else {
        result(
          FlutterError(
            code: "resolver_unavailable",
            message: "The timezone resolver is unavailable.",
            details: nil
          ))
        return
      }
      self.prayerLocationResolver.resolve(
        CLLocation(latitude: latitude, longitude: longitude)
      ) { resolved, error in
        guard let identifier = resolved?.timeZoneId
        else {
          result(
            FlutterError(
              code: "timezone_unavailable",
              message: error?.localizedDescription
                ?? "No IANA timezone was found for these coordinates.",
              details: nil
            ))
          return
        }
        result(identifier)
      }
    }
    prayerLocationChannel = locationChannel

    let systemChannel = FlutterMethodChannel(
      name: "com.aw.huda/prayer_system",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    prayerSystemChannel = systemChannel
    let center = NotificationCenter.default
    prayerSystemObservers.append(
      center.addObserver(
        forName: NSApplication.didBecomeActiveNotification,
        object: nil,
        queue: .main
      ) { [weak systemChannel] _ in
        systemChannel?.invokeMethod("systemChanged", arguments: "activation")
      })
    prayerSystemObservers.append(
      center.addObserver(
        forName: NSNotification.Name.NSSystemTimeZoneDidChange,
        object: nil,
        queue: .main
      ) { [weak systemChannel] _ in
        systemChannel?.invokeMethod("systemChanged", arguments: "timeZone")
      })
    prayerSystemObservers.append(
      center.addObserver(
        forName: NSNotification.Name.NSSystemClockDidChange,
        object: nil,
        queue: .main
      ) { [weak systemChannel] _ in
        systemChannel?.invokeMethod("systemChanged", arguments: "clock")
      })
    prayerSystemObservers.append(
      NSWorkspace.shared.notificationCenter.addObserver(
        forName: NSWorkspace.didWakeNotification,
        object: nil,
        queue: .main
      ) { [weak systemChannel] _ in
        systemChannel?.invokeMethod("systemChanged", arguments: "wake")
      })

    super.awakeFromNib()
  }

  deinit {
    for observer in prayerSystemObservers {
      NotificationCenter.default.removeObserver(observer)
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
  }

  override func performClose(_ sender: Any?) {
    if (NSApp.delegate as? AppDelegate)?.prayerService.backgroundEnabled == true {
      orderOut(sender)
      // Huda stays in the menu bar only. The Dock presence follows the
      // window, never the menu popover, so opening the popover can't move
      // the user to another app or Space.
      NSApp.setActivationPolicy(.accessory)
    } else {
      super.performClose(sender)
    }
  }
}

struct PrayerResolvedAppleLocation {
  let timeZoneId: String
}

enum PrayerAppleLocationResolverError: Error {
  case superseded
}

final class PrayerAppleLocationResolver {
  static func prefersModernAPI(operatingSystemMajorVersion: Int) -> Bool {
    operatingSystemMajorVersion >= 26
  }

  private let legacyGeocoder = CLGeocoder()
  private var modernRequest: AnyObject?
  private var activeToken: UUID?
  private var pendingCompletion: ((PrayerResolvedAppleLocation?, Error?) -> Void)?

  func resolve(
    _ location: CLLocation,
    completion: @escaping (PrayerResolvedAppleLocation?, Error?) -> Void
  ) {
    let supersededCompletion = cancelPending()
    let token = UUID()
    activeToken = token
    pendingCompletion = completion
    supersededCompletion?(nil, PrayerAppleLocationResolverError.superseded)
    guard activeToken == token else { return }
    if #available(macOS 26.0, *) {
      resolveModern(location, token: token)
    } else {
      resolveLegacy(location, token: token)
    }
  }

  private func cancelPending()
    -> ((PrayerResolvedAppleLocation?, Error?) -> Void)?
  {
    let completion = pendingCompletion
    legacyGeocoder.cancelGeocode()
    if #available(macOS 26.0, *) {
      (modernRequest as? MKReverseGeocodingRequest)?.cancel()
    }
    modernRequest = nil
    activeToken = nil
    pendingCompletion = nil
    return completion
  }

  @available(macOS 26.0, *)
  private func resolveModern(_ location: CLLocation, token: UUID) {
    guard let request = MKReverseGeocodingRequest(location: location) else {
      finish(token: token, resolved: nil, error: nil)
      return
    }
    modernRequest = request
    request.getMapItems { [weak self] items, error in
      let identifier = items?.compactMap(\.timeZone?.identifier).first(where: {
        TimeZone(identifier: $0) != nil
      })
      self?.finish(
        token: token,
        resolved: identifier.map(PrayerResolvedAppleLocation.init),
        error: error
      )
    }
  }

  private func resolveLegacy(_ location: CLLocation, token: UUID) {
    legacyGeocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
      let identifier = placemarks?.compactMap(\.timeZone?.identifier).first(where: {
        TimeZone(identifier: $0) != nil
      })
      self?.finish(
        token: token,
        resolved: identifier.map(PrayerResolvedAppleLocation.init),
        error: error
      )
    }
  }

  private func finish(
    token: UUID,
    resolved: PrayerResolvedAppleLocation?,
    error: Error?
  ) {
    guard activeToken == token else { return }
    let completion = pendingCompletion
    activeToken = nil
    pendingCompletion = nil
    modernRequest = nil
    completion?(resolved, error)
  }
}

/// Reminders, random Athkar and calendar events for `AppleReminderBackend`.
/// Requests keep the identifier and userInfo keys flutter_local_notifications
/// used (the decimal ID, `NotificationId`, `payload`), so requests from older
/// releases are listed, replaced and cancelled the same way, and taps route by
/// payload. The iOS runner has the same channel in `AppDelegate.swift`.
enum ReminderNotificationsChannel {
  private static weak var channel: FlutterMethodChannel?
  /// The latest tap, until Flutter takes it; it also covers the tap that
  /// launched Huda.
  private static var pendingTap: String?

  static func register(messenger: FlutterBinaryMessenger) -> FlutterMethodChannel {
    let channel = FlutterMethodChannel(
      name: "com.aw.huda/reminder_notifications",
      binaryMessenger: messenger
    )
    Self.channel = channel
    channel.setMethodCallHandler { call, result in
      let reply: (Any?) -> Void = { value in DispatchQueue.main.async { result(value) } }
      let center = UNUserNotificationCenter.current()
      switch call.method {
      case "schedule", "scheduleOnce":
        guard
          let arguments = call.arguments as? [String: Any],
          let request = request(arguments, repeating: call.method == "schedule")
        else {
          result(FlutterError(code: "invalid_reminder", message: "Invalid or past reminder.", details: nil))
          return
        }
        // macOS keeps 64 pending requests. Huda's prayer queue refills itself,
        // so a reminder takes the room of its farthest prayer request, and the
        // prayer queue is then re-planned around the reminders.
        center.getPendingNotificationRequests { pending in
          if pending.count >= notificationCapacity, !pending.contains(where: { $0.identifier == request.identifier }) {
            let farthest = pending.filter(MacPrayerService.isPrayerRequest).max {
              ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() ?? .distantPast <
                ($1.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() ?? .distantPast
            }
            guard let farthest else {
              reply(FlutterError(code: "schedule_failed", message: "macOS allows \(notificationCapacity) scheduled notifications.", details: nil))
              return
            }
            center.removePendingNotificationRequests(withIdentifiers: [farthest.identifier])
          }
          center.add(request) { error in
            reply(error.map { FlutterError(code: "schedule_failed", message: $0.localizedDescription, details: nil) })
            replanPrayers()
          }
        }
      case "pending":
        center.getPendingNotificationRequests { requests in reply(requests.compactMap(describe)) }
      case "cancel":
        guard let ids = (call.arguments as? [String: Any])?["ids"] as? [Int] else {
          result(FlutterError(code: "invalid_reminder", message: "Cancel needs ids.", details: nil))
          return
        }
        let identifiers = ids.map(String.init)
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
        result(nil)
        replanPrayers()
      case "authorization":
        center.getNotificationSettings { settings in
          let status: String =
            switch settings.authorizationStatus {
            case .authorized: "authorized"
            case .denied: "denied"
            case .provisional: "provisional"
            default: "notDetermined"
            }
          reply(status)
        }
      case "requestAuthorization":
        center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in reply(granted) }
      case "openSettings":
        // The app's own page in Notifications settings, else the Notifications pane.
        let pane = "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
        let app = Bundle.main.bundleIdentifier.flatMap { URL(string: "\(pane)?id=\($0)") }
        let opened = app.map { NSWorkspace.shared.open($0) } ?? false
        result(opened || URL(string: "x-apple.systempreferences:com.apple.preference.notifications")
          .map { NSWorkspace.shared.open($0) } ?? false)
      case "takeTap":
        result(pendingTap)
        pendingTap = nil
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    return channel
  }

  private static let notificationCapacity = 64

  /// The prayer queue sizes itself around other requests; re-plan it.
  private static func replanPrayers() {
    DispatchQueue.main.async { (NSApp.delegate as? AppDelegate)?.prayerService.reconcile() }
  }

  /// A tapped notification with a payload: Huda's window comes forward (it
  /// may be running in the menu bar only) and Flutter opens its page.
  static func tapped(_ payload: String) {
    DispatchQueue.main.async {
      (NSApp.delegate as? AppDelegate)?.revealMainWindow()
      pendingTap = payload
      channel?.invokeMethod("tapped", arguments: nil)
    }
  }

  /// How a notification with a payload shows while Huda is in front, from the
  /// `present*` flags flutter_local_notifications stored (absent means shown).
  static func presentation(_ userInfo: [AnyHashable: Any]) -> UNNotificationPresentationOptions? {
    guard userInfo["payload"] is String else { return nil }
    let flag = { (key: String) in userInfo[key] as? Bool ?? true }
    var options: UNNotificationPresentationOptions = []
    if flag("presentBanner") { options.insert(.banner) }
    if flag("presentList") { options.insert(.list) }
    if flag("presentSound") { options.insert(.sound) }
    if flag("presentBadge") { options.insert(.badge) }
    return options
  }

  /// Repeating: fixed minute, optional hour and Apple weekday (Sunday = 1),
  /// with no time zone so it follows the device. Once: a fixed instant.
  static func request(_ arguments: [String: Any], repeating: Bool) -> UNNotificationRequest? {
    guard
      let id = arguments["id"] as? Int,
      let title = arguments["title"] as? String,
      let body = arguments["body"] as? String,
      let payload = arguments["payload"] as? String
    else { return nil }
    let trigger: UNCalendarNotificationTrigger
    if repeating {
      guard let minute = arguments["minute"] as? Int, (0..<60).contains(minute) else { return nil }
      let hour = arguments["hour"] as? Int
      let weekday = arguments["weekday"] as? Int
      if let hour, !(0..<24).contains(hour) { return nil }
      if let weekday, hour == nil || !(1...7).contains(weekday) { return nil }
      var components = DateComponents()
      components.weekday = weekday
      components.hour = hour
      components.minute = minute
      trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
    } else {
      guard let utcMillis = arguments["utcMillis"] as? Int else { return nil }
      let date = Date(timeIntervalSince1970: TimeInterval(utcMillis) / 1000)
      guard date > Date() else { return nil }
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = .current
      let components = calendar.dateComponents(
        [.year, .month, .day, .hour, .minute, .second, .timeZone], from: date)
      trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
    }
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    if #available(macOS 12.0, *) {
      let timeSensitive = arguments["timeSensitive"] as? Bool == true
      content.interruptionLevel =
        timeSensitive && MacPrayerService.supportsTimeSensitive ? .timeSensitive : .active
    }
    content.userInfo = [
      "NotificationId": id,
      "title": title,
      "payload": payload,
      "presentAlert": true,
      "presentSound": true,
      "presentBadge": true,
      "presentBanner": true,
      "presentList": true,
    ]
    return UNNotificationRequest(identifier: String(id), content: content, trigger: trigger)
  }

  /// The plugin's shape. The ID comes from the identifier (prayers queued by
  /// `MacPrayerService` use decimal identifiers too) or `NotificationId`.
  /// `yearly` marks the yearly calendar triggers Huda 4.3.0 queued.
  static func describe(_ request: UNNotificationRequest) -> [String: Any]? {
    guard let id = Int(request.identifier) ?? request.content.userInfo["NotificationId"] as? Int else {
      return nil
    }
    var item: [String: Any] = ["id": id, "title": request.content.title, "body": request.content.body]
    if let payload = request.content.userInfo["payload"] as? String { item["payload"] = payload }
    if let trigger = request.trigger as? UNCalendarNotificationTrigger, trigger.repeats,
      trigger.dateComponents.month != nil, trigger.dateComponents.day != nil
    {
      item["yearly"] = true
    }
    return item
  }
}

/// The "Save image" action of the share sheets (`ShareImageSaver` in Dart):
/// `saveImage` with `{bytes: PNG, name: String}` writes `name.png` to
/// Downloads (`name 2.png` and so on beside an existing one, as Finder names
/// copies) and returns `true`. The sandbox needs
/// `com.apple.security.files.downloads.read-write`.
enum GalleryImageChannel {
  static func register(messenger: FlutterBinaryMessenger) -> FlutterMethodChannel {
    let channel = FlutterMethodChannel(name: "com.aw.huda/gallery", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      if call.method == "capabilities" {
        result(["copyImage": true, "setWallpaper": false])
        return
      }
      if call.method == "copyImage" {
        guard
          let arguments = call.arguments as? [String: Any],
          let bytes = arguments["bytes"] as? FlutterStandardTypedData,
          bytes.data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]),
          let image = NSBitmapImageRep(data: bytes.data),
          let tiff = image.tiffRepresentation
        else {
          result(FlutterError(code: "decode", message: nil, details: nil))
          return
        }
        let item = NSPasteboardItem()
        guard item.setData(bytes.data, forType: .png), item.setData(tiff, forType: .tiff) else {
          result(FlutterError(code: "write", message: nil, details: nil))
          return
        }
        let board = NSPasteboard.general
        board.clearContents()
        guard board.writeObjects([item]) else {
          result(FlutterError(code: "write", message: nil, details: nil))
          return
        }
        result(true)
        return
      }
      if call.method == "saveVideo" {
        saveVideo(call.arguments, result)
        return
      }
      if call.method == "shareVideos" {
        shareVideos(call.arguments, result)
        return
      }
      guard call.method == "saveImage" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let arguments = call.arguments as? [String: Any],
        let bytes = arguments["bytes"] as? FlutterStandardTypedData,
        !bytes.data.isEmpty,
        let name = (arguments["name"] as? String).map(sanitize),
        !name.isEmpty
      else {
        result(FlutterError(code: "invalid_arguments", message: "saveImage needs bytes and a name.", details: nil))
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let reply: (Any?) -> Void = { value in DispatchQueue.main.async { result(value) } }
        do {
          let downloads = try FileManager.default.url(
            for: .downloadsDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
          // .withoutOverwriting: a file that appears meanwhile fails the
          // write instead of being replaced.
          try bytes.data.write(to: uniqueURL(in: downloads, name: name), options: .withoutOverwriting)
          reply(true)
        } catch {
          reply(FlutterError(code: "save_failed", message: error.localizedDescription, details: nil))
        }
      }
    }
    return channel
  }

  /// `saveVideo {path, name}`: copies a finished MP4 to Downloads, like
  /// images (`name 2.mp4` beside an existing one); `true` once copied.
  static func saveVideo(_ arguments: Any?, _ result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let path = arguments["path"] as? String,
      FileManager.default.fileExists(atPath: path),
      let name = (arguments["name"] as? String).map(sanitize),
      !name.isEmpty
    else {
      result(FlutterError(code: "invalid_arguments", message: "saveVideo needs an MP4 path and a name.", details: nil))
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let reply: (Any?) -> Void = { value in DispatchQueue.main.async { result(value) } }
      do {
        let downloads = try FileManager.default.url(
          for: .downloadsDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        var target = downloads.appendingPathComponent("\(name).mp4")
        var index = 2
        while FileManager.default.fileExists(atPath: target.path) {
          target = downloads.appendingPathComponent("\(name) \(index).mp4")
          index += 1
        }
        // copyItem fails rather than replacing a file that appears meanwhile.
        try FileManager.default.copyItem(at: URL(fileURLWithPath: path), to: target)
        reply(true)
      } catch {
        reply(FlutterError(code: "save_failed", message: error.localizedDescription, details: nil))
      }
    }
  }

  /// The open share panel's delegate, which the picker holds weakly.
  private static var sharing: HudaVideoSharePicker?

  /// `shareVideos {paths, subject, cover, origin}`: the system share panel
  /// with the film's title and poster. Answers `success` once a service was
  /// chosen, `dismissed` otherwise.
  static func shareVideos(_ arguments: Any?, _ result: @escaping FlutterResult) {
    guard
      let arguments = arguments as? [String: Any],
      let paths = arguments["paths"] as? [String], !paths.isEmpty,
      paths.allSatisfy(FileManager.default.fileExists(atPath:)),
      let origin = arguments["origin"] as? [Double], origin.count == 4,
      let window = NSApp.windows.first(where: { $0 is MainFlutterWindow }),
      let view = (window.contentViewController as? FlutterViewController)?.view
    else {
      result(FlutterError(code: "invalid_arguments", message: "shareVideos needs MP4 paths and an origin.", details: nil))
      return
    }
    let subject = arguments["subject"] as? String
    let cover = (arguments["cover"] as? String).flatMap(NSImage.init(contentsOfFile:))
    var items: [Any] = paths.map(URL.init(fileURLWithPath:))
    if #available(macOS 13.0, *) {
      // Only the first: with several titled items the panel says "4 Images".
      items[0] = NSPreviewRepresentingActivityItem(item: items[0], title: subject, image: cover, icon: cover)
    }
    sharing?.finish("dismissed")
    let delegate = HudaVideoSharePicker(subject: subject) { status in
      sharing = nil
      result(status)
    }
    sharing = delegate
    let picker = NSSharingServicePicker(items: items)
    picker.delegate = delegate
    // Dart measures from the top; an unflipped view, from the bottom.
    let top = view.isFlipped ? origin[1] : view.bounds.height - origin[1] - origin[3]
    picker.show(
      relativeTo: NSRect(x: origin[0], y: top, width: origin[2], height: origin[3]),
      of: view, preferredEdge: view.isFlipped ? .minY : .maxY)
  }

  private static func uniqueURL(in directory: URL, name: String) -> URL {
    var url = directory.appendingPathComponent("\(name).png")
    var index = 2
    while FileManager.default.fileExists(atPath: url.path) {
      url = directory.appendingPathComponent("\(name) \(index).png")
      index += 1
    }
    return url
  }

  private static func sanitize(_ name: String) -> String {
    let invalid = CharacterSet(charactersIn: "/:\\").union(.controlCharacters)
    return String(name.unicodeScalars.map { invalid.contains($0) ? "_" : Character($0) })
      .trimmingCharacters(in: .whitespaces)
  }
}

/// Hears what the share panel did with a finished video, once.
private final class HudaVideoSharePicker: NSObject, NSSharingServicePickerDelegate {
  init(subject: String?, done: @escaping (String) -> Void) {
    self.subject = subject
    self.done = done
  }

  private let subject: String?
  private var done: ((String) -> Void)?

  func finish(_ status: String) {
    let done = self.done
    self.done = nil
    done?(status)
  }

  func sharingServicePicker(
    _: NSSharingServicePicker, delegateFor service: NSSharingService
  ) -> NSSharingServiceDelegate? {
    service.subject = subject
    return service.delegate
  }

  func sharingServicePicker(_: NSSharingServicePicker, didChoose service: NSSharingService?) {
    finish(service == nil ? "dismissed" : "success")
  }
}
