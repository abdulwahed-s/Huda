// Video render jobs on the Lock Screen and in the Dynamic Island (phase 4c):
// what the app (Runner) and the widget extension (HudaWidget) share. This file
// is compiled into both targets: the widget folder is synchronised into the
// extension, and Runner references it explicitly (project.pbxproj).
//
// - `HudaVideoAttributes`: the Live Activity's data. Only small values go in
//   the content state (ActivityKit's 4 KB payload limit): the words, the
//   progress and the segments. The cover is a JPEG the app writes into the
//   App Group (`HudaVideoCover`), which the extension reads.
// - `HudaVideoCancelIntent` / `HudaVideoShareIntent` (iOS 17+): the Live
//   Activity's buttons. As `LiveActivityIntent`s they run in the app's process,
//   which hands them to Dart through `HudaVideoIntentBridge`.

import Foundation

#if canImport(ActivityKit) && os(iOS)
  import ActivityKit
  import AppIntents

  @available(iOS 16.1, *)
  struct HudaVideoAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
      /// waiting | preparing | making | paused | done
      var stage: String
      /// "Making your video", "Video paused", "Your video is ready".
      var headline: String
      /// "1 min left", "Open Huda to continue", "3 parts".
      var status: String
      /// Formatted by Dart using the app's locale and Numerals setting.
      var percent: String?
      /// 0–1, or −1 while indeterminate.
      var progress: Double
      /// The bar's segments (fractions); one unless the video is split.
      var segments: [Double]
      /// Bumped when the cover file changes, so the views load it again.
      var cover: Int
    }

    /// The render job's id.
    var job: String
    /// "Al-Baqarah 255–257".
    var subject: String
    /// The buttons' words, in the app's language.
    var cancel: String
    var share: String
  }
#endif

/// The cover thumbnail in the App Group (`group.hudaHomeApp`), which the
/// widget extension can read.
enum HudaVideoCover {
  static let appGroup = "group.hudaHomeApp"

  static var directory: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
      .appendingPathComponent("Library/Caches/HudaVideo", isDirectory: true)
  }

  static func url(job: String) -> URL? {
    let safe = job.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
    guard !safe.isEmpty else { return nil }
    return directory?.appendingPathComponent("\(safe).jpg")
  }
}

/// The app palette's night colours (`NativeMiqaatLook`'s `night` in Flutter)
/// in the App Group: Huda writes them, the Live Activity reads them.
enum HudaNightPalette {
  private static let key = "huda_night_palette"
  private static var defaults: UserDefaults? { UserDefaults(suiteName: HudaVideoCover.appGroup) }

  static func store(_ colors: [String: String]) {
    guard !colors.isEmpty, defaults?.dictionary(forKey: key) as? [String: String] != colors else { return }
    defaults?.set(colors, forKey: key)
  }

  /// `#AARRGGBB` or `#RRGGBB` as 0xRRGGBB.
  static func rgb(_ name: String) -> UInt? {
    guard let hex = (defaults?.dictionary(forKey: key)?[name] as? String)?.dropFirst(),
      hex.count == 8 || hex.count == 6 else { return nil }
    return UInt(hex.suffix(6), radix: 16)
  }
}

/// The intents' way into the app. The app sets the handlers; in the widget
/// process they stay nil (the intents only run in the app there).
enum HudaVideoIntentBridge {
  static var cancel: ((String) -> Void)?
  static var open: ((String, String) -> Void)?
  /// A Share that launched Huda before Dart listened.
  static var pendingOpen: (job: String, action: String)?

  static func deliverOpen(job: String, action: String) {
    if let open {
      open(job, action)
    } else {
      pendingOpen = (job, action)
    }
  }
}

#if canImport(ActivityKit) && os(iOS)
  /// The Live Activity's Cancel (expanded Dynamic Island).
  @available(iOS 17.0, *)
  struct HudaVideoCancelIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = .init("Cancel", table: "VideoIntents")
    static var isDiscoverable = false
    @Parameter(title: "Job") var job: String

    init() {}
    init(job: String) { self.job = job }

    func perform() async throws -> some IntentResult {
      let job = self.job
      await MainActor.run { HudaVideoIntentBridge.cancel?(job) }
      return .result()
    }
  }

  /// The ready Live Activity's Share: opens Huda on the result, sharing.
  @available(iOS 17.0, *)
  struct HudaVideoShareIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = .init("Share", table: "VideoIntents")
    static var openAppWhenRun = true
    static var isDiscoverable = false
    @Parameter(title: "Job") var job: String

    init() {}
    init(job: String) { self.job = job }

    func perform() async throws -> some IntentResult {
      let job = self.job
      await MainActor.run { HudaVideoIntentBridge.deliverOpen(job: job, action: "share") }
      return .result()
    }
  }
#endif
