import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/cubit/quran/quran_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/screens/home_quran.dart';
import 'package:huda/presentation/widgets/design/huda_states.dart';

class _EmptyQuran extends QuranCubit {
  @override
  Future<void> loadQuran() async => emit(QuranLoaded([]));
}

void main() {
  testWidgets('search can find ayahs while the Quran index is empty', (
    tester,
  ) async {
    final cubit = _EmptyQuran();
    addTearDown(cubit.close);
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: HudaTheme.build(
          colorTheme: AppColors.defaultTheme,
          brightness: Brightness.light,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<QuranCubit>.value(
          value: cubit,
          child: const HomeQuran(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'الحمد لله');
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(HudaEmptyState), findsOneWidget);
  });
}
