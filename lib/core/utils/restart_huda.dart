import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:restart_app/restart_app.dart';

const _diagnostics = MethodChannel('com.aw.huda/diagnostics');

Future<bool> restartHuda() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) {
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
