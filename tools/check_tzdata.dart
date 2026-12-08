// Outputs the offsets from the same embedded "all" database used by Huda.
// The independent IANA comparison runs in .github/scripts/check-tzdata.py.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;
// Huda already uses this index from its pinned timezone_finder dependency.
// ignore: implementation_imports
import 'package:timezone_finder/src/index/boundary_store.dart' show sharedIndex;

import 'package:huda/core/services/prayer_zone_countries.dart';

typedef _Json = Map<String, dynamic>;

Future<void> main(List<String> args) async {
  final start = DateTime.parse('${args.single}T00:00:00Z');
  final targetMonth = DateTime.utc(start.year, start.month + 18);
  final lastDay = DateTime.utc(targetMonth.year, targetMonth.month + 1, 0).day;
  final end = DateTime.utc(
    targetMonth.year,
    targetMonth.month,
    start.day.clamp(1, lastDay),
  );
  initializeTimeZones();
  final fixtureInstants = _fixtureInstants();
  final zones = {
    ...tz
        .timeZoneDatabase
        .locations
        .keys, // Location selection accepts any bundled ID.
    ...sharedIndex.zoneNames,
    ...PrayerZoneCountries.country.keys,
    ...PrayerZoneCountries.sharedWith.keys,
    ...fixtureInstants.keys,
  }.toList()..sort();
  final startMillis = start.millisecondsSinceEpoch;
  final endMillis = end.millisecondsSinceEpoch;
  final source = await Isolate.resolvePackageUri(
    Uri.parse('package:timezone/data/latest_all.dart'),
  );
  final header = await File.fromUri(
    source!,
  ).openRead(0, 300).transform(utf8.decoder).join();
  final version = RegExp(
    r'Timezone data version: (\S+)',
  ).firstMatch(header)?.group(1);

  stdout.writeln(
    jsonEncode({
      'start': startMillis ~/ 1000,
      'end': endMillis ~/ 1000,
      'version': version ?? 'unknown',
    }),
  );
  for (final name in zones) {
    final location = tz.timeZoneDatabase.locations[name];
    if (location == null) {
      stdout.writeln(
        jsonEncode({'name': name, 'missing': true, 'fixtures': []}),
      );
      continue;
    }
    int offset(int instant) => location.timeZone(instant).offset.inSeconds;
    final transitions = [
      for (final instant in location.transitionAt)
        if (instant > startMillis &&
            instant < endMillis &&
            offset(instant - 1) != offset(instant))
          [instant ~/ 1000, offset(instant)],
    ];
    stdout.writeln(
      jsonEncode({
        'name': name,
        'initialOffset': offset(startMillis),
        'transitions': transitions,
        'fixtures': [
          for (final instant in fixtureInstants[name] ?? const <int>{})
            [instant ~/ 1000, offset(instant)],
        ],
      }),
    );
  }
}

Map<String, Set<int>> _fixtureInstants() {
  _Json read(String path) => jsonDecode(File(path).readAsStringSync()) as _Json;
  final instants = <String, Set<int>>{};
  void add(String zone, Object? actual) {
    if (actual is int) (instants[zone] ??= {}).add(actual);
  }

  final kotlin = read(
    'android/prayer_core/src/test/resources/dart_prayer_fixtures_v1.json',
  );
  for (final row in (kotlin['cases'] as List).cast<_Json>()) {
    final zone = (row['input'] as _Json)['timeZoneId'] as String;
    for (final event in (row['expected'] as _Json).values.whereType<_Json>()) {
      add(zone, event['utcMillis']);
    }
  }
  final dotnet = read(
    'windows/prayer_taskbar/Huda.PrayerTaskbar.Tests/Fixtures/huda-parity.json',
  );
  for (final row in (dotnet['fixtures'] as List).cast<_Json>()) {
    final config = row['configuration'] as _Json;
    final zone = (config['location'] as _Json)['timeZoneId'] as String;
    for (final value in (row['expectedUtc'] as _Json).values) {
      add(zone, value);
    }
  }
  for (final row in (dotnet['wallTimeCases'] as List).cast<_Json>()) {
    add(row['zone'] as String, row['expectedUtc']);
  }
  return instants;
}
