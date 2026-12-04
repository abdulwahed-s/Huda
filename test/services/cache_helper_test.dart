import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CacheHelper cache;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'seed': 'existing'});
    cache = CacheHelper();
    await cache.init();
  });

  test(
    'primitive writes preserve types and missing reads return null',
    () async {
      const values = {'bool': true, 'string': 'Huda', 'int': 5, 'double': 1.5};
      for (final entry in values.entries) {
        expect(
          await cache.saveData(key: entry.key, value: entry.value),
          isTrue,
        );
        expect(cache.getData(key: entry.key), entry.value);
      }
      expect(cache.getDataString(key: 'seed'), 'existing');
      expect(cache.getData(key: 'absent'), isNull);
      expect(cache.getDataString(key: 'absent'), isNull);
      expect(() => cache.getDataString(key: 'int'), throwsA(isA<TypeError>()));
    },
  );

  test(
    'integer lists are stored as strings and unsupported writes are rejected',
    () async {
      expect(await cache.saveData(key: 'list', value: <int>[1, -2]), isTrue);
      expect(cache.getData(key: 'list'), <String>['1', '-2']);
      expect(
        await cache.saveData(key: 'seed', value: {'unsupported': true}),
        isFalse,
      );
      expect(cache.getDataString(key: 'seed'), 'existing');
    },
  );

  test('put, contains, remove, and clear affect the same cache', () async {
    expect(await cache.put(key: 'enabled', value: true), isTrue);
    expect(await cache.put(key: 'count', value: 3), isTrue);
    expect(await cache.put(key: 'name', value: 'Huda'), isTrue);
    expect(cache.getData(key: 'enabled'), isTrue);
    expect(cache.getData(key: 'count'), 3);
    expect(cache.getDataString(key: 'name'), 'Huda');
    expect(await cache.containsKey(key: 'count'), isTrue);
    expect(await cache.removeData(key: 'count'), isTrue);
    expect(await cache.containsKey(key: 'count'), isFalse);
    expect(await cache.clearData(), isTrue);
    expect(await cache.containsKey(key: 'seed'), isFalse);
  });
}
