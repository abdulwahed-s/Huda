
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/prayer_display_name.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/presentation/widgets/design/huda_countdown.dart';
import 'package:huda/presentation/widgets/design/huda_countdown_format.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/core/theme/huda_theme_scope.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/hijri_date_utils.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/data/models/countdown_model.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_still.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_sky.dart';

export 'package:huda/presentation/widgets/prayer_times/prayer_sky.dart';


class PrayerSkyBand extends StatelessWidget {
  const PrayerSkyBand({
    super.key,
    required this.child,
    this.padding,
    this.times,
    this.hour,
    this.skyRoom = 0,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  final PrayerSkyTimes? times;
  final double? hour;

  final double skyRoom;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final radius = BorderRadius.circular(tokens.radius.lg);
    final base =
        padding?.resolve(Directionality.of(context)) ??
        EdgeInsets.all(tokens.space.md);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: tokens.gilt.withValues(alpha: 0.16)),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: HudaNight(
          ground: false,
          child: Stack(
            children: [
              Positioned.fill(
                child: PrayerSky(
                  times: times ?? PrayerSkyTimes.fallback,
                  hour: hour ?? prayerSkyHour(DateTime.now()),
                  veil: true,
                ),
              ),
              Padding(
                padding: base.copyWith(bottom: base.bottom + skyRoom),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PrayerSkyCard extends StatelessWidget {
  const PrayerSkyCard({
    super.key,
    required this.state,
    required this.countdown,
    required this.now,
    required this.locationMode,
    required this.timeZoneId,
    required this.onOpenLocation,
    this.clock = DateTime.now,
  });

  final DateTime Function() clock;

  final PrayerTimesLoaded state;
  final NextPrayerCountdown? countdown;
  final DateTime now;
  final PrayerLocationMode locationMode;
  final String? timeZoneId;

  final VoidCallback onOpenLocation;

  DateTime _wallClock(DateTime instant) => timeZoneId == null
      ? instant.toLocal()
      : PrayerTimeZoneService.wallClockAtInstant(instant, timeZoneId!);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final space = tokens.space;
    final times = PrayerSkyTimes.of(state, _wallClock);
    final hour = prayerSkyHour(_wallClock(now.toUtc()));
    return LayoutBuilder(
      builder: (context, constraints) {
        final short = MediaQuery.sizeOf(context).height < 480;
        final beside = short && constraints.maxWidth >= 420;
        final words = _Words(
          clock: clock,
          compact: beside,
          countdown: countdown,
          wallClock: _wallClock,
          provisional: state.provisional,
        );
        return PrayerSkyBand(
          times: times,
          hour: hour,
          padding: EdgeInsets.fromLTRB(space.md, space.md, space.md, space.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PlaceRow(
                place: prayerPlaceName(l10n, state),
                automatic: locationMode == PrayerLocationMode.automatic,
                updating: state.updating,
                onTap: onOpenLocation,
              ),
              SizedBox(height: space.sm),
              words,
              SizedBox(
                height: beside ? space.lg : (short ? space.xxl : space.giant),
              ),
              _DayLine(state: state),
            ],
          ),
        );
      },
    );
  }
}

const prayerSkyTextShadows = [
  Shadow(color: Color(0x73000000), blurRadius: 10),
  Shadow(color: Color(0x40000000), blurRadius: 3, offset: Offset(0, 1)),
];

String prayerPlaceName(AppLocalizations l10n, PrayerTimesLoaded state) {
  if (state.placemarks.isEmpty) return l10n.unknown;
  final place = state.placemarks.first;
  final parts = <String?>[
    place.locality,
    place.country,
  ].whereType<String>().where((part) => part.trim().isNotEmpty).toList();
  return parts.isEmpty ? l10n.unknown : parts.join(', ');
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.place,
    required this.automatic,
    required this.updating,
    required this.onTap,
  });

  final String place;
  final bool automatic;
  final bool updating;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final label = l10n.prayerLocationRowSemantics(place);
    return Row(
      children: [
        Flexible(
          child: Tooltip(
            message: l10n.prayerLocationTitle,
            child: Semantics(
              button: true,
              label: label,
              excludeSemantics: true,
              child: InkWell(
                key: const ValueKey('prayer-open-location'),
                onTap: onTap,
                borderRadius: BorderRadius.circular(tokens.radius.md),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(end: tokens.space.xxs),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          automatic
                              ? Icons.near_me_rounded
                              : Icons.location_on_rounded,
                          size: 18,
                          color: tokens.gilt,
                        ),
                        SizedBox(width: tokens.space.xs),
                        Flexible(
                          child: Text(
                            place,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: tokens.onChrome,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: tokens.onChromeMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: tokens.motion.of(context, tokens.motion.medium),
          child: updating
              ? Semantics(
                  key: const ValueKey('prayer-place-updating'),
                  liveRegion: true,
                  label: l10n.prayerLocationUpdating,
                  excludeSemantics: true,
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(start: tokens.space.xs),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        HudaLampSpinner(size: 14, color: tokens.gilt),
                        SizedBox(width: tokens.space.xxs),
                        Text(
                          l10n.prayerLocationUpdating,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: tokens.onChromeMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _Words extends StatelessWidget {
  const _Words({
    required this.clock,
    this.compact = false,
    required this.countdown,
    required this.wallClock,
    required this.provisional,
  });

  final NextPrayerCountdown? countdown;
  final DateTime Function(DateTime instant) wallClock;
  final bool provisional;

  final bool compact;

  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final l10n = AppLocalizations.of(context)!;
    final format = context.hudaFormat;
    final countdown = this.countdown;
    final ready = countdown?.prayer != null && countdown?.instant != null;
    final elapsed = ready && countdown!.isPastPrayer;
    final at = ready ? wallClock(countdown!.instant!) : null;
    final name = ready ? prayerDisplayName(l10n, countdown!.prayer!, at) : '…';
    final time = at == null ? null : format.time(at);
    final startedAgo = elapsed
        ? format.localize(
            l10n.prayerHeroStartedAgo(countdown.secondsPassed ~/ 60),
          )
        : null;
    final left = ready && !elapsed ? countdown!.duration.inSeconds : null;
    final counter = left == null
        ? null
        : CountdownFormat.spoken(Duration(seconds: left), l10n);
    final unitColor = Color.lerp(tokens.onChrome, tokens.onChromeMuted, 0.4);
    Widget arrival(TextStyle? style) => Text(
      l10n.prayerTimelineNow,
      style: style?.copyWith(color: tokens.gilt),
    );

    final eyebrow = Text(
      context.capitals(elapsed ? l10n.prayerHeroStarted : l10n.nextPrayer),
      style: context.type.eyebrow.copyWith(
        color: tokens.gilt,
        shadows: prayerSkyTextShadows,
      ),
    );
    final title = Text(
      name,
      maxLines: 2,
      style:
          (compact
                  ? theme.textTheme.headlineMedium
                  : theme.textTheme.displaySmall)
              ?.copyWith(
                color: tokens.onChrome,
                shadows: prayerSkyTextShadows,
                height: 1.1,
              ),
    );
    final detail = Wrap(
      spacing: tokens.space.sm,
      runSpacing: tokens.space.xxs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (time != null)
          Text(
            time,
            style: format.style(
              theme.textTheme.titleMedium!.copyWith(
                color: tokens.onChrome,
                shadows: prayerSkyTextShadows,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        if (elapsed) _Chip(label: l10n.prayerTimelineNow, lit: true),
        if (startedAgo != null)
          Text(
            startedAgo,
            style: format.style(
              theme.textTheme.bodyMedium!.copyWith(
                color: tokens.onChromeMuted,
                shadows: prayerSkyTextShadows,
              ),
            ),
          ),
        if (provisional)
          _Chip(
            label: l10n.prayerTimesProvisional,
            icon: Icons.hourglass_top_rounded,
          ),
      ],
    );
    final remaining = !ready
        ? Text(
            format.digits('--:--'),
            textDirection: TextDirection.ltr,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: tokens.onChromeMuted,
              shadows: prayerSkyTextShadows,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          )
        : counter == null
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              HudaCountdown(
                target: countdown!.instant!,
                clock: clock,
                style: theme.textTheme.headlineMedium!.copyWith(
                  color: tokens.onChrome,
                  shadows: prayerSkyTextShadows,
                ),
                unitColor: unitColor,
                unitScale: 0.48,
                smallUnitScale: 0.4,
                arrival: arrival(theme.textTheme.headlineMedium),
              ),
              Text(
                l10n.prayerHeroRemaining,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: tokens.onChromeMuted,
                  shadows: prayerSkyTextShadows,
                ),
              ),
            ],
          );

    return Semantics(
      container: true,
      liveRegion: false,
      label: ready
          ? [
              elapsed ? l10n.prayerHeroStarted : l10n.nextPrayer,
              name,
              ?time,
              ?startedAgo,
              if (counter != null) '$counter ${l10n.prayerHeroRemaining}',
              if (provisional) l10n.prayerTimesProvisional,
            ].join(', ')
          : l10n.prayerCountdownLoadingText,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                eyebrow,
                Wrap(
                  spacing: tokens.space.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [title, detail],
                ),
                if (left != null)
                  Wrap(
                    spacing: tokens.space.xs,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      HudaCountdown(
                        target: countdown!.instant!,
                        clock: clock,
                        spring: HudaSpring.focus,
                        style: theme.textTheme.titleLarge!.copyWith(
                          color: tokens.onChrome,
                          shadows: prayerSkyTextShadows,
                        ),
                        unitColor: unitColor,
                        unitScale: 0.6,
                        smallUnitScale: 0.52,
                        arrival: arrival(theme.textTheme.titleLarge),
                      ),
                      Text(
                        l10n.prayerHeroRemaining,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: tokens.onChromeMuted,
                          shadows: prayerSkyTextShadows,
                        ),
                      ),
                    ],
                  ),
              ],
            );
          }
          final words = HudaStill(
            bleed: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                eyebrow,
                title,
                SizedBox(height: tokens.space.xxs),
                detail,
              ],
            ),
          );
          if (remaining == null) return words;
          final scale = MediaQuery.textScalerOf(context).scale(1);
          if (constraints.maxWidth < 250 * scale) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                words,
                SizedBox(height: tokens.space.xs),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: remaining,
                ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: words),
              SizedBox(width: tokens.space.sm),
              remaining,
            ],
          );
        },
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.icon, this.lit = false});

  final String label;
  final IconData? icon;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final icon = this.icon;
    return Container(
      padding: EdgeInsetsDirectional.fromSTEB(
        tokens.space.xs,
        tokens.space.xxs / 2,
        tokens.space.xs,
        tokens.space.xxs / 2,
      ),
      decoration: BoxDecoration(
        color: lit ? tokens.gilt : tokens.onChrome.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(tokens.radius.sm),
        border: lit
            ? null
            : Border.all(color: tokens.onChrome.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: tokens.onChrome),
            SizedBox(width: tokens.space.xxs),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: lit ? tokens.chrome : tokens.onChrome,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayLine extends StatelessWidget {
  const _DayLine({required this.state});

  final PrayerTimesLoaded state;

  @override
  Widget build(BuildContext context) {
    final times = state.prayerTimes;
    final day = times.fajr ?? times.dhuhr;
    if (day == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final format = context.hudaFormat;
    final hijri = hijriDateFromDateTime(day);
    return Text(
      '${format.date(day, 'MMMEd')}${format.separator}'
      '${format.number(hijri.day)} ${hijriMonthName(l10n, hijri.month)} '
      '${format.number(hijri.year)}',
      style: format.style(
        Theme.of(
          context,
        ).textTheme.bodySmall!.copyWith(color: context.tokens.onChromeMuted),
      ),
    );
  }
}
