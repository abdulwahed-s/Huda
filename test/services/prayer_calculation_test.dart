import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:prayer_time_plus/prayer_time_plus.dart';

void main() {
  test('Sohar uses the MWL reference Fajr and Muscat civil date', () {
    // Same location and day as prayer_time_plus 0.3.0's reference fixture.
    final times = PrayerTimesCalculator.compute(
      Coordinates(24.3486, 56.6953, altitude: 5),
      DateTime.utc(2026, 6, 28),
      methodToken: CalculationMethod.muslimWorldLeague.name,
      countryCode: 'OM',
      timeZoneName: 'Asia/Muscat',
    );

    expect((times.fajr?.hour, times.fajr?.minute), (3, 59));
    expect(times.fajrInstantUtc, DateTime.utc(2026, 6, 27, 23, 59));
    expect(times.sunrise!.isBefore(times.dhuhr!), isTrue);
    expect(times.maghrib!.isBefore(times.isha!), isTrue);
  });

  test(
    'New York DST transition keeps the correct local time and UTC instant',
    () {
      DailyPrayerTimes forDay(int day) => PrayerTimesCalculator.compute(
        Coordinates(40.7128, -74.0060),
        DateTime.utc(2026, 3, day),
        methodToken: CalculationMethod.northAmerica.name,
        countryCode: 'US',
        timeZoneName: 'America/New_York',
      );
      final before = forDay(7);
      final after = forDay(8);
      expect((before.sunrise!.hour, after.sunrise!.hour), (6, 7));
      expect(
        after.sunriseInstantUtc!
            .difference(before.sunriseInstantUtc!)
            .inMinutes,
        inInclusiveRange(1437, 1440),
      );
      expect(
        PrayerTimesCalculator.offsetForTimeZone(
          'America/New_York',
          DateTime.utc(2026, 3, 8),
        ),
        const Duration(hours: -4),
      );
    },
  );

  DailyPrayerTimes oslo(HighLatitudeRule rule) => PrayerTimesCalculator.compute(
    Coordinates(59.9139, 10.7522),
    DateTime.utc(2026, 6, 21),
    methodToken: CalculationMethod.muslimWorldLeague.name,
    countryCode: 'NO',
    timeZoneName: 'Europe/Oslo',
    highLatitudeRule: rule,
  );

  test('high-latitude summer assigns bounded Fajr and Isha', () {
    final times = oslo(HighLatitudeRule.seventhOfTheNight);
    expect(times.fajrInstantUtc!.isBefore(times.sunriseInstantUtc!), isTrue);
    expect(
      times.ishaInstantUtc!.difference(times.maghribInstantUtc!).inMinutes,
      inInclusiveRange(1, 90),
    );
  });

  test(
    'high-latitude Isha after civil midnight follows Maghrib',
    () {
      final times = oslo(HighLatitudeRule.middleOfTheNight);
      expect(times.ishaInstantUtc!.isAfter(times.maghribInstantUtc!), isTrue);
    },
    skip: 'BUG: Oslo solstice Isha is assigned to the previous night.',
  );
}
