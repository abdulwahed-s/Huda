import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:huda/core/bootstrap/audio_service_ready.dart';
import 'package:huda/core/bootstrap/boot_timings.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/config/service_initializer.dart';
import 'package:huda/core/keys/hadith_key.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/services/prayer_widget_service.dart';
import 'package:huda/core/services/prayer_reliability_storage.dart';
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/core/services/quick_actions_service.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/widget_lantern_tokens.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/quran/quran.dart' show prepareVerses;
import 'package:huda/core/utils/first_moments.dart' show FirstMoments;
import 'package:huda/cubit/theme/theme_cubit.dart';
import 'package:huda/presentation/widgets/design/huda_beat.dart';

String? _findLinuxLibmpv() {
  final snap = Platform.environment['SNAP'];
  if (snap != null) {
    for (final path in [
      '$snap/usr/lib/x86_64-linux-gnu/libmpv.so.2',
      '$snap/usr/lib/aarch64-linux-gnu/libmpv.so.2',
    ]) {
      if (File(path).existsSync()) return path;
    }
    final arch = Platform.environment['SNAP_ARCH'] ?? 'amd64';
    return arch == 'arm64'
        ? '/usr/lib/aarch64-linux-gnu/libmpv.so.2'
        : '/usr/lib/x86_64-linux-gnu/libmpv.so.2';
  }

  for (final path in [
    '/usr/lib/x86_64-linux-gnu/libmpv.so.2',
    '/usr/lib/x86_64-linux-gnu/libmpv.so',
    '/usr/lib/aarch64-linux-gnu/libmpv.so.2',
    '/usr/lib/aarch64-linux-gnu/libmpv.so',
    '/usr/lib/libmpv.so.2',
    '/usr/lib/libmpv.so',
    '/usr/local/lib/libmpv.so.2',
    '/usr/local/lib/libmpv.so',
  ]) {
    if (File(path).existsSync()) return path;
  }
  return null;
}

bool _locatorReady = false;

void _ensureLocator(PrayerReliabilityStorage? prayerStorage) {
  if (_locatorReady) return;
  setupServiceLocator(prayerStorage: prayerStorage);
  _locatorReady = true;
}

Future<String> initCriticalAndGetRoute({
  @visibleForTesting PrayerReliabilityStorage? prayerStorage,
}) async {
  JustAudioMediaKit.ensureInitialized(
    windows: true,
    linux: true,
    macOS: false,
    iOS: false,
    android: false,
    libmpv: Platform.isLinux ? _findLinuxLibmpv() : null,
  );

  _ensureLocator(prayerStorage);
  await withinActiveBudget(_criticalServices.run(), _criticalBudget);

  _startBackgroundInit();

  await withinActiveBudget(
    BootTimings.critical.time('locator', getIt.allReady),
    _criticalBudget,
  );

  await _prepareFirstScreen();

  final onboardingCompleted =
      getIt<CacheHelper>().getData(key: 'onboarding_completed') as bool?;
  return (onboardingCompleted == true) ? AppRoute.home : AppRoute.onboarding;
}

Future<void> _prepareFirstScreen() async {
  final prefs = getIt<CacheHelper>();
  for (final work in [
    () => ThemeCubit.prepare(prefs, Brightness.light),
    () => ThemeCubit.prepare(prefs, Brightness.dark),
    prepareVerses,
  ]) {
    await letFramesPass();
    work();
  }
  await letFramesPass();
}

const Duration _criticalBudget = Duration(seconds: 8);

Color? _audioAccent() {
  try {
    if (!getIt.isRegistered<CacheHelper>()) return null;
    final palette = AppColors.fromStorage(
      getIt<CacheHelper>().getDataString(key: 'color_theme'),
    );
    return WidgetLanternTokens.of(
      palette,
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    ).notice;
  } catch (_) {
    return null;
  }
}

final _criticalServices = CriticalServices(initializeCriticalServices);

@visibleForTesting
class CriticalServices {
  CriticalServices(this._initialize);

  final Future<void> Function() _initialize;
  Future<void>? _run;

  Future<void> run() {
    return _run ??= _initialize().catchError((Object error, StackTrace stack) {
      _run = null;
      Error.throwWithStackTrace(error, stack);
    });
  }
}

@visibleForTesting
Future<T> withinActiveBudget<T>(
  Future<T> work,
  Duration budget, {
  Duration Function()? elapsed,
}) {
  const tick = Duration(milliseconds: 250);
  const maxTick = Duration(seconds: 1);
  final completer = Completer<T>();
  final clock = Stopwatch()..start();
  final readElapsed = elapsed ?? () => clock.elapsed;
  var spent = Duration.zero;
  var last = Duration.zero;
  late final Timer timer;
  timer = Timer.periodic(tick, (_) {
    final now = readElapsed();
    final step = now - last;
    last = now;
    spent += step > maxTick ? maxTick : step;
    if (spent >= budget && !completer.isCompleted) {
      timer.cancel();
      completer.completeError(
        TimeoutException('Critical bootstrap step timed out', budget),
      );
    }
  });
  work.then(
    (value) {
      timer.cancel();
      if (!completer.isCompleted) completer.complete(value);
    },
    onError: (Object error, StackTrace stack) {
      timer.cancel();
      if (!completer.isCompleted) completer.completeError(error, stack);
    },
  );
  return completer.future;
}

final _firstScreen = Completer<void>();

void firstScreenDrawn() {
  if (!_firstScreen.isCompleted) _firstScreen.complete();
}

Future<T> afterFirstScreen<T>(
  Future<T> Function() work, {
  Duration rest = Duration.zero,
}) => Future.any([
  _firstScreen.future,
  Future<void>.delayed(const Duration(seconds: 1)),
]).then((_) => rest > Duration.zero ? Future<void>.delayed(rest) : null).then((_) => work());

const lampsLit = Duration(milliseconds: 1450);

const _homeSettled = Duration(milliseconds: 2400);

bool _backgroundInitStarted = false;

void _startBackgroundInit() {
  unawaited(_runBackgroundInit());
}

Future<void> _runBackgroundInit() async {
  if (_backgroundInitStarted) return;
  _backgroundInitStarted = true;

  audioServiceReady = afterFirstScreen(
    () => _guard(
      'JustAudioBackground',
      () => JustAudioBackground.init(
        androidNotificationChannelId: 'com.huda.audio',
        androidNotificationChannelName: 'Quran Player',
        androidNotificationOngoing: true,
        androidNotificationIcon: 'drawable/ic_notification_quran',
        notificationColor: _audioAccent(),
      ),
      const Duration(seconds: 10),
    ),
    rest: lampsLit,
  );

  await Future.wait([
    _guard('Supabase', _initializeSupabase, const Duration(seconds: 10)),
    afterFirstScreen(
      () => _guard(
        'Notifications',
        initializeNotifications,
        const Duration(seconds: 8),
      ),
      rest: _homeSettled,
    ),
    afterFirstScreen(
      () => _guard(
        'PrayerWidget',
        PrayerWidgetService.initialize,
        const Duration(seconds: 8),
      ),
      rest: _homeSettled,
    ),
  ]);

  await initializeNonCriticalServicesAsync();

  unawaited(
    _guard(
      'Mushaf pack',
      getIt<MushafPackService>(instanceName: 'hafs').init,
      const Duration(seconds: 10),
    ),
  );
  unawaited(
    _guard(
      'Tajweed Mushaf pack',
      getIt<MushafPackService>(instanceName: 'tajweed').init,
      const Duration(seconds: 10),
    ),
  );
  unawaited(
    _guard(
      'IndoPak Mushaf pack',
      getIt<MushafPackService>(instanceName: 'indopak').init,
      const Duration(seconds: 10),
    ),
  );

  QuickActionsService.initialize();
}

Future<void> _guard(
  String name,
  Future<void> Function() op,
  Duration timeout,
) async {
  CrashReporter.bootStepStarted(name);
  try {
    await op().timeout(timeout);
    CrashReporter.bootStepEnded(name, 'ok');
  } on TimeoutException catch (e) {
    CrashReporter.bootStepEnded(name, 'timeout');
    debugPrint('⚠️ bootstrap step "$name" failed/timed out: $e');
  } catch (e, st) {
    CrashReporter.bootStepEnded(name, 'failed');
    CrashReporter.recordHandled(e, st, reason: bootReason(name));
    debugPrint('⚠️ bootstrap step "$name" failed/timed out: $e');
  }
}

Future<void> _initializeSupabase() async {
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );
  CrashReporter.supabaseReady();
}
