import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/services/app_icon_service.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/theme/theme_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import 'package:huda/presentation/widgets/settings/app_icon_picker.dart';
import 'package:huda/presentation/widgets/settings/color_theme_picker.dart';
import 'package:huda/presentation/widgets/settings/details_picker.dart';
import 'package:huda/presentation/widgets/settings/font_picker.dart';
import 'package:huda/presentation/widgets/settings/numerals_picker.dart';
import 'package:huda/presentation/widgets/settings/settings_layout.dart';
import 'package:huda/presentation/widgets/settings/settings_look_band.dart';
import 'package:huda/presentation/widgets/settings/text_size_slider.dart';
import 'package:huda/presentation/widgets/settings/time_format_picker.dart';

Future<void> showColorSettings(BuildContext context) => _show(
  context,
  AppLocalizations.of(context)!.colorTheme,
  const ColorSettings(),
  tall: true,
);

Future<void> showTextSettings(BuildContext context) => _show(
  context,
  AppLocalizations.of(context)!.settingsText,
  const TextSettings(),
);

Future<void> showNumberSettings(BuildContext context) => _show(
  context,
  AppLocalizations.of(context)!.settingsNumbersAndTime,
  const NumberSettings(),
);

Future<void> _show(
  BuildContext context,
  String title,
  Widget child, {
  bool tall = false,
}) => showHudaSheet<void>(
  context: context,
  title: title,
  maxDialogWidth: 480,
  tall: tall,
  builder: (_) => child,
);

/// Everything about color in one place: the palette, its details, the app
/// icon and pure black.
class ColorSettings extends StatelessWidget {
  const ColorSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final themes = context.watch<ThemeCubit>();
    final state = themes.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SettingsLookBand(),
        SizedBox(height: space.md),
        SettingsLabel(
          l10n.settingsColor,
          value: AppColors.getThemeName(state.colorTheme, context),
        ),
        ColorThemePicker(
          selectedTheme: state.colorTheme,
          showHeader: false,
          showNames: false,
          onThemeSelected: (colorTheme) {
            if (colorTheme == state.colorTheme) return;
            HudaHaptics.selection(context);
            themes.setColorTheme(colorTheme);
          },
        ),
        SizedBox(height: space.sm),
        SettingsLabel(
          l10n.colorDetails,
          value: DetailsPicker.nameOf(state.details, l10n),
        ),
        DetailsPicker(
          theme: state.colorTheme,
          selected: state.details,
          onSelected: themes.setDetails,
        ),
        if (AppIconService.isSupported) ...[
          SizedBox(height: space.md),
          SettingsLabel(l10n.appIcon),
          AppIconPicker(
            theme: state.colorTheme,
            followsColor: state.iconFollowsColor,
            onChanged: themes.setIconFollowsColor,
          ),
        ],
        if (state.themeMode != ThemeMode.light) ...[
          SizedBox(height: space.xs),
          MediaQuery.removePadding(
            context: context,
            removeLeft: true,
            removeRight: true,
            child: SwitchListTile(
              key: const ValueKey('settings-pure-black'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.settingsPureBlack),
              subtitle: Text(l10n.settingsPureBlackDescription),
              value: state.pureBlack,
              onChanged: (value) {
                HudaHaptics.selection(context);
                themes.setPureBlack(value);
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// Text size and font, under a line of real text that shows both.
class TextSettings extends StatelessWidget {
  const TextSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final themes = context.watch<ThemeCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: space.md,
            vertical: space.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(tokens.radius.md),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Text(l10n.sampleTextPreview, style: theme.textTheme.bodyLarge),
        ),
        SizedBox(height: space.xxs),
        const TextSizeControl(),
        SizedBox(height: space.sm),
        SettingsLabel(l10n.settingsAppFont),
        FontPicker(
          selectedFont: themes.state.fontFamily,
          onFontSelected: themes.setFontFamily,
        ),
      ],
    );
  }
}

/// The digits and the clock, which belong together: every time has both.
class NumberSettings extends StatelessWidget {
  const NumberSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final themes = context.watch<ThemeCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SettingsLookBand(),
        SizedBox(height: space.md),
        SettingsLabel(l10n.numerals),
        NumeralsPicker(
          selected: themes.state.numerals,
          onSelected: themes.setNumerals,
        ),
        SizedBox(height: space.md),
        SettingsLabel(l10n.timeFormat),
        TimeFormatPicker(
          selected: themes.state.timeFormat,
          onSelected: themes.setTimeFormat,
        ),
      ],
    );
  }
}
