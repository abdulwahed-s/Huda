import 'dart:async';

import 'package:huda/core/services/prayer_alerts/prayer_alert_settings.dart';
import 'package:huda/core/services/prayer_notification_models.dart';
import 'package:huda/core/services/prayer_notification_scheduler.dart';
import 'package:huda/core/services/service_locator.dart';

Future<void> reconcilePrayerAlerts(String reason) async {
  final PrayerScheduleResult result;
  try {
    result = await getIt<PrayerNotificationScheduler>().reconcile(
      reason: reason,
      force: true,
    );
  } catch (error) {
    throw PrayerAlertApplyException(
      PrayerAlertSaveFailure.scheduleFailed,
      error,
    );
  }
  final waitingForLocation =
      result.status == PrayerScheduleStatus.deferred &&
      result.message == PrayerNotificationScheduler.verificationPendingMessage;
  if (!result.isSuccess &&
      !waitingForLocation &&
      result.status != PrayerScheduleStatus.degraded &&
      result.status != PrayerScheduleStatus.locationUnavailable) {
    throw PrayerAlertApplyException(
      PrayerAlertSaveFailure.scheduleFailed,
      result.message,
    );
  }
}

class DelayedPrayerTest {
  Timer? _timer;
  Completer<bool>? _waiting;

  Future<bool> wait([Duration delay = const Duration(seconds: 10)]) {
    cancel();
    final waiting = _waiting = Completer<bool>();
    _timer = Timer(delay, () {
      if (!waiting.isCompleted) waiting.complete(true);
    });
    return waiting.future;
  }

  void cancel() {
    _timer?.cancel();
    final waiting = _waiting;
    if (waiting != null && !waiting.isCompleted) waiting.complete(false);
    _waiting = null;
  }
}

int clampBefore(int minutes, List<int> options) =>
    options.contains(minutes) ? minutes : 0;
