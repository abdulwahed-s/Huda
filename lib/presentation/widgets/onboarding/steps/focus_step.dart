import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/onboarding/onboarding_cubit.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_frame.dart';
import 'package:huda/presentation/widgets/onboarding/petal.dart';

class FocusStep extends StatefulWidget {
  const FocusStep({super.key});

  static String titleOf(AppLocalizations l10n, HomeThemeId theme) =>
      switch (theme) {
        HomeThemeId.prayerToday => l10n.setupFocusPrayer,
        HomeThemeId.quranJourney => l10n.setupFocusQuran,
        HomeThemeId.classic => l10n.setupFocusEverything,
      };

  @override
  State<FocusStep> createState() => _FocusStepState();
}

class _FocusStepState extends State<FocusStep> {
  late HomeThemeId _theme = OnboardingScope.read(
    context,
  ).environment.homePreferences.load().selectedTheme;

  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final preferences = OnboardingScope.read(
      context,
    ).environment.homePreferences;
    try {
      await preferences.save(
        preferences.load().copyWith(selectedTheme: _theme),
      );
      if (!mounted) return;
      // The preferences service returns void even if the cache refuses a write.
      if (preferences.load().selectedTheme != _theme) {
        showOnboardingError(context);
        return;
      }
      context.read<OnboardingCubit>().next();
    } catch (_) {
      if (!mounted) return;
      showOnboardingError(context);
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    String description(HomeThemeId theme) => switch (theme) {
      HomeThemeId.prayerToday => l10n.themePrayerTodayDescription,
      HomeThemeId.quranJourney => l10n.themeQuranJourneyDescription,
      HomeThemeId.classic => l10n.themeClassicDescription,
    };
    final tokens = context.tokens;
    final page = Theme.of(context);
    final scheme = page.colorScheme;

    Widget option(HomeThemeId theme) {
      final selected = theme == _theme;
      return PetalChoice(
        key: ValueKey('onboarding-focus-${theme.name}'),
        selected: selected,
        solid: true,
        minHeight: 52,
        onTap: () {
          if (selected || _saving) return;
          setState(() => _theme = theme);
        },
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(space.xxs),
            child: Text(
              FocusStep.titleOf(l10n, theme),
              textAlign: TextAlign.center,
              style: page.textTheme.titleSmall?.copyWith(
                color: selected ? tokens.onChrome : scheme.onSurface,
              ),
            ),
          ),
        ),
      );
    }

    return OnboardingStepFrame(
      art: OnboardingArt(home: _theme),
      primary: OnboardingAction(
        l10n.continueButton,
        advances: true,
        onPressed: _save,
      ),
      children: [
        OnboardingOptionGrid(
          minTileWidth: 86,
          maxColumns: 3,
          columnChoices: const [1, 3],
          children: [
            option(HomeThemeId.prayerToday),
            option(HomeThemeId.quranJourney),
            option(HomeThemeId.classic),
          ],
        ),
        SizedBox(height: space.md),
        // Reserve the tallest translation so the drawing stays put as
        // the user tries the three Home styles.
        Semantics(
          liveRegion: true,
          child: IndexedStack(
            alignment: Alignment.center,
            index: _theme.index,
            children: [
              for (final theme in HomeThemeId.values)
                Text(
                  description(theme),
                  textAlign: TextAlign.center,
                  style: page.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
