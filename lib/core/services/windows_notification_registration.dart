import 'package:flutter/services.dart';

class WindowsNotificationIdentity {
  const WindowsNotificationIdentity({
    required this.appName,
    required this.appUserModelId,
    required this.guid,
  });

  final String appName;
  final String appUserModelId;

  final String guid;
}

class WindowsNotificationRegistration {
  WindowsNotificationRegistration({
    MethodChannel? channel,
    this.settings = defaultSettings,
  }) : _channel = channel ?? const MethodChannel(channelName);

  static final shared = WindowsNotificationRegistration();
  static const channelName = 'com.aw.huda/windows_notifications';
  static const appId = 'awr.Huda-IslamicCompanionApp';
  static const defaultSettings = WindowsNotificationIdentity(
    appName: 'Huda',
    appUserModelId: appId,
    guid: 'a8c22b55-049e-422f-b30f-863694de08c8',
  );

  final MethodChannel _channel;
  final WindowsNotificationIdentity settings;
  Future<void>? _registration;

  Future<void> ensureRegistered() async {
    final registration = _registration ??= _channel
        .invokeMethod<void>('register', {
          'appId': settings.appUserModelId,
          'appName': settings.appName,
          'activatorGuid': settings.guid,
        })
        .timeout(const Duration(seconds: 30));
    try {
      await registration;
    } catch (_) {
      if (identical(_registration, registration)) _registration = null;
      rethrow;
    }
  }

  Future<bool> areNotificationsEnabled() async {
    await ensureRegistered();
    final setting = await _channel
        .invokeMethod<int>('settings', {'appId': settings.appUserModelId})
        .timeout(const Duration(seconds: 30));
    return setting == 0;
  }
}
