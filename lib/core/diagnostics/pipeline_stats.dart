import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'atomic_file.dart';

class PipelineStats {
  PipelineStats(this.directory, {DateTime Function()? now, this.mutation})
    : _now = now ?? DateTime.now;

  final Directory directory;
  final StorageMutation? mutation;
  final DateTime Function() _now;

  static const String fileName = 'pipeline_stats.json';

  static const String queued = 'queued';
  static const String sent = 'sent';
  static const String droppedCap = 'dropped_cap';
  static const String droppedOversize = 'dropped_oversize';
  static const String droppedPermanent = 'dropped_permanent';
  static const String droppedConfig = 'dropped_config';
  static const String evicted = 'evicted';
  static const String ttlExpired = 'ttl_expired';
  static const String sendFailures = 'send_failures';
  static const String rejectedRetryable = 'rejected_retryable';
  static const String corruptFiles = 'corrupt_files';
  static const String reporterErrors = 'reporter_errors';
  static const String shadowFailed = 'shadow_failed';
  static const String nativeParseFailures = 'native_parse_failures';

  static const String nativeHandledLocked = 'native_handled_locked';

  static const String mxUnrecognized = 'mx_unrecognized';
  static const String lastSuccessAt = 'last_success_at';
  static const String sessionsEvicted = 'sessions_evicted';
  static const String healthDropped = 'health_dropped';
  static const String directoryMigrated = 'diagnostics_dir_migrated';
  static const String _migrationRecorded = '_diagnostics_dir_migrated';

  Future<bool> recordDirectoryMigration() => _update((values) {
    if (values[_migrationRecorded] == true) return;
    values[_migrationRecorded] = true;
    values[directoryMigrated] = 1;
  });

  Future<void> _chain = Future<void>.value();

  File get _file => File(p.join(directory.path, fileName));

  Future<void> increment(String name, [int by = 1]) {
    if (by == 0) return Future<void>.value();
    return _update((values) {
      final current = values[name];
      values[name] = (current is int ? current : 0) + by;
    });
  }

  Future<void> markSuccess() => _update(
    (values) => values[lastSuccessAt] = _now().toUtc().toIso8601String(),
  );

  Future<void> subtract(Map<String, Object?> taken) => _update((values) {
    taken.forEach((name, amount) {
      if (name == lastSuccessAt || amount is! int) return;
      final current = values[name];
      if (current is! int) return;
      final left = current - amount;
      if (left > 0) {
        values[name] = left;
      } else {
        values.remove(name);
      }
    });
  });

  Future<Map<String, Object?>> snapshot() async {
    await _chain;
    return (await readJsonObject(_file) ?? <String, Object?>{})
      ..remove(_migrationRecorded);
  }

  Future<void> reset() => _update((values) {
    final last = values[lastSuccessAt];
    final migrationRecorded = values[_migrationRecorded];
    values.clear();
    if (migrationRecorded != null) {
      values[_migrationRecorded] = migrationRecorded;
    }
    if (last != null) values[lastSuccessAt] = last;
  });

  Future<bool> _update(void Function(Map<String, Object?> values) change) {
    final next = _chain.then((_) async {
      try {
        return await mutateStorage(mutation, () async {
              await directory.create(recursive: true);
              final values = await readJsonObject(_file) ?? <String, Object?>{};
              change(values);
              await writeJsonAtomic(_file, values);
              return true;
            }) ??
            false;
      } catch (_) {
        return false;
      }
    });
    _chain = next;
    return next;
  }
}
