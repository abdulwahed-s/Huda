import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/services/prayer_zone_countries.dart';
import 'package:huda/core/utils/version_utils.dart';
import 'package:huda/data/models/home/home_preferences.dart';

void main() {
  test(
    'Home falls back for missing, unknown and wrongly typed JSON fields',
    () {
      final defaults = HomePreferences.defaults().toJson();
      for (final invalid in <Map<String, dynamic>>[
        {},
        {
          'schemaVersion': 'future',
          'selectedTheme': ['classic'],
          'configurations': false,
        },
        {
          'selectedTheme': 'futureTheme',
          'configurations': {
            'classic': {
              'sections': [false, 'futureSection'],
              'primaryFeatures': 42,
              'viewMoreFeatures': ['futureFeature', null],
            },
          },
        },
      ]) {
        expect(HomePreferences.fromJson(invalid).toJson(), defaults);
      }
    },
  );

  test('Home migrates v1 focused themes and round-trips v3', () {
    final defaults = HomePreferences.defaults();
    final migrated = HomePreferences.fromJson({
      'schemaVersion': 1,
      'selectedTheme': 'prayerToday',
      'configurations': {
        'prayerToday': {
          'sections': ['quranTools'],
        },
      },
    });
    expect(migrated.schemaVersion, HomePreferences.currentSchemaVersion);
    expect(migrated.selectedTheme, HomeThemeId.prayerToday);
    expect(
      migrated.configurationFor(HomeThemeId.prayerToday).toJson(),
      defaults.configurationFor(HomeThemeId.prayerToday).toJson(),
    );
    expect(
      HomePreferences.fromJson(migrated.toJson()).toJson(),
      migrated.toJson(),
    );
  });

  test('every mapped country zone is in the bundled database', () {
    for (final zone in {
      ...PrayerZoneCountries.country.keys,
      ...PrayerZoneCountries.sharedWith.keys,
      for (final country in PrayerZoneCountries.country.values)
        if (PrayerTimesCalculator.timeZoneNameForCountry(country)
            case final zone?)
          zone,
    }) {
      expect(PrayerTimeZoneService.location(zone).name, zone);
    }
    const expected = {
      'Africa/Casablanca': 'MA',
      'Africa/Cairo': 'EG',
      'Asia/Riyadh': 'SA',
      'Asia/Jakarta': 'ID',
      'Asia/Pontianak': 'ID',
      'Asia/Makassar': 'ID',
      'Asia/Jayapura': 'ID',
      'America/New_York': 'US',
      'America/Los_Angeles': 'US',
      'Pacific/Honolulu': 'US',
    };
    for (final entry in expected.entries) {
      expect(
        PrayerZoneCountries.country[entry.key],
        entry.value,
        reason: entry.key,
      );
    }
  });

  test(
    'update precedence compares numeric components and ignores build metadata',
    () {
      expect(VersionUtils.isNewer('5.0.10', '5.0.9'), isTrue);
      expect(VersionUtils.isNewer('5.0.9', '5.0.10'), isFalse);
      expect(VersionUtils.isNewer('5.0.9+101', '5.0.9+100'), isFalse);
      expect(VersionUtils.isNewer('5.0.10+101', '5.0.9+100'), isTrue);
      expect(VersionUtils.isNewer('5.0', '5.0.0'), isFalse);
    },
  );

  test('a malformed remote version cannot advertise an update', () {
    for (final value in ['', 'latest', '5.1.preview', '8..0', '9.0.1 extra']) {
      expect(VersionUtils.isNewer(value, '5.0.9'), isFalse, reason: value);
    }
  });
}
