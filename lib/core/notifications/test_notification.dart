import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:huda/core/notifications/notification_orchestrator.dart';
import 'package:huda/core/notifications/notification_permissions.dart';
import 'package:huda/core/notifications/reminder_model.dart';
import 'package:huda/core/services/linux_prayer_tray_bridge.dart';
import 'package:huda/core/services/notification_ids.dart';
import 'package:timezone/timezone.dart' as tz;

enum TestNotificationOutcome {
  scheduled,

  mayBeLate,

  notificationsOff,

  serviceNotRunning,

  failed,
}

abstract final class TestNotification {
  static const delay = Duration(seconds: 10);
  static const payloadTag = 'huda-test-v1';

  static Future<TestNotificationOutcome> send({
    required String title,
    required String body,
    NotificationOrchestrator? orchestrator,
    @visibleForTesting TargetPlatform? platform,
    @visibleForTesting bool Function()? linuxServiceRunning,
    @visibleForTesting Future<bool> Function()? notificationsEnabled,
    @visibleForTesting Future<bool> Function()? exactAlarms,
    @visibleForTesting DateTime Function()? now,
  }) async {
    try {
      final target = platform ?? defaultTargetPlatform;
      if (target == TargetPlatform.linux) {
        final running =
            linuxServiceRunning?.call() ??
            LinuxPrayerTrayBridge.status.value.serviceAvailable;
        if (!running) return TestNotificationOutcome.serviceNotRunning;
      } else if (!await (notificationsEnabled ??
          NotificationPermissions.areEnabled)()) {
        return TestNotificationOutcome.notificationsOff;
      }
      final exact = await (exactAlarms ??
          NotificationPermissions.canScheduleExact)();
      final at = (now?.call() ?? DateTime.now()).add(delay);
      final accepted = await (orchestrator ?? NotificationOrchestrator.shared)
          .scheduleOnce(
            PlannedNotification(
              id: NotificationIds.testNotification,
              category: ReminderCategory.reminder,
              style: ReminderStyle.dailyReminder,
              title: title,
              body: body,
              payload: jsonEncode([payloadTag, at.millisecondsSinceEpoch]),
              at: tz.TZDateTime.from(at, tz.local),
              repeat: NotificationRepeat.none,
            ),
          );
      if (!accepted) return TestNotificationOutcome.failed;
      return exact
          ? TestNotificationOutcome.scheduled
          : TestNotificationOutcome.mayBeLate;
    } catch (error) {
      debugPrint('Test notification failed: $error');
      return TestNotificationOutcome.failed;
    }
  }
}
