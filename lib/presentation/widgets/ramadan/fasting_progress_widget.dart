import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_countdown.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_time_picker.dart';

class RamadanFast extends StatefulWidget {
  const RamadanFast({
    super.key,
    required this.fajrTime,
    required this.maghribTime,
    this.clock,
    this.isRamadan = true,
  });

  final bool isRamadan;
  final DateTime fajrTime;
  final DateTime maghribTime;
  final DateTime Function()? clock;

  @override
  State<RamadanFast> createState() => _RamadanFastState();
}

class _RamadanFastState extends State<RamadanFast> {
  /// How long "Now" stays after iftar or imsak arrives before the card
  /// turns to the next one.
  static const _arrivalHold = Duration(minutes: 5);

  Timer? _minute;

  /// While set, the card keeps showing the moment that just arrived.
  ({DateTime until, DateTime from, DateTime to, bool fasting})? _held;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  /// The countdown ticks itself; the card (progress bar, labels) only needs
  /// a minute-aligned refresh, and none while it's off screen.
  void _schedule() {
    _minute?.cancel();
    final now = DateTime.now();
    _minute = Timer(
      Duration(milliseconds: 60000 - now.second * 1000 - now.millisecond + 5),
      () {
        if (!mounted) return;
        if (TickerMode.valuesOf(context).enabled) setState(() {});
        _schedule();
      },
    );
  }

  void _arrived(DateTime from, DateTime to, bool fasting) {
    setState(() {
      _held = (
        until: _now().add(_arrivalHold),
        from: from,
        to: to,
        fasting: fasting,
      );
    });
  }

  @override
  void dispose() {
    _minute?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final space = tokens.space;
    // Times and numbers follow the Numerals and Time format settings.
    final format = context.hudaFormat;
    final now = _now();
    final fajr = widget.fajrTime;
    final maghrib = widget.maghribTime;

    final held = _held != null && now.isBefore(_held!.until) ? _held : null;
    if (held == null) _held = null;
    var fasting = now.isAfter(fajr) && now.isBefore(maghrib);
    DateTime from;
    DateTime to;
    if (held != null) {
      fasting = held.fasting;
      from = held.from;
      to = held.to;
    } else if (fasting) {
      from = fajr;
      to = maghrib;
    } else if (now.isAfter(maghrib)) {
      from = maghrib;
      to = fajr.add(const Duration(days: 1));
    } else {
      from = maghrib.subtract(const Duration(days: 1));
      to = fajr;
    }
    final total = to.difference(from);
    final progress = total.inSeconds <= 0
        ? 0.0
        : (now.difference(from).inSeconds / total.inSeconds).clamp(0.0, 1.0);
    final left = (to.difference(now).inSeconds / 60).ceil().clamp(0, 24 * 60);
    final when = hudaTimeUntil(context, left);
    final next = fasting ? l10n.iftarLabel : l10n.imsaakLabel;

    Widget end(String label, DateTime time, {required bool next}) => Column(
      crossAxisAlignment: next
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: next ? tokens.gilt : tokens.onChromeMuted,
          ),
        ),
        Text(
          format.time(time),
          style: format.style(
            theme.textTheme.titleLarge!.copyWith(
              color: tokens.onChrome,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.capitals(
            widget.isRamadan ? l10n.ramadanTodaysFast : l10n.today,
          ),
          style: context.type.eyebrow.copyWith(color: tokens.gilt),
        ),
        SizedBox(height: space.sm),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: space.lg,
          runSpacing: space.xs,
          children: [
            end(
              fasting ? l10n.imsaakLabel : l10n.iftarLabel,
              fasting ? fajr : maghrib,
              next: false,
            ),
            end(
              fasting ? l10n.iftarLabel : l10n.imsaakLabel,
              fasting ? maghrib : fajr,
              next: true,
            ),
          ],
        ),
        SizedBox(height: space.sm),
        Semantics(
          value: format.percent(progress),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: progress),
            duration: tokens.motion.of(context, tokens.motion.long),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => CustomPaint(
              size: const Size(double.infinity, 8),
              painter: _FastBar(
                value: value,
                track: tokens.onChrome.withValues(alpha: 0.14),
                fill: tokens.gilt,
                rtl: Directionality.of(context) == TextDirection.rtl,
              ),
            ),
          ),
        ),
        SizedBox(height: space.sm),
        HudaStateSwitcher(
          stateKey: fasting,
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            container: true,
            label: left == 0
                ? '$next, ${l10n.prayerTimelineNow}'
                : fasting
                ? l10n.ramadanIftarIn(when)
                : l10n.ramadanImsakIn(when),
            excludeSemantics: true,
            child: Row(
              key: ValueKey(fasting),
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  next,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: tokens.gilt,
                  ),
                ),
                SizedBox(width: space.sm),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: HudaCountdown(
                      target: to,
                      clock: _now,
                      style: theme.textTheme.headlineSmall!.copyWith(
                        color: tokens.onChrome,
                      ),
                      unitColor: Color.lerp(
                        tokens.onChrome,
                        tokens.onChromeMuted,
                        0.4,
                      ),
                      unitScale: 0.5,
                      smallUnitScale: 0.42,
                      arrival: Text(
                        l10n.prayerTimelineNow,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: tokens.gilt,
                        ),
                      ),
                      shine: tokens.onChrome,
                      onArrived: held == null
                          ? () => _arrived(from, to, fasting)
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Text(
          format.localize(
            fasting
                ? l10n.durationOfFasting(total.inHours, total.inMinutes % 60)
                : l10n.durationOfIftar(total.inHours, total.inMinutes % 60),
          ),
          style: format.style(
            theme.textTheme.bodySmall!.copyWith(color: tokens.onChromeMuted),
          ),
        ),
      ],
    );
  }
}

class _FastBar extends CustomPainter {
  const _FastBar({
    required this.value,
    required this.track,
    required this.fill,
    required this.rtl,
  });

  final double value;
  final Color track;
  final Color fill;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = track,
    );
    if (value <= 0) return;
    final width = (size.width * value).clamp(size.height, size.width);
    final rect = rtl
        ? Rect.fromLTWH(size.width - width, 0, width, size.height)
        : Rect.fromLTWH(0, 0, width, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()..color = fill,
    );
    final x = rtl ? rect.left + size.height / 2 : rect.right - size.height / 2;
    canvas.drawCircle(
      Offset(x, size.height / 2),
      size.height * 0.9,
      Paint()..color = fill,
    );
  }

  @override
  bool shouldRepaint(_FastBar old) =>
      old.value != value ||
      old.track != track ||
      old.fill != fill ||
      old.rtl != rtl;
}
