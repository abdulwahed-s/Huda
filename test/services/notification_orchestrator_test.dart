import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/notifications/notification_orchestrator.dart';
import 'package:huda/core/notifications/reminder_backend.dart';
import 'package:huda/core/notifications/reminder_model.dart';
import 'package:huda/core/services/notification_capacity_policy.dart';
import 'package:huda/core/services/notification_ids.dart';
import 'package:huda/core/services/reminder_notification_content.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class _Queue implements ReminderBackend {
  final pending = <int, QueuedNotification>{};
  final batches = <ReminderChanges>[];

  @override
  ReminderBackendCapabilities get capabilities =>
      const ReminderBackendCapabilities(supported: true, repeatsAthkar: true);
  @override
  Future<void> prepare() async {}
  @override
  Future<T> session<T>(Future<T> Function() action) => action();
  @override
  Future<List<QueuedNotification>> inventory() async => pending.values.toList();
  @override
  Future<String> scheduleMode() async => 'exactAllowWhileIdle';
  @override
  Future<ApplyReport> apply(ReminderChanges changes) async {
    batches.add(changes);
    for (final id in changes.cancel) {
      pending.remove(id);
    }
    for (final item in changes.schedule) {
      pending[item.id] = QueuedNotification(
        id: item.id,
        title: item.title,
        body: item.body,
        payload: item.payload,
        instantUtc: item.at.toUtc(),
      );
    }
    return const ApplyReport();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<NotificationOrchestrator> create(
    _Queue queue,
    HudaNotificationPlatform platform,
    Map<String, Object> prefs,
  ) async {
    SharedPreferences.setMockInitialValues(prefs);
    final cache = CacheHelper();
    await cache.init();
    final orchestrator = NotificationOrchestrator(
      cache: cache,
      backend: queue,
      policy: NotificationCapacityPolicy.forPlatform(platform),
      now: () => tz.TZDateTime.utc(2026, 1, 15, 12),
      content: () async => ReminderNotificationContent.of(
        lookupAppLocalizations(const Locale('en')),
      ),
      calendarReminders: () async => [],
      onPrayerCapacityChanged: (_) async {},
      onAthkarScheduled: (_, _) async {},
      reshuffleWhileRunning: false,
    );
    addTearDown(orchestrator.dispose);
    return orchestrator;
  }

  test(
    'sync replaces owned reminders and is idempotent on the same inventory',
    () async {
      final queue = _Queue();
      const foreign = 920;
      queue.pending[foreign] = const QueuedNotification(id: foreign);
      queue.pending[NotificationIds.checklistReminder] =
          const QueuedNotification(id: NotificationIds.checklistReminder);
      final service = await create(queue, HudaNotificationPlatform.ios, {
        'quranReminder': true,
        'quranReminderTime': '19:30',
      });

      await service.syncNow('test');
      final batch = queue.batches.single;
      expect(batch.cancel, {NotificationIds.checklistReminder});
      final quran = batch.schedule.single;
      expect(quran.id, NotificationIds.quranReminder);
      expect(quran.at, tz.TZDateTime.utc(2026, 1, 15, 19, 30));
      expect(queue.pending, contains(foreign));
      await service.syncNow('repeat');
      expect(queue.batches, hasLength(1));
    },
  );

  for (final platform in [
    HudaNotificationPlatform.ios,
    HudaNotificationPlatform.macos,
  ]) {
    test(
      '${platform.name} preserves prayer capacity in a nearly full queue',
      () async {
        final queue = _Queue();
        for (var i = 0; i < 17; i++) {
          queue.pending[8000 + i] = QueuedNotification(id: 8000 + i);
        }
        final service = await create(queue, platform, {
          'quranReminder': true,
          'randomAthkar': true,
          'randomAthkarFrequency': 10,
        });

        final result = await service.syncNow('nearly full');

        expect(queue.batches.single.schedule.map((it) => it.id), [
          NotificationIds.quranReminder,
        ]);
        expect(
          queue.pending,
          hasLength(18),
        ); // 60 total with 42 reserved for prayers.
        expect(result.athkarIncomplete, isTrue);
      },
    );
  }
}
