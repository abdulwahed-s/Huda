import 'package:flutter_test/flutter_test.dart';
import 'package:hijri_plus/hijri_plus.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/quran/juz_data.dart' as juz_data;
import 'package:huda/core/quran/mushaf_pagination.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/quran/quran_text.dart';
import 'package:huda/core/quran/surah_data.dart' as surah_data;
import 'package:huda/core/services/hijri_calendar_service.dart';
import 'package:huda/core/services/islamic_event_service.dart';
import 'package:huda/core/services/khatma_service.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/utils/hijri_date_utils.dart';
import 'package:huda/core/utils/hizb_calculator.dart';
import 'package:huda/cubit/hijri_calendar/hijri_calendar_cubit.dart';
import 'package:huda/cubit/ramadan/ramadan_cubit.dart';
import 'package:huda/data/models/islamic_event_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CacheHelper cache;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cache = CacheHelper();
    await cache.init();
  });

  test(
    'Hijri month lengths and year rollover respect the saved adjustment',
    () async {
      final calendar = HijriCalendarService(cache: cache);
      addTearDown(calendar.dispose);
      await calendar.initialize();
      getIt.registerSingleton<HijriCalendarService>(calendar);
      addTearDown(() => getIt.unregister<HijriCalendarService>());
      expect(calendar.daysInMonth(1446, 9), 29);
      expect(calendar.daysInMonth(1447, 9), 30);
      final lastDay = calendar.toGregorian(
        HijriDate(1447, 12, calendar.daysInMonth(1447, 12)),
      );
      expect(hijriDateFromDateTime(lastDay).year, 1447);
      await calendar.setAdjustmentChoice(HijriAdjustmentChoice.plusOne);
      final shifted = hijriDateFromDateTime(lastDay);
      expect((shifted.year, shifted.month, shifted.day), (1448, 1, 1));
      final reopened = HijriCalendarService(cache: cache);
      addTearDown(reopened.dispose);
      await reopened.initialize();
      expect(reopened.adjustmentChoice, HijriAdjustmentChoice.plusOne);
      expect(reopened.toGregorian(HijriDate(1448, 1, 1)), lastDay);
    },
  );

  test(
    'Ramadan, Eid and Dhul Hijjah remote events honor inclusive local dates',
    () async {
      final calendar = HijriCalendarService(cache: cache);
      addTearDown(calendar.dispose);
      await calendar.initialize();
      var now = DateTime(2026);
      var remote = const IslamicEventConfig(
        id: 'fixture',
        eventKey: 'ramadan',
        hijriMonth: 9,
        hijriDayStart: 1,
        hijriDayEnd: 30,
        actionRoute: '/ramadan',
        iconName: 'moon',
        priority: 1,
      );
      final service = IslamicEventService(
        cacheHelper: cache,
        hijriCalendarService: calendar,
        now: () => now,
        remoteEventLoader: () async => remote,
      );
      Future<bool> isRemote(HijriDate day) async {
        final civil = calendar.toGregorian(day);
        now = DateTime(civil.year, civil.month, civil.day, 10);
        return (await service.getActiveEvent())?.isRemoteConfigured ?? false;
      }

      expect(
        await isRemote(HijriDate(1447, 8, calendar.daysInMonth(1447, 8))),
        isFalse,
      );
      expect(await isRemote(HijriDate(1447, 9, 1)), isTrue);
      expect(service.nextRefreshAt(), now.add(const Duration(hours: 6)));
      expect(await isRemote(HijriDate(1447, 9, 30)), isTrue);
      expect(await isRemote(HijriDate(1447, 10, 1)), isFalse);

      remote = const IslamicEventConfig(
        id: 'eid',
        eventKey: 'eidAdha',
        hijriMonth: 12,
        hijriDayStart: 10,
        hijriDayEnd: 13,
        actionRoute: '/',
        iconName: 'moon',
        priority: 1,
      );
      expect(await isRemote(HijriDate(1447, 12, 9)), isFalse);
      expect(await isRemote(HijriDate(1447, 12, 10)), isTrue);
      expect(await isRemote(HijriDate(1447, 12, 13)), isTrue);
      await calendar.setAdjustmentChoice(HijriAdjustmentChoice.plusOne);
      now = now.add(const Duration(hours: 7));
      expect((await service.getActiveEvent())?.isRemoteConfigured, isNot(true));
    },
  );

  test(
    'corrupt Hijri calendar event storage opens with an empty calendar',
    () async {
      await cache.saveData(key: 'events', value: '{"1/1/1448": [');
      final calendar = HijriCalendarService(cache: cache);
      addTearDown(calendar.dispose);
      final cubit = HijriCalendarCubit(
        cacheHelper: cache,
        calendarService: calendar,
      );
      addTearDown(cubit.close);
      expect(cubit.state.events, isEmpty);
      await Future<void>.value();
    },
  );

  test(
    'Ramadan tracker includes exactly the 29 or 30 days in the chosen year',
    () async {
      await cache.saveData(key: 'latitude', value: '23.588');
      await cache.saveData(key: 'longitude', value: '58.383');
      await cache.saveData(key: 'country_code', value: 'OM');
      final calendar = HijriCalendarService(cache: cache);
      addTearDown(calendar.dispose);
      await calendar.initialize();

      for (final (year, length) in [(1446, 29), (1447, 30)]) {
        final start = calendar.toGregorian(HijriDate(year, 9, 1));
        var now = start;
        final cubit = RamadanCubit(
          cache,
          hijriCalendarService: calendar,
          now: () => now,
        );
        addTearDown(cubit.close);
        await cubit.loadRamadanData();
        final ramadan = cubit.state as RamadanLoaded;
        expect(ramadan.currentDay, 1);
        expect(
          ramadan.ramadanDays.map((day) => day.dayNumber),
          List.generate(length, (index) => index + 1),
        );
        expect(
          ramadan.ramadanDays.last.gregorianDate,
          calendar.toGregorian(HijriDate(year, 9, length)),
        );

        now = calendar.toGregorian(HijriDate(year, 10, 1));
        await cubit.loadRamadanData();
        final eid = cubit.state as RamadanLoaded;
        expect(eid.isRamadan, isFalse);
        expect(eid.currentDay, 0);
        expect(eid.hijriYear, year);
        expect(eid.ramadanDays, hasLength(length));
      }
    },
  );

  test('uneven reading plans cover all pages and ayahs once', () {
    final service = KhatmaService(cache: cache);
    addTearDown(service.dispose);
    final cumulative = [0];
    for (var surah = 1; surah <= 114; surah++) {
      cumulative.add(cumulative.last + quran.getVerseCount(surah));
    }
    int ayahIndex(int surah, int verse) => cumulative[surah - 1] + verse;

    for (final days in [1, 7, 29, 30, 31, 97, 604]) {
      var nextPage = 1;
      var nextAyah = 1;
      for (var day = 0; day < days; day++) {
        final range = service.rangeDetailsForDay(day, days);
        expect(range.startPage, nextPage);
        expect(range.endPage, greaterThanOrEqualTo(range.startPage));
        expect(ayahIndex(range.startSurah, range.startVerse), nextAyah);
        nextPage = range.endPage + 1;
        nextAyah = ayahIndex(range.endSurah, range.endVerse) + 1;
      }
      expect(nextPage, 605);
      expect(nextAyah, 6237);
    }
  });

  test(
    'resume a plan, record successive days and stop at completion',
    () async {
      final service = KhatmaService(cache: cache);
      addTearDown(service.dispose);
      await service.startPlanFromDay(7, 4);
      expect(service.currentDayIndex, 4);
      expect(service.totalPagesRead, 4 * 604 ~/ 7);
      await service.markTodayDone();
      expect(service.currentDayIndex, 5);
      expect(service.pagesRemaining, 604 - 5 * 604 ~/ 7);
      for (var i = 0; i < 3; i++) {
        await service.markTodayDone();
      }
      expect(service.isCompleted, isTrue);
      expect(service.currentDayIndex, 7);
      expect(service.pagesRemaining, 0);
    },
  );

  test(
    'Quran text, both paginations, juz tables and Hizb boundaries are consistent',
    () {
      expect(surah_data.surah, hasLength(114));
      expect(juz_data.juz, hasLength(30));
      final all = [
        for (var surah = 1; surah <= 114; surah++)
          for (var verse = 1; verse <= quran.getVerseCount(surah); verse++)
            (surah, verse),
      ];
      expect(all, hasLength(6236));
      expect(
        quranText.map(
          (verse) => (verse['surah_number'], verse['verse_number']),
        ),
        all,
      );
      final juzVerses = [
        for (var juz = 1; juz <= 30; juz++)
          for (final range in quran.getSurahAndVersesFromJuz(juz).entries)
            for (
              var verse = range.value.first;
              verse <= range.value.last;
              verse++
            )
              (range.key, verse),
      ];
      expect(juzVerses, all);

      for (final pagination in [
        MushafPagination.madani,
        MushafPagination.indopak,
      ]) {
        final verses = <(int, int)>[];
        for (var page = 1; page <= pagination.pageCount; page++) {
          for (final section in pagination.sectionsOf(page).cast<Map>()) {
            for (
              var verse = section['start'] as int;
              verse <= (section['end'] as int);
              verse++
            ) {
              final surah = section['surah'] as int;
              expect(pagination.pageOf(surah, verse), page);
              verses.add((surah, verse));
            }
          }
        }
        expect(verses, all);
      }
      expect(getHizbTextForPage(quran.getPageData(1)), 'Hizb 1');
      expect(
        getHizbTextForPage(quran.getPageData(quran.getPageNumber(2, 142))),
        'Hizb 3',
      );
      expect(
        getHizbTextForPage(quran.getPageData(quran.getPageNumber(2, 26))),
        '1/4 Hizb 1',
      );
    },
  );
}
