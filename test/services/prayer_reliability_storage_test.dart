import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/services/prayer_reconciliation_state.dart';
import 'package:huda/core/services/prayer_reliability_storage.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:path/path.dart' as p;

import 'prayer_fixtures.dart';

const _lockTimeout = Duration(milliseconds: 75);
const _staleLockAge = Duration(milliseconds: 100);
const _timeoutMessage = 'Timed out waiting for prayer scheduling ownership';

Future<AtomicPrayerReliabilityStorage> _openStorage(Directory directory) =>
    AtomicPrayerReliabilityStorage.create(
      directory: directory,
      lockTimeout: _lockTimeout,
      staleLockAge: _staleLockAge,
    );

void main() {
  setUpAll(PrayerTimeZoneService.initializeDatabase);

  group('schedule ownership', () {
    late Directory directory;
    late AtomicPrayerReliabilityStorage storage;
    late File lock;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('huda-ownership-test-');
      addTearDown(() => directory.delete(recursive: true));
      storage = await _openStorage(directory);
      lock = File(
        p.join(
          directory.path,
          '${AtomicPrayerReliabilityStorage.fileName}.lock',
        ),
      );
    });

    test('two instances serialize callers for the same directory', () async {
      final other = await _openStorage(directory);
      final entered = Completer<void>();
      final release = Completer<void>();
      final events = <String>[];
      final first = storage.runExclusive(() async {
        events.add('first entered');
        entered.complete();
        await release.future;
        events.add('first exited');
      });

      await entered.future;
      final second = other.runExclusive(() async {
        events.add('second entered');
        return 42;
      });
      try {
        expect(events, ['first entered']);
      } finally {
        release.complete();
        await first;
        expect(await second, 42);
      }
      expect(events, ['first entered', 'first exited', 'second entered']);
    });

    test('a path left without an owner can be claimed', () async {
      await lock.writeAsString('');
      await lock.setLastModified(DateTime.utc(2000));

      await expectLater(
        storage.runExclusive(() async {
          // Linux locks the existing inode and keeps the file after release.
          if (!Platform.isLinux) {
            final owner = jsonDecode(await lock.readAsString()) as Map;
            expect(owner['pid'], pid);
            expect(owner['ownerToken'], isNotEmpty);
          }
          return 'acquired';
        }),
        completion('acquired'),
      );
      expect(await lock.exists(), Platform.isLinux);
    });

    test(
      'a live owner blocks another isolate until ownership times out',
      () async {
        final path = directory.path;
        await storage.runExclusive(() async {
          final before = await lock.readAsString();
          await expectLater(
            Isolate.run(() async {
              final other = await _openStorage(Directory(path));
              return other.runExclusive(() async => 'acquired prematurely');
            }),
            throwsA(
              isA<TimeoutException>()
                  .having((error) => error.message, 'message', _timeoutMessage)
                  .having((error) => error.duration, 'duration', _lockTimeout),
            ),
          );
          expect(await lock.readAsString(), before);
        });

        expect(await storage.runExclusive(() async => 'released'), 'released');
      },
    );
  });

  group('state file', () {
    late Directory directory;
    late AtomicPrayerReliabilityStorage storage;
    late File primary;
    late File backup;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('huda-state-test-');
      addTearDown(() => directory.delete(recursive: true));
      storage = await _openStorage(directory);
      primary = File(
        p.join(directory.path, AtomicPrayerReliabilityStorage.fileName),
      );
      backup = File('${primary.path}.backup');
    });

    test('atomic writes round-trip and rotate the backup', () async {
      expect((await storage.read()).status, PrayerStorageReadStatus.absent);
      final first = prayerState();
      final second = prayerState(revision: 2);
      await storage.runExclusive(() => storage.write(first));
      final savedFirst = await primary.readAsString();
      await storage.runExclusive(() => storage.write(second));

      final reopened = await _openStorage(directory);
      final read = await reopened.read();
      expect(read.status, PrayerStorageReadStatus.valid);
      expect(read.state?.toJson(), second.toJson());
      expect(await backup.readAsString(), savedFirst);
      expect(
        await directory
            .list()
            .map((file) => file.path)
            .any((path) => path.contains('.tmp.')),
        isFalse,
      );
    });

    test(
      'a corrupt primary falls back to backup, then reports corrupt',
      () async {
        final first = prayerState();
        await storage.write(first);
        await storage.write(prayerState(revision: 2));
        await primary.writeAsString('{corrupt');

        final recovered = await storage.read();
        expect(recovered.status, PrayerStorageReadStatus.recoveredBackup);
        expect(recovered.state?.toJson(), first.toJson());

        await backup.writeAsString('{corrupt');
        final corrupt = await storage.read();
        expect(corrupt.status, PrayerStorageReadStatus.corrupt);
        expect(corrupt.state, isNull);
      },
    );

    test('reads legacy unwrapped state, including schema 1', () async {
      final state = prayerState();
      await primary.writeAsString(
        jsonEncode({...state.toJson(), 'schemaVersion': 1}),
      );
      final read = await storage.read();
      expect(read.status, PrayerStorageReadStatus.valid);
      expect(read.state?.toJson(), state.toJson());
    });

    test(
      'rejects an envelope with a checksum that no longer matches',
      () async {
        await storage.write(prayerState());
        final envelope = jsonDecode(await primary.readAsString()) as Map;
        (envelope['state'] as Map)['scheduleRevision'] = 2;
        await primary.writeAsString(jsonEncode(envelope));

        final read = await storage.read();
        expect(read.status, PrayerStorageReadStatus.corrupt);
        expect(read.state, isNull);
      },
    );

    test(
      'rejects unsupported envelope and state schemas independently',
      () async {
        final state = prayerState().toJson();
        Future<PrayerStorageReadStatus> writeAndRead(int version) async {
          await primary.writeAsString(
            jsonEncode({
              'storageSchemaVersion': version,
              'state': state,
              'sha256': sha256
                  .convert(utf8.encode(jsonEncode(state)))
                  .toString(),
            }),
          );
          return (await storage.read()).status;
        }

        const version = AtomicPrayerReliabilityStorage.storageSchemaVersion;
        expect(await writeAndRead(version), PrayerStorageReadStatus.valid);
        expect(
          await writeAndRead(version + 1),
          PrayerStorageReadStatus.corrupt,
        );
        state['schemaVersion'] = PrayerReliabilityState.schemaVersion + 1;
        expect(await writeAndRead(version), PrayerStorageReadStatus.corrupt);
      },
    );

    test(
      'the validation worker initializes its own IANA timezone database',
      () async {
        final state = prayerState();
        final stateJson = state.toJson();
        expect(
          await Isolate.run(() => PrayerReliabilityState.tryParse(stateJson)),
          isNull,
        );

        // Write with the normal configuration to exercise the worker read even
        // if worker serialization also develops a timezone regression.
        await storage.write(state);
        final worker = await AtomicPrayerReliabilityStorage.create(
          directory: directory,
          useValidationWorker: true,
        );
        final read = await worker.read();
        expect(read.status, PrayerStorageReadStatus.valid);
        expect(read.state?.activeLocation?.timeZoneId, prayerFixtureZone);

        final next = prayerState(revision: 2);
        await worker.write(next);
        expect((await worker.read()).state?.toJson(), next.toJson());
      },
    );
  });

  group('typed state parser', () {
    test('round-trips current state with a location and display snapshot', () {
      final json = prayerState().toJson();
      expect(PrayerReliabilityState.tryParse(json)?.toJson(), json);
    });

    test('rejects a revision counter behind its location', () {
      final json = prayerState().toJson()..['revisionCounter'] = 0;
      expect(PrayerReliabilityState.tryParse(json), isNull);
    });

    test('rejects a location with an invalid IANA timezone', () {
      final json = prayerState().toJson();
      (json['activeLocation'] as Map)['timeZoneId'] = 'Mars/Olympus';
      expect(PrayerReliabilityState.tryParse(json), isNull);
    });
  });
}
