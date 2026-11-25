import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'atomic_file.dart';
import 'native_bridge.dart' show DesktopNativeCounts;
import 'pipeline_stats.dart';

/// `YYYY-MM-DD` in UTC.
String utcDay(DateTime time) {
  final utc = time.toUtc();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${utc.year.toString().padLeft(4, '0')}-${two(utc.month)}-${two(utc.day)}';
}

/// One (UTC day, build) row of counters (plan section 4.6).
class HealthRecord {
  HealthRecord({
    required this.day,
    required this.build,
    this.previousBuild,
    this.platform,
    this.channel,
    this.sessions = 0,
    this.foregroundSessions = 0,
    this.crashedSessions = 0,
    this.uiErrorSessions = 0,
    Map<String, int>? exitCounts,
    Map<String, Object?>? pipeline,
    this.rev = 1,
    this.sentRev = 0,
    this.sentAt,
    this.attempts = 0,
    this.nextTryAt,
    this.dead = false,
    List<String>? crashedIds,
  }) : crashedIds = crashedIds ?? <String>[],
       exitCounts = exitCounts ?? <String, int>{},
       pipeline = pipeline ?? <String, Object?>{};

  final String day;
  final int? build;
  int? previousBuild;
  String? platform;
  String? channel;
  int sessions;
  int foregroundSessions;
  int crashedSessions;
  int uiErrorSessions;
  final Map<String, int> exitCounts;

  /// Pipeline counters already carried by earlier acknowledged sends of this
  /// row; the next send adds what has accumulated since.
  final Map<String, Object?> pipeline;

  /// Bumped on every change; `sentRev` is the revision the server has.
  int rev;
  int sentRev;
  DateTime? sentAt;

  /// Sends that got no clear answer (retryable rejection, or a response
  /// without `health`). Capped, so a row can't be resent forever.
  int attempts;
  DateTime? nextTryAt;

  /// The server permanently refused this row (or answered with nothing
  /// usable [HealthStore.maxAttempts] times): never sent again.
  bool dead;

  /// Sessions already credited to `crashed_sessions` (bounded), so crediting
  /// the same session twice is a no-op.
  final List<String> crashedIds;

  String get key => keyFor(day, build);

  static String keyFor(String day, int? build) => '$day|${build ?? 'x'}';

  bool get dirty => rev > sentRev;

  Map<String, Object?> toJson() => <String, Object?>{
    'day': day,
    'build': build,
    'previous_build': previousBuild,
    'platform': platform,
    'channel': channel,
    'sessions': sessions,
    'foreground_sessions': foregroundSessions,
    'crashed_sessions': crashedSessions,
    'ui_error_sessions': uiErrorSessions,
    'exit_counts': exitCounts,
    'pipeline': pipeline,
    'rev': rev,
    'sent_rev': sentRev,
    'sent_at': sentAt?.toUtc().toIso8601String(),
    'attempts': attempts,
    'next_try_at': nextTryAt?.toUtc().toIso8601String(),
    'dead': dead,
    'crashed_ids': crashedIds,
  };

  static HealthRecord? tryParse(Object? json) {
    if (json is! Map) return null;
    final day = json['day'];
    if (day is! String || DateTime.tryParse(day) == null) return null;
    int number(Object? value) => value is int && value >= 0 ? value : 0;
    final exit = json['exit_counts'];
    final pipeline = json['pipeline'];
    return HealthRecord(
      day: day,
      build: json['build'] is int ? json['build'] as int : null,
      previousBuild: json['previous_build'] is int
          ? json['previous_build'] as int
          : null,
      platform: json['platform'] is String ? json['platform'] as String : null,
      channel: json['channel'] is String ? json['channel'] as String : null,
      sessions: number(json['sessions']),
      foregroundSessions: number(json['foreground_sessions']),
      crashedSessions: number(json['crashed_sessions']),
      uiErrorSessions: number(json['ui_error_sessions']),
      exitCounts: exit is Map
          ? {
              for (final entry in exit.entries)
                if (entry.key is String && entry.value is int)
                  entry.key as String: entry.value as int,
            }
          : null,
      pipeline: pipeline is Map ? Map<String, Object?>.from(pipeline) : null,
      rev: number(json['rev']) == 0 ? 1 : number(json['rev']),
      sentRev: number(json['sent_rev']),
      sentAt: DateTime.tryParse('${json['sent_at']}'),
      attempts: number(json['attempts']),
      nextTryAt: DateTime.tryParse('${json['next_try_at']}'),
      dead: json['dead'] == true,
      crashedIds: json['crashed_ids'] is List
          ? [
              for (final id in json['crashed_ids'] as List)
                if (id is String) id,
            ]
          : null,
    );
  }
}

/// The record a request carries, plus what is needed to settle it afterwards.
class Heartbeat {
  Heartbeat({
    required this.key,
    required this.rev,
    required this.payload,
    required this.pipelineTaken,
    this.rowPipeline = const {},
  });

  final String key;
  final int rev;

  /// The `health` object of the request body (plan section 4.6).
  final Map<String, Object?> payload;

  /// The pipeline counters (all of them, including those already folded into
  /// the row) that this heartbeat reports; on acknowledgement the part that
  /// came from the live counters is subtracted from them.
  final Map<String, Object?> pipelineTaken;
  final Map<String, Object?> rowPipeline;
}

enum HealthOutcome { accepted, permanent, retryable, unknown }

/// What the server said about the heartbeat.
class HealthAnswer {
  const HealthAnswer(this.outcome, {this.reason});

  final HealthOutcome outcome;
  final String? reason;

  /// Parses the response's `health` value. Anything that isn't a clear
  /// `accepted` or a `rejected` with `permanent` is [HealthOutcome.unknown] or
  /// retryable: the heartbeat is kept, with its attempts counted.
  /// `dropped` (the server decided not to store it) is final, like a
  /// permanent rejection.
  static HealthAnswer parse(Object? value) {
    if (value is! Map) return const HealthAnswer(HealthOutcome.unknown);
    final status = value['status'];
    final reason = value['reason'] is String ? value['reason'] as String : null;
    switch (status) {
      case 'accepted':
        return const HealthAnswer(HealthOutcome.accepted);
      case 'dropped':
        return HealthAnswer(
          HealthOutcome.permanent,
          reason: reason ?? 'dropped',
        );
      case 'rejected':
        return value['permanent'] == true
            ? HealthAnswer(HealthOutcome.permanent, reason: reason)
            : HealthAnswer(HealthOutcome.retryable, reason: reason);
      default:
        return const HealthAnswer(HealthOutcome.unknown);
    }
  }
}

/// Health counters (plan Phase 2 item 6): per (UTC day, build), persisted to
/// `<diagnostics>/health_counters.json`, flushed as one heartbeat per request.
///
/// Rules, in short:
/// * Only the main isolate's UI session counts. Headless background runs are
///   not sessions here (they would dilute crash-free sessions).
/// * The server **overwrites** a row per (install, day, build), so a row is
///   sent as running totals. Today's row is sent once (the first flush of the
///   day); a finished day is sent again if something changed since (a crash
///   credited at the next launch, a late session).
/// * A named retryable refusal (`paused`, `busy`, `install_cap`, ...) backs
///   off and is retried until the 14-day retention drops the row. At most
///   [maxAttempts] answers with no usable `health` per row; a permanent
///   refusal or `dropped` ends the row for good.
/// * Rows older than [retention] and beyond [maxRecords] are dropped (counted
///   as `health_dropped`), so a device that never reaches the server can't
///   grow the file.
///
/// Consent: the caller only uses this after consent; `clearPending` wipes the
/// file with the rest of `diagnostics/`.
class HealthStore {
  HealthStore(
    this.directory, {
    DateTime Function()? now,
    this.stats,
    this.allowed,
    this.mutation,
  }) : _now = now ?? DateTime.now;

  final Directory directory;
  final PipelineStats? stats;
  final DateTime Function() _now;

  /// Consulted before every write (and again just before the file is
  /// replaced): a withdrawn consent must never get a counters file back.
  final bool Function()? allowed;
  final StorageMutation? mutation;

  bool get _allowed => allowed?.call() ?? true;

  static const String fileName = 'health_counters.json';
  static const Duration retention = Duration(days: 14);
  static const int maxRecords = 30;
  static const int maxAttempts = 6;
  static const Duration retryGap = Duration(hours: 6);

  Future<void> _chain = Future<void>.value();

  File get _file => File(p.join(directory.path, fileName));

  // ---- counting ------------------------------------------------------------

  Future<void> sessionStarted({
    DateTime? at,
    required int? build,
    int? previousBuild,
    String? platform,
    String? channel,
  }) => _change(at ?? _now(), build, (record) {
    record.sessions += 1;
    record.previousBuild = previousBuild ?? record.previousBuild;
    record.platform = platform ?? record.platform;
    record.channel = channel ?? record.channel;
    return true;
  });

  Future<void> foregroundReached({DateTime? at, required int? build}) =>
      _change(at ?? _now(), build, (record) {
        record.foregroundSessions += 1;
        return true;
      });

  Future<void> uiErrorSession({DateTime? at, required int? build}) =>
      _change(at ?? _now(), build, (record) {
        record.uiErrorSessions += 1;
        return true;
      });

  /// Credits a crashed session to the day and build it **ran** in (principle
  /// 7), whenever it is found (the next launch).
  ///
  /// Idempotent per [sessionId]: crediting the same session again changes
  /// nothing.
  Future<void> crashedSession({
    required String sessionId,
    required DateTime sessionStart,
    required int? build,
    String? platform,
    String? channel,
  }) => _change(sessionStart, build, (record) {
    if (record.crashedIds.contains(sessionId)) return false;
    record.crashedIds.add(sessionId);
    if (record.crashedIds.length > 50) record.crashedIds.removeAt(0);
    record.crashedSessions += 1;
    record.platform = platform ?? record.platform;
    record.channel = channel ?? record.channel;
    return true;
  });

  Future<void> addExit(
    String name, {
    DateTime? at,
    required int? build,
    int by = 1,
  }) => _change(at ?? _now(), build, (record) {
    if (by <= 0) return false;
    record.exitCounts[name] = (record.exitCounts[name] ?? 0) + by;
    return true;
  });

  /// Sets an `exit_counts` entry that is a flag, not a count (for example
  /// `lmk_report_supported`: whether the OS can report low-memory kills).
  Future<void> setExitValue(
    String name,
    int value, {
    DateTime? at,
    required int? build,
  }) => _change(at ?? _now(), build, (record) {
    if (record.exitCounts[name] == value) return false;
    record.exitCounts[name] = value;
    return true;
  });

  /// A fatal native crash in a visible activity that no session explains
  /// (the process died before Dart wrote one): one session, one foreground
  /// session and one crashed session of its build and day. Idempotent per
  /// [id] (the event id), like [crashedSession].
  Future<void> unmatchedCrashSession({
    required String id,
    required DateTime at,
    required int build,
    String? platform,
    String? channel,
  }) => _change(at, build, (record) {
    if (record.crashedIds.contains(id)) return false;
    record.crashedIds.add(id);
    if (record.crashedIds.length > 50) record.crashedIds.removeAt(0);
    record.sessions += 1;
    record.foregroundSessions += 1;
    record.crashedSessions += 1;
    record.platform = platform ?? record.platform;
    record.channel = channel ?? record.channel;
    return true;
  });

  /// Applies one native batch (plan section 4.6): `exit_counts` into the
  /// rows, and returns the part of the native pipeline [stats] not applied
  /// yet (the caller adds it to `PipelineStats`).
  ///
  /// Count keys are `<name>` or `<name>@<build>`. Idempotent across a lost
  /// acknowledgement: what was applied for a batch is remembered in this
  /// file, and a repeat of the same batch adds only what grew. Any other
  /// batch id, lower included (the native state was reset), starts from
  /// nothing. A count with a build goes to that build's newest row that has
  /// sessions (the server only takes rows with sessions); without one, or
  /// without such a row, to today's row of [currentBuild].
  Future<Map<String, int>> applyNativeBatch({
    required int batch,
    required Map<String, int> counts,
    Map<String, int> stats = const {},
    required int? currentBuild,
    String? platform,
    String? channel,
  }) async {
    final statsDelta = <String, int>{};
    final written = await _update((records) {
      final same = _nativeBatch == batch;
      final appliedStats = same ? _nativeAppliedStats : const <String, int>{};
      statsDelta.clear();
      for (final entry in stats.entries) {
        final delta = entry.value - (appliedStats[entry.key] ?? 0);
        if (delta > 0) statsDelta[entry.key] = delta;
      }
      _applyNativeCounts(
        records,
        same,
        counts,
        currentBuild,
        platform,
        channel,
      );
      _nativeBatch = batch;
      _nativeApplied = Map<String, int>.of(counts);
      _nativeAppliedStats = Map<String, int>.of(stats);
    });
    // Not saved (no consent, or the write failed): nothing was applied.
    return written ? statsDelta : const <String, int>{};
  }

  Future<Set<String>> desktopReceipts() async {
    await _chain;
    await _read();
    return _desktopApplied.keys.toSet();
  }

  /// Desktop file receipts and their counters are committed in one write.
  /// A partial or lost native ack can therefore retry without counting twice.
  Future<bool> applyDesktopBatch({
    required int? batch,
    required Map<String, int> stats,
    required Map<String, DesktopNativeCounts> files,
    required Map<String, int> nativeExitCounts,
    required int? currentBuild,
    required String platform,
    String? channel,
  }) => _update((records) {
    final now = _now();
    final today = utcDay(now);
    final currentKey = HealthRecord.keyFor(today, currentBuild);
    HealthRecord current() => records.putIfAbsent(
      currentKey,
      () => HealthRecord(
        day: today,
        build: currentBuild,
        platform: platform,
        channel: channel,
        rev: 0,
      ),
    );
    void addStats(Map<String, int> increments) {
      if (increments.isEmpty) return;
      final record = current();
      for (final entry in increments.entries) {
        final previous = record.pipeline[entry.key];
        record.pipeline[entry.key] =
            (previous is int ? previous : 0) + entry.value;
      }
      record.rev += 1;
    }

    final sameBatch = batch != null && _nativeBatch == batch;
    _applyNativeCounts(
      records,
      sameBatch,
      nativeExitCounts,
      currentBuild,
      platform,
      channel,
    );
    final previous = sameBatch ? _nativeAppliedStats : const <String, int>{};
    final acknowledgedStats = Map<String, int>.of(previous);
    final delta = <String, int>{};
    for (final entry in stats.entries) {
      final change = entry.value - (previous[entry.key] ?? 0);
      if (change <= 0) continue;
      delta[entry.key] = change;
      acknowledgedStats[entry.key] = entry.value;
    }
    addStats(delta);
    if (batch != null) {
      _nativeBatch = batch;
      _nativeApplied = {
        if (sameBatch) ..._nativeApplied,
        for (final entry in nativeExitCounts.entries)
          if (!sameBatch || entry.value > (_nativeApplied[entry.key] ?? 0))
            entry.key: entry.value,
      };
      _nativeAppliedStats = acknowledgedStats;
    }

    final cutoff = now.subtract(retention).millisecondsSinceEpoch;
    _desktopApplied.removeWhere((_, at) => at < cutoff);
    for (final entry in files.entries) {
      final value = entry.value;
      final receipt = value.receiptKey ?? entry.key;
      if (_desktopApplied.containsKey(receipt)) continue;
      _desktopApplied[receipt] = now.millisecondsSinceEpoch;
      addStats(value.stats);
      final exit = value.exit;
      if (exit != null) {
        final at = value.at;
        final matching = at == null || value.build == null
            ? null
            : records[HealthRecord.keyFor(utcDay(at), value.build)];
        final record = matching != null && matching.sessions > 0
            ? matching
            : current();
        record.exitCounts[exit] = (record.exitCounts[exit] ?? 0) + 1;
        record.rev += 1;
      }
    }
    while (_desktopApplied.length > 2048) {
      _desktopApplied.remove(_desktopApplied.keys.first);
    }
  });

  void _applyNativeCounts(
    Map<String, HealthRecord> records,
    bool sameBatch,
    Map<String, int> counts,
    int? currentBuild,
    String? platform,
    String? channel,
  ) {
    final applied = sameBatch ? _nativeApplied : const <String, int>{};
    final today = utcDay(_now());
    for (final entry in counts.entries) {
      final delta = entry.value - (applied[entry.key] ?? 0);
      if (delta <= 0) continue;
      final at = entry.key.lastIndexOf('@');
      final name = at < 0 ? entry.key : entry.key.substring(0, at);
      final build = at < 0 ? null : int.tryParse(entry.key.substring(at + 1));
      HealthRecord? target;
      if (build != null && build != currentBuild) {
        for (final record in records.values) {
          if (record.build != build || record.sessions <= 0) continue;
          if (target == null || record.day.compareTo(target.day) > 0) {
            target = record;
          }
        }
      }
      target ??= records.putIfAbsent(
        HealthRecord.keyFor(today, currentBuild),
        () => HealthRecord(day: today, build: currentBuild, rev: 0),
      );
      target.exitCounts[name] = (target.exitCounts[name] ?? 0) + delta;
      target.platform ??= platform;
      target.channel ??= channel;
      target.rev += 1;
    }
  }

  // The native batch already applied (persisted with the rows).
  int? _nativeBatch;
  Map<String, int> _nativeApplied = const <String, int>{};
  Map<String, int> _nativeAppliedStats = const <String, int>{};
  Map<String, int> _desktopApplied = <String, int>{};

  Future<void> _change(
    DateTime at,
    int? build,
    bool Function(HealthRecord record) change,
  ) => _update((records) {
    final day = utcDay(at);
    final key = HealthRecord.keyFor(day, build);
    final record = records.putIfAbsent(
      key,
      () => HealthRecord(day: day, build: build, rev: 0),
    );
    if (change(record)) record.rev += 1;
  });

  // ---- heartbeat -----------------------------------------------------------

  /// The next row to send (oldest day first), or `null`. [pipeline] is the
  /// live counter snapshot to add to the row's folded totals.
  Future<Heartbeat?> nextDue({
    String? installId,
    Map<String, Object?> pipeline = const {},
  }) async {
    await _chain;
    final records = await _read();
    final now = _now();
    final today = utcDay(now);
    final due =
        [
          for (final record in records.values)
            if (_sendable(record, today, now)) record,
        ]..sort((a, b) {
          final byDay = a.day.compareTo(b.day);
          return byDay != 0 ? byDay : (a.build ?? -1).compareTo(b.build ?? -1);
        });
    if (due.isEmpty) return null;
    final record = due.first;

    final merged = <String, Object?>{...record.pipeline};
    pipeline.forEach((name, value) {
      if (value is int) {
        final base = merged[name];
        merged[name] = (base is int ? base : 0) + value;
      } else if (name == PipelineStats.lastSuccessAt && value is String) {
        merged[name] = value;
      }
    });
    final payload = <String, Object?>{
      'day': record.day,
      'install_id': installId,
      'platform': record.platform ?? 'android',
      'channel': record.channel ?? 'unknown',
      'build': record.build,
      'previous_build': record.previousBuild,
      'sessions': record.sessions,
      'foreground_sessions': record.foregroundSessions,
      'crashed_sessions': record.crashedSessions,
      'ui_error_sessions': record.uiErrorSessions,
      'exit_counts': record.exitCounts,
      'pipeline': merged,
    };
    return Heartbeat(
      key: record.key,
      rev: record.rev,
      payload: payload,
      pipelineTaken: pipeline,
      rowPipeline: Map.of(record.pipeline),
    );
  }

  bool _sendable(HealthRecord record, String today, DateTime now) {
    if (record.dead || record.sessions <= 0) return false;
    if (!record.dirty || record.attempts >= maxAttempts) return false;
    final next = record.nextTryAt;
    if (next != null && now.isBefore(next)) return false;
    // Today's row is still growing: send it once, then wait for the day to
    // end before sending the final totals.
    if (record.day == today && record.sentRev > 0) return false;
    return true;
  }

  /// Records what the server said about [heartbeat].
  Future<void> resolve(Heartbeat heartbeat, HealthAnswer answer) async {
    var acknowledged = false;
    await _update((records) {
      final record = records[heartbeat.key];
      if (record == null) return;
      final now = _now();
      switch (answer.outcome) {
        case HealthOutcome.accepted:
          record
            ..sentRev = heartbeat.rev
            ..sentAt = now
            ..attempts = 0
            ..nextTryAt = null;
          final carried = _carry(heartbeat);
          for (final entry in record.pipeline.entries) {
            final value = entry.value;
            if (value is! int) continue;
            final then = heartbeat.rowPipeline[entry.key];
            final delta = value - (then is int ? then : 0);
            if (delta <= 0) continue;
            final sent = carried[entry.key];
            carried[entry.key] = (sent is int ? sent : 0) + delta;
          }
          record.pipeline
            ..clear()
            ..addAll(carried);
          acknowledged = true;
        case HealthOutcome.permanent:
          record.dead = true;
        case HealthOutcome.retryable:
          // A named, non-permanent refusal (`paused`, `busy`, `ip_cap`, ...)
          // says "later": back off and keep the row until the retention
          // window drops it. It never counts toward `dead`.
          final reason = answer.reason;
          record.nextTryAt = reason == 'install_cap' || reason == 'global_cap'
              ? _nextUtcMidnight(now).add(const Duration(minutes: 5))
              : now.add(retryGap);
        case HealthOutcome.unknown:
          // No usable `health` in a 2xx: only this case is capped.
          record.attempts += 1;
          record.nextTryAt = now.add(retryGap);
          if (record.attempts >= maxAttempts) record.dead = true;
      }
    });
    if (acknowledged) {
      // The live counters now live in the row (and on the server): take them
      // out, keeping anything counted since the snapshot.
      await stats?.subtract(heartbeat.pipelineTaken);
    }
  }

  /// The row's folded pipeline totals after an acknowledged send: what the
  /// payload carried.
  static Map<String, Object?> _carry(Heartbeat heartbeat) {
    final pipeline = heartbeat.payload['pipeline'];
    return pipeline is Map
        ? Map<String, Object?>.from(pipeline)
        : <String, Object?>{};
  }

  static DateTime _nextUtcMidnight(DateTime now) {
    final utc = now.toUtc();
    return DateTime.utc(utc.year, utc.month, utc.day + 1);
  }

  /// Whether anything is waiting to be sent (cheap: one small file).
  Future<bool> hasDue() async {
    try {
      await _chain;
      final records = await _read();
      final now = _now();
      final today = utcDay(now);
      return records.values.any((r) => _sendable(r, today, now));
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, HealthRecord>> snapshot() async {
    await _chain;
    return _read();
  }

  // ---- storage -------------------------------------------------------------

  Future<Map<String, HealthRecord>> _read() async {
    final json = await readJsonObject(_file);
    final out = <String, HealthRecord>{};
    final native = json?['native_counts'];
    Map<String, int> ints(Object? value) => <String, int>{
      if (value is Map)
        for (final entry in value.entries)
          if (entry.key is String && entry.value is int)
            entry.key as String: entry.value as int,
    };
    if (native is Map && native['batch'] is int) {
      _nativeBatch = native['batch'] as int;
      _nativeApplied = ints(native['applied']);
      _nativeAppliedStats = ints(native['applied_stats']);
    } else {
      _nativeBatch = null;
      _nativeApplied = const <String, int>{};
      _nativeAppliedStats = const <String, int>{};
    }
    _desktopApplied = ints(json?['desktop_applied']);
    final records = json?['records'];
    if (records is List) {
      for (final entry in records) {
        final record = HealthRecord.tryParse(entry);
        if (record != null) out[record.key] = record;
      }
    }
    return out;
  }

  /// Completes with whether the file was written.
  Future<bool> _update(
    void Function(Map<String, HealthRecord> records) change,
  ) {
    final next = _chain.then((_) async {
      try {
        return await mutateStorage(mutation, () async {
              if (!_allowed) return false;
              await directory.create(recursive: true);
              final records = await _read();
              if (!_allowed) return false;
              change(records);
              final dropped = _prune(records);
              if (!_allowed) return false;
              await writeJsonAtomic(_file, <String, Object?>{
                'schema': 1,
                'records': [for (final r in records.values) r.toJson()],
                if (_nativeBatch != null)
                  'native_counts': <String, Object?>{
                    'batch': _nativeBatch,
                    'applied': _nativeApplied,
                    'applied_stats': _nativeAppliedStats,
                  },
                if (_desktopApplied.isNotEmpty)
                  'desktop_applied': _desktopApplied,
              });
              if (dropped > 0) {
                unawaited(
                  stats?.increment(PipelineStats.healthDropped, dropped),
                );
              }
              return true;
            }) ??
            false;
      } catch (_) {
        // Counters must never break the app.
        return false;
      }
    });
    _chain = next;
    return next;
  }

  /// Age and count limits. Returns how many rows that still had unsent
  /// changes were dropped.
  int _prune(Map<String, HealthRecord> records) {
    var lostUnsent = 0;
    final cutoff = utcDay(_now().subtract(retention));
    records.removeWhere((_, record) {
      final old = record.day.compareTo(cutoff) < 0;
      if (old && record.dirty && !record.dead) lostUnsent += 1;
      return old;
    });
    if (records.length > maxRecords) {
      final oldest = records.values.toList()
        ..sort((a, b) => a.day.compareTo(b.day));
      for (final record in oldest.take(records.length - maxRecords)) {
        if (record.dirty && !record.dead) lostUnsent += 1;
        records.remove(record.key);
      }
    }
    return lostUnsent;
  }
}
