import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/diagnostics/diagnostics_lab.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/services/home_preferences_service.dart';
import 'package:huda/core/services/rating_service.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/app_fonts.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/cubit/theme/theme_cubit.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/home_customization/home_customization_labels.dart';
import 'package:huda/presentation/widgets/settings/crash_reporting_settings_section.dart';
import 'package:huda/presentation/widgets/settings/details_picker.dart';
import 'package:huda/presentation/widgets/settings/diagnostics_lab_section.dart';
import 'package:huda/presentation/widgets/settings/language_picker.dart';
import 'package:huda/presentation/widgets/settings/settings_layout.dart';
import 'package:huda/presentation/widgets/settings/settings_sheets.dart';
import 'package:huda/presentation/widgets/settings/theme_mode_control.dart';

class SettingsBody extends StatelessWidget {
  const SettingsBody({super.key, required this.showPrivacy});

  final bool showPrivacy;

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    var index = 0;
    Widget reveal(Widget child) => HudaReveal(index: index++, child: child);
    // One line each, with room to breathe (owner, 2026-12-25: shorter rows
    // felt shrunk).
    return ListTileTheme.merge(
      minTileHeight: 64,
      child: SettingsColumns(
        start: [reveal(const SettingsAppearanceSection())],
        end: [
          reveal(const _GeneralSection()),
          if (showPrivacy) ...[
            SizedBox(height: space.xl),
            reveal(const _PrivacySection()),
          ],
          SizedBox(height: space.xl),
          reveal(const _SupportSection()),
          if (diagnosticsLabEnabled) ...[
            SizedBox(height: space.xl),
            reveal(const DiagnosticsLabSection()),
          ],
        ],
      ),
    );
  }
}

/// Light and dark, then one line for each of the rest: what is chosen shows on
/// the line, and a tap opens only that.
class SettingsAppearanceSection extends StatelessWidget {
  const SettingsAppearanceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final format = context.hudaFormat;
    final state = context.watch<ThemeCubit>().state;
    final size = format.percent(state.textScaleFactor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: l10n.theme,
          child: const ThemeModeControl(),
        ),
        SizedBox(height: context.tokens.space.xl),
        HudaSection(
          title: l10n.settingsAppearance,
          children: [
            HudaSettingsRow(
              key: const ValueKey('settings-color'),
              icon: Icons.palette_outlined,
              title: l10n.colorTheme,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ColorPair(theme: state.colorTheme, details: state.details),
                  const SizedBox(width: 10),
                  const _Chevron(),
                ],
              ),
              onTap: () => showColorSettings(context),
            ),
            HudaSettingsRow(
              key: const ValueKey('settings-text'),
              icon: Icons.text_fields_rounded,
              title: l10n.settingsText,
              value: state.fontFamily == AppFonts.amiri
                  ? 'Amiri · $size'
                  : size,
              trailing: const _Chevron(),
              onTap: () => showTextSettings(context),
            ),
            HudaSettingsRow(
              key: const ValueKey('settings-numbers'),
              icon: Icons.schedule_rounded,
              title: l10n.settingsNumbersAndTime,
              value: format.hm(17, 30),
              trailing: const _Chevron(),
              onTap: () => showNumberSettings(context),
            ),
          ],
        ),
      ],
    );
  }
}

/// The chosen color with its details, as on the app itself.
class _ColorPair extends StatelessWidget {
  const _ColorPair({required this.theme, required this.details});

  final AppColorTheme theme;
  final HudaDetails details;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.getColorScheme(theme);
    final duration = context.tokens.motion.of(
      context,
      context.tokens.motion.short,
    );
    return Semantics(
      label: [
        AppColors.getThemeName(theme, context),
        DetailsPicker.nameOf(details, AppLocalizations.of(context)!),
      ].join(', '),
      child: SizedBox(
        width: 36,
        height: 36,
        child: Stack(
          children: [
            PositionedDirectional(
              start: 0,
              top: 0,
              child: AnimatedContainer(
                duration: duration,
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [palette.primary, palette.primaryVariant],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              end: 0,
              bottom: 0,
              child: AnimatedContainer(
                duration: duration,
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: HudaTheme.giltFor(palette, details, dark: true),
                  border: Border.all(
                    width: 2,
                    color: Theme.of(context).cardTheme.color!,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GeneralSection extends StatelessWidget {
  const _GeneralSection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final themes = context.watch<ThemeCubit>();
    final haptics = themes.state.hapticsEnabled;
    return HudaSection(
      title: l10n.settingsGeneral,
      children: [
        const LanguageRow(),
        const _HomeLayoutRow(),
        if (PlatformUtils.isMobile || PlatformUtils.isMacOS)
          HudaSettingsRow(
            key: const ValueKey('settings-widgets'),
            icon: Icons.widgets_outlined,
            title: l10n.widgetManagement,
            trailing: const _Chevron(),
            onTap: () =>
                Navigator.pushNamed(context, AppRoute.widgetManagement),
          ),
        if (HudaHaptics.supported(context))
          HudaSettingsRow(
            key: const ValueKey('settings-haptics'),
            icon: Icons.vibration_rounded,
            title: l10n.settingsHapticFeedback,
            trailing: Switch(
              value: haptics,
              onChanged: (value) => _setHaptics(context, themes, value),
            ),
            onTap: () => _setHaptics(context, themes, !haptics),
          ),
      ],
    );
  }

  void _setHaptics(BuildContext context, ThemeCubit themes, bool value) {
    themes.setHapticsEnabled(value);
    if (value) HudaHaptics.selection(context);
  }
}

class _HomeLayoutRow extends StatefulWidget {
  const _HomeLayoutRow();

  @override
  State<_HomeLayoutRow> createState() => _HomeLayoutRowState();
}

class _HomeLayoutRowState extends State<_HomeLayoutRow> {
  HomeThemeId? _style;

  @override
  void initState() {
    super.initState();
    _read();
  }

  void _read() {
    if (!getIt.isRegistered<HomePreferencesService>()) return;
    try {
      _style = getIt<HomePreferencesService>().load().selectedTheme;
    } catch (_) {
      _style = null;
    }
  }

  Future<void> _open() async {
    await Navigator.pushNamed(context, AppRoute.homeCustomization);
    if (mounted) setState(_read);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final style = _style;
    return HudaSettingsRow(
      key: const ValueKey('settings-home'),
      icon: Icons.dashboard_customize_outlined,
      title: l10n.customizeHome,
      value: style == null ? null : homeThemeName(context, style),
      trailing: const _Chevron(),
      onTap: _open,
    );
  }
}

class _PrivacySection extends StatelessWidget {
  const _PrivacySection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return HudaSection(
      title: l10n.settingsPrivacy,
      footer: l10n.crashReportingPrivacyNote,
      children: const [CrashReportingSwitchRow()],
    );
  }
}

class _SupportSection extends StatelessWidget {
  const _SupportSection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return HudaSection(
      title: l10n.supportAndFeedback,
      children: [
        HudaSettingsRow(
          key: const ValueKey('settings-rate'),
          icon: Icons.star_outline_rounded,
          title: l10n.rateOurApp,
          trailing: const _Chevron(),
          onTap: () => RatingService.instance.showRatingDialog(context),
        ),
        HudaSettingsRow(
          key: const ValueKey('settings-feedback'),
          icon: Icons.forum_outlined,
          title: l10n.feedbackAndIssueActionTitle,
          trailing: const _Chevron(),
          onTap: () => Navigator.pushNamed(context, AppRoute.feedback),
        ),
      ],
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) => Icon(
    Icons.chevron_right_rounded,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}
