import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/services/quran_widget_service.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/theme/theme_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/design/huda_toast.dart';
import 'package:huda/presentation/widgets/settings/language_picker.dart';
import 'package:huda/presentation/widgets/settings/settings_choice_sheet.dart';
import 'package:huda/presentation/widgets/widget_management/quran_widget_preview.dart';
import 'package:huda/presentation/widgets/widget_management/widget_settings_parts.dart';

class QuranVerseWidgetTab extends StatefulWidget {
  const QuranVerseWidgetTab({super.key});

  @override
  State<QuranVerseWidgetTab> createState() => _QuranVerseWidgetTabState();
}

class _QuranVerseWidgetTabState extends State<QuranVerseWidgetTab> {
  late QuranWidgetSettings _settings;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _settings = QuranWidgetService.readSettings();
  }

  Future<void> _commit(QuranWidgetSettings next) async {
    setState(() => _settings = next);
    try {
      await QuranWidgetService.updateCustomization(next);
    } catch (error) {
      if (!mounted) return;
      _failed(error);
    }
  }

  void _failed(Object error) => showHudaToast(
    context,
    message: AppLocalizations.of(context)!.errorUpdatingWidget('$error'),
    kind: HudaToastKind.failed,
  );

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await QuranWidgetService.refreshNow();
      if (!mounted) return;
      setState(() => _settings = QuranWidgetService.readSettings());
      showHudaToast(
        context,
        message: AppLocalizations.of(context)!.quranWidgetUpdated,
      );
    } catch (error) {
      if (mounted) _failed(error);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _reset() async {
    if (!await confirmWidgetReset(context)) return;
    try {
      await QuranWidgetService.resetCustomization();
      if (mounted) {
        showHudaToast(
          context,
          message: AppLocalizations.of(context)!.widgetResetDone,
        );
      }
    } catch (error) {
      if (mounted) _failed(error);
    } finally {
      if (mounted) {
        setState(() => _settings = QuranWidgetService.readSettings());
      }
    }
  }

  Future<void> _pickLanguage() async {
    final l10n = AppLocalizations.of(context)!;
    final appLanguage = Localizations.localeOf(context).languageCode;
    final automatic = _settings.effectiveLanguage(appLanguage);
    final picked = await showSettingsChoiceSheet<QuranWidgetTranslationLanguage>(
      context: context,
      title: l10n.translationLanguage,
      description: l10n.translationLanguageDescription,
      selected: _settings.language,
      choices: [
        for (final language in QuranWidgetTranslationLanguage.values)
          SettingsChoice(
            key: ValueKey('widgets-language-${language.name}'),
            value: language,
            title: language == QuranWidgetTranslationLanguage.auto
                ? l10n.automatic
                : nativeLanguageName(language.code!),
            titleDirection: language == QuranWidgetTranslationLanguage.auto
                ? null
                : languageDirection(language.code!),
            subtitle: language == QuranWidgetTranslationLanguage.auto
                ? (automatic == null
                      ? l10n.arabicTranslationHidden
                      : l10n.translationSource(quranTranslationSource(automatic)))
                : quranTranslationSource(language.code),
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
    final appColorTheme = context.select<ThemeCubit, AppColorTheme>(
      (c) => c.state.colorTheme,
    );
    final details = context.select<ThemeCubit, HudaDetails?>(
      (c) => c.state.savedDetails,
    );
    final effective = _settings.effectiveLanguage(
      Localizations.localeOf(context).languageCode,
    );
    final palette = _settings.visualTheme.palette ?? appColorTheme;

    return WidgetSettingsLayout(
      preview: WidgetPreviewStage(
        child: QuranWidgetPreview(
          settings: _settings,
          palette: palette,
          details: details,
          language: effective,
        ),
      ),
      add: WidgetAddSection(
        androidName: 'HudaGlanceWidgetReceiver',
        qualifiedAndroidName: 'com.aw.huda.widget.HudaGlanceWidgetReceiver',
        addLabel: l10n.addWidget,
      ),
      sections: [
        HudaSection(
          title: l10n.translationLanguage,
          children: [
            HudaSettingsRow(
              key: const ValueKey('widgets-quran-language'),
              icon: Icons.translate_rounded,
              title: _settings.language == QuranWidgetTranslationLanguage.auto
                  ? l10n.automatic
                  : nativeLanguageName(_settings.language.code!),
              subtitle: effective == null
                  ? l10n.arabicTranslationHidden
                  : l10n.translationSource(quranTranslationSource(effective)),
              trailing: Icon(
                Icons.unfold_more_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onTap: _pickLanguage,
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            HudaSectionHeader(l10n.quranWidgetTypography),
            HudaCard(
              padding: EdgeInsets.all(space.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TypeGroup(
                    sizeLabel: l10n.ayahTextSize,
                    boldLabel: l10n.boldAyah,
                    value: _settings.ayahTextSize,
                    bold: _settings.ayahBold,
                    onBold: (v) => _commit(_settings.copyWith(ayahBold: v)),
                    onSize: (v) => setState(
                      () => _settings = _settings.copyWith(ayahTextSize: v),
                    ),
                    onSizeEnd: (v) =>
                        _commit(_settings.copyWith(ayahTextSize: v)),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: space.sm),
                    child: const Divider(height: 1),
                  ),
                  _TypeGroup(
                    sizeLabel: l10n.translationTextSize,
                    boldLabel: l10n.boldTranslation,
                    value: _settings.translationTextSize,
                    bold: _settings.translationBold,
                    onBold: (v) =>
                        _commit(_settings.copyWith(translationBold: v)),
                    onSize: (v) => setState(
                      () => _settings = _settings.copyWith(
                        translationTextSize: v,
                      ),
                    ),
                    onSizeEnd: (v) =>
                        _commit(_settings.copyWith(translationTextSize: v)),
                  ),
                ],
              ),
            ),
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
                glyph: (color) => Text(
                  'آ',
                  textDirection: TextDirection.rtl,
                  textScaler: TextScaler.noScaling,
                  style: context.type.arabicTitle.copyWith(
                    color: color,
                    fontSize: 24,
                    height: 1,
                  ),
                ),
                swatches: [
                  for (final theme in QuranWidgetVisualTheme.values)
                    () {
                      // The swatch is the widget's own plate and gilt.
                      final p = QuranWidgetPreview.colorsFor(
                        theme.palette ?? appColorTheme,
                        Brightness.dark,
                        details,
                      );
                      return WidgetThemeSwatch(
                        id: theme.name,
                        label: theme == QuranWidgetVisualTheme.auto
                            ? l10n.themeAuto
                            : AppColors.getThemeName(theme.palette!, context),
                        background: p.fieldEnd,
                        foreground: p.rim,
                        automatic: theme == QuranWidgetVisualTheme.auto,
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
        WidgetAdvancedSection(
          refreshLabel: l10n.forceQuranWidgetUpdate,
          refreshingLabel: l10n.quranWidgetUpdating,
          refreshing: _refreshing,
          onRefresh: _refresh,
          onReset: _reset,
        ),
      ],
    );
  }
}

class _TypeGroup extends StatelessWidget {
  const _TypeGroup({
    required this.sizeLabel,
    required this.boldLabel,
    required this.value,
    required this.bold,
    required this.onBold,
    required this.onSize,
    required this.onSizeEnd,
  });

  final String sizeLabel;
  final String boldLabel;
  final int value;
  final bool bold;
  final ValueChanged<bool> onBold;
  final ValueChanged<int> onSize;
  final ValueChanged<int> onSizeEnd;

  // The size is the preferred size: the widget still shrinks the
  // translation, then the ayah, so the ayah is never cut.
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        WidgetSizeControl(
          label: sizeLabel,
          value: value,
          min: 70,
          max: 140,
          onChanged: onSize,
          onChangeEnd: onSizeEnd,
        ),
        WidgetSwitchRow(
          icon: Icons.format_bold_rounded,
          label: boldLabel,
          value: bold,
          onChanged: onBold,
        ),
      ],
    );
  }
}

String quranTranslationSource(String? code) =>
    const {
      'en': 'Saheeh International',
      'tr': 'Diyanet İşleri',
      'fr': 'Muhammad Hamidullah',
      'de': 'Bubenheim & Elyas',
      'es': 'Julio Cortes',
      'ur': 'Fateh Muhammad Jalandhry',
      'ru': 'Elmir Kuliev',
      'ms': 'Abdullah Muhammad Basmeih',
      'bn': 'Muhiuddin Khan',
    }[code] ??
    'Saheeh International';
