import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/localization/localization_cubit.dart';
import 'package:huda/cubit/onboarding/onboarding_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_frame.dart';
import 'package:huda/presentation/widgets/onboarding/petal.dart';

const Map<String, String> onboardingGreetings = {
  'en': 'Welcome',
  'ar': 'أهلًا وسهلًا',
  'tr': 'Hoş geldiniz',
  'fr': 'Bienvenue',
  'es': 'Bienvenido',
  'de': 'Willkommen',
  'ru': 'Добро пожаловать',
  'ur': 'خوش آمدید',
  'ms': 'Selamat datang',
  'bn': 'স্বাগতম',
};

const Set<String> _rtlLanguages = {'ar', 'ur'};

class WelcomeLanguageStep extends StatefulWidget {
  const WelcomeLanguageStep({super.key});

  @override
  State<WelcomeLanguageStep> createState() => _WelcomeLanguageStepState();
}

class _WelcomeLanguageStepState extends State<WelcomeLanguageStep> {
  String? _pending;

  Future<void> _choose(Locale locale) async {
    setState(() => _pending = locale.languageCode);
    await OnboardingScope.read(context).switchLanguage(locale);
    if (mounted && _pending == locale.languageCode) {
      setState(() => _pending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final current = context.watch<LocalizationCubit>().state.locale;
    final chosen = _pending ?? current.languageCode;
    final veil = OnboardingScope.of(context).veil;
    return OnboardingStepFrame(
      veilContent: false,
      primary: OnboardingAction(
        l10n.getStarted,
        advances: true,
        key: const ValueKey('onboarding-get-started'),
        onPressed: () => context.read<OnboardingCubit>().next(),
      ),
      children: [
        FadeTransition(opacity: veil, child: PetalHeading(l10n.language)),
        SizedBox(height: space.xs),
        _LanguageGrid(
          children: [
            for (final locale in LocalizationCubit.supportedLocales)
              _LanguageTile(
                key: ValueKey('onboarding-language-${locale.languageCode}'),
                code: locale.languageCode,
                selected: locale.languageCode == chosen,
                onTap: () => _choose(locale),
              ),
          ],
        ),
      ],
    );
  }
}

class _LanguageGrid extends StatelessWidget {
  const _LanguageGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(
      builder: (context, constraints) {
        final minTile = 150 * scale;
        var columns = ((constraints.maxWidth + space.xs) / (minTile + space.xs))
            .floor()
            .clamp(1, 5);
        if (columns > 2 && columns < 5) columns = 2;
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += columns) {
          if (i > 0) rows.add(SizedBox(height: space.xs));
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < columns; j++) ...[
                    if (j > 0) SizedBox(width: space.xs),
                    Expanded(
                      child: i + j < children.length
                          ? children[i + j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          ),
        );
      },
    );
  }
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    super.key,
    required this.code,
    required this.selected,
    required this.onTap,
  });

  final String code;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = LocalizationCubit.languageNames[code] ?? code;
    final greeting = onboardingGreetings[code] ?? name;
    final direction = _rtlLanguages.contains(code)
        ? TextDirection.rtl
        : TextDirection.ltr;
    return Semantics(
      label: name,
      excludeSemantics: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      onTap: selected ? null : onTap,
      child: PetalChoice(
        selected: selected,
        onTap: selected ? null : onTap,
        minHeight: 59,
        child: Directionality(
          textDirection: direction,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: space.xs,
              vertical: space.xxs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 16,
                          height: 1.35,
                          color: selected ? scheme.primary : scheme.onSurface,
                        ),
                      ),
                      Text(
                        greeting,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.32,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                PetalSeal(selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
