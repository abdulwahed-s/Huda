// The platform side of video render jobs (`VideoBackground` in Dart,
// lib/core/services/video/video_background.dart). Kept byte-identical in
// ios/Runner/ and macos/Runner/.
//
// `com.aw.huda/video_jobs`, standard method codec:
// - `begin {job, …}` → Bool. macOS: an App Nap exemption (a user-initiated
//   activity) while the queue renders. iOS: nothing to start; Flutter stops
//   painting in the background, so Dart pauses there and resumes on return.
// - `update {…}` → nil (no ongoing notification on Apple platforms).
// - `end {job}` → nil: ends the activity / background task.
// - `notify {id, title, body, payload, channel}` → "posted" | "notAllowed" |
//   "failed". Posts only when notifications are already allowed (never
//   prompts; the app asks through NotificationPermissions). The payload goes
//   in userInfo["payload"], so the runner's existing delegate routes the tap
//   to NotificationTaps (ReminderNotificationsChannel.tapped).
// - `dismiss {id}` → nil.
// - `backgroundTask {begin: Bool}` → nil. iOS: beginBackgroundTask for the
//   few seconds Dart needs to record a pause; Dart → `expiring` when iOS ends
//   the grace period.
// - `requestAuthorization {provisional: Bool}` → Bool (the test harness).
//
// System surfaces (phase 4c):
// - `surface {job, stage, headline, subject, status, line, chip, progress,
//   segments, part, eta, cover, outputs, labels}` → nil. iOS: the Live
//   Activity and the iOS 26 continued-processing task
//   (HudaVideoActivityController.swift). macOS: the Dock tile's bar and the
//   menu-bar popover's row (HudaVideoMacSurfaces.swift).
// - `dismissSurface {job}` → nil; `liveActivity {job}` → Bool (iOS);
//   `pendingOpen` → {job, action} | nil (a Live Activity Share that launched
//   Huda before Dart listened).
// - `notify` also takes `cover`: a PNG attached as the thumbnail.
// - To Dart: `open {job, action}` (Live Activity Share, popover links),
//   `continued {running}` (iOS 26), and `cancelRequested {job}` from the
//   Live Activity's or the popover's Cancel.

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
      // The video's cover as the thumbnail (spec n12). The system moves the
      // file it is given, so it gets a copy.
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
