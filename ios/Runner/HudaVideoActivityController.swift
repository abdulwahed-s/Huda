// iOS system surfaces for video render jobs (phase 4c), driven by
// `HudaVideoJobs` (`com.aw.huda/video_jobs` → `surface`, `dismissSurface`,
// `liveActivity`, `pendingOpen`, `begin`, `end`).
//
// 1. The Live Activity (iOS 16.2+; HudaVideoActivityShared.swift and the
//    widget's HudaVideoLiveActivity.swift): requested while Huda is in front
//    when a job starts, updated with each surface Dart sends (throttled
//    there), ended with the ready state (Share) or at once when cancelled or
//    failed. Each update runs inside a short background task, so the pause
//    sent as Huda leaves still lands.
//
// 2. iOS 26 continued processing with background GPU (BGContinuedProcessing-
//    Task, `.gpu`): when the device supports it and the app carries the
//    `com.apple.developer.background-tasks.continued-processing.gpu`
//    entitlement, a job asks the system to keep it running. While the task
//    runs, the system shows its own progress UI (title, subtitle, progress,
//    Stop), so the Live Activity steps aside (never two progress UIs for one
//    job), and Flutter's GPU is turned back on after Huda leaves the front
//    (`FlutterEngine.isGpuDisabled`, public API), so frames keep coming.
//    Without the entitlement or device support, submission fails and nothing
//    changes: the job pauses in the background as before.

import Flutter
import Foundation
import UIKit

#if canImport(ActivityKit)
  import ActivityKit
#endif
#if canImport(BackgroundTasks)
  import BackgroundTasks
#endif

final class HudaVideoActivityController {
  static let shared = HudaVideoActivityController()

  /// To Dart: `cancelRequested`, `open`, `continued`.
  var onCancel: ((String) -> Void)?
  var onOpen: ((String, String) -> Void)?
  var onContinued: ((Bool) -> Void)?

  /// Jobs with a Live Activity requested (kept synchronously, since
  /// updates are asynchronous).
  private var shown = Set<String>()
  // Dart queries immediately after the terminal surface to decide on a banner.
  private var readyActivity: String?
  /// The cover version written into the App Group, by job.
  private var covers: [String: Int] = [:]
  private var coverSources: [String: String] = [:]
  /// Updates run one after another.
  private var chain: Task<Void, Never>?
  private var sceneObserver: NSObjectProtocol?
  private var appObserver: NSObjectProtocol?

  private init() {
    HudaVideoIntentBridge.cancel = { [weak self] job in self?.onCancel?(job) }
    HudaVideoIntentBridge.open = { [weak self] job, action in self?.onOpen?(job, action) }
  }

  /// A Share tapped before Dart listened.
  func takePendingOpen() -> [String: String]? {
    guard let pending = HudaVideoIntentBridge.pendingOpen else { return nil }
    HudaVideoIntentBridge.pendingOpen = nil
    return ["job": pending.job, "action": pending.action]
  }

  // MARK: Surfaces

  func surface(_ map: [String: Any]) {
    guard let job = map["job"] as? String, !job.isEmpty,
      let stage = map["stage"] as? String else { return }
    if #available(iOS 26.0, *) { continued?.update(map) }
    #if canImport(ActivityKit)
      if #available(iOS 16.2, *) { liveActivity(job: job, stage: stage, map: map) }
    #endif
  }

  func dismiss(job: String) {
    if readyActivity == job { readyActivity = nil }
    #if canImport(ActivityKit)
      if #available(iOS 16.2, *) { endActivity(job: job, state: nil, immediately: true) }
    #endif
    removeCover(job: job)
  }

  /// Whether a Live Activity shows [job] (so Dart skips a banner).
  func isShowing(job: String) -> Bool {
    #if canImport(ActivityKit)
      if #available(iOS 16.2, *) {
        return (readyActivity == job || hasActiveActivity(job))
          && ActivityAuthorizationInfo().areActivitiesEnabled
      }
    #endif
    return false
  }

  #if canImport(ActivityKit)
    @available(iOS 16.2, *)
    private func hasActiveActivity(_ job: String) -> Bool {
      Activity<HudaVideoAttributes>.activities.contains {
        $0.attributes.job == job && $0.activityState == .active
      }
    }

    @available(iOS 16.2, *)
    private func liveActivity(job: String, stage: String, map: [String: Any]) {
      // The system's own progress UI is up: never two for one job.
      if #available(iOS 26.0, *), continued?.running == true {
        if shown.contains(job) { endActivity(job: job, state: nil, immediately: true) }
        return
      }
      let active = ["waiting", "preparing", "making", "paused"].contains(stage)
      let state = HudaVideoAttributes.ContentState(
        stage: stage,
        headline: map["headline"] as? String ?? "",
        status: map["status"] as? String ?? "",
        percent: map["percent"] as? String,
        progress: (map["progress"] as? NSNumber).map { $0.doubleValue < 0 ? -1 : $0.doubleValue / 1000 } ?? -1,
        segments: (map["segments"] as? [NSNumber])?.map { $0.doubleValue / 1000 } ?? [1],
        cover: writeCover(job: job, path: map["cover"] as? String)
      )
      if !active {
        readyActivity = stage == "done" && hasActiveActivity(job) ? job : nil
        if shown.contains(job) {
          endActivity(job: job, state: stage == "done" ? state : nil, immediately: stage != "done")
        }
        if readyActivity != job { removeCover(job: job) }
        return
      }
      if let activity = Activity<HudaVideoAttributes>.activities.first(where: {
        $0.attributes.job == job && $0.activityState == .active
      }) {
        shown.insert(job)
        enqueue { await activity.update(ActivityContent(state: state, staleDate: nil, relevanceScore: Self.makingRelevance)) }
        return
      }
      // Starting one needs Huda in front (ActivityKit refuses otherwise).
      guard !shown.contains(job), ActivityAuthorizationInfo().areActivitiesEnabled,
        UIApplication.shared.applicationState != .background else { return }
      // One card at a time, ready ones too: iOS stacks an app's cards with an
      // older ready one on top, whatever its score, and would hide this job's
      // progress and Cancel. The older videos stay in Huda.
      for other in Activity<HudaVideoAttributes>.activities where other.attributes.job != job {
        if readyActivity == other.attributes.job { readyActivity = nil }
        removeCover(job: other.attributes.job)
        enqueue { await other.end(nil, dismissalPolicy: .immediate) }
      }
      let labels = map["labels"] as? [String: Any] ?? [:]
      let attributes = HudaVideoAttributes(
        job: job,
        subject: map["subject"] as? String ?? "",
        cancel: labels["cancel"] as? String ?? String(localized: "Cancel", table: "VideoIntents"),
        share: labels["share"] as? String ?? String(localized: "Share", table: "VideoIntents")
      )
      do {
        _ = try Activity.request(
          attributes: attributes,
          content: ActivityContent(state: state, staleDate: nil, relevanceScore: Self.makingRelevance),
          pushType: nil
        )
        shown.insert(job)
      } catch {
        NSLog("Huda video: no Live Activity: \(error)")
      }
    }

    /// The job being made outranks ready cards still on the Lock Screen
    /// (they score 0): iOS stacks one app's activities by this score, and
    /// the newest progress must not hide behind an older "ready" card.
    static let makingRelevance: Double = 100

    /// Ends [job]'s activity: with the ready state (stays on the Lock Screen
    /// for 30 minutes, Share on it) or at once.
    @available(iOS 16.2, *)
    private func endActivity(
      job: String, state: HudaVideoAttributes.ContentState?, immediately: Bool
    ) {
      shown.remove(job)
      for activity in Activity<HudaVideoAttributes>.activities where activity.attributes.job == job {
        let content = state.map { ActivityContent(state: $0, staleDate: nil) }
        let policy: ActivityUIDismissalPolicy =
          immediately ? .immediate : .after(Date().addingTimeInterval(30 * 60))
        enqueue { await activity.end(content, dismissalPolicy: policy) }
      }
    }
  #endif

  /// Runs [work] after the previous update, inside a background task so an
  /// update sent as Huda leaves the front still completes.
  private func enqueue(_ work: @escaping () async -> Void) {
    let previous = chain
    chain = Task { @MainActor in
      await previous?.value
      let lease = BackgroundLease()
      await work()
      lease.end()
    }
  }

  /// A few seconds of background time for one update.
  @MainActor
  private final class BackgroundLease {
    private var id = UIBackgroundTaskIdentifier.invalid

    init() {
      id = UIApplication.shared.beginBackgroundTask(withName: "Huda video activity") { [weak self] in
        self?.end()
      }
    }

    func end() {
      guard id != .invalid else { return }
      UIApplication.shared.endBackgroundTask(id)
      id = .invalid
    }
  }

  // MARK: Cover

  /// Writes a small JPEG of the cover into the App Group (the extension
  /// can't read the app's cache, and Live Activity images must be small).
  /// Returns its version (0 = none).
  private func writeCover(job: String, path: String?) -> Int {
    guard let path, !path.isEmpty else { return covers[job] ?? 0 }
    if coverSources[job] == path, let version = covers[job] { return version }
    guard let url = HudaVideoCover.url(job: job), let image = UIImage(contentsOfFile: path) else {
      return covers[job] ?? 0
    }
    let size = CGSize(width: 150, height: 267)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
      image.draw(in: CGRect(origin: .zero, size: size))
    }
    guard let data = small.jpegData(compressionQuality: 0.82) else { return covers[job] ?? 0 }
    do {
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
    } catch {
      NSLog("Huda video: cover not written: \(error)")
      return covers[job] ?? 0
    }
    let version = (covers[job] ?? 0) + 1
    covers[job] = version
    coverSources[job] = path
    return version
  }

  private func removeCover(job: String) {
    covers[job] = nil
    coverSources[job] = nil
    if let url = HudaVideoCover.url(job: job) { try? FileManager.default.removeItem(at: url) }
  }

  // MARK: iOS 26 continued processing

  /// The running continued-processing task, if any (type-erased so the
  /// stored property needs no availability).
  private var continuedBox: AnyObject?

  @available(iOS 26.0, *)
  private var continued: ContinuedTask? {
    get { continuedBox as? ContinuedTask }
    set { continuedBox = newValue }
  }

  private var submissions = 0

  /// `begin` from Dart: a job starts (Huda is in front).
  func begin(job: String, title: String, subtitle: String) {
    // Enable only with the GPU entitlement and matching provisioning profiles.
    // supportedResources describes the hardware, not this target's signing.
    #if HUDA_CONTINUED_GPU
      if #available(iOS 26.0, *) { submitContinued(job: job, title: title, subtitle: subtitle) }
    #endif
  }

  /// `end` from Dart: the queue is empty.
  func end() {
    if #available(iOS 26.0, *) { continued?.finish(success: true) }
  }

  @available(iOS 26.0, *)
  private func submitContinued(job: String, title: String, subtitle: String) {
    // No value without background GPU: Flutter paints with Metal.
    guard BGTaskScheduler.supportedResources.contains(.gpu), continued == nil else { return }
    // Continued-processing handlers are registered when submitted, each
    // under its own identifier (Info.plist permits `<bundle>.video.*`).
    submissions += 1
    let bundle = Bundle.main.bundleIdentifier ?? "com.aw.huda"
    let identifier = "\(bundle).video.\(ProcessInfo.processInfo.processIdentifier).\(submissions)"
    let registered = BGTaskScheduler.shared.register(
      forTaskWithIdentifier: identifier, using: .main
    ) { [weak self] task in
      guard let self, let task = task as? BGContinuedProcessingTask else {
        task.setTaskCompleted(success: false)
        return
      }
      self.started(task)
    }
    guard registered else { return }
    let request = BGContinuedProcessingTaskRequest(
      identifier: identifier, title: title, subtitle: subtitle)
    request.strategy = .fail
    request.requiredResources = .gpu
    continued = ContinuedTask(job: job, controller: self)
    do {
      try BGTaskScheduler.shared.submit(request)
    } catch {
      // Not entitled, not supported now, or busy: pause in the background.
      NSLog("Huda video: no continued processing: \(error)")
      continued = nil
    }
  }

  @available(iOS 26.0, *)
  private func started(_ task: BGContinuedProcessingTask) {
    guard let box = continued else {
      task.setTaskCompleted(success: false)
      return
    }
    box.attach(task)
    // The system shows its progress now; ours steps aside.
    #if canImport(ActivityKit)
      for job in shown { endActivity(job: job, state: nil, immediately: true) }
    #endif
    watchScenes()
    onContinued?(true)
  }

  @available(iOS 26.0, *)
  fileprivate func continuedEnded(_ box: ContinuedTask) {
    guard continued === box else { return }
    continued = nil
    // Back to Flutter's own rule: no GPU while Huda is in the background.
    if UIApplication.shared.applicationState == .background { engine?.isGpuDisabled = true }
    onContinued?(false)
  }

  /// Flutter turns its GPU off when the scene leaves the front; while the
  /// task (with background GPU) runs, turn it back on just after.
  private func watchScenes() {
    guard sceneObserver == nil else { return }
    let handler: (Notification) -> Void = { [weak self] _ in
      DispatchQueue.main.async {
        guard let self else { return }
        if #available(iOS 26.0, *), self.continued?.running == true {
          self.engine?.isGpuDisabled = false
        }
      }
    }
    sceneObserver = NotificationCenter.default.addObserver(
      forName: UIScene.didEnterBackgroundNotification, object: nil, queue: .main, using: handler)
    appObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main, using: handler)
  }

  private var engine: FlutterEngine? {
    for scene in UIApplication.shared.connectedScenes {
      guard let windows = (scene as? UIWindowScene)?.windows else { continue }
      for window in windows {
        if let flutter = window.rootViewController as? FlutterViewController { return flutter.engine }
      }
    }
    return nil
  }
}

/// One continued-processing task and the job it carries.
@available(iOS 26.0, *)
private final class ContinuedTask {
  let job: String
  private weak var controller: HudaVideoActivityController?
  private var task: BGContinuedProcessingTask?
  var running: Bool { task != nil }

  init(job: String, controller: HudaVideoActivityController) {
    self.job = job
    self.controller = controller
  }

  func attach(_ task: BGContinuedProcessingTask) {
    self.task = task
    task.progress.totalUnitCount = 1000
    task.expirationHandler = { [weak self] in
      // The system needs it back, or the user tapped Stop: the job pauses
      // (Dart) and continues when Huda is opened.
      DispatchQueue.main.async {
        guard let self else { return }
        self.finish(success: false)
      }
    }
  }

  /// The task follows the queue: each job's surface while it is made; it
  /// ends with `end` (the queue is empty) or when the system takes it back.
  func update(_ map: [String: Any]) {
    guard let task else { return }
    let stage = map["stage"] as? String ?? ""
    guard ["waiting", "preparing", "making", "paused"].contains(stage) else { return }
    if let permille = (map["progress"] as? NSNumber)?.int64Value, permille >= 0 {
      task.progress.completedUnitCount = permille
    }
    task.updateTitle(map["headline"] as? String ?? task.title,
                     subtitle: map["line"] as? String ?? task.subtitle)
  }

  func finish(success: Bool) {
    if let task {
      self.task = nil
      task.setTaskCompleted(success: success)
    }
    controller?.continuedEnded(self)
  }
}
