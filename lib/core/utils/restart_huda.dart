import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:restart_app/restart_app.dart';

const _diagnostics = MethodChannel('com.aw.huda/diagnostics');

/// The Linux runner invalidates the monitored build at the exec boundary.
Future<bool> restartHuda() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) {
    return Restart.restartApp();
  }
  try {
    return await _diagnostics.invokeMethod<bool>('restartApp') ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}
