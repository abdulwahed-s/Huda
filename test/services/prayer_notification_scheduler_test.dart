// Reconcile uses the verified active or staged location and the saved
// calculation and delivery settings. It plans future alerts in the location
// zone and reserves room for unrelated notifications. Under storage ownership
// it journals the desired events before changing the queue, then verifies
// readback before committing revisions, coverage and the widget projection.
// Recovery diffs the journal against OS readback and suppresses elapsed IDs.
// An incomplete operation must leave the previous committed coverage intact.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/notifications/pending_notification.dart';
import 'package:huda/core/services/notification_capacity_policy.dart';
import 'package:huda/core/services/prayer_display_snapshot.dart';
import 'package:huda/core/services/prayer_location_generation.dart';
import 'package:huda/core/services/prayer_location_repository.dart';
import 'package:huda/core/services/prayer_notification_gateway.dart';
import 'package:huda/core/services/prayer_notification_models.dart';
import 'package:huda/core/services/prayer_notification_scheduler.dart';
import 'package:huda/core/services/prayer_push_service.dart';
import 'package:huda/core/services/prayer_reconciliation_state.dart';
import 'package:huda/core/services/prayer_reliability_storage.dart';
import 'package:huda/core/services/prayer_schedule_configuration.dart';
import 'package:huda/core/services/windows_prayer_experience.dart';
import 'package:prayer_time_plus/prayer_time_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CacheHelper cache;
  late InMemoryPrayerReliabilityStorage storage;
  late PrayerLocationRepository repository;
  late _Gateway gateway;
  late DateTime now;
  late List<int> publications;

  PrayerNotificationScheduler scheduler({
    HudaNotificationPlatform platform = HudaNotificationPlatform.macos,
    PrayerLocationRepository? locationRepository,
  }) => PrayerNotificationScheduler(
    cacheHelper: cache,
    notifications: gateway,
    capacityPolicy: NotificationCapacityPolicy.forPlatform(platform),
    pushSynchronizer: _Push(),
    locationRepository: locationRepository ?? repository,
    now: () => now,
    widgetPublisher:
        ({
          required generation,
          required scheduleRevision,
          required publicationRevision,
          required configurationSignature,
        }) async => publications.add(scheduleRevision),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cache = CacheHelper();
    await cache.init();
    storage = InMemoryPrayerReliabilityStorage(initialState: prayerState());
    repository = PrayerLocationRepository(cacheHelper: cache, storage: storage);
    gateway = _Gateway();
    now = prayerFixtureTime;
    publications = [];
  });

  test(
    'first reconcile commits verified events, then keeps matching alerts',
    () async {
      final service = scheduler();
      final first = await service.reconcile();
      final committed = storage.state!;
      expect(first.status, PrayerScheduleStatus.scheduled);
      expect(first.scheduledCount, 50);
      expect(first.pendingCount, gateway.pending.length);
      expect(committed.journal, isNull);
      expect(
        committed.committedEvents.map((event) => event.id),
        gateway.pending.keys,
      );
      expect(
        committed.acknowledgedCoverageUntilUtc,
        committed.committedEvents.last.scheduledInstantUtc,
      );
      expect(publications, [committed.scheduleRevision]);

      final second = await service.reconcile();
      expect(second.status, PrayerScheduleStatus.upToDate);
      expect(second.scheduledCount, 0);
      expect(gateway.attempts, first.scheduledCount);
      expect(gateway.cancelled, isEmpty);
      expect(storage.state!.scheduleRevision, committed.scheduleRevision);
      expect(publications, [committed.scheduleRevision]);
    },
  );

  test(
    'changed calculation and per-prayer settings replace the affected plan',
    () async {
      final service = scheduler(platform: HudaNotificationPlatform.windows);
      await service.reconcile();
      final before = storage.state!;
      final oldFajr = before.committedEvents.firstWhere(
        (event) => event.prayer == Prayer.fajr,
      );
      const delivery = WindowsPrayerExperience(
        configured: true,
        mode: WindowsPrayerReminderMode.adhan,
        reciterId: 'test-reciter',
        overrides: {'dhuhr': WindowsPrayerOverride(off: true)},
      );
      await cache.saveData(
        key: WindowsPrayerExperience.preferencesKey,
        value: jsonEncode(delivery.toMap()),
      );
      await repository.saveDisplay(
        before.displaySnapshot!.withSettings(
          method: 'karachi',
          madhab: 'hanafi',
          offsets: {'fajr': 23},
        ),
      );

      final result = await service.reconcile();
      final after = storage.state!;
      expect(result.status, PrayerScheduleStatus.scheduled);
      expect(after.scheduleRevision, greaterThan(before.scheduleRevision));
      expect(after.committedConfiguration!.methodToken, 'karachi');
      expect(after.committedConfiguration!.madhabToken, 'hanafi');
      expect(after.committedConfiguration!.offsets['fajr'], 23);
      expect(
        after.committedConfiguration!.windowsExperience!.reciterId,
        'test-reciter',
      );
      expect(
        after.committedEvents.any((event) => event.prayer == Prayer.dhuhr),
        isFalse,
      );
      final newFajr = after.committedEvents.firstWhere(
        (event) => event.id == oldFajr.id,
      );
      expect(newFajr.scheduledInstantUtc, isNot(oldFajr.scheduledInstantUtc));
      expect(
        gateway.cancelled,
        contains(
          before.committedEvents
              .firstWhere((event) => event.prayer == Prayer.dhuhr)
              .id,
        ),
      );
    },
  );

  test(
    'activates a staged timezone and keeps the preceding day’s after-midnight Isha',
    () async {
      final service = scheduler();
      await service.reconcile();
      final old = storage.state!;
      now = DateTime.utc(2026, 6, 21, 22, 30);
      final revision = await repository.beginIntent(PrayerLocationMode.manual);
      final oslo = PrayerLocationGeneration(
        revision: revision!,
        mode: PrayerLocationMode.manual,
        latitude: 59.9139,
        longitude: 10.7522,
        timeZoneId: 'Europe/Oslo',
        timeZoneProvenance: PrayerTimeZoneProvenance.coordinateResolved,
        capturedAtUtc: now,
        committedAtUtc: now,
        source: PrayerLocationSource.explicit,
        countryCode: 'NO',
      );
      expect(await repository.stageCandidate(oslo), isTrue);
      await repository.saveDisplay(
        prayerDisplay(oslo, revision: revision).withSettings(
          method: 'muslimWorldLeague',
          highLatitude: 'middleOfTheNight',
          offsets: {'isha': 2},
        ),
      );
      gateway.timeZoneName = oslo.timeZoneId;
      expect(
        (await service.activateCandidate(
          candidate: oslo,
          reason: 'travel',
        )).status,
        PrayerScheduleStatus.scheduled,
      );
      final first = storage.state!.committedEvents.firstWhere(
        (event) => event.prayer == Prayer.isha,
      );
      expect(storage.state!.activeLocation!.timeZoneId, oslo.timeZoneId);
      expect(storage.state!.pendingCandidate, isNull);
      expect(first.prayer, Prayer.isha);
      expect(first.scheduledInstantUtc, DateTime.utc(2026, 6, 21, 23, 21));
      expect(first.scheduledTime.day, 22);
      expect(
        gateway.pending.keys.toSet().intersection(
          old.committedEvents.map((event) => event.id).toSet(),
        ),
        isEmpty,
      );

      gateway.pending.remove(first.id);
      now = first.scheduledInstantUtc.add(const Duration(minutes: 1));
      await service.reconcile();
      expect(
        storage.state!.occurrenceHistory.map((record) => record.occurrenceId),
        contains(first.id),
      );
      expect(gateway.pending, isNot(contains(first.id)));
      expect(
        storage.state!.committedEvents.first.scheduledInstantUtc.isAfter(now),
        isTrue,
      );
    },
  );

  for (final platform in [
    HudaNotificationPlatform.ios,
    HudaNotificationPlatform.macos,
  ]) {
    test(
      '${platform.name} shares its 60 slots with unrelated alerts',
      () async {
        for (var id = 1; id <= 57; id++) {
          gateway.pending[id] = PendingNotification(id, null, null, null);
        }
        final result = await scheduler(platform: platform).reconcile();
        expect(result.status, PrayerScheduleStatus.scheduled);
        expect(result.pendingCount, 3);
        expect(gateway.pending, hasLength(60));
        expect(gateway.cancelled, isEmpty);
      },
    );
  }

  for (final throwsAfterAcceptance in [false, true]) {
    test(
      'partial apply (accepted before throw: $throwsAfterAcceptance) resumes from the journal',
      () async {
        final service = scheduler();
        gateway.failAt = 3;
        gateway.throwAfterAccepting = throwsAfterAcceptance;
        final failed = await service.reconcile();
        final interrupted = storage.state!;
        final journal = interrupted.journal!;
        final acceptedBeforeRetry = gateway.pending.length;
        expect(failed.status, PrayerScheduleStatus.degraded);
        expect(failed.isSuccess, isFalse);
        expect(failed.coverageUntil, isNull);
        expect(
          failed.message,
          startsWith(
            throwsAfterAcceptance ? 'schedule-uncertain:' : 'schedule-failed:',
          ),
        );
        expect(
          interrupted.workflowIssues,
          contains(PrayerWorkflowIssue.notifications),
        );
        expect(interrupted.committedEvents, isEmpty);
        expect(publications, isEmpty);
        expect(journal.phase, PrayerReconciliationPhase.degraded);
        expect(
          journal.completedOrUncertainOperations,
          hasLength(throwsAfterAcceptance ? 1 : 0),
        );

        final recreatedStorage = InMemoryPrayerReliabilityStorage(
          initialState: PrayerReliabilityState.tryParse(
            jsonDecode(jsonEncode(interrupted.toJson())),
          )!,
        );
        final recreated = scheduler(
          locationRepository: PrayerLocationRepository(
            cacheHelper: cache,
            storage: recreatedStorage,
          ),
        );
        gateway.failAt = null;
        final retried = await recreated.reconcile();
        expect(retried.status, PrayerScheduleStatus.scheduled);
        expect(
          retried.scheduledCount,
          journal.desiredEvents.length - acceptedBeforeRetry,
        );
        expect(
          recreatedStorage.state!.scheduleRevision,
          journal.scheduleRevision,
        );
        expect(recreatedStorage.state!.journal, isNull);
        expect(
          recreatedStorage.state!.workflowIssues,
          isNot(contains(PrayerWorkflowIssue.notifications)),
        );
        expect(publications, [journal.scheduleRevision]);
      },
    );
  }

  test(
    'truncated journal recovers the backup, but two corrupt copies fail closed',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'huda-scheduler-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final atomic = await AtomicPrayerReliabilityStorage.create(
        directory: directory,
        useValidationWorker: false,
      );
      final service = scheduler(
        locationRepository: PrayerLocationRepository(
          cacheHelper: cache,
          storage: atomic,
        ),
      );
      await atomic.write(prayerState());
      await atomic.write(prayerState());
      final primary = File(
        '${directory.path}/${AtomicPrayerReliabilityStorage.fileName}',
      );
      final backup = File('${primary.path}.backup');
      await primary.writeAsString('{"schemaVersion":1,"journal":');
      expect(
        (await service.reconcile()).status,
        PrayerScheduleStatus.scheduled,
      );
      expect((await atomic.read()).status, PrayerStorageReadStatus.valid);

      final attempts = gateway.attempts;
      await primary.writeAsString('{"journal":');
      await backup.writeAsString('invalid');
      final result = await service.reconcile();
      expect(result.status, PrayerScheduleStatus.failed);
      expect(result.message, PrayerScheduleResult.localFailureMessage);
      expect(gateway.attempts, attempts);
    },
  );

  test(
    'a live external owner timing out leaves pending notifications untouched',
    () {
      final held = _HeldStorage(storage);
      final service = scheduler(
        locationRepository: PrayerLocationRepository(
          cacheHelper: cache,
          storage: held,
        ),
      );
      fakeAsync((clock) {
        PrayerScheduleResult? result;
        unawaited(service.reconcile().then((value) => result = value));
        clock.flushMicrotasks();
        expect(result, isNull);
        clock.elapse(const Duration(seconds: 3));
        expect(result?.status, PrayerScheduleStatus.failed);
        expect(result?.message, PrayerScheduleResult.localFailureMessage);
        expect(gateway.attempts, 0);
        expect(publications, isEmpty);
      });
    },
  );

  test('an abandoned lock record does not prevent scheduling', () async {
    final directory = await Directory.systemTemp.createTemp(
      'huda-abandoned-lock-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final atomic = await AtomicPrayerReliabilityStorage.create(
      directory: directory,
      staleLockAge: Duration.zero,
      useValidationWorker: false,
    );
    await atomic.write(prayerState());
    final lock = File(
      '${directory.path}/${AtomicPrayerReliabilityStorage.fileName}.lock',
    );
    await lock.writeAsString('');
    await lock.setLastModified(DateTime.utc(2000));
    final service = scheduler(
      locationRepository: PrayerLocationRepository(
        cacheHelper: cache,
        storage: atomic,
      ),
    );
    expect((await service.reconcile()).status, PrayerScheduleStatus.scheduled);
  });
}

class _Gateway implements PrayerNotificationGateway {
  final pending = <int, PendingNotification>{};
  final cancelled = <int>{};
  int attempts = 0;
  int? failAt;
  bool throwAfterAccepting = false;

  @override
  String timeZoneName = prayerFixtureZone;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> areNotificationsAllowed() async => true;

  @override
  Future<bool> canScheduleExactNotifications() async => true;

  @override
  Future<String> refreshTimeZone() async => timeZoneName;

  @override
  Future<String> schedulingCapabilitySignature() async => 'exact';

  @override
  Future<List<PendingNotification>> pendingNotificationRequests() async =>
      pending.values.toList();

  @override
  Future<bool> schedulePrayerEvent(
    PrayerNotificationEvent event, {
    bool? allowExact,
  }) async {
    attempts++;
    if (attempts == failAt && !throwAfterAccepting) return false;
    pending[event.id] = PendingNotification(
      event.id,
      null,
      null,
      event.payload,
    );
    if (attempts == failAt) {
      throw StateError('Connection lost after acceptance');
    }
    return true;
  }

  @override
  Future<void> cancelNotifications(Iterable<int> ids) async {
    for (final id in ids) {
      cancelled.add(id);
      pending.remove(id);
    }
  }
}

class _Push implements PrayerPushSynchronizer {
  @override
  Future<PrayerPushSyncResult> syncFallback({
    required DateTime? localCoverageUntil,
    required String timeZoneName,
    required String reason,
    int locationRevision = 0,
    int scheduleRevision = 0,
    String configurationSignature = '',
    PrayerScheduleConfiguration? configuration,
    Set<int> suppressedOccurrenceIds = const {},
  }) async => PrayerPushSyncResult(
    PrayerPushSyncStatus.acknowledged,
    acceptedLocationRevision: locationRevision,
    acceptedScheduleRevision: scheduleRevision,
    ownershipUntilUtc: localCoverageUntil,
  );

  @override
  Future<PrayerPushSyncResult> disable({
    required String reason,
    int locationRevision = 0,
    int scheduleRevision = 0,
  }) async => const PrayerPushSyncResult(PrayerPushSyncStatus.unsupported);
}

class _HeldStorage implements PrayerReliabilityStorage {
  _HeldStorage(this.delegate);
  final InMemoryPrayerReliabilityStorage delegate;

  @override
  Future<T> runExclusive<T>(Future<T> Function() action) => Future.delayed(
    const Duration(seconds: 1),
    () => throw TimeoutException(
      'Timed out waiting for prayer scheduling ownership',
    ),
  );

  @override
  Future<PrayerStorageRead> read() => delegate.read();

  @override
  Future<void> write(PrayerReliabilityState state) => delegate.write(state);
}
