import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/services/prayer_moment_resolver.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/cubit/islamic_event/islamic_event_cubit.dart';
import 'package:huda/core/services/prayer_display_snapshot.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_countdown.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/home_gallery.dart';
import 'package:huda/presentation/widgets/home/home_identity.dart';
import 'package:huda/presentation/widgets/home/home_prayer_day.dart';
import 'package:huda/presentation/widgets/home/special_event/day/day_moment.dart';
import 'package:huda/presentation/widgets/home/special_event/day/day_stage.dart';
import 'package:huda/presentation/widgets/home/special_event/event_visual_identity.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_identity.dart';
import 'package:prayer_time_plus/prayer_time_plus.dart' show Prayer;

// Prayer today: "the lit hour". The time left is the hero, set large in a
// soft halo of five petals of light, one per prayer: passed petals glow, the
// next brightens as it nears. The petals light in turn as Home opens (the
// first lamps of Home's lamplighter). Under it the moment's line and the
// day as a quiet timetable with a five-petal rosette per prayer.

/// Paints a five-petal rosette: five round petals around a heart. Filled
/// for passed and current prayers, a fine outline for those ahead.
void paintHomeRosette(
  Canvas canvas,
  Offset center,
  double radius,
  Color color, {
  bool filled = true,
  double stroke = 1,
}) {
  final petal = radius * 0.44;
  final reach = radius * 0.52;
  final paint = Paint()
    ..color = color
    ..isAntiAlias = true
    ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
    ..strokeWidth = stroke;
  final petals = Path();
  for (var i = 0; i < 5; i++) {
    final a = -math.pi / 2 + i * 2 * math.pi / 5;
    petals.addOval(
      Rect.fromCircle(
        center: center + Offset(math.cos(a), math.sin(a)) * reach,
        radius: petal,
      ),
    );
  }
  if (filled) {
    canvas.drawPath(petals, paint);
  } else {
    // The outline of the union: draw each petal's outer arc only.
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      final c = center + Offset(math.cos(a), math.sin(a)) * reach;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: petal),
        a - math.pi * 0.62,
        math.pi * 1.24,
        false,
        paint,
      );
    }
  }
  canvas.drawCircle(
    center,
    radius * (filled ? 0.24 : 0.16),
    Paint()..color = filled ? color : color.withValues(alpha: color.a * 0.9),
  );
}

class HomeRosette extends StatelessWidget {
  const HomeRosette({
    super.key,
    required this.color,
    this.size = 16,
    this.filled = true,
  });

  final Color color;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _RosettePainter(color: color, filled: filled),
  );
}

class _RosettePainter extends CustomPainter {
  const _RosettePainter({required this.color, required this.filled});

  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) => paintHomeRosette(
    canvas,
    size.center(Offset.zero),
    size.shortestSide / 2,
    color,
    filled: filled,
    stroke: 0.9,
  );

  @override
  bool shouldRepaint(_RosettePainter old) =>
      old.color != color || old.filled != filled;
}

/// How strongly each prayer's petal is lit (0 = clear, 1 = full).
List<double> homeHaloLevels(HomePrayerDay? day, double near) {
  final five = [
    for (final m in day?.moments ?? const <HomeDayMoment>[])
      if (m.prayer != Prayer.sunrise) m,
  ];
  if (five.length != 5) return List.filled(5, 0.05);
  return [
    for (final m in five)
      switch (m.status) {
        HomeStation.passed => 0.34,
        HomeStation.lit => 0.42 + 0.5 * near,
        HomeStation.ahead => 0.05,
      },
  ];
}

/// The halo of five petals behind the countdown.
class HomePrayerHalo extends StatelessWidget {
  const HomePrayerHalo({
    super.key,
    required this.size,
    required this.levels,
    required this.near,
    required this.child,
  });

  final double size;
  final List<double> levels;
  final double near;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final lights = [
      for (var i = 0; i < 5; i++) HomeLamplighter.lightOf(context, i),
    ];
    return SizedBox(
      width: size,
      height: size * 0.82,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: -size * 0.09,
            height: size,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _HaloPainter(
                  gilt: tokens.gilt,
                  levels: levels,
                  near: near,
                  lights: lights,
                  day: HomeDayStage.of(context),
                  rtl: Directionality.of(context) == TextDirection.rtl,
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _HaloPainter extends CustomPainter {
  _HaloPainter({
    required this.gilt,
    required this.levels,
    required this.near,
    required this.lights,
    required this.day,
    required this.rtl,
  }) : super(repaint: Listenable.merge([...lights, day]));

  final Color gilt;
  final List<double> levels;
  final double near;
  final List<Animation<double>> lights;

  /// Before a special day opens, its light goes round the petals.
  final ValueListenable<DayMoment?>? day;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final first = lights.first.value;
    canvas.drawCircle(
      c,
      s * 0.45,
      Paint()
        ..shader = RadialGradient(
          colors: [
            gilt.withValues(alpha: (0.14 + 0.24 * near) * first),
            gilt.withValues(alpha: (0.05 + 0.08 * near) * first),
            gilt.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: c, radius: s * 0.45)),
    );
    final petal = Rect.fromCenter(
      center: Offset(c.dx, c.dy - s * 0.28),
      width: s * 0.22,
      height: s * 0.34,
    );
    for (var i = 0; i < 5; i++) {
      final light = lights[i].value;
      final k = math.min(
        1.25,
        levels[i] * light +
            0.05 * (1 - light) +
            0.95 * (day?.value?.petal(i) ?? 0),
      );
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate((rtl ? -1 : 1) * i * 2 * math.pi / 5);
      canvas.translate(-c.dx, -c.dy);
      canvas.drawOval(
        petal,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.3),
            radius: 0.65,
            colors: [
              gilt.withValues(alpha: 0.7 * k),
              gilt.withValues(alpha: 0),
            ],
          ).createShader(petal),
      );
      canvas.drawOval(
        petal,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = gilt.withValues(alpha: 0.04 + 0.3 * k),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) =>
      old.day != day ||
      old.gilt != gilt ||
      old.near != near ||
      old.rtl != rtl ||
      !_same(old.levels, levels);

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The moment the hero shows: the prayer that has just begun while its
/// iqamah window is open, otherwise [next].
HomeNextPrayer? homeLitMoment(HomePrayerDay? day, HomeNextPrayer? next) {
  final started = day?.started;
  if (started == null) return next;
  return (
    prayer: started.prayer,
    name: started.name,
    time: started.time,
    instant: started.instant,
    started: true,
    minutesSince: day!.now.difference(started.instant).inMinutes,
    tomorrow: false,
  );
}

/// Rebuilds [builder] at each minute boundary, so "started N min ago" and
/// the lit petal stay true while nothing else changes.
class HomeMinuteTick extends StatelessWidget {
  const HomeMinuteTick({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: HomeClock.minutes,
    builder: (context, _) => builder(context),
  );
}

/// How near the next prayer is, from 0 (an hour and a half or more) to 1.
double homePrayerNear(HomeNextPrayer? next) {
  if (next == null || next.started) return next?.started == true ? 1 : 0;
  final left = next.instant.difference(HomeClock.now().toUtc()).inSeconds;
  return (1 - left / (90 * 60)).clamp(0.0, 1.0);
}

bool homeIsRamadan(BuildContext context) {
  final state = context.watch<IslamicEventCubit>().state;
  return state is IslamicEventActive &&
      switch (IslamicEventKind.tryParse(state.event.eventKey)) {
        IslamicEventKind.ramadan || IslamicEventKind.lastTenRamadan => true,
        _ => false,
      };
}

/// The countdown block: the eyebrow (next prayer and its name, or "Iftar"),
/// the time left set large and rolling, then the time it falls.
class HomeLitCount extends StatelessWidget {
  const HomeLitCount({
    super.key,
    required this.next,
    this.compact = false,
    this.align = TextAlign.center,
  });

  final HomeNextPrayer? next;
  final bool compact;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final format = context.hudaFormat;
    final next = this.next;
    final cross = align == TextAlign.center
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;
    final muted = tokens.onChrome.withValues(alpha: 0.74);
    final counter = context.type.counter.copyWith(
      color: tokens.onChrome,
      fontSize: compact ? 56 : null,
      height: 1.05,
      shadows: [
        Shadow(color: tokens.gilt.withValues(alpha: 0.35), blurRadius: 28),
      ],
    );
    if (next == null) {
      return Text(
        l10n.prayerTimes,
        textAlign: align,
        style: theme.textTheme.headlineMedium?.copyWith(color: tokens.onChrome),
      );
    }
    final iftar =
        !next.started &&
        next.prayer == Prayer.maghrib &&
        homeIsRamadan(context);
    final eyebrow = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: context.capitals(
              next.started
                  ? l10n.prayerHeroStarted
                  : iftar
                  ? l10n.iftarLabel
                  : l10n.nextPrayer,
            ),
          ),
          if (!iftar) ...[
            const TextSpan(text: '  ·  '),
            TextSpan(
              text: context.capitals(next.name),
              style: TextStyle(color: tokens.onChrome),
            ),
          ],
        ],
      ),
      textAlign: align,
      style: context.type.eyebrow.copyWith(color: tokens.gilt),
    );
    final when = next.tomorrow
        ? l10n.remindersNextTomorrow(next.time)
        : iftar
        ? '${next.name}${format.separator}${next.time}'
        : l10n.prayerWidgetAtTime(next.time);
    final Widget big = next.started
        ? Text(
            format.localize(l10n.prayerHeroStartedAgo(next.minutesSince)),
            textAlign: align,
            style: format.style(
              theme.textTheme.headlineMedium!.copyWith(color: tokens.onChrome),
            ),
          )
        : HudaCountdown(
            target: next.instant,
            clock: HomeClock.now,
            style: counter,
            unitColor: muted,
            unitScale: 0.34,
            smallUnitScale: 0.3,
            arrival: Text(
              l10n.prayerTimelineNow,
              style: counter.copyWith(color: tokens.gilt),
            ),
            shine: tokens.onChrome,
            onArrived: () => HomeNextPrayerBuilder.arrived(context),
          );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: cross,
        children: [
          eyebrow,
          SizedBox(height: tokens.space.xs),
          FittedBox(fit: BoxFit.scaleDown, child: big),
          SizedBox(height: tokens.space.xxs),
          Text(
            next.started ? next.time : when,
            textAlign: align,
            style: format.style(
              theme.textTheme.bodyLarge!.copyWith(color: muted),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------- the moment's line

typedef HomeMomentLine = ({String text, String source});

/// A line for the moment: the Qur'an or an authentic hadith with its
/// reference (the macOS companion's checked set), or null when nothing fits.
/// Mirrors `PrayerMenuSnapshot.lineKey(at:)` on macOS.
HomeMomentLine? homeMomentLine(BuildContext context, PrayerTimesLoaded state) {
  final l10n = AppLocalizations.of(context)!;
  final times = state.prayerTimes;
  DateTime? at(Prayer p) => PrayerTimesCalculator.adjustedInstantFor(
    times,
    p,
    state.offsets,
  )?.toUtc();
  final fajr = at(Prayer.fajr), sunrise = at(Prayer.sunrise);
  final dhuhr = at(Prayer.dhuhr), asr = at(Prayer.asr);
  final maghrib = at(Prayer.maghrib), isha = at(Prayer.isha);
  if (fajr == null ||
      sunrise == null ||
      dhuhr == null ||
      asr == null ||
      maghrib == null ||
      isha == null) {
    return null;
  }
  final now = HomeClock.now().toUtc();
  final zone = context.read<PrayerTimesCubit>().prayerTimeZoneId;
  final wall = zone == null
      ? now.toLocal()
      : PrayerTimeZoneService.wallClockAtInstant(now, zone);
  final friday = wall.weekday == DateTime.friday;
  final moment = PrayerMomentResolver.resolve(
    now: now,
    iqamah: state.iqamahSettings,
    transitions: [
      for (final p in [
        Prayer.fajr,
        Prayer.dhuhr,
        Prayer.asr,
        Prayer.maghrib,
        Prayer.isha,
      ])
        PrayerTransition(prayer: p, instant: at(p)!),
    ],
  );
  const minute = Duration(minutes: 1);
  DateTime end(Prayer p, DateTime t) =>
      t.add(state.iqamahSettings.windowFor(p));
  bool within(DateTime a, DateTime b) => !now.isBefore(a) && now.isBefore(b);

  final key = () {
    if (moment != null) {
      if (!moment.isElapsed &&
          moment.prayerInstant.difference(now) <= minute * 10) {
        return 'wudu';
      }
      if (moment.isElapsed &&
          now.difference(moment.prayerInstant) < minute * 4) {
        return 'adhan';
      }
      if (moment.isElapsed) {
        return moment.prayer == Prayer.fajr ? 'fajrSunnah' : 'iqamah';
      }
    }
    if (within(end(Prayer.fajr, fajr), sunrise)) return 'morning';
    if (within(sunrise, sunrise.add(minute * 20))) return null;
    if (within(sunrise.add(minute * 20), dhuhr.subtract(minute * 45))) {
      return friday ? 'kahf' : 'duha';
    }
    if (within(dhuhr.subtract(minute * 45), dhuhr)) {
      return friday ? 'salawat' : 'beforeDhuhr';
    }
    if (within(end(Prayer.dhuhr, dhuhr), asr.subtract(minute * 45))) {
      return friday ? 'salawat' : 'middle';
    }
    if (within(asr.subtract(minute * 45), asr)) return 'beforeAsr';
    if (within(end(Prayer.asr, asr), maghrib)) {
      return friday ? 'fridayHour' : 'evening';
    }
    if (within(end(Prayer.maghrib, maghrib), isha)) return 'afterMaghrib';
    final ishaEnd = end(Prayer.isha, isha);
    if (within(ishaEnd, ishaEnd.add(minute * 120))) return 'witr';
    // The night runs from Maghrib to Fajr; its last third is for duʿa.
    final (DateTime, DateTime) night;
    if (now.isBefore(fajr)) {
      night = (maghrib.subtract(const Duration(days: 1)), fajr);
    } else if (!now.isBefore(ishaEnd)) {
      night = (maghrib, fajr.add(const Duration(days: 1)));
    } else {
      return null;
    }
    final lastThird = night.$2.subtract(night.$2.difference(night.$1) ~/ 3);
    return now.isBefore(lastThird) ? 'kursi' : 'lastThird';
  }();
  return switch (key) {
    'wudu' => (
      text: l10n.macPrayerMenuLineWudu,
      source: l10n.macPrayerMenuSourceWudu,
    ),
    'adhan' => (
      text: l10n.macPrayerMenuLineAdhan,
      source: l10n.macPrayerMenuSourceAdhan,
    ),
    'iqamah' => (
      text: l10n.macPrayerMenuLineIqamah,
      source: l10n.macPrayerMenuSourceIqamah,
    ),
    'fajrSunnah' => (
      text: l10n.macPrayerMenuLineFajrSunnah,
      source: l10n.macPrayerMenuSourceFajrSunnah,
    ),
    'morning' => (
      text: l10n.macPrayerMenuLineMorning,
      source: l10n.macPrayerMenuSourceMorning,
    ),
    'duha' => (
      text: l10n.macPrayerMenuLineDuha,
      source: l10n.macPrayerMenuSourceDuha,
    ),
    'beforeDhuhr' => (
      text: l10n.macPrayerMenuLineBeforeDhuhr,
      source: l10n.macPrayerMenuSourceBeforeDhuhr,
    ),
    'middle' => (
      text: l10n.macPrayerMenuLineMiddle,
      source: l10n.macPrayerMenuSourceMiddle,
    ),
    'beforeAsr' => (
      text: l10n.macPrayerMenuLineBeforeAsr,
      source: l10n.macPrayerMenuSourceBeforeAsr,
    ),
    'evening' => (
      text: l10n.macPrayerMenuLineEvening,
      source: l10n.macPrayerMenuSourceEvening,
    ),
    'afterMaghrib' => (
      text: l10n.macPrayerMenuLineAfterMaghrib,
      source: l10n.macPrayerMenuSourceAfterMaghrib,
    ),
    'witr' => (
      text: l10n.macPrayerMenuLineWitr,
      source: l10n.macPrayerMenuSourceWitr,
    ),
    'kursi' => (
      text: l10n.macPrayerMenuLineKursi,
      source: l10n.macPrayerMenuSourceKursi,
    ),
    'lastThird' => (
      text: l10n.macPrayerMenuLineLastThird,
      source: l10n.macPrayerMenuSourceLastThird,
    ),
    'kahf' => (
      text: l10n.macPrayerMenuLineKahf,
      source: l10n.macPrayerMenuSourceKahf,
    ),
    'salawat' => (
      text: l10n.macPrayerMenuLineSalawat,
      source: l10n.macPrayerMenuSourceSalawat,
    ),
    'fridayHour' => (
      text: l10n.macPrayerMenuLineFridayHour,
      source: l10n.macPrayerMenuSourceFridayHour,
    ),
    _ => null,
  };
}

class HomeMomentLineView extends StatelessWidget {
  const HomeMomentLineView({
    super.key,
    required this.line,
    this.onChrome = true,
    this.align = TextAlign.center,
  });

  final HomeMomentLine line;
  final bool onChrome;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final format = context.hudaFormat;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final ink = onChrome
        ? tokens.onChrome.withValues(alpha: 0.88)
        : theme.colorScheme.onSurface;
    final source = onChrome ? tokens.gilt : tokens.ornament;
    return Semantics(
      container: true,
      label: '${line.text} ${line.source}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: align == TextAlign.center
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            line.text,
            textAlign: align,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: ink,
              fontStyle: arabic ? FontStyle.normal : FontStyle.italic,
            ),
          ),
          SizedBox(height: tokens.space.xxs),
          Text(
            format.localize(line.source),
            textAlign: align,
            style: format.style(
              theme.textTheme.labelMedium!.copyWith(
                color: source,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- timetable

/// The day as a quiet timetable: Fajr, sunrise (small), Dhuhr or Jumuʿah,
/// Asr, Maghrib and Isha, each under a rosette; the current or next prayer
/// lit from below with a gilt rule.
class HomeTimetable extends StatelessWidget {
  const HomeTimetable({super.key, required this.day, this.onChrome = true});

  final HomePrayerDay? day;
  final bool onChrome;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final format = context.hudaFormat;
    final moments = day?.moments;
    if (moments == null) return const SizedBox.shrink();
    final ink = onChrome ? tokens.onChrome : theme.colorScheme.onSurface;
    final gilt = onChrome ? tokens.gilt : tokens.ornament;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final m in moments)
            Flexible(
              flex: m.prayer == Prayer.sunrise ? 7 : 10,
              child: _Cell(moment: m, ink: ink, gilt: gilt, format: format),
            ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.moment,
    required this.ink,
    required this.gilt,
    required this.format,
  });

  final HomeDayMoment moment;
  final Color ink;
  final Color gilt;
  final HudaFormat format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final small = moment.prayer == Prayer.sunrise;
    final lit = moment.status == HomeStation.lit;
    final passed = moment.status == HomeStation.passed;
    final mark = small
        ? Icon(Icons.wb_twilight_rounded, size: 14, color: gilt)
        : HomeRosette(
            color: passed ? gilt.withValues(alpha: 0.6) : gilt,
            filled: lit || passed,
            size: lit ? 16 : 14,
          );
    final nameStyle =
        (small ? theme.textTheme.labelMedium : theme.textTheme.titleSmall)!
            .copyWith(
              color: lit ? gilt : ink,
              fontWeight: lit ? FontWeight.w700 : FontWeight.w400,
              fontStyle: small ? FontStyle.italic : null,
            );
    final timeStyle = format.style(
      (small ? theme.textTheme.labelSmall : theme.textTheme.bodySmall)!
          .copyWith(color: ink.withValues(alpha: lit ? 1 : 0.82)),
    );
    return Semantics(
      label: '${moment.name} ${moment.time}',
      selected: lit,
      excludeSemantics: true,
      child: Opacity(
        opacity: passed ? 0.62 : (small ? 0.82 : 1),
        child: DecoratedBox(
          decoration: lit
              ? BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(tokens.radius.md),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      gilt.withValues(alpha: 0.2),
                      gilt.withValues(alpha: 0),
                    ],
                  ),
                  border: Border(bottom: BorderSide(color: gilt, width: 1.5)),
                )
              : const BoxDecoration(),
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: tokens.space.xs,
              horizontal: 2,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(height: 16, child: Center(child: mark)),
                SizedBox(height: tokens.space.xxs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(moment.name, maxLines: 1, style: nameStyle),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(moment.time, maxLines: 1, style: timeStyle),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ place + status

/// The place, and under it an honest status line that stays silent unless
/// the times are updating, provisional, need checking, or failed.
class HomePrayerPlace extends StatelessWidget {
  const HomePrayerPlace({super.key, required this.state, this.onOpen});

  final PrayerTimesLoaded state;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final muted = tokens.onChrome.withValues(alpha: 0.74);
    final issues = state.workflowIssues;
    final failed =
        issues.contains(PrayerWorkflowIssue.calculation) ||
        issues.contains(PrayerWorkflowIssue.storage);
    Widget? status;
    final small = theme.textTheme.labelMedium!.copyWith(
      color: muted,
      fontWeight: FontWeight.w400,
    );
    Widget lamp({required bool lit, Color? color}) => Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: lit ? tokens.gilt : (color ?? Colors.transparent),
        border: lit || color != null
            ? null
            : Border.all(color: tokens.gilt, width: 1.2),
        boxShadow: lit
            ? [
                BoxShadow(
                  color: tokens.gilt.withValues(alpha: 0.6),
                  blurRadius: 6,
                ),
              ]
            : null,
      ),
    );
    Widget line(Widget mark, String text, {Widget? trailing}) => Padding(
      padding: EdgeInsets.only(top: tokens.space.xxs),
      child: Semantics(
        liveRegion: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            mark,
            SizedBox(width: tokens.space.xs),
            Flexible(
              child: Text(text, textAlign: TextAlign.center, style: small),
            ),
            ?trailing,
          ],
        ),
      ),
    );
    if (state.workflowRetrying) {
      status = line(const HudaLampSpinner(size: 12), l10n.prayerRetryingTitle);
    } else if (failed) {
      status = line(
        lamp(lit: false, color: theme.colorScheme.error),
        issues.contains(PrayerWorkflowIssue.calculation)
            ? l10n.prayerFixCalculationTitle
            : l10n.prayerFixSavingTitle,
        trailing: TextButton(
          onPressed: () =>
              context.read<PrayerTimesCubit>().retryPrayerUpdates(),
          style: TextButton.styleFrom(
            foregroundColor: tokens.gilt,
            minimumSize: const Size(48, 40),
          ),
          child: Text(l10n.retry),
        ),
      );
    } else if (state.updating) {
      status = line(lamp(lit: true), l10n.prayerLocationUpdating);
    } else if (state.provisional) {
      status = line(lamp(lit: false), l10n.prayerTimesProvisional);
    } else if (issues.contains(PrayerWorkflowIssue.verification)) {
      status = line(lamp(lit: false), l10n.prayerFixCheckTitle);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: onOpen != null,
          child: InkWell(
            onTap: onOpen,
            borderRadius: BorderRadius.circular(tokens.radius.md),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: tokens.space.xs),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.place_outlined, size: 16, color: muted),
                    SizedBox(width: tokens.space.xxs),
                    Flexible(
                      child: Text(
                        prayerPlaceName(l10n, state),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: muted,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ?status,
      ],
    );
  }
}
