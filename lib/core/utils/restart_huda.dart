import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:restart_app/restart_app.dart';

const _diagnostics = MethodChannel('com.aw.huda/diagnostics');

/// The Linux runner invalidates the monitored build at the exec boundary.
Future<bool> restartHuda() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) {
    // Android must end the process: audio_service keeps one cached Flutter
    // engine per process, so a new activity alone reattaches to the same
    // Dart state and shows the same screen again.
    final result = await Restart.restartApp(
      forceKill: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
    );
    return result.success;
  }
  try {
    return await _diagnostics.invokeMethod<bool>('restartApp') ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}
