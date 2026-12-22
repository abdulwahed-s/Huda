import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/services/hijri_calendar_service.dart';
import 'package:huda/core/services/prayer_calendar_data.dart';
import 'package:huda/core/services/prayer_display_snapshot.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/utils/hijri_date_utils.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/data/models/cards/card_window.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';

// Exclude revision, notification status, iqamah and unrelated adjustments.
Object? _settings(PrayerDisplaySnapshot? s) {
  if (s == null) return null;
  final p = s.location;
  return (
    p.latitude, p.longitude, p.timeZoneId, p.countryCode,
    s.method, s.madhab, s.highLatitude,
    s.angles.fajr, s.angles.maghrib, s.angles.isha,
    s.offsets['maghrib'] ?? 0, s.offsets['asr'] ?? 0,
  );
}

/// Reuse prayer state for place/settings updates. Sleep until the next
/// boundary rather than polling or rebuilding on each countdown tick.
class CardTiming extends StatefulWidget {
  const CardTiming({super.key, required this.clock, required this.builder});
  final DateTime Function() clock;
  // null means unavailable. An empty list is a valid, closed window.
  final Widget Function(BuildContext, List<CardWindow>?) builder;

  @override
  State<CardTiming> createState() => _CardTimingState();
}

class _CardTimingState extends State<CardTiming> with WidgetsBindingObserver {
  final calendar = getIt.isRegistered<HijriCalendarService>()
      ? getIt<HijriCalendarService>()
      : null;
  Timer? wake;
  Object? settings;
  final timetable = <DateTime, DailyPrayerTimes>{};
  final elapsed = Stopwatch();
  DateTime? sampled;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    calendar?.addListener(refresh);
  }

  void checkClock() {
    final start = sampled;
    if (start == null) return;
    final drift = widget.clock().difference(start) - elapsed.elapsed;
    if (drift.abs() > const Duration(seconds: 1)) refresh();
  }

  void refresh() => setState(() {});
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    wake?.cancel();
    HomeClock.minutes.removeListener(checkClock);
    calendar?.removeListener(refresh);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  List<CardWindow>? current(PrayerDisplaySnapshot? snapshot) {
    wake?.cancel();
    sampled = null;
    if (snapshot == null) return null;
    try {
      final data = PrayerCalendarData(snapshot);
      final now = PrayerTimeZoneService.atInstant(
        widget.clock(),
        data.timeZoneId,
      );
      sampled = now;
      elapsed
        ..reset()
        ..start();
      final offset = Duration(minutes: data.offsets['maghrib'] ?? 0);
      // Undo the elapsed offset on the instant before looking up civil days.
      // A late sunset can still belong to the preceding prayer date.
      final base = data.localToday(now.toUtc().subtract(offset));
      DateTime date(int delta) =>
          DateTime(base.year, base.month, base.day + delta);
      DailyPrayerTimes times(int delta) => timetable.putIfAbsent(
        date(delta),
        () => data.calculate(date(delta)),
      );
      DateTime? sunset(int delta) =>
          times(delta).maghribInstantUtc?.add(offset);
      timetable.removeWhere(
        (day, _) => day.isBefore(date(-2)) || day.isAfter(date(2)),
      );
      DateTime next = PrayerTimeZoneService.fromWallClock(
        DateTime(now.year, now.month, now.day + 1),
        data.timeZoneId,
      ).toUtc();
      void consider(DateTime boundary) {
        if (boundary.isAfter(now) && boundary.isBefore(next)) next = boundary;
      }
      try {
        var day = 0;
        final center = sunset(0);
        if (center == null) return null;
        if (!center.isAfter(now)) {
          day++;
        } else if (sunset(-1)?.isAfter(now) ?? false) {
          day--;
        }
        final end = sunset(day), start = sunset(day - 1);
        if (end == null ||
            start == null ||
            !end.isAfter(now) ||
            start.isAfter(now)) {
          return null;
        }
        consider(end);
        // Schedule the Friday reminder at the saved place's actual Asr.
        final asr = date(day).weekday == DateTime.friday
            ? times(day).asrInstantUtc?.add(
                Duration(minutes: data.offsets['asr'] ?? 0),
              )
            : null;
        if (asr != null) consider(asr);
        final active = CardWindow.at(
          asr: asr,
          local: now,
          calendar: activeHijriCalendar,
          prayerDate: date(day),
          maghrib: end,
          previousMaghrib: start,
        );
        if (active.any((w) => w.matches('ramadan'))) {
          consider(end.subtract(const Duration(hours: 1)));
          consider(start.add(const Duration(minutes: 30)));
        }
        return active;
      } finally {
        wake = Timer(next.difference(now), refresh);
      }
    } on Exception {
      // A missing zone or unusable timetable cannot justify a timed hint.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = context.select<PrayerTimesCubit?, Object?>(
      (cubit) => _settings(cubit?.verifiedExportSnapshot),
    );
    if (key != settings) {
      if (settings == null) HomeClock.minutes.addListener(checkClock);
      if (key == null) HomeClock.minutes.removeListener(checkClock);
      settings = key;
      timetable.clear();
    }
    final snapshot = context.read<PrayerTimesCubit?>()?.verifiedExportSnapshot;
    return widget.builder(context, current(snapshot));
  }
}
