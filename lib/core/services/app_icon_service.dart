import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/theme/app_colors.dart';

class AppIconService {
  AppIconService._();

  static const _channel = MethodChannel('com.aw.huda/app_icon');

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static String nameOf(AppColorTheme? palette) =>
      palette == null || palette == AppColorTheme.ink ? 'huda' : palette.name;

  static Timer? _settle;

  static void apply(AppColorTheme? palette, {bool settle = false}) {
    if (!isSupported) return;
    _settle?.cancel();
    if (settle && defaultTargetPlatform == TargetPlatform.iOS) {
      _settle = Timer(const Duration(milliseconds: 1500), () => _set(palette));
    } else {
      unawaited(_set(palette));
    }
  }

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
    }
  }
}
