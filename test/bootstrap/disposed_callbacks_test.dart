import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/mixins/surah/audio_manager_mixin.dart';
import 'package:huda/core/mixins/surah/modal_manager_mixin.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/home_preferences_service.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/cubit/notifications/notifications_cubit.dart';
import 'package:huda/cubit/onboarding/onboarding_cubit.dart';
import 'package:huda/cubit/onboarding/onboarding_environment.dart';
import 'package:huda/data/models/surah_model.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/notifications/notification_access_controller.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_frame.dart';
import 'package:huda/presentation/widgets/onboarding/steps/prayer_alerts_step.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Audio extends Fake implements AudioPlayer {
  final states = StreamController<PlayerState>.broadcast();
  final positions = StreamController<Duration>.broadcast();
  final durations = StreamController<Duration?>.broadcast();
  final pausing = Completer<void>();

  @override
  Stream<PlayerState> get playerStateStream => states.stream;
  @override
  Stream<Duration> get positionStream => positions.stream;
  @override
  Stream<Duration?> get durationStream => durations.stream;
  @override
  Future<void> pause() => pausing.future;
}

class _AudioHost extends StatefulWidget {
  const _AudioHost({super.key});

  @override
  State<_AudioHost> createState() => _AudioHostState();
}

class _AudioHostState extends State<_AudioHost>
    with ModalManagerMixin<_AudioHost>, AudioManagerMixin<_AudioHost> {
  @override
  void initState() {
    super.initState();
    setupAudioListeners();
  }

  void updateHost(VoidCallback changes) => setState(changes);

  @override
  Widget build(BuildContext context) => const SizedBox();
  @override
  SurahModel get surah => throw UnimplementedError();
  @override
  int get surahNumber => 1;
  @override
  bool get isOfflineMode => true;
  @override
  void onAyahTap(int index) {}
  @override
  void stopAudioIfPlaying() {}
  @override
  void resetAudioState() {}
}

class _DelayedAnswerCache extends CacheHelper {
  final answer = Completer<bool>();
  bool started = false;

  @override
  Future<bool> saveData({required String key, required dynamic value}) {
    if (key != PrayerAlertsStep.answeredKey) {
      return super.saveData(key: key, value: value);
    }
    started = true;
    return answer.future;
  }
}

class _DeniedAccess extends NotificationAccessController {
  _DeniedAccess(NotificationsCubit cubit) : super(cubit: cubit);

  @override
  Future<void> refresh() async {}

  @override
  NotificationAccess get access => const NotificationAccess(
    notificationsEnabled: false,
    notificationNeedsSettings: true,
  );
}

void main() {
  testWidgets('audio callbacks cannot update a disposed modal owner', (
    tester,
  ) async {
    final audio = _Audio();
    final coordinator = AudioCoordinator();
    getIt.registerSingleton<AudioPlayer>(audio);
    getIt.registerSingleton<AudioCoordinator>(coordinator);
    addTearDown(getIt.reset);
    final key = GlobalKey<_AudioHostState>();
    final modal = GlobalKey();
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: visible,
        builder: (_, showing, child) => Column(
          children: [
            if (showing) _AudioHost(key: key),
            child!,
          ],
        ),
        child: SizedBox(key: modal),
      ),
    );

    final state = key.currentState!;
    state
      ..isBottomSheetOpen = true
      ..bindModalState(modal.currentContext!, state.updateHost)
      ..playingAyahIndex = 0;
    coordinator.requestAudio(AudioCoordinator.surahAyah);
    audio.states.add(PlayerState(true, ProcessingState.ready));
    await tester.pump();
    final pausing = state.playPauseAudio(0);

    visible.value = false;
    await tester.pump();
    expect(modal.currentContext?.mounted, isTrue);
    expect(audio.states.hasListener, isFalse);
    expect(audio.positions.hasListener, isFalse);
    expect(audio.durations.hasListener, isFalse);
    audio.states.add(PlayerState(true, ProcessingState.completed));
    audio.positions.add(const Duration(seconds: 1));
    audio.durations.add(const Duration(seconds: 2));
    audio.pausing.complete();
    await pausing;
    await tester.pump();
    expect(tester.takeException(), isNull);
    await audio.states.close();
    await audio.positions.close();
    await audio.durations.close();
  });

  testWidgets('saving the alerts answer cannot advance a disposed step', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final cache = _DelayedAnswerCache();
    await cache.init();
    getIt.registerSingleton<CacheHelper>(cache);
    addTearDown(getIt.reset);
    final notifications = NotificationsCubit();
    final access = _DeniedAccess(notifications);
    final environment = OnboardingEnvironment(
      cache: cache,
      homePreferences: HomePreferencesService(cache: cache),
      appVersion: () async => '5.1.0',
      onWifi: () async => false,
      downloadMushaf: (_) {},
      setCrashConsent: (_) async {},
      createAccess: (_, _) => access,
    );
    final cubit = OnboardingCubit(environment: environment)
      ..goTo(OnboardingStep.alerts);
    addTearDown(() async {
      access.dispose();
      await notifications.close();
      await cubit.close();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: HudaTheme.build(
          colorTheme: AppColors.defaultTheme,
          brightness: Brightness.light,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: OnboardingScope(
              environment: environment,
              access: access,
              finish: () async {},
              switchLanguage: (_) async {},
              veil: const AlwaysStoppedAnimation(0),
              sheet: OnboardingSession(),
              child: const PrayerAlertsStep(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final answer = find.byKey(const ValueKey('onboarding-alerts-without'));
    await tester.ensureVisible(answer);
    await tester.tap(answer);
    expect(cache.started, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());

    cache.answer.complete(true);
    await tester.pump();
    expect(cubit.state.current, OnboardingStep.alerts);
    expect(tester.takeException(), isNull);
  });
}
