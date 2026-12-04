import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/prayer_display_snapshot.dart';
import 'package:huda/core/services/prayer_location_coordinator.dart';
import 'package:huda/core/services/prayer_location_generation.dart';
import 'package:huda/core/services/prayer_location_repository.dart';
import 'package:huda/core/services/prayer_notification_models.dart';
import 'package:huda/core/services/prayer_reliability_storage.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_fixtures.dart';

class _Activator implements PrayerLocationActivator {
  PrayerLocationGeneration? received;
  PrayerScheduleStatus status = PrayerScheduleStatus.upToDate;

  @override
  Future<PrayerScheduleResult> activateCandidate({
    required PrayerLocationGeneration candidate,
    required String reason,
  }) async {
    received = candidate;
    return PrayerScheduleResult(status: status);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Activator activator;
  late PrayerLocationCoordinator coordinator;
  late PrayerLocationRepository repository;
  late List<PrayerDisplaySnapshot> published;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      PrayerTimesCalculator.methodKey: 'muslimWorldLeague',
    });
    final cache = CacheHelper();
    await cache.init();
    repository = PrayerLocationRepository(
      cacheHelper: cache,
      storage: InMemoryPrayerReliabilityStorage(),
      now: () => prayerFixtureTime,
    );
    activator = _Activator();
    published = [];
    coordinator = PrayerLocationCoordinator(
      cacheHelper: cache,
      repository: repository,
      activator: activator,
      timeZoneResolver: (_, _, _) async => prayerFixtureZone,
      metadataResolver: (_, _) async => const PrayerLocationMetadata(),
      onDisplay: (display) async => published.add(display),
      now: () => prayerFixtureTime,
    );
  });

  PrayerLocationFix fix({
    double latitude = 23.58,
    double? accuracy = 20,
    Duration age = Duration.zero,
  }) => PrayerLocationFix(
    latitude: latitude,
    longitude: 58.38,
    accuracyMeters: accuracy,
    capturedAtUtc: prayerFixtureTime.subtract(age),
  );

  test(
    'invalid, stale and inaccurate fixes leave storage and scheduling untouched',
    () async {
      for (final (location, expected) in [
        (fix(latitude: double.nan), PrayerLocationUpdateStatus.rejectedInvalid),
        (
          fix(age: const Duration(minutes: 31)),
          PrayerLocationUpdateStatus.rejectedStale,
        ),
        (fix(accuracy: 5001), PrayerLocationUpdateStatus.rejectedInaccurate),
      ]) {
        final result = await coordinator.submit(
          fix: location,
          mode: PrayerLocationMode.automatic,
          source: PrayerLocationSource.foreground,
          reason: 'test',
        );
        expect(result.status, expected);
      }
      expect(published, isEmpty);
      expect(activator.received, isNull);
      expect((await repository.readState()).revisionCounter, 0);
    },
  );

  test(
    'an explicit manual fix publishes before reporting degraded scheduling',
    () async {
      activator.status = PrayerScheduleStatus.degraded;
      final result = await coordinator.submit(
        fix: fix(latitude: 23.0),
        mode: PrayerLocationMode.manual,
        source: PrayerLocationSource.explicit,
        reason: 'test',
        explicitUserAction: true,
        suppliedMetadata: const PrayerLocationMetadata(
          locality: 'Oman',
          lookupSucceeded: true,
        ),
      );

      expect(result.status, PrayerLocationUpdateStatus.degraded);
      expect(activator.received?.revision, result.generation?.revision);
      expect(activator.received?.timeZoneId, prayerFixtureZone);
      expect(
        published.last.issues,
        contains(PrayerWorkflowIssue.notifications),
      );
      expect(
        (await repository.readCommittedDisplay())?.location.revision,
        result.generation?.revision,
      );
    },
  );
}
