import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hijri_plus/hijri_plus.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/islamic_event_service.dart';
import 'package:huda/data/api/nominatim_service.dart';
import 'package:huda/data/models/islamic_event_config.dart';
import 'package:huda/data/models/location_search_error.dart';
import 'package:huda/data/services/location_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Object? response;
  late String expectedPath;

  setUp(() => expectedPath = '/functions/v1/geocode-proxy');

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final client = MockClient((request) async {
      expect(request.url.path, expectedPath);
      return http.Response(
        jsonEncode(response),
        200,
        headers: {'content-type': 'application/json'},
        request: request,
      );
    });
    final supabase = await Supabase.initialize(
      url: 'https://example.invalid',
      publishableKey: 'fixture',
      httpClient: client,
      authOptions: const FlutterAuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(supabase.dispose);
  });

  test(
    'autocomplete ignores missing or malformed suggestion envelopes',
    () async {
      final service = NominatimService();
      for (final payload in [
        null,
        'bad payload',
        {},
        {'suggestions': false},
      ]) {
        response = payload;
        expect(
          await service.autocompleteCities('Muscat', languageCode: 'en'),
          isEmpty,
        );
      }
    },
  );

  test(
    'autocomplete ignores incomplete entries and retains valid places',
    () async {
      response = {
        'suggestions': [
          false,
          {'placeId': 'missing-title'},
          {'placeId': 'muscat', 'primaryText': 'Muscat'},
        ],
      };
      final service = LocationService();
      final matches = await service.searchCity('Mus', languageCode: 'en');
      expect(matches.single.displayName, 'Muscat');
      expect(matches.single.placeId, 'muscat');
    },
  );

  test(
    'the prayer search boundary converts malformed fields to a typed failure',
    () async {
      response = {
        'suggestions': [
          {'placeId': true, 'primaryText': 'Malformed'},
        ],
      };
      await expectLater(
        LocationService().searchCity('Mus', languageCode: 'en'),
        throwsA(isA<LocationSearchException>()),
      );
    },
  );

  test(
    'a selected city with missing geometry returns a typed failure',
    () async {
      final service = LocationService();
      response = {
        'suggestions': [
          {'placeId': 'muscat', 'primaryText': 'Muscat'},
        ],
      };
      final matches = await service.searchCity('Mus', languageCode: 'en');
      response = {
        'results': [
          {'formatted_address': 'Muscat'},
        ],
      };
      await expectLater(
        service.resolveCity(matches.single, languageCode: 'en'),
        throwsA(isA<LocationSearchException>()),
      );
    },
  );

  test(
    'startup excludes malformed Islamic events and accepts valid rows',
    () async {
      expectedPath = '/rest/v1/islamic_events';
      final cache = CacheHelper();
      await cache.init();
      final service = IslamicEventService(
        cacheHelper: cache,
        now: () => DateTime(2026, 6, 28, 12),
        hijriDateResolver: (_) => HijriDate(1448, 2, 17),
      );
      const valid = IslamicEventConfig(
        id: 'fixture',
        eventKey: 'fixture-event',
        hijriMonth: 2,
        hijriDayStart: 16,
        hijriDayEnd: 18,
        actionRoute: '/home',
        iconName: 'calendar',
        priority: 1,
      );
      for (final badRow in [
        <String, Object?>{},
        {...valid.toJson(), 'hijri_month': 'bad month'},
      ]) {
        response = [badRow];
        expect(
          (await service.getActiveEvent())?.isRemoteConfigured,
          isNot(true),
        );
      }
      response = [valid.toJson()];
      expect(await service.getActiveEvent(), valid);
    },
  );
}
