import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/prayer_display_name.dart';
import 'package:huda/core/services/prayer_moment_resolver.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_setup_checklist.dart';
import 'package:prayer_time_plus/prayer_time_plus.dart' show Prayer;

/// Today's prayers for Home: each prayer and sunrise with its wall time and
/// whether it has passed, is the current or next moment, or lies ahead.
(IconData, String) homePrayerUnavailable(
  AppLocalizations l10n,
  PrayerTimesState state,
) {
  final problem = prayerLocationProblemIn(state);
  return switch (problem) {
    null => (Icons.add_location_alt_outlined, l10n.prayerSetupRequired),
    PrayerLocationProblem.denied || PrayerLocationProblem.blocked => (
      Icons.location_off_outlined,
      prayerLocationProblemText(l10n, problem),
    ),
    PrayerLocationProblem.servicesOff => (
      Icons.location_disabled_outlined,
      prayerLocationProblemText(l10n, problem),
    ),
    _ => (Icons.error_outline, prayerLocationProblemText(l10n, problem)),
  };
}

enum HomeStation { passed, lit, ahead }

typedef HomeDayMoment = ({
  Prayer prayer,
  String name,
  String time,
  DateTime instant,
  HomeStation status,
});

class HomePrayerDay {
  HomePrayerDay._(this.moments, this.now, this.started);

  static const _order = [
    Prayer.fajr,
    Prayer.sunrise,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];

  static HomePrayerDay? of(BuildContext context, PrayerTimesLoaded state) {
    final l10n = AppLocalizations.of(context)!;
    final format = context.hudaFormat;
    final times = state.prayerTimes;
    final now = HomeClock.now().toUtc();
    final moment = PrayerMomentResolver.resolve(
      now: now,
      iqamah: state.iqamahSettings,
      transitions: [
        for (final entry in PrayerTimesCalculator.dailyAdjustedInstants(
          times,
          state.offsets,
        ).entries)
          PrayerTransition(prayer: entry.key, instant: entry.value),
      ],
    );
    final moments = <HomeDayMoment>[];
    for (final prayer in _order) {
      final instant = PrayerTimesCalculator.adjustedInstantFor(
        times,
        prayer,
        state.offsets,
      );
      final wall = PrayerTimesCalculator.adjustedTimeFor(
        times,
        prayer,
        state.offsets,
      );
      if (instant == null || wall == null) return null;
      if (moments.isNotEmpty && !instant.isAfter(moments.last.instant)) {
        return null;
      }
      moments.add((
        prayer: prayer,
        name: prayerDisplayName(l10n, prayer, wall),
        time: format.time(wall),
        instant: instant.toUtc(),
        status: moment?.prayer == prayer
            ? HomeStation.lit
            : !instant.isAfter(now)
            ? HomeStation.passed
            : HomeStation.ahead,
      ));
    }
    if (moment == null && !moments.last.instant.isAfter(now)) {
      final fajr = moments.first;
      moments[0] = (
        prayer: fajr.prayer,
        name: fajr.name,
        time: fajr.time,
        instant: fajr.instant,
        status: HomeStation.lit,
      );
    }
    HomeDayMoment? started;
    if (moment != null && moment.isElapsed) {
      for (final m in moments) {
        if (m.prayer == moment.prayer) started = m;
      }
    }
    return HomePrayerDay._(moments, now, started);
  }

  final List<HomeDayMoment> moments;
  final DateTime now;

  /// The prayer whose time has begun and whose iqamah window is still open.
  final HomeDayMoment? started;
}
