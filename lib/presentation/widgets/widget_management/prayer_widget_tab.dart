import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/services/prayer_widget_service.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/theme/theme_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/design/huda_toast.dart';
import 'package:huda/presentation/widgets/settings/language_picker.dart';
import 'package:huda/presentation/widgets/settings/settings_choice_sheet.dart';
import 'package:huda/presentation/widgets/widget_management/prayer_widget_preview.dart';
import 'package:huda/presentation/widgets/widget_management/widget_settings_parts.dart';

class PrayerWidgetTab extends StatefulWidget {
  const PrayerWidgetTab({super.key});

  @override
  State<PrayerWidgetTab> createState() => _PrayerWidgetTabState();
}

class _PrayerWidgetTabState extends State<PrayerWidgetTab> {
  late PrayerWidgetSettings _settings;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _settings = PrayerWidgetService.readSettings();
  }

  void _failed(Object error) => showHudaToast(
    context,
    message: AppLocalizations.of(context)!.errorUpdatingWidget('$error'),
    kind: HudaToastKind.failed,
  );

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await PrayerWidgetService.forceUpdate();
      if (!mounted) return;
      showHudaToast(
        context,
        message: AppLocalizations.of(context)!.prayerWidgetUpdated,
      );
    } catch (error) {
      if (mounted) _failed(error);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _commit(PrayerWidgetSettings next) async {
    setState(() => _settings = next);
    try {
      await PrayerWidgetService.updateCustomization(next);
    } catch (error) {
      if (!mounted) return;
      setState(() => _settings = PrayerWidgetService.readSettings());
      _failed(error);
    }
  }

  Future<void> _reset() async {
    if (!await confirmWidgetReset(context)) return;
    try {
      await PrayerWidgetService.resetCustomization();
      if (!mounted) return;
      setState(() => _settings = PrayerWidgetService.readSettings());
      showHudaToast(
        context,
        message: AppLocalizations.of(context)!.widgetResetDone,
      );
    } catch (error) {
      if (mounted) _failed(error);
    }
  }

  Future<void> _pickLanguage() async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showSettingsChoiceSheet<PrayerWidgetLanguage>(
      context: context,
      title: l10n.language,
      selected: _settings.language,
      choices: [
        for (final language in PrayerWidgetLanguage.values)
          SettingsChoice(
            key: ValueKey('widgets-language-${language.name}'),
            value: language,
            title: language == PrayerWidgetLanguage.auto
                ? l10n.automatic
                : nativeLanguageName(language.code),
            titleDirection: language == PrayerWidgetLanguage.auto
                ? null
                : languageDirection(language.code),
            subtitle: language == PrayerWidgetLanguage.auto
                ? nativeLanguageName(
                    Localizations.localeOf(context).languageCode,
                  )
                : localizedLanguageName(l10n, language.code),
          ),
      ],
    );
    if (picked != null && picked != _settings.language) {
      await _commit(_settings.copyWith(language: picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final appColorTheme = context.select<ThemeCubit, AppColorTheme>(
      (c) => c.state.colorTheme,
    );
    final details = context.select<ThemeCubit, HudaDetails?>(
      (c) => c.state.savedDetails,
    );
    final palette = _settings.visualTheme.palette ?? appColorTheme;
    final colors = PrayerWidgetPreview.colorsFor(
      palette,
      brightness,
      details,
    );
    final languageCode = _settings.language == PrayerWidgetLanguage.auto
        ? Localizations.localeOf(context).languageCode
        : _settings.language.code;

    return WidgetSettingsLayout(
      preview: WidgetPreviewStage(
        child: PrayerWidgetPreview(
          settings: _settings,
          palette: palette,
          details: details,
          languageCode: languageCode,
        ),
      ),
      add: WidgetAddSection(
        androidName: 'PrayerWidgetReceiver',
        qualifiedAndroidName: PrayerWidgetService.androidReceiverName,
        addLabel: l10n.addPrayerWidget,
      ),
      sections: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            HudaSectionHeader(l10n.design),
            for (final design in PrayerWidgetDesign.values) ...[
              if (design != PrayerWidgetDesign.values.first)
                SizedBox(height: space.xs),
              HudaChoiceRow(
                key: ValueKey('widgets-design-${design.name}'),
                leading: PrayerDesignIcon(design: design, colors: colors),
                title: design == PrayerWidgetDesign.hero
                    ? l10n.prayerWidgetDesignNext
                    : l10n.prayerWidgetDesignDay,
                subtitle: design == PrayerWidgetDesign.hero
                    ? l10n.prayerWidgetDesignNextDescription
                    : l10n.prayerWidgetDesignDayDescription,
                selected: _settings.design == design,
                onTap: () {
                  if (_settings.design == design) return;
                  HudaHaptics.selection(context);
                  _commit(_settings.copyWith(design: design));
                },
              ),
            ],
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            HudaSectionHeader(l10n.widgetTheme),
            HudaCard(
              padding: EdgeInsets.all(space.sm),
              child: WidgetThemeGrid(
                glyph: (color) => Icon(
                  Icons.local_florist_rounded,
                  size: 22,
                  color: color,
                ),
                swatches: [
                  for (final theme in PrayerWidgetVisualTheme.values)
                    () {
                      // The swatch is the widget's own plate and rose.
                      final c = PrayerWidgetPreview.colorsFor(
                        theme.palette ?? appColorTheme,
                        Brightness.dark,
                        details,
                      );
                      return WidgetThemeSwatch(
                        id: theme.name,
                        label: theme == PrayerWidgetVisualTheme.auto
                            ? l10n.themeAuto
                            : AppColors.getThemeName(theme.palette!, context),
                        background: c.plate,
                        foreground: c.accent,
                        automatic: theme == PrayerWidgetVisualTheme.auto,
                        selected: _settings.visualTheme == theme,
                        onTap: () =>
                            _commit(_settings.copyWith(visualTheme: theme)),
                      );
                    }(),
                ],
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            HudaSectionHeader(l10n.content),
            HudaCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      space.md,
                      space.md,
                      space.md,
                      space.xs,
                    ),
                    child: WidgetSizeControl(
                      label: l10n.contentSize,
                      value: _settings.contentSize,
                      min: 60,
                      max: 140,
                      onChanged: (value) => setState(
                        () =>
                            _settings = _settings.copyWith(contentSize: value),
                      ),
                      onChangeEnd: (value) =>
                          _commit(_settings.copyWith(contentSize: value)),
                    ),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  HudaSettingsRow(
                    key: const ValueKey('widgets-prayer-transparent'),
                    icon: Icons.layers_clear_outlined,
                    title: l10n.prayerWidgetTransparent,
                    trailing: Switch.adaptive(
                      value: !_settings.backgroundEnabled,
                      onChanged: (transparent) => _commit(
                        _settings.copyWith(backgroundEnabled: !transparent),
                      ),
                    ),
                    onTap: () => _commit(
                      _settings.copyWith(
                        backgroundEnabled: !_settings.backgroundEnabled,
                      ),
                    ),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  HudaSettingsRow(
                    key: const ValueKey('widgets-prayer-language'),
                    icon: Icons.translate_rounded,
                    title: l10n.language,
                    subtitle: _settings.language == PrayerWidgetLanguage.auto
                        ? l10n.automatic
                        : nativeLanguageName(_settings.language.code),
                    trailing: Icon(
                      Icons.unfold_more_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: _pickLanguage,
                  ),
                ],
              ),
            ),
          ],
        ),
        WidgetAdvancedSection(
          refreshLabel: l10n.forcePrayerWidgetUpdate,
          refreshingLabel: l10n.prayerWidgetUpdating,
          refreshing: _refreshing,
          onRefresh: _refresh,
          onReset: _reset,
        ),
      ],
    );
  }
}
