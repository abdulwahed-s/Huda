import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/theme/app_colors.dart';

/// Changes the app icon where the system allows it: Android and iPhone.
///
/// An icon is Huda's own (null), gold on ink, or a palette's ("My color",
/// Settings, Appearance): the same gold on the palette's chrome. The names
/// match Android's launcher entries (`HudaAppIcon.kt`) and the iPhone
/// pictures (`HudaAppIcon.swift`); `local/ld/app-icon/build.py` draws them.
class AppIconService {
  AppIconService._();

  static const _channel = MethodChannel('com.aw.huda/app_icon');

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// The Ink palette's icon is Huda's own: gold on ink.
  static String nameOf(AppColorTheme? palette) =>
      palette == null || palette == AppColorTheme.ink ? 'huda' : palette.name;

  static Timer? _settle;

  /// Android shows the icon once Huda is left. iOS changes it at once, with
  /// its own message, so while someone tries palettes ([settle]) it waits for
  /// the one they stay on.
  static void apply(AppColorTheme? palette, {bool settle = false}) {
    if (!isSupported) return;
    _settle?.cancel();
    if (settle && defaultTargetPlatform == TargetPlatform.iOS) {
      _settle = Timer(const Duration(milliseconds: 1500), () => _set(palette));
    } else {
      unawaited(_set(palette));
    }
  }

  /// Android forgets nothing, but a restored or cleared app can disagree with
  /// its launcher entry. iOS would show its message, so it is left alone.
  static void syncAtLaunch(AppColorTheme? palette) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(_set(palette));
    }
  }

  static Future<void> _set(AppColorTheme? palette) async {
    try {
      await _channel.invokeMethod<bool>('set', nameOf(palette));
    } on PlatformException catch (error) {
      debugPrint('Could not change the app icon: $error');
    } on MissingPluginException {
      // Tests and headless engines have no icon to change.
    }
  }
}
