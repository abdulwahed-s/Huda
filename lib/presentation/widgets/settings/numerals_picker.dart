import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/settings/settings_choice_cells.dart';

/// Settings › Numbers and time › Numerals: each choice shows its own digits.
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
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;

    SettingsChoiceCell cell(HudaNumerals numerals, String label) {
      final digits = numerals.resolve(language);
      return SettingsChoiceCell(
        key: ValueKey('settings-numerals-${numerals.name}'),
        // Urdu's own 4, 6 and 7 are what set it apart from Persian.
        sample: digits == DigitSystem.urdu ? '۴۶۷' : digits.digits('123'),
        sampleStyle: digits.style(
          theme.textTheme.titleMedium!.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        label: label,
        description: numerals == HudaNumerals.automatic
            ? l10n.numeralsAutomaticDescription
            : null,
        selected: selected == numerals,
        onTap: () => onSelected(numerals),
      );
    }

    return SettingsChoiceCells([
      cell(HudaNumerals.automatic, l10n.numeralsAutomatic),
      cell(HudaNumerals.western, l10n.numeralsWestern),
      cell(HudaNumerals.arabicIndic, l10n.numeralsArabicIndic),
      cell(HudaNumerals.urdu, l10n.numeralsUrdu),
      cell(HudaNumerals.bengali, l10n.numeralsBengali),
    ]);
  }
}
