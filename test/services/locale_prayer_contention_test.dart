import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/prayer_location_repository.dart';
import 'package:huda/core/services/prayer_reliability_storage.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/cubit/localization/localization_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ObservedRepository extends PrayerLocationRepository {
  _ObservedRepository({required super.cacheHelper, required super.storage});

  final attempted = Completer<void>();

  @override
  Future<T> synchronized<T>(
    Future<T> Function(PrayerLocationRepositorySession) action,
  ) {
    if (!attempted.isCompleted) attempted.complete();
    return super.synchronized(action);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a saved locale renders immediately while its legacy mirror waits for prayer ownership',
    () async {
      SharedPreferences.setMockInitialValues({'app_locale': 'fr'});
      final cache = CacheHelper();
      await cache.init();
      final path = await Directory.systemTemp.createTemp('huda-locale-lock-');
      addTearDown(() => path.delete(recursive: true));
      final scheduler = await AtomicPrayerReliabilityStorage.create(
        directory: path,
      );
      final localeStorage = await AtomicPrayerReliabilityStorage.create(
        directory: path,
      );
      final repository = _ObservedRepository(
        cacheHelper: cache,
        storage: localeStorage,
      );
      getIt.registerSingleton<CacheHelper>(cache);
      getIt.registerSingleton<PrayerLocationRepository>(repository);
      addTearDown(getIt.reset);

      final prayerWidgetPublished = Completer<void>();
      if (Platform.isMacOS) {
        const channel = MethodChannel('com.aw.huda/mac_widgets');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          final values = (call.arguments as Map)['values'] as Map;
          if (values.containsKey('prayer_widget_settings_v2')) {
            prayerWidgetPublished.complete();
          }
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      }

      final acquired = Completer<void>();
      final release = Completer<void>();
      final owner = scheduler.runExclusive(() async {
        acquired.complete();
        await release.future;
      });
      await acquired.future;
      final cubit = LocalizationCubit();
      addTearDown(cubit.close);

      try {
        await repository.attempted.future;
        expect(cubit.state.locale, const Locale('fr'));
        expect(cache.getData(key: 'locale'), isNull);
      } finally {
        release.complete();
        await owner;
      }

      // A subsequent read queues behind the locale writer on the same path.
      await repository.readState();
      expect(cache.getDataString(key: 'locale'), 'fr');
      expect(cache.getDataString(key: 'app_locale'), 'fr');
      if (Platform.isMacOS) await prayerWidgetPublished.future;
    },
  );
}
