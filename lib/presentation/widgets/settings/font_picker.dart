import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/app_fonts.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/settings/settings_choice_cells.dart';

class FontPicker extends StatelessWidget {
  final String selectedFont;
  final ValueChanged<String> onFontSelected;

  const FontPicker({
    super.key,
    required this.selectedFont,
    required this.onFontSelected,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final system =
        (theme.brightness == Brightness.dark
                ? theme.typography.white
                : theme.typography.black)
            .titleSmall
            ?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              fontFamilyFallback: const ['Amiri'],
            );
    final amiri = theme.textTheme.titleSmall?.copyWith(
      fontFamily: AppFonts.amiri,
      color: scheme.onSurface,
    );

    return SettingsChoiceCells([
      SettingsChoiceCell(
        key: const ValueKey('settings-font-amiri'),
        label: 'Amiri',
        labelStyle: amiri,
        selected: selectedFont == AppFonts.amiri,
        onTap: () => onFontSelected(AppFonts.amiri),
      ),
      SettingsChoiceCell(
        key: const ValueKey('settings-font-system'),
        label: l10n.settingsSystemFont,
        labelStyle: system,
        selected: selectedFont == AppFonts.system,
        onTap: () => onFontSelected(AppFonts.system),
      ),
    ]);
  }
}
