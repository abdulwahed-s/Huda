import 'package:flutter/foundation.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/core/services/windows_notification_registration.dart';

Future<void> prepareReminderNotifications() async {
  await PrayerTimeZoneService.refreshLocalTimeZone();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
    await WindowsNotificationRegistration.shared.ensureRegistered();
  }
}
