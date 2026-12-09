import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/prayer_notification_planner.dart';
import 'package:huda/core/services/prayer_schedule_configuration.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/services/prayer_widget_service.dart';
import 'package:prayer_time_plus/prayer_time_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_fixtures.dart';

void expectOrdered(DailyPrayerTimes times) {
  const prayers = [
    Prayer.fajr,
    Prayer.sunrise,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];
  for (var index = 1; index < prayers.length; index++) {
    final previous = times.instantForPrayer(prayers[index - 1])!;
    final current = times.instantForPrayer(prayers[index])!;
    expect(
      current.isAfter(previous),
      isTrue,
      reason: '${prayers[index].name} $current must follow $previous',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
      final followingDay = forDay(9);
      for (final day in [before, after, followingDay]) {
        expectOrdered(day);
      }
      expect(
        (before.sunrise!.hour, after.sunrise!.hour, followingDay.sunrise!.hour),
        (6, 7, 7),
      );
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

  for (final rule in [
    HighLatitudeRule.middleOfTheNight,
    HighLatitudeRule.seventhOfTheNight,
    HighLatitudeRule.twilightAngle,
  ]) {
    test('Oslo at the summer solstice has ordered times with ${rule.name}', () {
      final times = oslo(rule);
      expectOrdered(times);
      expect(
        times.ishaInstantUtc!.difference(times.maghribInstantUtc!).inMinutes,
        inInclusiveRange(1, 180),
      );
      if (rule == HighLatitudeRule.middleOfTheNight) {
        expect(times.ishaInstantUtc, DateTime.utc(2026, 6, 21, 23, 19));
        expect((times.isha!.day, times.isha!.hour), (22, 1));
      }
      if (rule == HighLatitudeRule.twilightAngle) {
        expect(times.ishaInstantUtc, DateTime.utc(2026, 6, 21, 22, 12));
      }
    });
  }

  test('Tromsø keeps a sunset after civil midnight on the prayer day', () {
    final times = PrayerTimesCalculator.compute(
      Coordinates(69.6492, 18.9553),
      DateTime.utc(2027, 7, 21),
      methodToken: 'auto',
      countryCode: 'NO',
      timeZoneName: 'Europe/Oslo',
    );
    expect(times.maghribInstantUtc, DateTime.utc(2027, 7, 21, 22, 12));
    expect(times.maghribInstantUtc!.isAfter(times.asrInstantUtc!), isTrue);
    expect((times.maghrib!.day, times.maghrib!.hour), (22, 0));
  });

  test('Kazan keeps Fajr when it falls before the starting midnight', () {
    final times = PrayerTimesCalculator.compute(
      Coordinates(55.7963, 49.1088),
      DateTime.utc(2026, 6, 21),
      methodToken: CalculationMethod.muslimWorldLeague.name,
      countryCode: 'RU',
      timeZoneName: 'Europe/Moscow',
      highLatitudeRule: HighLatitudeRule.middleOfTheNight,
    );
    expectOrdered(times);
    expect(times.fajr!.day, 20);
  });

  test('Ushuaia winter solstice has ordered times', () {
    final times = PrayerTimesCalculator.compute(
      Coordinates(-54.8019, -68.3030),
      DateTime.utc(2026, 6, 21),
      methodToken: CalculationMethod.muslimWorldLeague.name,
      countryCode: 'AR',
      timeZoneName: 'America/Argentina/Ushuaia',
      highLatitudeRule: HighLatitudeRule.twilightAngle,
    );
    expectOrdered(times);
  });

  test('polar estimates reach the widget and notification plan', () async {
    SharedPreferences.setMockInitialValues({});
    final cache = CacheHelper();
    await cache.init();
    final location = prayerLocation().copyWith(
      latitude: 69.6492,
      longitude: 18.9553,
      timeZoneId: 'Europe/Oslo',
      countryCode: 'NO',
      locality: 'Tromsø',
    );
    final display = prayerDisplay(
      location,
      revision: 1,
    ).withSettings(offsets: {});
    final now = DateTime.utc(2027, 6, 21, 10);
    final plan = PrayerNotificationPlanner(cache).buildFromConfiguration(
      now: now,
      maxEvents: 10,
      horizon: const Duration(hours: 14),
      configuration: PrayerScheduleConfiguration.fromDisplay(
        display,
        deviceTimeZoneId: location.timeZoneId,
        localeCode: 'en',
      ),
    )!;
    final payload = PrayerWidgetService.displayPayload(
      display,
      cacheHelper: cache,
      now: now,
    );
    final days = payload['precomputedDays'] as Map;
    final day = days['2027-06-21'] as Map;
    for (final (prayer, instant) in [
      (Prayer.asr, DateTime.utc(2027, 6, 21, 15, 43)),
      (Prayer.maghrib, DateTime.utc(2027, 6, 21, 22, 25)),
      (Prayer.isha, DateTime.utc(2027, 6, 21, 22, 37)),
    ]) {
      expect(day[prayer.name], instant.millisecondsSinceEpoch);
      expect(
        plan.events
            .where((event) => event.prayer == prayer)
            .map((event) => event.scheduledInstantUtc),
        contains(instant),
      );
    }
  });

  test(
    'after midnight the notification and widget use the same Isha',
    () async {
      SharedPreferences.setMockInitialValues({});
      final cache = CacheHelper();
      await cache.init();
      final location = prayerLocation().copyWith(
        latitude: 59.9139,
        longitude: 10.7522,
        timeZoneId: 'Europe/Oslo',
        countryCode: 'NO',
        locality: 'Oslo',
      );
      final display = prayerDisplay(location, revision: 1).withSettings(
        method: CalculationMethod.muslimWorldLeague.name,
        highLatitude: HighLatitudeRule.middleOfTheNight.name,
        offsets: const {'isha': 2},
      );
      final now = DateTime.utc(2026, 6, 21, 22, 5);
      final plan = PrayerNotificationPlanner(cache).buildFromConfiguration(
        now: now,
        maxEvents: 4,
        horizon: const Duration(hours: 3),
        configuration: PrayerScheduleConfiguration.fromDisplay(
          display,
          deviceTimeZoneId: location.timeZoneId,
          localeCode: 'en',
        ),
      )!;
      final payload = PrayerWidgetService.displayPayload(
        display,
        cacheHelper: cache,
        now: now,
      );
      final days = payload['precomputedDays'] as Map;
      final widgetIsha = (days['2026-06-21'] as Map)['isha'];
      final expectedIsha = DateTime.utc(2026, 6, 21, 23, 21);
      final event = plan.events.singleWhere(
        (event) => event.prayer == Prayer.isha,
      );
      expect(event.scheduledInstantUtc, expectedIsha);
      expect(widgetIsha, expectedIsha.millisecondsSinceEpoch);
    },
  );
}
