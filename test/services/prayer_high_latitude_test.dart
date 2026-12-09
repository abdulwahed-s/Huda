import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:prayer_time_plus/prayer_time_plus.dart';

typedef _City = (String, double, double, String, String);
const _london = ('London', 51.5072, -0.1276, 'GB', 'Europe/London');
const _oslo = ('Oslo', 59.9139, 10.7522, 'NO', 'Europe/Oslo');
const _tromso = ('Tromsø', 69.6492, 18.9553, 'NO', 'Europe/Oslo');
const _normalCities = [
  ('Makkah', 21.4225, 39.8262, 'SA', 'Asia/Riyadh'),
  ('Cairo', 30.0444, 31.2357, 'EG', 'Africa/Cairo'),
  ('Istanbul', 41.0082, 28.9784, 'TR', 'Europe/Istanbul'),
  ('New York', 40.7128, -74.006, 'US', 'America/New_York'),
];
const _prayers = [
  Prayer.fajr,
  Prayer.sunrise,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];

DailyPrayerTimes _times(_City city, DateTime date, {HighLatitudeRule? rule}) =>
    PrayerTimesCalculator.compute(
      Coordinates(city.$2, city.$3),
      date,
      countryCode: city.$4,
      timeZoneName: city.$5,
      highLatitudeRule:
          rule ?? PrayerTimesCalculator.highLatitudeRuleFromToken('automatic'),
    );

String _clock(DateTime? time) => time == null
    ? '—'
    : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

Iterable<DateTime> _days(DateTime start, DateTime end) sync* {
  for (
    var day = start;
    !day.isAfter(end);
    day = day.add(const Duration(days: 1))
  ) {
    yield day;
  }
}

List<int?> _utcTimes(DailyPrayerTimes times) => [
  for (final prayer in _prayers)
    times.instantForPrayer(prayer)?.millisecondsSinceEpoch,
];

void main() {
  test('every 2027 instant matches the previous default in four cities', () {
    // SHA-256 of all six UTC instants for each day, captured before the change.
    const before = {
      'Makkah':
          'f007c01805379946bbb8adf646ed0742cf91801aa3b0839f19fe13455d26bd9d',
      'Cairo':
          '127042a587c23bf44a4684e813fa46814d7a561ba16e3f617ae3ab596f0510ac',
      'Istanbul':
          'd1516584fbf5e9b737ac9dcb61fd6c5b1e536a817d8c0768e05e32ca04947e0c',
      'New York':
          '6475ec207a1450a85a18de2cc531136bc9a6fd9e6e02f7fddc3ffd1e2d5fd268',
    };
    for (final city in _normalCities) {
      final instants = [
        for (final date in _days(
          DateTime.utc(2027),
          DateTime.utc(2027, 12, 31),
        ))
          _utcTimes(_times(city, date)),
      ];
      expect(
        sha256.convert(utf8.encode(jsonEncode(instants))).toString(),
        before[city.$1],
        reason: city.$1,
      );
    }
  });

  for (final (city, start, end) in [
    (_london, DateTime.utc(2027, 5, 15), DateTime.utc(2027, 7, 31)),
    (_oslo, DateTime.utc(2027, 4), DateTime.utc(2027, 8, 31)),
  ]) {
    test(
      '${city.$1} default follows twilight angle without a seasonal jump',
      () {
        DailyPrayerTimes? previous;
        for (final day in _days(start, end)) {
          final current = _times(city, day);
          expect(
            _utcTimes(current),
            _utcTimes(_times(city, day, rule: HighLatitudeRule.twilightAngle)),
            reason: day.toIso8601String(),
          );
          if (previous != null) {
            for (final prayer in [Prayer.fajr, Prayer.isha]) {
              final step =
                  current
                      .instantForPrayer(prayer)!
                      .difference(previous.instantForPrayer(prayer)!)
                      .inMinutes -
                  1440;
              expect(
                step.abs(),
                lessThanOrEqualTo(20),
                reason: '$day ${prayer.name}',
              );
            }
          }
          previous = current;
        }
      },
    );
  }

  test('London keeps the measured twilight times across the May switch', () {
    for (final (date, fajr, isha) in [
      ('2027-05-21', '02:35', '23:12'),
      ('2027-05-22', '02:34', '23:13'),
      ('2027-06-21', '02:31', '23:27'),
    ]) {
      final times = _times(_london, DateTime.parse(date));
      expect(
        (_clock(times.fajr), _clock(times.isha)),
        (fajr, isha),
        reason: date,
      );
    }
  });

  for (final day in [
    DateTime.utc(2027, 1, 15),
    DateTime.utc(2027, 6, 21),
    DateTime.utc(2027, 12, 21),
  ]) {
    test(
      'Tromsø has six strictly ordered times on ${day.month}/${day.day}',
      () {
        final instants = _utcTimes(_times(_tromso, day));
        expect(instants, everyElement(isNotNull));
        for (var i = 1; i < instants.length; i++) {
          expect(instants[i]!, greaterThan(instants[i - 1]!));
        }
      },
    );
  }

  test(
    'None still estimates the solar events and preserves missing twilight',
    () {
      final times = _times(
        _tromso,
        DateTime.utc(2027, 6, 21),
        rule: HighLatitudeRule.none,
      );
      expect(times.sunriseInstantUtc, isNotNull);
      expect(times.asrInstantUtc!.isAfter(times.dhuhrInstantUtc!), isTrue);
      expect(times.maghribInstantUtc, isNotNull);
      expect(times.fajrInstantUtc, isNull);
      expect(times.ishaInstantUtc, isNull);
    },
  );
  test('Tromsø tiny night still has Isha after Maghrib', () {
    final times = PrayerTimesCalculator.compute(
      Coordinates(_tromso.$2, _tromso.$3),
      DateTime.utc(2027, 7, 26),
      methodToken: 'southKorea',
      countryCode: _tromso.$4,
      timeZoneName: _tromso.$5,
      highLatitudeRule: HighLatitudeRule.seventhOfTheNight,
    );
    expect(times.ishaInstantUtc!.isAfter(times.maghribInstantUtc!), isTrue);
  });

  test(
    'Tromsø blends across the switch between real and estimated sunrise',
    () {
      final before = _times(
        _tromso,
        DateTime.utc(2027, 7, 20),
      ).sunriseInstantUtc!;
      final after = _times(
        _tromso,
        DateTime.utc(2027, 7, 21),
      ).sunriseInstantUtc!;
      expect(
        (after.difference(before).inMinutes - 1440).abs(),
        lessThanOrEqualTo(20),
      );
    },
  );
}
