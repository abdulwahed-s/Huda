import Flutter
import UIKit

final class HudaShortcuts: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  private static let ids: Set<String> = [
    "quran", "prayer", "athkar", "recitation", "radio", "audiobook", "tasbih", "ramadan",
  ]
  private static let iconsBuildKey = "huda.shortcuts.iconsBuild"
  private static let legacy = [
    "action_quran": "quran", "action_prayer_time": "prayer", "action_athkar": "athkar",
  ]
  private static let icons = [
    "quran": "ShortcutQuran", "prayer": "ShortcutPrayer", "athkar": "ShortcutAthkar",
    "tasbih": "ShortcutTasbih", "ramadan": "ShortcutRamadan", "recitation": "ShortcutRecitation",
    "radio": "ShortcutRadio", "audiobook": "ShortcutAudiobook",
  ]

  private let channel: FlutterMethodChannel
  private var pending: [String] = []

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.aw.huda/shortcuts", binaryMessenger: registrar.messenger())
    let instance = HudaShortcuts(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
    registrar.addSceneDelegate(instance)
  }

  private init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "takePending":
      result(pending)
      pending.removeAll()
    case "update":
      guard let items = call.arguments as? [[String: Any]] else {
        result(FlutterError(code: "BAD_ARGS", message: "Expected shortcut items", details: nil))
        return
      }
      let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
      let defaults = UserDefaults.standard
      if defaults.string(forKey: Self.iconsBuildKey) != build {
        UIApplication.shared.shortcutItems = []
        defaults.set(build, forKey: Self.iconsBuildKey)
      }
      UIApplication.shared.shortcutItems = items.compactMap(Self.item)
      result(true)
    case "clear":
      UIApplication.shared.shortcutItems = []
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func item(_ map: [String: Any]) -> UIApplicationShortcutItem? {
    guard let type = map["type"] as? String, ids.contains(type),
      let title = map["title"] as? String
    else { return nil }
    let subtitle = (map["subtitle"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    let icon = (map["icon"] as? String).flatMap { icons[$0] }.map {
      UIApplicationShortcutIcon(templateImageName: $0)
    }
    return UIApplicationShortcutItem(
      type: type, localizedTitle: title, localizedSubtitle: subtitle, icon: icon, userInfo: nil)
  }

  @discardableResult
  private func receive(_ item: UIApplicationShortcutItem) -> Bool {
    guard let id = Self.ids.contains(item.type) ? item.type : Self.legacy[item.type] else {
      return false
    }
    pending.append(id)
    channel.invokeMethod("pending", arguments: nil)
    return true
  }

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    guard let item = connectionOptions?.shortcutItem else { return false }
    return receive(item)
  }

  func windowScene(
    _ windowScene: UIWindowScene,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) -> Bool {
    let handled = receive(shortcutItem)
    completionHandler(handled)
    return handled
  }
}
