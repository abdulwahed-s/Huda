import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/notifications/notification_access_controller.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_alerts_ready_card.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_palette.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_setup_checklist.dart';

/// First-run setup on the Prayer Times page, one step at a time:
/// 1 where you are, 2 prayer alerts, 3 reliable delivery.
///
/// Each step is answered by doing it or by "Not now" (the same snooze the
/// ready card uses), so whatever is skipped here isn't asked again on the
/// times page.
class PrayerSetupFlow extends StatefulWidget {
  const PrayerSetupFlow({
    super.key,
    required this.place,
    required this.placeName,
    required this.access,
    required this.items,
    required this.snoozed,
    required this.onSnooze,
  });

  /// The "Where are you?" card, shown while no place is set.
  final Widget place;

  /// The chosen place once step 1 is done; null while it's still open.
  final String? placeName;

  final NotificationAccessController access;

  /// Every readiness item that applies now, snoozed or not.
  final List<PrayerReadinessItem> items;

  final bool Function(PrayerReadinessKind kind) snoozed;
  final Future<void> Function(PrayerReadinessKind kind) onSnooze;

  @override
  State<PrayerSetupFlow> createState() => _PrayerSetupFlowState();
}

class _PrayerSetupFlowState extends State<PrayerSetupFlow> {
  bool _busy = false;

  /// The system prompt was answered with "Don't allow" here.
  bool _declined = false;

  // Steps stay in the list once seen, so the count doesn't shrink as
  // items are granted.
  bool _hasAlerts = false;
  bool _hasReliability = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final access = widget.access.access;
    final items = widget.items;
    final pending = items.where((item) => !widget.snoozed(item.kind)).toList();

    bool isAlerts(PrayerReadinessItem item) =>
        item.kind == PrayerReadinessKind.notifications;

    _hasAlerts |= access != null;
    _hasReliability |=
        PlatformUtils.isAndroid || items.any((item) => !isAlerts(item));

    final placeDone = widget.placeName != null;
    final alertsItem = pending.where(isAlerts).firstOrNull;
    final reliabilityItem = pending.where((i) => !isAlerts(i)).firstOrNull;

    final alertsStatus = !placeDone
        ? PrayerSetupStepStatus.upcoming
        : alertsItem != null
        ? PrayerSetupStepStatus.active
        : (access?.notificationsEnabled ?? false)
        ? PrayerSetupStepStatus.done
        : PrayerSetupStepStatus.skipped;
    final reliabilityStatus = !placeDone || alertsItem != null
        ? PrayerSetupStepStatus.upcoming
        : reliabilityItem != null
        ? PrayerSetupStepStatus.active
        : items.any((item) => !isAlerts(item))
        ? PrayerSetupStepStatus.skipped
        : PrayerSetupStepStatus.done;

    final steps = <_Step>[
      _Step(
        icon: Icons.location_on_rounded,
        title: l10n.prayerSetupLocationTitle,
        status: placeDone
            ? PrayerSetupStepStatus.done
            : PrayerSetupStepStatus.active,
        summary: widget.placeName ?? l10n.prayerSetupLocationIntro,
      ),
      if (_hasAlerts)
        _Step(
          icon: Icons.notifications_active_rounded,
          title: l10n.prayerSetupAlertsTitle,
          status: alertsStatus,
          summary: switch (alertsStatus) {
            PrayerSetupStepStatus.done => l10n.prayerSetupAlertsOn,
            PrayerSetupStepStatus.skipped => l10n.setupSkippedLater,
            _ => l10n.prayerSetupAlertsHint,
          },
          item: alertsItem,
        ),
      if (_hasReliability)
        _Step(
          icon: Icons.battery_charging_full_rounded,
          title: l10n.prayerSetupReliableTitle,
          status: reliabilityStatus,
          summary: switch (reliabilityStatus) {
            PrayerSetupStepStatus.done => l10n.prayerSetupReliableOn,
            PrayerSetupStepStatus.skipped => l10n.setupSkippedLater,
            _ => l10n.setupPermissionNotAsked,
          },
          item: reliabilityItem,
        ),
    ];
    final total = steps.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (total > 1) ...[_Progress(steps: steps), SizedBox(height: space.sm)],
        for (final (i, step) in steps.indexed) ...[
          if (i > 0) SizedBox(height: space.xs),
          AnimatedSwitcher(
            duration: context.tokens.motion.of(
              context,
              context.tokens.motion.medium,
            ),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SizeTransition(
                sizeFactor: animation,
                alignment: Alignment.topCenter,
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey('prayer-setup-$i-${step.status.name}'),
              child: Semantics(
                container: true,
                label: context.hudaFormat.localize(l10n.prayerSetupStepLabel(i + 1, total)),
                child: step.status != PrayerSetupStepStatus.active
                    ? _CollapsedStep(number: i + 1, step: step)
                    : i == 0
                    ? widget.place
                    : _activeStep(l10n, step, i + 1, total),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _activeStep(AppLocalizations l10n, _Step step, int number, int total) {
    final item = step.item!;
    final alerts = item.kind == PrayerReadinessKind.notifications;
    final warning =
        item.warning ??
        (alerts && _declined
            ? (
                title: l10n.prayerNotificationsOffTitle,
                text: l10n.prayerSetupAlertsDeclined,
                icon: Icons.notifications_off_outlined,
              )
            : null);
    return PrayerSetupActiveStep(
      number: number,
      total: total,
      busy: _busy,
      step: PrayerSetupStep(
        icon: item.icon,
        title: item.title,
        status: PrayerSetupStepStatus.active,
        summary: item.message,
        message: item.message,
        warning: warning,
        primary: PrayerSetupAction(
          item.action.label,
          item.action.icon,
          () => _run(item),
        ),
        links: [
          PrayerSetupAction(
            alerts
                ? l10n.prayerSetupContinueWithoutAlerts
                : l10n.permissionExplainerNotNow,
            Icons.close_rounded,
            () => widget.onSnooze(item.kind),
          ),
        ],
      ),
    );
  }

  Future<void> _run(PrayerReadinessItem item) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await item.action.onPressed();
    } catch (error) {
      debugPrint('Prayer setup action failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await widget.access.refresh();
    if (!mounted || item.kind != PrayerReadinessKind.notifications) return;
    final access = widget.access.access;
    setState(() => _declined = access?.needsNotification ?? false);
  }
}

class _Step {
  const _Step({
    required this.icon,
    required this.title,
    required this.status,
    required this.summary,
    this.item,
  });

  final IconData icon;
  final String title;
  final PrayerSetupStepStatus status;
  final String summary;

  /// What the step asks for while it's active (alerts and reliability).
  final PrayerReadinessItem? item;
}

class _Progress extends StatelessWidget {
  const _Progress({required this.steps});

  final List<_Step> steps;

  @override
  Widget build(BuildContext context) {
    final palette = PrayerPalette.of(context);
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final current = steps.indexWhere(
      (step) => step.status == PrayerSetupStepStatus.active,
    );
    final shown = current < 0 ? steps.length : current + 1;
    return Semantics(
      label: context.hudaFormat.localize(l10n.prayerSetupStepLabel(shown, steps.length)),
      excludeSemantics: true,
      child: Row(
        children: [
          for (final (i, step) in steps.indexed) ...[
            if (i > 0) SizedBox(width: space.xxs),
            Expanded(
              child: AnimatedContainer(
                duration: context.tokens.motion.of(
                  context,
                  context.tokens.motion.medium,
                ),
                height: 4,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: switch (step.status) {
                    PrayerSetupStepStatus.done => palette.primary,
                    PrayerSetupStepStatus.skipped => palette.warning,
                    PrayerSetupStepStatus.active => palette.primary.withValues(
                      alpha: 0.45,
                    ),
                    PrayerSetupStepStatus.upcoming => palette.tintStrong,
                  },
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CollapsedStep extends StatelessWidget {
  const _CollapsedStep({required this.number, required this.step});

  final int number;
  final _Step step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final palette = PrayerPalette.of(context);
    final upcoming = step.status == PrayerSetupStepStatus.upcoming;
    final badge = switch (step.status) {
      PrayerSetupStepStatus.done => palette.success,
      PrayerSetupStepStatus.skipped => palette.warning,
      _ => palette.faint,
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.space.md,
        vertical: tokens.space.sm,
      ),
      decoration: BoxDecoration(
        color: upcoming ? palette.card : palette.cardRaised,
        borderRadius: BorderRadius.circular(tokens.radius.lg),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: badge.withValues(alpha: 0.14),
            ),
            alignment: Alignment.center,
            child: switch (step.status) {
              PrayerSetupStepStatus.done => Icon(
                Icons.check_rounded,
                size: 18,
                color: badge,
              ),
              PrayerSetupStepStatus.skipped => Icon(
                Icons.remove_rounded,
                size: 18,
                color: badge,
              ),
              _ => Text(
                context.hudaFormat.number(number),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: palette.muted,
                ),
              ),
            },
          ),
          SizedBox(width: tokens.space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: upcoming ? palette.muted : palette.ink,
                  ),
                ),
                Text(
                  step.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: step.status == PrayerSetupStepStatus.skipped
                        ? palette.warning
                        : palette.faint,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: tokens.space.xs),
          Icon(step.icon, size: 20, color: upcoming ? palette.faint : badge),
        ],
      ),
    );
  }
}
