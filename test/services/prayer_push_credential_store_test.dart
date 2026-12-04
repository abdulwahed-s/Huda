import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/prayer_push_credential_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SecureStore implements PrayerPushSecureStore {
  final values = <String, String>{};
  bool failWrites = false;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) throw StateError('Secure storage unavailable');
    values[key] = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const idKey = PrayerPushCredentialStore.legacyIdKey;
  const secretKey = PrayerPushCredentialStore.legacySecretKey;
  const secureKey = PrayerPushCredentialStore.secureIdentityKey;
  late CacheHelper cache;
  late _SecureStore secure;
  late PrayerPushCredentialStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      idKey: 'legacy-id',
      secretKey: 'legacy-secret',
    });
    cache = CacheHelper();
    await cache.init();
    secure = _SecureStore();
    store = PrayerPushCredentialStore(cacheHelper: cache, secureStore: secure);
  });

  test(
    'malformed secure JSON falls back to legacy and migrates its identity',
    () async {
      secure.values[secureKey] = '{broken';

      final identity = await store.read();

      expect(identity?.id, 'legacy-id');
      expect(identity?.secret, 'legacy-secret');
      expect(jsonDecode(secure.values[secureKey]!), {
        'id': 'legacy-id',
        'secret': 'legacy-secret',
      });
      expect(await cache.containsKey(key: idKey), isFalse);
      expect(await cache.containsKey(key: secretKey), isFalse);
      expect((await store.read())?.id, 'legacy-id');
    },
  );

  test('a failed secure write retains the legacy credentials', () async {
    secure.values[secureKey] = '[]';
    secure.failWrites = true;

    expect((await store.read())?.id, 'legacy-id');
    expect(cache.getDataString(key: idKey), 'legacy-id');
    expect(cache.getDataString(key: secretKey), 'legacy-secret');
  });
}
