import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_frame.dart';
import 'package:huda/presentation/widgets/onboarding/petal.dart';

void main() {
  final theme = petalTheme(
    HudaTheme.build(
      colorTheme: AppColorTheme.teal,
      brightness: Brightness.light,
    ),
  );

  for (final rtl in [false, true]) {
    final locale = Locale(rtl ? 'ar' : 'en');
    Widget host(Widget child, {double scale = 1}) => MaterialApp(
      theme: theme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              size: const Size(370, 600),
              textScaler: TextScaler.linear(scale),
              disableAnimations: scale > 1,
            ),
            child: Center(child: SizedBox(width: 370, child: child)),
          ),
        ),
      ),
    );

    testWidgets('Reading samples stay clear when switching layouts ($locale)', (
      tester,
    ) async {
      var selected = 0;
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, update) {
              final labels = AppLocalizations.of(context)!;
              return OnboardingOptionGrid(
                minTileWidth: 150,
                children: [
                  for (var i = 0; i < 2; i++)
                    OnboardingOption(
                      key: ValueKey('option-$i'),
                      title: i == 0
                          ? labels.readingModeScrollList
                          : labels.readingModeMushaf,
                      selected: i == selected,
                      preview: SizedBox(key: ValueKey('sample-$i'), height: 56),
                      onTap: () => update(() => selected = i),
                    ),
                ],
              );
            },
          ),
        ),
      );
      final samples = [
        for (var i = 0; i < 2; i++) find.byKey(ValueKey('sample-$i')),
      ];
      final initial = samples.map(tester.getRect).toList();
      expect(initial.first.top, initial.last.top);
      for (final i in [1, 0, 1]) {
        // The whole card handles taps, including the non-interactive sample.
        await tester.tapAt(initial[i].center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 55));
        expect(selected, i);
        final seal = find.descendant(
          of: find.byKey(ValueKey('option-$i')),
          matching: find.byType(PetalSeal),
        );
        expect(tester.widget<PetalSeal>(seal).selected, isTrue);
        expect(
          tester.getRect(seal).top,
          greaterThanOrEqualTo(initial[i].bottom),
        );
        expect(samples.map(tester.getRect), initial);
      }
      await tester.pumpAndSettle();
    });

    testWidgets(
      'Enlarged actions remain separate and follow reading order ($locale)',
      (tester) async {
        final actions = <String>[];
        await tester.pumpWidget(
          host(
            Builder(
              builder: (context) => OnboardingActionBar(
                back: () => actions.add('back'),
                primary: OnboardingAction(
                  AppLocalizations.of(context)!.continueButton,
                  advances: true,
                  onPressed: () => actions.add('continue'),
                ),
              ),
            ),
            scale: 2,
          ),
        );
        final back = find.byKey(const ValueKey('onboarding-back'));
        final next = find.byType(FilledButton);
        final a = tester.getRect(back), b = tester.getRect(next);
        expect(a.overlaps(b), isFalse);
        expect(a.center.dx > b.center.dx, rtl);
        await tester.tap(back);
        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(actions, ['back', 'continue']);
      },
    );
  }
}
