import 'package:material_ui/material_ui.dart';
import 'package:huda/core/layout/insets.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/zakat_calculator/zakat_calculator_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import 'package:huda/presentation/widgets/design/huda_states.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';
import 'package:huda/presentation/widgets/zakat_calculator/zakat_identity.dart';
import 'package:huda/presentation/widgets/zakat_calculator/zakat_result.dart';

Future<void> showZakatAbout(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  return showHudaSheet<void>(
    context: context,
    title: l10n.aboutZakat,
    builder: (context) {
      final space = context.tokens.space;
      final theme = Theme.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Ornament(
            painter: ZakatMizanPainter(
              style: OrnamentStyle.of(context),
              tilt: 0,
            ),
            size: const Size(double.infinity, 96),
          ),
          SizedBox(height: space.lg),
          Text(
            l10n.zakatDescription,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    },
  );
}

class ZakatSkeleton extends StatelessWidget {
  const ZakatSkeleton({
    super.key,
    this.result = true,
    this.ledger = true,
    this.totals = true,
  });

  final bool result;
  final bool ledger;

  final bool totals;

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    Widget line() => Padding(
      padding: EdgeInsets.symmetric(vertical: space.sm),
      child: Row(
        children: [
          const HudaSkeletonBlock(width: 38, height: 38, circle: true),
          SizedBox(width: space.md),
          const Expanded(child: HudaSkeletonLines(lines: 2)),
          SizedBox(width: space.md),
          const HudaSkeletonBlock(width: 120, height: 44),
        ],
      ),
    );
    return HudaSkeleton(
      announce: ledger,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (result) const HudaSkeletonBlock(height: 220),
          if (result && ledger) SizedBox(height: space.xl),
          if (!ledger && totals) ...[
            SizedBox(height: space.xl),
            const HudaSkeletonBlock(height: 180),
          ],
          if (ledger) ...[
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: HudaSkeletonBlock(width: 96, height: 12),
            ),
            SizedBox(height: space.sm),
            for (var i = 0; i < 6; i++) line(),
          ],
        ],
      ),
    );
  }
}

class ZakatResultStrip extends StatelessWidget {
  const ZakatResultStrip({
    super.key,
    required this.state,
    required this.visible,
    required this.onTap,
  });

  final ZakatCalculatorLoaded state;
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final space = tokens.space;
    final calc = state.calculation;
    final empty = !zakatHasAmounts(calc);
    final due = calc.isZakatDue;
    final status = !calc.hasKnownNisab
        ? l10n.zakatNisabNeedsPrice
        : empty
        ? l10n.zakatEmptyTitle
        : (due ? l10n.zakatIsDue : l10n.noZakatDue);
    final duration = tokens.motion.of(context, tokens.motion.medium);
    final insets = MediaQuery.paddingOf(context);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 1),
        duration: duration,
        curve: tokens.motion.emphasized,
        child: Material(
          color: scheme.surfaceContainerLow,
          shape: Border(top: BorderSide(color: scheme.outlineVariant)),
          child: InkWell(
            onTap: onTap,
            child: Semantics(
              button: true,
              label: '${l10n.zakatShowResult}. $status',
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  space.md + insets.left,
                  space.sm,
                  space.md + insets.right,
                  space.sm + context.bottomInset,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      height: 40,
                      child: !calc.hasKnownNisab
                          ? null
                          : ExcludeSemantics(
                              child: ZakatBalance(
                                wealth: calc.netAssets,
                                nisab: calc.nisabValue,
                                due: due,
                              ),
                            ),
                    ),
                    SizedBox(width: space.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (calc.hasKnownNisab)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: ZakatCountUp(
                                value: calc.zakatAmount,
                                currency: state.selectedCurrency,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: due
                                      ? scheme.primary
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(width: space.xs),
                    Icon(
                      Icons.keyboard_arrow_up_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ZakatPriceSource extends StatelessWidget {
  const ZakatPriceSource({super.key, required this.state, this.prefix});

  final ZakatCalculatorLoaded state;

  final String? prefix;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final date = state.priceDate;
    final working =
        !state.nisabPriceIsManual &&
        state.priceStatus == ZakatPriceStatus.updating;
    final source = state.nisabPriceIsManual
        ? l10n.zakatPriceYours
        : working
        ? l10n.zakatPriceUpdating
        : date == null
        ? null
        : l10n.zakatPriceMarket(zakatPriceDay(context, date));
    final text = [?prefix, ?source].join(' · ');
    return HudaStateSwitcher(
      stateKey: (working, state.nisabPriceIsManual, date),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (working) ...[
            HudaLampSpinner(size: 14, color: tokens.gilt),
            SizedBox(width: tokens.space.xs),
          ],
          Flexible(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ZakatPriceBanner extends StatelessWidget {
  const ZakatPriceBanner({
    super.key,
    required this.state,
    required this.onRetry,
    this.below = false,
  });

  final ZakatCalculatorLoaded state;
  final VoidCallback onRetry;

  final bool below;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final date = state.priceDate;
    final status = switch (state.priceStatus) {
      ZakatPriceStatus.failed => HudaStatus.failed,
      ZakatPriceStatus.retrying => HudaStatus.retrying,
      _ => null,
    };
    final motion = context.tokens.motion;
    final duration = motion.of(context, motion.medium);
    final switcher = AnimatedSwitcher(
      duration: duration,
      child: status == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              key: ValueKey(status),
              padding: below
                  ? EdgeInsets.only(top: space.md)
                  : EdgeInsets.only(bottom: space.md),
              child: HudaStatusBanner(
                status: status,
                message: !state.calculation.hasKnownNisab
                    ? l10n.zakatNisabNeedsPrice
                    : date == null
                    ? null
                    : l10n.zakatPriceFailed(zakatPriceDay(context, date)),
                onRetry: onRetry,
              ),
            ),
    );
    if (duration == Duration.zero) return switcher;
    return AnimatedSize(
      duration: duration,
      curve: motion.emphasized,
      alignment: Alignment.topCenter,
      child: switcher,
    );
  }
}

String zakatPriceDay(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(
      context,
    ).formatMediumDate(DateUtils.dateOnly(date)).replaceAll(' ', '\u00A0');
