// Weekly only: TZ=UTC flutter test tools/prayer_sweep_test.dart.
// Set HUDA_SWEEP_OUTPUT to emit inputs and Dart results for native tests.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hijri_plus/hijri_plus.dart';
import 'package:huda/core/services/prayer_notification_models.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:prayer_time_plus/prayer_time_plus.dart';
import 'package:timezone/timezone.dart' as tz;

const _prayers = [
  Prayer.fajr,
  Prayer.sunrise,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];
const _rules = {
  HighLatitudeRule.automatic: 'automatic',
  HighLatitudeRule.middleOfTheNight: 'middle_of_night',
  HighLatitudeRule.seventhOfTheNight: 'seventh_of_night',
  HighLatitudeRule.twilightAngle: 'twilight_angle',
  HighLatitudeRule.none: 'none',
};

class _City {
  const _City(this.name, this.lat, this.lon, this.country, this.zone);
  final String name, country, zone;
  final double lat, lon;
}

const _cities = [
  _City('Muscat', 23.588, 58.3829, 'OM', 'Asia/Muscat'),
  _City('Dubai', 25.2048, 55.2708, 'AE', 'Asia/Dubai'),
  _City('Makkah', 21.4225, 39.8262, 'SA', 'Asia/Riyadh'),
  _City('Doha', 25.2854, 51.5310, 'QA', 'Asia/Qatar'),
  _City('Kuwait City', 29.3759, 47.9774, 'KW', 'Asia/Kuwait'),
  _City('Amman', 31.9539, 35.9106, 'JO', 'Asia/Amman'),
  _City('Istanbul', 41.0082, 28.9784, 'TR', 'Europe/Istanbul'),
  _City('Tehran', 35.6892, 51.3890, 'IR', 'Asia/Tehran'),
  _City('Cairo', 30.0444, 31.2357, 'EG', 'Africa/Cairo'),
  _City('Casablanca', 33.5731, -7.5898, 'MA', 'Africa/Casablanca'),
  _City('Dakar', 14.7167, -17.4677, 'SN', 'Africa/Dakar'),
  _City('Lagos', 6.5244, 3.3792, 'NG', 'Africa/Lagos'),
  _City('Nairobi', -1.2921, 36.8219, 'KE', 'Africa/Nairobi'),
  _City('Cape Town', -33.9249, 18.4241, 'ZA', 'Africa/Johannesburg'),
  _City('Karachi', 24.8607, 67.0011, 'PK', 'Asia/Karachi'),
  _City('Delhi', 28.6139, 77.2090, 'IN', 'Asia/Kolkata'),
  _City('Kathmandu', 27.7172, 85.3240, 'NP', 'Asia/Kathmandu'),
  _City('Dhaka', 23.8103, 90.4125, 'BD', 'Asia/Dhaka'),
  _City('Almaty', 43.2220, 76.8512, 'KZ', 'Asia/Almaty'),
  _City('Kuala Lumpur', 3.1390, 101.6869, 'MY', 'Asia/Kuala_Lumpur'),
  _City('Jakarta', -6.2088, 106.8456, 'ID', 'Asia/Jakarta'),
  _City('Makassar', -5.1477, 119.4327, 'ID', 'Asia/Makassar'),
  _City('Tokyo', 35.6762, 139.6503, 'JP', 'Asia/Tokyo'),
  _City('Oslo', 59.9139, 10.7522, 'NO', 'Europe/Oslo'),
  _City('Tromsø', 69.6492, 18.9553, 'NO', 'Europe/Oslo'),
  _City('Reykjavík', 64.1466, -21.9426, 'IS', 'Atlantic/Reykjavik'),
  _City('London', 51.5072, -0.1276, 'GB', 'Europe/London'),
  _City('Paris', 48.8566, 2.3522, 'FR', 'Europe/Paris'),
  _City('Berlin', 52.5200, 13.4050, 'DE', 'Europe/Berlin'),
  _City('Moscow', 55.7558, 37.6173, 'RU', 'Europe/Moscow'),
  _City('New York', 40.7128, -74.0060, 'US', 'America/New_York'),
  _City('Los Angeles', 34.0522, -118.2437, 'US', 'America/Los_Angeles'),
  _City('Anchorage', 61.2181, -149.9003, 'US', 'America/Anchorage'),
  _City('St. John’s', 47.5615, -52.7126, 'CA', 'America/St_Johns'),
  _City('Havana', 23.1136, -82.3666, 'CU', 'America/Havana'),
  _City('Mexico City', 19.4326, -99.1332, 'MX', 'America/Mexico_City'),
  _City('São Paulo', -23.5505, -46.6333, 'BR', 'America/Sao_Paulo'),
  _City('Ushuaia', -54.8019, -68.3030, 'AR', 'America/Argentina/Ushuaia'),
  _City('Puerto Toro', -55.081, -67.074, 'CL', 'America/Punta_Arenas'),
  _City('Adelaide', -34.9285, 138.6007, 'AU', 'Australia/Adelaide'),
  _City('Auckland', -36.8509, 174.7645, 'NZ', 'Pacific/Auckland'),
];

typedef _Json = Map<String, dynamic>;

DailyPrayerTimes _compute(
  _City city,
  DateTime day,
  String method,
  Madhab madhab,
  HighLatitudeRule rule,
) => PrayerTimesCalculator.compute(
  Coordinates(city.lat, city.lon),
  day,
  methodToken: method,
  countryCode: city.country,
  timeZoneName: city.zone,
  madhab: madhab,
  highLatitudeRule: rule,
);

String _date(DateTime day) => day.toIso8601String().split('T').first;

void _summary(String message) {
  // ignore: avoid_print
  print(message);
  final path = Platform.environment['GITHUB_STEP_SUMMARY'];
  if (path != null) {
    File(path).writeAsStringSync('$message\n', mode: FileMode.append);
  }
}

class _Findings {
  final counts = <String, int>{};
  final examples = <String, Map<String, String>>{};
  final affected = <String, Map<String, int>>{};

  void add(String category, String city, String example) {
    counts.update(category, (count) => count + 1, ifAbsent: () => 1);
    final group = examples.putIfAbsent(category, () => {});
    group.putIfAbsent(city, () => example);
    affected
        .putIfAbsent(category, () => {})
        .update(city, (count) => count + 1, ifAbsent: () => 1);
  }

  Iterable<String> get lines sync* {
    for (final entry in counts.entries) {
      yield '\n### ${entry.key} (${entry.value})';
      final cities = affected[entry.key]!.entries.toList()
        ..sort((left, right) => right.value.compareTo(left.value));
      yield cities.map((item) => '${item.key}: ${item.value}').join(', ');
      for (final example in examples[entry.key]!.values.take(12)) {
        yield '- $example';
      }
    }
  }
}

// If a calculated wall clock falls in a DST gap, the zone resolver shifts it
// into the first interval after the transition. Remove that extra shift only
// when it explains the daily jump, including the next day's return.
int _springGapSeconds(tz.Location zone, DateTime instant) {
  final millis = instant.millisecondsSinceEpoch;
  final current = zone.lookupTimeZone(millis);
  final before = zone.timeZone(current.start - 1);
  final gap = current.timeZone.offset - before.offset;
  return gap > Duration.zero && millis - current.start < gap.inMilliseconds
      ? gap.inSeconds
      : 0;
}

bool _nearSolarMidnight(DailyPrayerTimes day, Prayer prayer) {
  final dawn = day.sunriseInstantUtc;
  final dusk = day.maghribInstantUtc;
  final event = day.instantForPrayer(prayer);
  if (dawn == null || dusk == null || event == null) return false;
  final night = dawn.difference(dusk).inSeconds % 86400;
  final midpoint = prayer == Prayer.fajr
      ? dawn.subtract(Duration(seconds: night ~/ 2))
      : dusk.add(Duration(seconds: night ~/ 2));
  return event.difference(midpoint).inMinutes.abs() <= 120;
}

void main() {
  test(
    'coming year has consistent UTC prayer schedules',
    () {
      final timer = Stopwatch()..start();
      final rawStart = Platform.environment['HUDA_SWEEP_START'];
      final start = rawStart == null
          ? DateTime.now().toUtc()
          : DateTime.parse(rawStart);
      final first = DateTime.utc(start.year, start.month, start.day);
      final end = DateTime.utc(start.year + 1, start.month, start.day);
      final calendar = UmmAlQuraCalendar();
      final days = [
        for (
          var day = first;
          day.isBefore(end);
          day = day.add(const Duration(days: 1))
        )
          (day, calendar.toHijriDateTime(day).date.month == 9),
      ];
      final findings = _Findings();
      final kotlinRows = <_Json>[];
      final dotnetRows = <_Json>[];
      final sampleOffsets = {
        15,
        days.length ~/ 4,
        days.length ~/ 2,
        3 * days.length ~/ 4,
      };
      var total = 0;
      final exceptions = <String, int>{};
      void accept(String name) =>
          exceptions.update(name, (value) => value + 1, ifAbsent: () => 1);

      for (final city in _cities) {
        final zone = PrayerTimeZoneService.location(city.zone);
        for (final method in PrayerTimesCalculator.pickerMethodTokens) {
          final effective = PrayerTimesCalculator.resolveMethod(
            method,
            city.country,
          );
          for (final madhab in Madhab.values) {
            for (final rule in _rules.keys) {
              final previous = List<DateTime?>.filled(_prayers.length, null);
              var previousRamadan = false;
              DailyPrayerTimes? previousDay;
              for (var i = 0; i < days.length; i++) {
                final (day, ramadan) = days[i];
                final result = _compute(city, day, method, madhab, rule);
                total++;
                String label(Prayer prayer) =>
                    '${city.name}, ${_date(day)}, $method/${madhab.name}/${rule.name}, ${prayer.name}';
                DateTime? last;
                for (var p = 0; p < _prayers.length; p++) {
                  final prayer = _prayers[p];
                  final instant = result.instantForPrayer(prayer);
                  final yesterday = previous[p];
                  previous[p] = instant;
                  if (instant == null) {
                    final twilight =
                        prayer == Prayer.fajr || prayer == Prayer.isha;
                    if (twilight &&
                        rule == HighLatitudeRule.none &&
                        city.lat.abs() >= 45 &&
                        result.sunriseInstantUtc != null &&
                        result.maghribInstantUtc != null) {
                      accept('None leaves unreachable twilight unavailable');
                    } else {
                      findings.add(
                        'Unavailable without a matching rule',
                        city.name,
                        label(prayer),
                      );
                    }
                    continue;
                  }
                  if (last != null && !instant.isAfter(last)) {
                    findings.add(
                      'Prayers out of order',
                      city.name,
                      '${label(prayer)}: $last → $instant',
                    );
                  }
                  last = instant;
                  if (yesterday == null) continue;
                  final ramadanStep =
                      prayer == Prayer.isha &&
                          effective == CalculationMethod.ummAlQura &&
                          ramadan != previousRamadan
                      ? (ramadan ? 1800 : -1800)
                      : 0;
                  final utcStep =
                      instant.difference(yesterday).inSeconds - 86400;
                  if (utcStep.abs() <= 1200) continue;
                  var unexplained = utcStep;
                  final withRamadan = utcStep - ramadanStep;
                  // The cap can absorb the interval change on both sides of Ramadan.
                  if (withRamadan.abs() < unexplained.abs()) {
                    unexplained = withRamadan;
                    if (unexplained.abs() <= 1200) {
                      accept('Umm al-Qura Ramadan Isha interval');
                      continue;
                    }
                  }
                  final gapChange =
                      _springGapSeconds(zone, instant) -
                      _springGapSeconds(zone, yesterday);
                  final withoutGap = unexplained - gapChange;
                  if (withoutGap.abs() < unexplained.abs()) {
                    unexplained = withoutGap;
                    if (unexplained.abs() <= 1200) {
                      accept('DST gap shifted the resolved wall time');
                      continue;
                    }
                  }

                  final twilight =
                      prayer == Prayer.fajr || prayer == Prayer.isha;
                  // A solar-angle crossing speeds up near its limit. With the
                  // midpoint rule it can also switch to the midpoint bound.
                  // An hour still bounds this step near solar midnight.
                  if (twilight &&
                      city.lat.abs() >= 45 &&
                      unexplained.abs() <= 3600 &&
                      (rule == HighLatitudeRule.none ||
                          rule == HighLatitudeRule.middleOfTheNight) &&
                      (_nearSolarMidnight(result, prayer) ||
                          _nearSolarMidnight(previousDay!, prayer))) {
                    accept(
                      rule == HighLatitudeRule.none
                          ? 'None follows steep twilight near solar midnight'
                          : 'Middle of the night reaches the midnight bound',
                    );
                    continue;
                  }
                  findings.add(
                    'Discontinuous day-to-day times',
                    city.name,
                    '${label(prayer)}: ${unexplained ~/ 60} min beyond DST/Ramadan',
                  );
                }
                previousDay = result;
                previousRamadan = ramadan;
                if ((sampleOffsets.contains(i) ||
                        (city.name == 'Tromsø' &&
                            day.month == 5 &&
                            day.day == 17)) &&
                    ((method == 'auto' &&
                            madhab == Madhab.shafi &&
                            rule == HighLatitudeRule.automatic) ||
                        (method == 'karachi' &&
                            madhab == Madhab.hanafi &&
                            rule == HighLatitudeRule.none))) {
                  _sample(
                    city,
                    day,
                    method,
                    madhab,
                    rule,
                    result,
                    kotlinRows,
                    dotnetRows,
                  );
                }
              }
            }
          }
        }
      }

      final output = Platform.environment['HUDA_SWEEP_OUTPUT'];
      if (output != null) {
        final dir = Directory(output)..createSync(recursive: true);
        File(
          '${dir.path}/kotlin.json',
        ).writeAsStringSync(jsonEncode({'cases': kotlinRows}));
        File(
          '${dir.path}/dotnet.json',
        ).writeAsStringSync(jsonEncode({'fixtures': dotnetRows}));
      }
      _summary(
        [
          '## Prayer-time sweep',
          '${_date(first)} through ${_date(days.last.$1)}. **$total schedules** in '
              '${timer.elapsed.inSeconds}s across ${_cities.length} cities. '
              '${kotlinRows.length} schedules sampled for native parity.',
          '### Rule and calendar exceptions',
          for (final entry in exceptions.entries)
            '- ${entry.key}: ${entry.value}',
          if (findings.counts.isEmpty) 'No unexplained findings.',
          ...findings.lines,
        ].join('\n\n'),
      );
      expect(findings.counts, isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 12)),
  );

  test('published reference timings agree within the documented margin', () {
    final reference =
        jsonDecode(
              File(
                'test/fixtures/prayer_external_reference.json',
              ).readAsStringSync(),
            )
            as _Json;
    final differences = <String>[];
    var checked = 0;
    for (final row in (reference['cases'] as List).cast<_Json>()) {
      final city = _cities.singleWhere((city) => city.name == row['city']);
      final result = _compute(
        city,
        DateTime.parse(row['date'] as String),
        row['method'] as String,
        Madhab.values.byName(row['madhab'] as String),
        HighLatitudeRule.automatic,
      );
      final expected = row['localTimes'] as _Json;
      for (final prayer in _prayers) {
        final target = DateTime.parse(
          "${row['date']}T${expected[prayer.name]}:00Z",
        );
        final time = result.timeForPrayer(prayer)!;
        final actual = DateTime.utc(
          time.year,
          time.month,
          time.day,
          time.hour,
          time.minute,
        );
        final error = actual.difference(target).inMinutes;
        checked++;
        if (error.abs() > (reference['toleranceMinutes'] as int)) {
          differences.add(
            "${city.name} ${row['date']} ${prayer.name}: $error min",
          );
        }
      }
    }
    _summary(
      'External reference: $checked timings, ${differences.length} outside tolerance.'
      '${differences.isEmpty ? "" : "\n\n- ${differences.join("\n- ")}"}',
    );
    expect(differences, isEmpty);
  });
}

final _dotnetSample =
    ((jsonDecode(
                      File(
                        'windows/prayer_taskbar/Huda.PrayerTaskbar.Tests/Fixtures/huda-parity.json',
                      ).readAsStringSync(),
                    )
                    as _Json)['fixtures']
                as List)
            .first['configuration']
        as _Json;

void _sample(
  _City city,
  DateTime day,
  String method,
  Madhab madhab,
  HighLatitudeRule rule,
  DailyPrayerTimes result,
  List<_Json> kotlin,
  List<_Json> dotnet,
) {
  final location = {
    'latitude': city.lat,
    'longitude': city.lon,
    'countryCode': city.country,
    'timeZoneId': city.zone,
  };
  final instants = {
    for (final prayer in _prayers) prayer.name: result.instantForPrayer(prayer),
  };
  kotlin.add({
    'date': _date(day),
    'input': {
      ...location,
      'method': method,
      'madhab': madhab.name,
      'highLatitude': rule.name,
      'fajrAngle': 18.0,
      'maghribAngle': 0.0,
      'ishaAngle': 17.0,
      'offsets': {},
    },
    'expected': {
      for (final prayer in _prayers.where((value) => value != Prayer.sunrise))
        prayer.name: instants[prayer.name] == null
            ? null
            : {
                'utcMillis': instants[prayer.name]!.millisecondsSinceEpoch,
                'id': PrayerNotificationEvent.idFor(
                  PrayerTimeZoneService.wallClockAtInstant(
                    instants[prayer.name]!,
                    city.zone,
                  ),
                  prayer,
                ),
              },
    },
  });
  final params = PrayerTimesCalculator.buildParameters(
    methodToken: method,
    countryCode: city.country,
  );
  dotnet.add({
    'name': '${city.name}-${_date(day)}-$method-${madhab.name}-${rule.name}',
    'date': _date(day),
    'configuration': {
      ..._dotnetSample,
      'location': {..._dotnetSample['location'] as _Json, ...location},
      'calculation': {
        ..._dotnetSample['calculation'] as _Json,
        'methodChoice': method,
        'methodKey': PrayerTimesCalculator.resolveMethod(
          method,
          city.country,
        ).key,
        'madhab': madhab.name,
        'highLatitudeRule': _rules[rule],
        'fajrAngle': params.fajrAngle,
        'maghribIsInterval': params.maghribIsInterval,
        'maghribValue': params.maghribValue,
        'ishaIsInterval': params.ishaIsInterval,
        'ishaValue': params.ishaValue,
      },
    },
    'expectedUtc': {
      for (final entry in instants.entries)
        entry.key: entry.value?.millisecondsSinceEpoch,
    },
  });
}
