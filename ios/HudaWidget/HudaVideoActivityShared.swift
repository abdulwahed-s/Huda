import Foundation

#if canImport(ActivityKit) && os(iOS)
  import ActivityKit
  import AppIntents

  @available(iOS 16.1, *)
  struct HudaVideoAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
      var stage: String
      var headline: String
      var status: String
      var percent: String?
      var progress: Double
      var segments: [Double]
      var cover: Int
    }

    var job: String
    var subject: String
    var cancel: String
    var share: String
  }
#endif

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

enum HudaNightPalette {
  private static let key = "huda_night_palette"
  private static var defaults: UserDefaults? { UserDefaults(suiteName: HudaVideoCover.appGroup) }

  static func store(_ colors: [String: String]) {
    guard !colors.isEmpty, defaults?.dictionary(forKey: key) as? [String: String] != colors else { return }
    defaults?.set(colors, forKey: key)
  }

  static func rgb(_ name: String) -> UInt? {
    guard let hex = (defaults?.dictionary(forKey: key)?[name] as? String)?.dropFirst(),
      hex.count == 8 || hex.count == 6 else { return nil }
    return UInt(hex.suffix(6), radix: 16)
  }
}

enum HudaVideoIntentBridge {
  static var cancel: ((String) -> Void)?
  static var open: ((String, String) -> Void)?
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
