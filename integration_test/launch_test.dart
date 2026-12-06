import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:dart_pdf_editor_assets/dart_pdf_editor_assets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:huda/core/bootstrap/bootstrap.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/diagnostics/iphone_lab_network.dart';
import 'package:huda/core/services/huda_android_geolocator.dart';
import 'package:huda/core/services/prayer_reliability_storage.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/theme/huda_system_ui.dart';
import 'package:huda/presentation/screens/bootstrapper.dart';
import 'package:huda/presentation/screens/home.dart';
import 'package:huda/presentation/screens/onboarding_screen.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/services/prayer_fixtures.dart';

enum _LaunchCase { fresh, returning, malformed }

const _launchRoutePrefix = '/__huda_test_launch/';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.onlyPumps;
  // Android supplies the case through its launch intent. The Apple and
  // Windows runners pass it through the app process environment.
  final initialRoute = PlatformDispatcher.instance.defaultRouteName;
  final launchCase = _LaunchCase.values.byName(
    initialRoute.startsWith(_launchRoutePrefix)
        ? initialRoute.substring(_launchRoutePrefix.length)
        : Platform.environment['HUDA_LAUNCH_CASE'] ??
              const String.fromEnvironment(
                'HUDA_LAUNCH_CASE',
                defaultValue: 'fresh',
              ),
  );
  binding.reportData = {'launchCase': launchCase.name};

  testWidgets('Huda launches with HTTP unavailable (${launchCase.name})', (
    tester,
  ) async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final previousFlutterError = FlutterError.onError;
      final dispatcher = PlatformDispatcher.instance;
      final previousPlatformError = dispatcher.onError;
      final previousErrorWidget = ErrorWidget.builder;
      final flutterErrors = <FlutterErrorDetails>[];
      final platformErrors = <(Object, StackTrace)>[];
      FlutterError.onError = (details) {
        flutterErrors.add(details);
        previousFlutterError?.call(details);
      };
      dispatcher.onError = (error, stack) {
        platformErrors.add((error, stack));
        return true;
      };

      final retry = find.byType(BootRetry, skipOffstage: false);
      final onboarding = find.byType(OnboardingScreen);
      final home = find.byType(Home);
      const expectFreshLaunch = bool.fromEnvironment(
        'HUDA_EXPECT_FRESH_LAUNCH',
      );

      bool onCurrentRoute(Finder screen) => screen.evaluate().any(
        (element) => ModalRoute.of(element)?.isCurrent ?? false,
      );

      void checkFrame() {
        final exception = tester.takeException();
        expect(retry, findsNothing, reason: 'BootRetry appeared during launch');
        expect(flutterErrors, isEmpty);
        expect(platformErrors, isEmpty);
        expect(exception, isNull);
      }

      try {
        final storage = await _seed(launchCase);
        // Match lib/main.dart's app setup. The test zone catches uncaught
        // asynchronous errors, and the offline override replaces the lab guard.
        CrashReporter.initializeMain();
        registerBundledEditorAssets();
        unawaited(HudaSystemUi.enableEdgeToEdge());
        if (Platform.isAndroid) {
          GeolocatorPlatform.instance = HudaAndroidGeolocator();
        }
        runApp(
          storage == null
              ? const Bootstrapper()
              : Bootstrapper(
                  initialize: () =>
                      initCriticalAndGetRoute(prayerStorage: storage),
                ),
        );

        final clock = Stopwatch()..start();
        do {
          await tester.pump(const Duration(milliseconds: 100));
          checkFrame();
          if (onCurrentRoute(onboarding) || onCurrentRoute(home)) {
            break;
          }
        } while (clock.elapsed < const Duration(seconds: 60));

        expect(
          onCurrentRoute(onboarding) || onCurrentRoute(home),
          isTrue,
          reason: 'Huda did not finish launching within 60 seconds',
        );
        if (launchCase == _LaunchCase.returning) {
          expect(
            onCurrentRoute(home),
            isTrue,
            reason: 'Returning users must reach Home',
          );
        } else if (expectFreshLaunch && launchCase == _LaunchCase.fresh) {
          expect(
            onCurrentRoute(onboarding),
            isTrue,
            reason: 'First launch must open Onboarding',
          );
        }

        // Observe Home's initial cubit loads and native callbacks after layout.
        final followUp = Stopwatch()..start();
        final observation = launchCase == _LaunchCase.returning
            ? const Duration(seconds: 5)
            : const Duration(milliseconds: 500);
        while (followUp.elapsed < observation) {
          await tester.pump(const Duration(milliseconds: 100));
          checkFrame();
        }
      } finally {
        FlutterError.onError = previousFlutterError;
        dispatcher.onError = previousPlatformError;
        ErrorWidget.builder = previousErrorWidget;
      }
    }, IPhoneLabHttpOverrides());
  });
}

Future<AtomicPrayerReliabilityStorage?> _seed(_LaunchCase launchCase) async {
  if (launchCase == _LaunchCase.fresh) return null;

  // Use real preferences and the real state file without overwriting a local
  // installation's saved location or completion flag.
  SharedPreferences.setPrefix('huda_launch_${launchCase.name}.');
  final cache = CacheHelper();
  await cache.init();
  await cache.clearData();
  final directory = await Directory.systemTemp.createTemp('huda-launch-');
  addTearDown(() => _removeLaunchDirectory(directory));
  final storage = await AtomicPrayerReliabilityStorage.create(
    directory: directory,
  );

  switch (launchCase) {
    case _LaunchCase.returning:
      PrayerTimeZoneService.initializeDatabase();
      await storage.write(prayerState());
      expect(
        await cache.saveData(key: 'onboarding_completed', value: true),
        isTrue,
      );
    case _LaunchCase.malformed:
      for (final entry in {
        PrayerTimesCalculator.latKey: true,
        PrayerTimesCalculator.lonKey: '58.383',
        PrayerTimesCalculator.timeZoneIdKey: prayerFixtureZone,
      }.entries) {
        expect(
          await cache.saveData(key: entry.key, value: entry.value),
          isTrue,
        );
      }
    case _LaunchCase.fresh:
      break;
  }
  return storage;
}

Future<void> _removeLaunchDirectory(Directory directory) async {
  const retryDelay = Duration(milliseconds: 100);
  const retryCount = 4;
  for (var attempt = 0; ; attempt++) {
    try {
      await directory.delete(recursive: true);
      return;
    } on FileSystemException catch (error) {
      if (!Platform.isWindows) rethrow;
      // Startup work can still be releasing handles when the test ends.
      if (attempt == retryCount) {
        debugPrint('Could not clean up launch test storage: $error');
        return;
      }
      await Future<void>.delayed(retryDelay);
    }
  }
}
