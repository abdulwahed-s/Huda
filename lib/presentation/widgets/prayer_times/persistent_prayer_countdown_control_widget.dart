import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/core/services/android_prayer_countdown.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_toast.dart';
import 'package:huda/presentation/widgets/notifications/permission_handlers.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_palette.dart';

class PersistentPrayerCountdownControlWidget extends StatefulWidget {
  const PersistentPrayerCountdownControlWidget({super.key});

  @override
  State<PersistentPrayerCountdownControlWidget> createState() =>
      _PersistentPrayerCountdownControlWidgetState();
}

class _PersistentPrayerCountdownControlWidgetState
    extends State<PersistentPrayerCountdownControlWidget>
    with WidgetsBindingObserver {
  PrayerCountdownSettings? _settings;
  PrayerCountdownStatus? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refreshStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    final settings = await AndroidPrayerCountdown.load();
    if (mounted) setState(() => _settings = settings);
    await _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    try {
      final status = await AndroidPrayerCountdown.status();
      if (mounted) setState(() => _status = status);
    } catch (error) {
      debugPrint('Prayer countdown status failed: $error');
    }
  }

  Future<void> _save(PrayerCountdownSettings next) async {
    final previous = _settings;
    if (previous == null || _busy) return;
    if (next.enabled &&
        !previous.enabled &&
        !await PermissionHandlers.requestNotificationPermission(context)) {
      return;
    }
    setState(() {
      _settings = next;
      _busy = true;
    });
    try {
      final status = await AndroidPrayerCountdown.save(next);
      if (mounted) setState(() => _status = status);
    } catch (error) {
      debugPrint('Prayer countdown save failed: $error');
      if (!mounted) return;
      setState(() => _settings = previous);
      showHudaToast(
        context,
        kind: HudaToastKind.failed,
        message: AppLocalizations.of(context)!.prayerCountdownSaveFailed,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final palette = PrayerPalette.of(context);
    final settings = _settings;
    final enabled = settings?.enabled ?? false;
    final problem = enabled ? _problem(l10n) : null;

    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const HudaIconMark(Icons.timer_outlined),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.prayerCountdownTitle,
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _statusText(l10n, enabled),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: !enabled
                              ? palette.muted
                              : problem != null
                              ? palette.warning
                              : colors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: enabled,
                  onChanged: settings == null || _busy
                      ? null
                      : (value) => _save(settings.copyWith(enabled: value)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.prayerCountdownDescription,
              style: theme.textTheme.bodyMedium?.copyWith(color: palette.muted),
            ),
            if (problem != null) ...[
              const SizedBox(height: 10),
              _ProblemBanner(
                problem: problem,
                onOpenSettings: problem.target == null
                    ? null
                    : () =>
                          AndroidPrayerCountdown.openSettings(problem.target!),
              ),
            ],
            if (settings != null && enabled) ...[
              const SizedBox(height: 14),
              Text(
                l10n.prayerCountdownStyle,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: palette.muted,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final style in PrayerCountdownStyle.values) ...[
                    if (style != PrayerCountdownStyle.values.first)
                      const SizedBox(width: 8),
                    Expanded(
                      child: _StyleChoice(
                        style: style,
                        label: _styleLabel(l10n, style),
                        selected: settings.style == style,
                        onTap: _busy || settings.style == style
                            ? null
                            : () => _save(settings.copyWith(style: style)),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              _option(
                l10n.prayerCountdownLockScreen,
                settings.lockScreen,
                (value) => _save(settings.copyWith(lockScreen: value)),
              ),
              if (settings.style == PrayerCountdownStyle.timetable)
                _option(
                  l10n.prayerCountdownShowSunrise,
                  settings.showSunrise,
                  (value) => _save(settings.copyWith(showSunrise: value)),
                )
              else if (_status?.liveUpdateSupported ?? false)
                _option(
                  l10n.prayerCountdownLiveUpdate,
                  settings.liveUpdate,
                  (value) => _save(settings.copyWith(liveUpdate: value)),
                  subtitle: l10n.prayerCountdownLiveUpdateHint,
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _statusText(AppLocalizations l10n, bool enabled) {
    if (!enabled) return l10n.prayerCountdownOff;
    if (_status?.posted ?? false) return l10n.prayerCountdownShowing;
    return l10n.prayerCountdownNotShowing;
  }

  _CountdownProblem? _problem(AppLocalizations l10n) {
    final status = _status;
    final settings = _settings;
    if (status == null || settings == null) return null;
    if (!status.notificationsAllowed) {
      return _CountdownProblem(
        l10n.prayerCountdownNotificationsOff,
        PrayerCountdownSettingsTarget.app,
      );
    }
    if (status.channelBlocked) {
      return _CountdownProblem(
        l10n.prayerCountdownChannelOff,
        PrayerCountdownSettingsTarget.channel,
      );
    }
    if (!status.hasLocation) {
      return _CountdownProblem(l10n.prayerCountdownNeedsLocation, null);
    }
    if (settings.style != PrayerCountdownStyle.timetable &&
        settings.liveUpdate &&
        status.liveUpdateSupported &&
        !status.liveUpdateAllowed) {
      return _CountdownProblem(
        l10n.prayerCountdownLiveUpdateOff,
        PrayerCountdownSettingsTarget.liveUpdate,
      );
    }
    return null;
  }

  String _styleLabel(AppLocalizations l10n, PrayerCountdownStyle style) =>
      switch (style) {
        PrayerCountdownStyle.progress => l10n.prayerCountdownStyleProgress,
        PrayerCountdownStyle.timetable => l10n.prayerCountdownStyleTimetable,
        PrayerCountdownStyle.minimal => l10n.prayerCountdownStyleMinimal,
      };

  Widget _option(
    String label,
    bool value,
    ValueChanged<bool> onChanged, {
    String? subtitle,
  }) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text(label, style: Theme.of(context).textTheme.bodyMedium),
    subtitle: subtitle == null
        ? null
        : Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: PrayerPalette.of(context).muted,
            ),
          ),
    value: value,
    onChanged: _busy ? null : onChanged,
  );
}

class _CountdownProblem {
  const _CountdownProblem(this.message, this.target);

  final String message;
  final PrayerCountdownSettingsTarget? target;
}

class _ProblemBanner extends StatelessWidget {
  const _ProblemBanner({required this.problem, required this.onOpenSettings});

  final _CountdownProblem problem;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final palette = PrayerPalette.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: palette.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: palette.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              problem.message,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: palette.ink),
            ),
          ),
          if (onOpenSettings != null)
            TextButton(
              onPressed: onOpenSettings,
              child: Text(AppLocalizations.of(context)!.openSettings),
            ),
        ],
      ),
    );
  }
}

class _StyleChoice extends StatelessWidget {
  const _StyleChoice({
    required this.style,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final PrayerCountdownStyle style;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = PrayerPalette.of(context);
    final line = palette.muted.withValues(alpha: 0.35);

    Widget bar(double widthFactor, {Color? color, double height = 4}) =>
        FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: widthFactor,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: color ?? line,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );

    // The notification's "String of lights": a rosette for each prayer on
    // a thread, the next one lit (PrayerCountdownThread on Android).
    final gold = colors.primary;
    Widget thread({bool cells = false}) => SizedBox(
      height: cells ? 12 : 10,
      child: CustomPaint(
        painter: _ThreadSketch(
          gold: gold,
          muted: palette.muted,
          rtl: Directionality.of(context) == TextDirection.rtl,
        ),
        size: Size.infinite,
      ),
    );
    Widget lead(double widthFactor) => Row(
      children: [
        CustomPaint(
          painter: _ThreadSketch(
            gold: gold,
            muted: palette.muted,
            single: true,
          ),
          size: const Size(9, 9),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: bar(widthFactor, color: palette.ink.withValues(alpha: 0.55)),
        ),
      ],
    );

    final sketch = switch (style) {
      PrayerCountdownStyle.minimal => [
        lead(0.75),
        const SizedBox(height: 5),
        bar(0.4),
      ],
      PrayerCountdownStyle.progress => [
        lead(0.7),
        const SizedBox(height: 7),
        thread(),
      ],
      PrayerCountdownStyle.timetable => [
        lead(0.8),
        const SizedBox(height: 5),
        thread(cells: true),
        const SizedBox(height: 3),
        Row(
          children: [
            for (var i = 0; i < 6; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i == 3 ? gold : line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    };

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected
            ? colors.primary.withValues(alpha: 0.10)
            : palette.cardRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? colors.primary : palette.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 34,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: sketch,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    color: selected ? colors.primary : palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tiny "String of lights": six rosettes (dots at this size) on a thread,
/// lit up to the fourth, which is the next prayer.
class _ThreadSketch extends CustomPainter {
  const _ThreadSketch({
    required this.gold,
    required this.muted,
    this.single = false,
    this.rtl = false,
  });

  final Color gold;
  final Color muted;
  final bool single;
  final bool rtl;

  void _rosette(Canvas canvas, Offset c, double r, Color color) {
    final paint = Paint()..color = color;
    for (var i = 0; i < 5; i++) {
      final a = (-90 + i * 72) * math.pi / 180;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * r * 0.5,
        r * 0.42,
        paint,
      );
    }
    canvas.drawCircle(c, r * 0.26, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (single) {
      _rosette(canvas, size.center(Offset.zero), size.shortestSide / 2, gold);
      return;
    }
    final y = size.height / 2, cell = size.width / 6;
    double x(int i) => rtl ? size.width - cell * (i + .5) : cell * (i + .5);
    canvas.drawLine(
      Offset(x(0), y),
      Offset(x(5), y),
      Paint()
        ..color = muted.withValues(alpha: 0.4)
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      Offset(x(0), y),
      Offset(x(2) + cell * 0.6, y),
      Paint()
        ..color = gold
        ..strokeWidth = 1.2,
    );
    for (var i = 0; i < 6; i++) {
      _rosette(
        canvas,
        Offset(x(i), y),
        i == 3 ? size.height * 0.5 : size.height * 0.3,
        i == 3
            ? gold
            : i < 3
            ? gold.withValues(alpha: 0.55)
            : muted.withValues(alpha: 0.45),
      );
    }
  }

  @override
  bool shouldRepaint(_ThreadSketch old) =>
      old.gold != gold ||
      old.muted != muted ||
      old.single != single ||
      old.rtl != rtl;
}
