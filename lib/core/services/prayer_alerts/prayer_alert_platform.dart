import 'package:flutter/foundation.dart';
import 'package:huda/core/services/prayer_alerts/prayer_alert_settings.dart';

abstract class PrayerAlertPlatform<T> {
  ValueListenable<T?> get applied;

  Future<void> refresh();

  PrayerAlertCapabilities capabilities(T settings);
  PrayerAlertSettings view(T settings);
  T change(T settings, PrayerAlertChange change);

  Future<T> apply(T previous, T next);

  String? warning(T requested, T acknowledged) => null;

  Duration get debounce => const Duration(milliseconds: 300);

  Future<PrayerTestOutcome> sendTest(
    String prayer,
    T settings, {
    required String title,
    required String body,
  });

  Future<void> stopTest();
}
