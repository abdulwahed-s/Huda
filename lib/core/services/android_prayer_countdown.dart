import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PrayerCountdownStyle { progress, timetable, minimal }

@immutable
class PrayerCountdownSettings {
  const PrayerCountdownSettings({
    this.enabled = true,
    this.style = PrayerCountdownStyle.progress,
    this.lockScreen = true,
    this.showSunrise = true,
    this.liveUpdate = false,
  });

  final bool enabled;
  final PrayerCountdownStyle style;
  final bool lockScreen;

  final bool showSunrise;

  final bool liveUpdate;

  PrayerCountdownSettings copyWith({
    bool? enabled,
    PrayerCountdownStyle? style,
    bool? lockScreen,
    bool? showSunrise,
    bool? liveUpdate,
  }) => PrayerCountdownSettings(
    enabled: enabled ?? this.enabled,
    style: style ?? this.style,
    lockScreen: lockScreen ?? this.lockScreen,
    showSunrise: showSunrise ?? this.showSunrise,
    liveUpdate: liveUpdate ?? this.liveUpdate,
  );
}

@immutable
class PrayerCountdownStatus {
  const PrayerCountdownStatus({
    required this.posted,
    required this.notificationsAllowed,
    required this.channelBlocked,
    required this.hasLocation,
    required this.liveUpdateSupported,
    required this.liveUpdateAllowed,
  });

  factory PrayerCountdownStatus.fromMap(Map<Object?, Object?> map) =>
      PrayerCountdownStatus(
        posted: map['posted'] == true,
        notificationsAllowed: map['notificationsAllowed'] != false,
        channelBlocked: map['channelBlocked'] == true,
        hasLocation: map['hasLocation'] == true,
        liveUpdateSupported: map['liveUpdateSupported'] == true,
        liveUpdateAllowed: map['liveUpdateAllowed'] == true,
      );

  final bool posted;
  final bool notificationsAllowed;
  final bool channelBlocked;
  final bool hasLocation;
  final bool liveUpdateSupported;
  final bool liveUpdateAllowed;
}

enum PrayerCountdownSettingsTarget { app, channel, liveUpdate }

abstract final class AndroidPrayerCountdown {
  static const _channel = MethodChannel('com.aw.huda/prayer_countdown');

  static const enabledKey = 'persistent_prayer_countdown_enabled';
  static const styleKey = 'prayer_countdown_style';
  static const lockScreenKey = 'prayer_countdown_lock_screen';
  static const showSunriseKey = 'prayer_countdown_show_sunrise';
  static const liveUpdateKey = 'prayer_countdown_live_update';

  static Future<PrayerCountdownSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    const defaults = PrayerCountdownSettings();
    final style = prefs.getString(styleKey);
    return PrayerCountdownSettings(
      enabled: prefs.getBool(enabledKey) ?? defaults.enabled,
      style: PrayerCountdownStyle.values.firstWhere(
        (value) => value.name == style,
        orElse: () => defaults.style,
      ),
      lockScreen: prefs.getBool(lockScreenKey) ?? defaults.lockScreen,
      showSunrise: prefs.getBool(showSunriseKey) ?? defaults.showSunrise,
      liveUpdate: prefs.getBool(liveUpdateKey) ?? defaults.liveUpdate,
    );
  }

  static Future<PrayerCountdownStatus> save(
    PrayerCountdownSettings settings,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(enabledKey, settings.enabled);
    await prefs.setString(styleKey, settings.style.name);
    await prefs.setBool(lockScreenKey, settings.lockScreen);
    await prefs.setBool(showSunriseKey, settings.showSunrise);
    await prefs.setBool(liveUpdateKey, settings.liveUpdate);
    return refresh();
  }

  static Future<PrayerCountdownStatus> refresh() => _status('apply');

  static Future<PrayerCountdownStatus> status() => _status('status');

  static Future<bool> openSettings(
    PrayerCountdownSettingsTarget target,
  ) async =>
      await _channel.invokeMethod<bool>('openSettings', {
        'target': target.name,
      }) ??
      false;

  static Future<PrayerCountdownStatus> _status(String method) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(method);
    return PrayerCountdownStatus.fromMap(map ?? const {});
  }
}
