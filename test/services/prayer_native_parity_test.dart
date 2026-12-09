// The checked-in native fixture inputs are the source of truth. To deliberately
// replace their expected values after reviewing a calculation change, run
// HUDA_REGENERATE_PRAYER_FIXTURES=1 flutter test test/services/prayer_native_parity_test.dart
// and review the fixture diff and all native test results before committing.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/services/prayer_iqamah_settings.dart';
import 'package:huda/core/services/prayer_moment_resolver.dart';
import 'package:huda/core/services/prayer_notification_models.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:prayer_time_plus/prayer_time_plus.dart';

const _kotlinPath =
    'android/prayer_core/src/test/resources/dart_prayer_fixtures_v1.json';
const _dotnetPath =
    'windows/prayer_taskbar/Huda.PrayerTaskbar.Tests/Fixtures/huda-parity.json';

typedef _Json = Map<String, dynamic>;
final _regenerate =
    Platform.environment['HUDA_REGENERATE_PRAYER_FIXTURES'] == '1';

// Inputs are shared when generating both native fixture formats.
const _highLatitudeCases = [
  (
    'london-before-fallback',
    '2027-05-21',
    51.5072,
    -0.1276,
    'GB',
    'Europe/London',
    'automatic',
    'auto',
  ),
  (
    'london-after-fallback',
    '2027-05-22',
    51.5072,
    -0.1276,
    'GB',
    'Europe/London',
    'automatic',
    'auto',
  ),
  (
    'london-midsummer',
    '2027-06-21',
    51.5072,
    -0.1276,
    'GB',
    'Europe/London',
    'automatic',
    'auto',
  ),
  (
    'oslo-before-fallback',
    '2027-04-19',
    59.9139,
    10.7522,
    'NO',
    'Europe/Oslo',
    'automatic',
    'auto',
  ),
  (
    'oslo-after-fallback',
    '2027-04-20',
    59.9139,
    10.7522,
    'NO',
    'Europe/Oslo',
    'automatic',
    'auto',
  ),
  (
    'tromso-january-asr',
    '2027-01-15',
    69.6492,
    18.9553,
    'NO',
    'Europe/Oslo',
    'automatic',
    'auto',
  ),
  (
    'tromso-polar-day',
    '2027-06-21',
    69.6492,
    18.9553,
    'NO',
    'Europe/Oslo',
    'automatic',
    'auto',
  ),
  (
    'tromso-polar-night',
    '2027-12-21',
    69.6492,
    18.9553,
    'NO',
    'Europe/Oslo',
    'automatic',
    'auto',
  ),
  (
    'tromso-polar-day-none',
    '2027-06-21',
    69.6492,
    18.9553,
    'NO',
    'Europe/Oslo',
    'none',
    'auto',
  ),
  (
    'puerto-toro-summer',
    '2027-12-21',
    -55.081,
    -67.074,
    'CL',
    'America/Punta_Arenas',
    'automatic',
    'auto',
  ),
  (
    'ushuaia-summer',
    '2027-12-21',
    -54.8019,
    -68.303,
    'AR',
    'America/Argentina/Ushuaia',
    'automatic',
    'auto',
  ),
  (
    'tromso-blend-before',
    '2027-07-20',
    69.6492,
    18.9553,
    'NO',
    'Europe/Oslo',
    'automatic',
    'auto',
  ),
  (
    'tromso-blend-after',
    '2027-07-21',
    69.6492,
    18.9553,
    'NO',
    'Europe/Oslo',
    'automatic',
    'auto',
  ),
  (
    'tromso-tiny-night',
    '2027-07-26',
    69.6492,
    18.9553,
    'NO',
    'Europe/Oslo',
    'seventhOfTheNight',
    'southKorea',
  ),
];

void _addKotlinCases(_Json fixture) {
  final rows = (fixture['cases'] as List).cast<_Json>();
  final template = rows.first;
  final names = rows.map((row) => row['name']).toSet();
  for (final (name, date, lat, lon, country, zone, rule, methodToken)
      in _highLatitudeCases) {
    if (names.contains(name)) continue;
    rows.add({
      'name': name,
      'date': date,
      'input': {
        ...template['input'] as _Json,
        'latitude': lat,
        'longitude': lon,
        'countryCode': country,
        'timeZoneId': zone,
        'highLatitude': rule,
        'method': methodToken,
      },
      'expected': <String, dynamic>{
        for (final key in (template['expected'] as _Json).keys) key: null,
      },
    });
  }
}

void _addDotnetCases(_Json fixture) {
  final rows = (fixture['fixtures'] as List).cast<_Json>();
  final template = rows.first['configuration'] as _Json;
  final names = rows.map((row) => row['name']).toSet();
  for (final (name, date, lat, lon, country, zone, rule, methodToken)
      in _highLatitudeCases) {
    if (names.contains(name)) continue;
    final method = PrayerTimesCalculator.resolveMethod(methodToken, country);
    final params = method.getParameters();
    rows.add({
      'name': name,
      'date': date,
      'configuration': {
        ...template,
        'location': {
          ...template['location'] as _Json,
          'latitude': lat,
          'longitude': lon,
          'countryCode': country,
          'timeZoneId': zone,
          'countryName': null,
        },
        'calculation': {
          ...template['calculation'] as _Json,
          'methodChoice': methodToken,
          'methodKey': method.key,
          'highLatitudeRule': rule == 'seventhOfTheNight'
              ? 'seventh_of_night'
              : rule,
          'fajrAngle': params.fajrAngle,
          'maghribIsInterval': params.maghribIsInterval,
          'maghribValue': params.maghribValue,
          'ishaIsInterval': params.ishaIsInterval,
          'ishaValue': params.ishaValue,
        },
      },
      'expectedUtc': <String, dynamic>{
        for (final name in PrayerTimesCalculator.offsetPrayerKeys) name: null,
      },
    });
  }
}

Map<Prayer, DateTime> _instants(_Json location, _Json settings, String date) {
  final angles = settings['angles'] as _Json;
  const highLatitudeAliases = {
    'middle_of_night': 'middleOfTheNight',
    'seventh_of_night': 'seventhOfTheNight',
    'twilight_angle': 'twilightAngle',
  };
  final rule = settings['highLatitude'] as String;
  final times = PrayerTimesCalculator.compute(
    Coordinates(
      (location['latitude'] as num).toDouble(),
      (location['longitude'] as num).toDouble(),
    ),
    DateTime.parse(date),
    methodToken: settings['method'] as String,
    countryCode: location['countryCode'] as String? ?? '',
    timeZoneName: location['timeZoneId'] as String,
    madhab: PrayerTimesCalculator.madhabFromToken(settings['madhab'] as String),
    highLatitudeRule: PrayerTimesCalculator.highLatitudeRuleFromToken(
      highLatitudeAliases[rule] ?? rule,
    ),
    customAngles: CustomPrayerAngles.fromStoredValues(
      fajr: angles['fajr'],
      maghrib: angles['maghrib'],
      isha: angles['isha'],
    ),
  );
  final offsets = Map<String, int>.from(settings['offsets'] as Map);
  return {
    for (final prayer in Prayer.values)
      if (PrayerTimesCalculator.adjustedInstantFor(times, prayer, offsets)
          case final instant?)
        prayer: instant,
  };
}

_Json _read(String path) => jsonDecode(File(path).readAsStringSync()) as _Json;

String _serialize(_Json fixture, {bool indent = false}) {
  final encoder = indent
      ? const JsonEncoder.withIndent('  ')
      : const JsonEncoder();
  return '${encoder.convert(fixture)}${indent ? '\n' : ''}';
}

void _write(String path, _Json fixture, {bool indent = false}) {
  File(path).writeAsStringSync(_serialize(fixture, indent: indent));
}

DateTime _utc(Object millis) =>
    DateTime.fromMillisecondsSinceEpoch(millis as int, isUtc: true);

void main() {
  test(
    'Dart regenerates all Kotlin prayer instants and local occurrence IDs',
    () {
      final fixture = _read(_kotlinPath);
      if (_regenerate) _addKotlinCases(fixture);
      final differences = <String>[];
      for (final row in (fixture['cases'] as List).cast<_Json>()) {
        final input = row['input'] as _Json;
        final expected = row['expected'] as _Json;
        final actual = _instants(input, {
          ...input,
          'angles': {
            'fajr': input['fajrAngle'],
            'maghrib': input['maghribAngle'],
            'isha': input['ishaAngle'],
          },
        }, row['date'] as String);
        for (final name in expected.keys) {
          final prayer = Prayer.values.byName(name);
          final instant = actual[prayer];
          final observation = instant == null
              ? null
              : {
                  'utcMillis': instant.millisecondsSinceEpoch,
                  'id': PrayerNotificationEvent.idFor(
                    PrayerTimeZoneService.wallClockAtInstant(
                      instant,
                      input['timeZoneId'] as String,
                    ),
                    prayer,
                  ),
                };
          final previous = expected[name] as _Json?;
          if (_regenerate) {
            expected[name] = observation;
          } else if (previous == null || observation == null
              ? previous != observation
              : ((previous['utcMillis'] as int) - observation['utcMillis']!)
                            .abs() >
                        1000 ||
                    previous['id'] != observation['id']) {
            differences.add(
              "${row['date']} ${input['timeZoneId']} ${input['method']} "
              "${input['madhab']} ${input['highLatitude']} $name: $previous → $observation",
            );
          }
        }
      }
      if (_regenerate) _write(_kotlinPath, fixture);
      expect(differences, isEmpty, reason: differences.take(25).join('\n'));
    },
  );

  test('Dart regenerates all C# prayer, countdown and wall-time cases', () {
    final fixture = _read(_dotnetPath);
    if (_regenerate) _addDotnetCases(fixture);
    final differences = <String>[];
    for (final row in (fixture['fixtures'] as List).cast<_Json>()) {
      final config = row['configuration'] as _Json;
      final calculation = config['calculation'] as _Json;
      final actual = _instants(config['location'] as _Json, {
        'method': calculation['methodChoice'],
        'madhab': calculation['madhab'],
        'highLatitude': calculation['highLatitudeRule'],
        'angles': {
          'fajr': calculation['fajrAngle'],
          'maghrib': calculation['maghribValue'],
          'isha': calculation['ishaValue'],
        },
        'offsets': calculation['manualOffsets'],
      }, row['date'] as String);
      final expected = row['expectedUtc'] as _Json;
      for (final name in expected.keys) {
        final instant =
            actual[Prayer.values.byName(name)]?.millisecondsSinceEpoch;
        if (_regenerate) {
          expected[name] = instant;
        } else if (instant != expected[name]) {
          differences.add("${row['name']} $name: ${expected[name]} → $instant");
        }
      }
    }
    for (final row in (fixture['momentCases'] as List).cast<_Json>()) {
      final now = _utc(row['nowUtc'] as int);
      final moment = PrayerMomentResolver.resolve(
        now: now,
        transitions: (row['events'] as List).cast<_Json>().map(
          (event) => PrayerTransition(
            prayer: Prayer.values.byName(event['key'] as String),
            instant: _utc(event['timeUtc'] as int),
          ),
        ),
        iqamah: PrayerIqamahSettings.sanitize(row['iqamahMinutes']),
      )!;
      final duration = moment.prayerInstant.difference(now).abs();
      final observations = {
        'expectedPrayer': moment.prayer.name,
        'expectedElapsed': moment.isElapsed,
        'expectedSeconds': duration.inSeconds,
      };
      for (final entry in observations.entries) {
        if (_regenerate) {
          row[entry.key] = entry.value;
        } else if (row[entry.key] != entry.value) {
          differences.add(
            "${row['name']} ${entry.key}: ${row[entry.key]} → ${entry.value}",
          );
        }
      }
    }
    for (final row in (fixture['wallTimeCases'] as List).cast<_Json>()) {
      final instant = PrayerTimeZoneService.fromWallClock(
        DateTime.parse("${row['wall']}Z"),
        row['zone'] as String,
      ).millisecondsSinceEpoch;
      if (_regenerate) {
        row['expectedUtc'] = instant;
      } else if (row['expectedUtc'] != instant) {
        differences.add(
          "${row['zone']} ${row['wall']}: ${row['expectedUtc']} → $instant",
        );
      }
    }
    if (_regenerate) _write(_dotnetPath, fixture, indent: true);
    final apple = _appleFixture(fixture);
    if (_regenerate) {
      _write(_applePath, apple, indent: true);
    } else {
      expect(
        File(_applePath).readAsStringSync(),
        _serialize(apple, indent: true),
        reason:
            'Regenerate the Swift projection after changing the source fixture.',
      );
    }
    expect(differences, isEmpty, reason: differences.take(25).join('\n'));
  });
}

// Exercise the shared Swift wire format with the same UTC expectations as C#.
const _applePath = 'test/fixtures/mac_prayer_calculation_parity.json';

_Json _appleFixture(_Json fixture) {
  final names = {
    for (final item in _highLatitudeCases) item.$1,
    'method-muslimWorldLeague',
    'method-karachi',
    'makkah-2026-02-18',
    'makkah-outside-SA-2026-02-18',
    'fractional-kathmandu-hanafi',
    'new-york-2026-03-08',
    'oslo-none',
    'oslo-middleOfTheNight',
    'custom-angles-offsets',
    'tromso-missing-solar',
    'tromso-sunset-after-midnight',
  };
  const appleRules = {
    'middle_of_night': 'middleOfTheNight',
    'seventh_of_night': 'seventhOfTheNight',
    'twilight_angle': 'twilightAngle',
  };
  final cases = <_Json>[];
  for (final row in (fixture['fixtures'] as List).cast<_Json>()) {
    if (!names.contains(row['name'])) continue;
    final config = row['configuration'] as _Json;
    final location = config['location'] as _Json;
    final calculation = config['calculation'] as _Json;
    final zone = location['timeZoneId'] as String;
    final rule = calculation['highLatitudeRule'] as String;
    final method = calculation['methodChoice'] as String;
    final noon = DateTime.parse("${row['date']}T12:00:00Z");
    cases.add({
      'name': row['name'],
      'dateMillis': PrayerTimeZoneService.fromWallClock(
        noon,
        zone,
      ).millisecondsSinceEpoch,
      'schedule': {
        'version': 1,
        'deviceTimeZoneId': zone,
        'schedulingCapability': 'fixture',
        'location': {
          ...location,
          'schemaVersion': 1,
          'timeZoneProvenance': 'coordinateResolved',
          'capturedAtUtc': '2026-01-01T00:00:00.000Z',
          'committedAtUtc': '2026-01-01T00:00:00.000Z',
          'source': 'explicit',
        },
        'methodToken': PrayerTimesCalculator.resolveMethod(
          method,
          location['countryCode'] as String? ?? '',
        ).name,
        'madhabToken': calculation['madhab'],
        'highLatitudeRuleToken': appleRules[rule] ?? rule,
        'customAngles': {
          'fajr': 18.0,
          'maghrib': 0.0,
          'isha': 17.0,
          if (method == 'other') ...{
            'fajr': calculation['fajrAngle'],
            'maghrib': calculation['maghribValue'],
            'isha': calculation['ishaValue'],
          },
        },
        'offsets': calculation['manualOffsets'],
        'localeCode': 'en',
      },
      'expected': row['expectedUtc'],
    });
  }
  expect(cases.length, names.length);
  return {'cases': cases};
}
