import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/prayer_location_generation.dart';
import 'package:huda/core/services/prayer_location_repository.dart';
import 'package:huda/core/services/prayer_reliability_storage.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_fixtures.dart';

const _legacyPreferences = <String, Object>{
  PrayerTimesCalculator.latKey: '23.588',
  PrayerTimesCalculator.lonKey: '58.383',
  PrayerTimesCalculator.timeZoneIdKey: ' $prayerFixtureZone ',
  PrayerTimesCalculator.locationModeKey: 'manual',
  PrayerTimesCalculator.countryCodeKey: 'OM',
  PrayerLocationRepository.localityKey: ' Muscat ',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(PrayerTimeZoneService.initializeDatabase);

  late Directory directory;
  late AtomicPrayerReliabilityStorage storage;
  late CacheHelper cache;
  late PrayerLocationRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cache = CacheHelper();
    await cache.init();
    directory = await Directory.systemTemp.createTemp('huda-location-test-');
    addTearDown(() => directory.delete(recursive: true));
    storage = await AtomicPrayerReliabilityStorage.create(directory: directory);
    repository = PrayerLocationRepository(
      cacheHelper: cache,
      storage: storage,
      now: () => prayerFixtureTime,
    );
  });

  test(
    'initialize persists absent state when there is no legacy location',
    () async {
      expect((await storage.read()).status, PrayerStorageReadStatus.absent);

      await repository.initialize();

      final saved = await storage.read();
      expect(saved.status, PrayerStorageReadStatus.valid);
      expect(saved.state?.revisionCounter, 0);
      expect(saved.state?.activeLocation, isNull);
      expect(await repository.readCommittedDisplay(), isNull);
    },
  );

  test(
    'initialize migrates the legacy location and repairs its projection',
    () async {
      SharedPreferences.setMockInitialValues(_legacyPreferences);
      await cache.init();
      expect((await storage.read()).status, PrayerStorageReadStatus.absent);

      await repository.initialize();

      final read = await storage.read();
      expect(read.status, PrayerStorageReadStatus.valid);
      final active = read.state!.activeLocation!;
      expect(active.revision, prayerFixtureTime.microsecondsSinceEpoch);
      expect(read.state?.latestIntentRevision, active.revision);
      expect(active.mode, PrayerLocationMode.manual);
      expect(active.source, PrayerLocationSource.migration);
      expect(
        active.timeZoneProvenance,
        PrayerTimeZoneProvenance.legacyApproximate,
      );
      expect(active.timeZoneId, prayerFixtureZone);
      expect(active.latitude, 23.588);
      expect(active.longitude, 58.383);
      expect(active.countryCode, 'OM');
      expect(active.locality, 'Muscat');
      final projection = cache.getDataString(
        key: PrayerLocationRepository.generationProjectionKey,
      );
      expect(jsonDecode(projection!), active.toJson());
    },
  );

  test(
    'initialize tolerates a legacy latitude stored with the wrong type',
    () async {
      SharedPreferences.setMockInitialValues({
        ..._legacyPreferences,
        PrayerTimesCalculator.latKey: true,
      });
      await cache.init();

      await repository.initialize();

      final read = await storage.read();
      expect(read.status, PrayerStorageReadStatus.valid);
      expect(read.state?.activeLocation, isNull);
    },
  );

  test(
    'saveDisplay rejects older location/display revisions and stale expectations',
    () async {
      final state = prayerState(revision: 2);
      final location = state.activeLocation!;
      await storage.write(state);
      final newer = prayerDisplay(location, revision: 7);
      expect(
        await repository.saveDisplay(newer, expectedDisplayRevision: 2),
        isTrue,
      );

      expect(
        await repository.saveDisplay(
          prayerDisplay(prayerLocation(), revision: 8),
        ),
        isFalse,
      );
      expect(
        await repository.saveDisplay(prayerDisplay(location, revision: 6)),
        isFalse,
      );
      expect(
        await repository.saveDisplay(
          prayerDisplay(location, revision: 8),
          expectedDisplayRevision: 2,
        ),
        isFalse,
      );

      expect(
        (await repository.readCommittedDisplay())?.toJson(),
        newer.toJson(),
      );
      final projection = cache.getDataString(
        key: PrayerLocationRepository.displayProjectionKey,
      );
      expect(jsonDecode(projection!), newer.toJson());
    },
  );

  test(
    'readCommittedDisplay reads while another instance holds ownership',
    () async {
      final state = prayerState();
      await storage.write(state);
      final other = await AtomicPrayerReliabilityStorage.create(
        directory: directory,
      );
      final acquired = Completer<void>();
      final release = Completer<void>();
      final owner = other.runExclusive(() async {
        acquired.complete();
        await release.future;
      });

      await acquired.future;
      try {
        final display = await repository.readCommittedDisplay().timeout(
          const Duration(seconds: 2),
        );
        expect(display?.toJson(), state.displaySnapshot!.toJson());
      } finally {
        release.complete();
        await owner;
      }
    },
  );
}
