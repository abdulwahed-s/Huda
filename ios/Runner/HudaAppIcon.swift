import Flutter
import UIKit

/// The app icon: Huda's own (nil), or a palette's picture in the asset
/// catalog ("My color"). iOS tells the person each time it changes, so Flutter asks
/// only when they chose it.
enum HudaAppIcon {
  private static let palettes: Set = [
    "teal", "green", "blue", "indigo", "purple", "pink", "red", "orange", "gold", "brown",
    "maroon", "olive", "petrol", "silver",
  ]

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.aw.huda/app_icon", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "set", let icon = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      let app = UIApplication.shared
      let name = palettes.contains(icon) ? "AppIcon\(icon.capitalized)" : nil
      guard name != nil || icon == "huda", app.supportsAlternateIcons else {
        result(false)
        return
      }
      guard app.alternateIconName != name else {
        result(true)
        return
      }
      app.setAlternateIconName(name) { error in
        if let error { NSLog("Huda: changing the app icon failed: \(error)") }
        DispatchQueue.main.async { result(error == nil) }
      }
    }
  }
}
