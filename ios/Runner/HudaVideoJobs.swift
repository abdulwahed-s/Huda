import Foundation
import UserNotifications

#if os(iOS)
  import Flutter
  import UIKit
#else
  import FlutterMacOS
  import AppKit
#endif

final class HudaVideoJobs: NSObject {
  static let name = "com.aw.huda/video_jobs"
  private static var shared: HudaVideoJobs?

  private let channel: FlutterMethodChannel
  #if os(iOS)
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
  #else
    private var activity: NSObjectProtocol?
  #endif

  @discardableResult
  static func register(messenger: FlutterBinaryMessenger) -> FlutterMethodChannel {
    let channel = FlutterMethodChannel(name: name, binaryMessenger: messenger)
    let jobs = HudaVideoJobs(channel: channel)
    shared = jobs
    channel.setMethodCallHandler { call, result in jobs.handle(call, result) }
    return channel
  }

  private init(channel: FlutterMethodChannel) {
    self.channel = channel
    let cancel: (String) -> Void = { [weak channel] job in
      channel?.invokeMethod("cancelRequested", arguments: ["job": job])
    }
    let open: (String, String) -> Void = { [weak channel] job, action in
      channel?.invokeMethod("open", arguments: ["job": job, "action": action])
    }
    #if os(iOS)
      let surfaces = HudaVideoActivityController.shared
      surfaces.onContinued = { [weak channel] running in
        channel?.invokeMethod("continued", arguments: ["running": running])
      }
    #else
      let surfaces = HudaVideoMacSurfaces.shared
    #endif
    surfaces.onCancel = cancel
    surfaces.onOpen = open
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "begin":
      #if os(macOS)
        if activity == nil {
          activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated],
            reason: "Huda is making a video")
        }
      #else
        HudaVideoActivityController.shared.begin(
          job: arguments["job"] as? String ?? "",
          title: arguments["title"] as? String ?? "",
          subtitle: arguments["text"] as? String ?? "")
      #endif
      result(true)
    case "update":
      result(nil)
    case "end":
      #if os(macOS)
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        HudaVideoMacSurfaces.shared.end()
      #else
        endBackgroundTask()
        HudaVideoActivityController.shared.end()
      #endif
      result(nil)
    case "surface":
      #if os(iOS)
        HudaVideoActivityController.shared.surface(arguments)
      #else
        HudaVideoMacSurfaces.shared.surface(arguments)
      #endif
      result(nil)
    case "dismissSurface":
      let job = arguments["job"] as? String ?? ""
      #if os(iOS)
        HudaVideoActivityController.shared.dismiss(job: job)
      #else
        HudaVideoMacSurfaces.shared.dismiss(job: job)
      #endif
      result(nil)
    case "liveActivity":
      #if os(iOS)
        result(HudaVideoActivityController.shared.isShowing(job: arguments["job"] as? String ?? ""))
      #else
        result(false)
      #endif
    case "pendingOpen":
      #if os(iOS)
        result(HudaVideoActivityController.shared.takePendingOpen())
      #else
        result(nil)
      #endif
    case "notify":
      notify(arguments, result)
    case "dismiss":
      if let id = arguments["id"] as? Int {
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [String(id)])
        center.removePendingNotificationRequests(withIdentifiers: [String(id)])
      }
      result(nil)
    case "backgroundTask":
      #if os(iOS)
        if arguments["begin"] as? Bool == true {
          beginBackgroundTask()
        } else {
          endBackgroundTask()
        }
      #endif
      result(nil)
    case "requestAuthorization":
      var options: UNAuthorizationOptions = [.alert, .sound]
      if arguments["provisional"] as? Bool == true { options.insert(.provisional) }
      UNUserNotificationCenter.current().requestAuthorization(options: options) { granted, _ in
        DispatchQueue.main.async { result(granted) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func notify(_ arguments: [String: Any], _ result: @escaping FlutterResult) {
    let reply: (String) -> Void = { value in DispatchQueue.main.async { result(value) } }
    guard let id = arguments["id"] as? Int, let payload = arguments["payload"] as? String else {
      result("failed")
      return
    }
    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      let allowed: Bool
      switch settings.authorizationStatus {
      case .authorized, .provisional: allowed = true
      #if os(iOS)
        case .ephemeral: allowed = true
      #endif
      default: allowed = false
      }
      guard allowed else {
        reply("notAllowed")
        return
      }
      let content = UNMutableNotificationContent()
      content.title = arguments["title"] as? String ?? ""
      content.body = arguments["body"] as? String ?? ""
      content.sound = .default
      content.userInfo = ["payload": payload, "hudaVideo": true]
      #if os(iOS)
        if #available(iOS 15.0, *) { content.interruptionLevel = .active }
      #endif
      if let cover = arguments["cover"] as? String,
        let attachment = Self.coverAttachment(cover, id: id) {
        content.attachments = [attachment]
      }
      let request = UNNotificationRequest(identifier: String(id), content: content, trigger: nil)
      center.add(request) { error in reply(error == nil ? "posted" : "failed") }
    }
  }

  private static func coverAttachment(_ path: String, id: Int) -> UNNotificationAttachment? {
    let source = URL(fileURLWithPath: path)
    guard FileManager.default.fileExists(atPath: source.path) else { return nil }
    let copy = FileManager.default.temporaryDirectory
      .appendingPathComponent("huda-video-cover-\(id)-\(UUID().uuidString).png")
    do {
      try FileManager.default.copyItem(at: source, to: copy)
      return try UNNotificationAttachment(identifier: "cover", url: copy, options: nil)
    } catch {
      try? FileManager.default.removeItem(at: copy)
      return nil
    }
  }

  #if os(iOS)
    private func beginBackgroundTask() {
      guard backgroundTask == .invalid else { return }
      backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Huda video") {
        [weak self] in
        self?.channel.invokeMethod("expiring", arguments: nil)
        self?.endBackgroundTask()
      }
    }

    private func endBackgroundTask() {
      guard backgroundTask != .invalid else { return }
      UIApplication.shared.endBackgroundTask(backgroundTask)
      backgroundTask = .invalid
    }
  #endif
}
