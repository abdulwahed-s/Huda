import 'package:flutter/foundation.dart';
import 'package:huda/core/notifications/android_reminder_backend.dart';
import 'package:huda/core/notifications/linux_reminder_backend.dart';
import 'package:huda/core/notifications/apple_reminder_backend.dart';
import 'package:huda/core/notifications/reminder_model.dart';
import 'package:huda/core/notifications/windows_reminder_backend.dart';

class ReminderBackendCapabilities {
  const ReminderBackendCapabilities({
    required this.supported,
    this.repeatsAthkar = false,
  });

  final bool supported;

  final bool repeatsAthkar;
}

abstract interface class ReminderBackend {
  ReminderBackendCapabilities get capabilities;

  Future<void> prepare();

  Future<T> session<T>(Future<T> Function() action);

  Future<List<QueuedNotification>> inventory();

  Future<String> scheduleMode();

  Future<ApplyReport> apply(ReminderChanges changes);

  static ReminderBackend forPlatform() {
    if (kIsWeb) return const UnsupportedReminderBackend();
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows => WindowsReminderBackend(),
      TargetPlatform.android => AndroidReminderBackend(),
      TargetPlatform.iOS || TargetPlatform.macOS => AppleReminderBackend(),
      TargetPlatform.linux => LinuxReminderBackend(),
      _ => const UnsupportedReminderBackend(),
    };
  }
}

class UnsupportedReminderBackend implements ReminderBackend {
  const UnsupportedReminderBackend();

  @override
  ReminderBackendCapabilities get capabilities =>
      const ReminderBackendCapabilities(supported: false);

  @override
  Future<void> prepare() async {}

  @override
  Future<T> session<T>(Future<T> Function() action) => action();

  @override
  Future<List<QueuedNotification>> inventory() async => const [];

  @override
  Future<String> scheduleMode() async => 'exactAllowWhileIdle';

  @override
  Future<ApplyReport> apply(ReminderChanges changes) async =>
      ApplyReport(failed: {for (final item in changes.schedule) item.id});
}
