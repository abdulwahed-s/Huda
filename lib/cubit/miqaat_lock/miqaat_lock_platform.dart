import 'dart:io';

import 'package:flutter/foundation.dart';

enum MiqaatLockPlatform {
  android,
  ios,
  other;

  @visibleForTesting
  static MiqaatLockPlatform? debugOverride;

  static MiqaatLockPlatform get current =>
      debugOverride ??
      (Platform.isAndroid
          ? android
          : Platform.isIOS
          ? ios
          : other);
}
