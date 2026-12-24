import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/home_preferences_service.dart';
import 'package:huda/cubit/onboarding/onboarding_cubit.dart';
import 'package:huda/cubit/onboarding/onboarding_environment.dart';

class _SetupCache extends CacheHelper {
  final writes = <String>[];
  final saved = <String, Object?>{};
  String? refuse;

  @override
  Future<bool> saveData({required String key, required dynamic value}) async {
    writes.add(key);
    if (key == refuse) return false;
    saved[key] = value;
    return true;
  }
}

void main() {
  late _SetupCache cache;
  late OnboardingCubit setup;
  late Completer<String> version;

  setUp(() {
    cache = _SetupCache();
    version = Completer<String>();
    setup = OnboardingCubit(
      environment: OnboardingEnvironment(
        cache: cache,
        homePreferences: HomePreferencesService(cache: cache),
        appVersion: () => version.future,
        onWifi: () async => false,
        downloadMushaf: (_) {},
        setCrashConsent: (_) async {},
        createAccess: (_, _) => throw UnsupportedError('No permission prompts'),
      ),
    );
  });
  tearDown(() => setup.close());

  for (final key in [
    OnboardingCubit.setupVersionKey,
    OnboardingCubit.completedKey,
  ]) {
    test('review allows a retry after a refused write to $key', () async {
      setup.goTo(OnboardingStep.summary);
      version.complete('5.1.0');
      cache.refuse = key;
      await expectLater(setup.finish(), throwsStateError);
      expect(setup.state.finishing, isFalse);
      expect(setup.state.current, OnboardingStep.summary);
      expect(cache.saved[OnboardingCubit.completedKey], isNull);

      cache.refuse = null;
      await setup.finish();
      expect(cache.saved[OnboardingCubit.completedKey], isTrue);
      expect(
        cache.saved[OnboardingCubit.setupVersionKey],
        OnboardingCubit.setupVersion,
      );
    });
  }

  test(
    'repeated Skip all while saving writes completion once and last',
    () async {
      final first = setup.finish();
      await setup.finish();
      expect(setup.state.finishing, isTrue);
      expect(cache.saved[OnboardingCubit.completedKey], isNull);
      version.complete('5.1.0');
      await first;
      expect(cache.writes, [
        OnboardingCubit.setupVersionKey,
        OnboardingCubit.whatsNewKey,
        OnboardingCubit.completedKey,
      ]);
    },
  );
}
