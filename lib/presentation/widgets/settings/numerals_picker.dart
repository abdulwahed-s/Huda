import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';

/// Settings › Appearance › Numerals: each choice shows its own digits.
class NumeralsPicker extends StatelessWidget {
  const NumeralsPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final HudaNumerals selected;
  final ValueChanged<HudaNumerals> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;

    Widget sample(HudaNumerals numerals) {
      final digits = numerals.resolve(language);
      // Urdu's own 4, 6 and 7 are what set it apart from Persian.
      final text = digits == DigitSystem.urdu ? '۴۶۷' : digits.digits('123');
      return SizedBox(
        width: 52,
        child: Text(
          text,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: digits.style(
            theme.textTheme.titleMedium!.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    final options = [
      (HudaNumerals.automatic, l10n.numeralsAutomatic),
      (HudaNumerals.western, l10n.numeralsWestern),
      (HudaNumerals.arabicIndic, l10n.numeralsArabicIndic),
      (HudaNumerals.urdu, l10n.numeralsUrdu),
      (HudaNumerals.bengali, l10n.numeralsBengali),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (numerals, title)) in options.indexed) ...[
          if (i > 0) SizedBox(height: space.xs),
          HudaChoiceRow(
            key: ValueKey('settings-numerals-${numerals.name}'),
            title: title,
            subtitle: numerals == HudaNumerals.automatic
                ? l10n.numeralsAutomaticDescription
                : null,
            leading: ExcludeSemantics(child: sample(numerals)),
            selected: selected == numerals,
            onTap: () {
              if (numerals == selected) return;
              HudaHaptics.selection(context);
              onSelected(numerals);
            },
          ),
        ],
      ],
    );
  }
}
