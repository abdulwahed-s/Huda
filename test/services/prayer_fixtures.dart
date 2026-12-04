import 'package:huda/core/services/prayer_display_snapshot.dart';
import 'package:huda/core/services/prayer_location_generation.dart';
import 'package:huda/core/services/prayer_reconciliation_state.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';

final prayerFixtureTime = DateTime.utc(2026, 1, 15, 12);
const prayerFixtureZone = 'Asia/Muscat';

PrayerLocationGeneration prayerLocation({int revision = 1}) =>
    PrayerLocationGeneration(
      revision: revision,
      mode: PrayerLocationMode.manual,
      latitude: 23.588,
      longitude: 58.383,
      timeZoneId: prayerFixtureZone,
      timeZoneProvenance: PrayerTimeZoneProvenance.coordinateResolved,
      countryCode: 'OM',
      locality: 'Muscat',
      capturedAtUtc: prayerFixtureTime,
      committedAtUtc: prayerFixtureTime,
      source: PrayerLocationSource.explicit,
    );

PrayerDisplaySnapshot prayerDisplay(
  PrayerLocationGeneration location, {
  required int revision,
}) => PrayerDisplaySnapshot(
  location: location,
  method: PrayerTimesCalculator.defaultMethodToken,
  madhab: PrayerTimesCalculator.defaultMadhabToken,
  highLatitude: PrayerTimesCalculator.defaultHighLatitudeToken,
  angles: CustomPrayerAngles.defaults,
  offsets: const {'fajr': 2},
  revision: revision,
);

PrayerReliabilityState prayerState({int revision = 1}) {
  final location = prayerLocation(revision: revision);
  return PrayerReliabilityState(
    revisionCounter: revision,
    latestIntentRevision: revision,
    latestIntentMode: location.mode,
    activeLocation: location,
    displaySnapshot: prayerDisplay(location, revision: revision),
  );
}
