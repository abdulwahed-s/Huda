import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'atomic_file.dart';
import 'breadcrumbs.dart';
import 'classify.dart';
import 'diagnostic_event.dart';
import 'native/dotnet_records.dart';
import 'native/linux_records.dart';
import 'native/windows_records.dart';
import 'outbox.dart';
import 'pipeline_stats.dart';
import 'session_store.dart';

part 'native/desktop_bridge.dart';

// ---------------------------------------------------------------------------
// Channel client (plan Phase 4 item 7). Native captures, persists and hands
// over; everything below the channel (matching, attribution, scrubbing,
// fingerprints) happens here, in Dart, where it is tested.
// ---------------------------------------------------------------------------

/// One native inbox file: its name (the acknowledgement id) and its JSON
/// (`null` when it couldn't be read or parsed).
class NativeRecord {
  const NativeRecord(this.file, this.json, {this.unreadException});
  final String file;
  final Map<String, Object?>? json;
  final ({int pid, int at})? unreadException;
}

/// What `collectPending` returned.
class NativePending {
  const NativePending({
    this.records = const [],
    this.exitCounts = const {},
    this.countBatch,
    this.stats = const {},
    this.lowMemoryKillReportSupported,
    this.processStates = const [],
    this.incompleteDiagnosticsSinceMs,
  });

  final List<NativeRecord> records;

  /// iOS/macOS: the last process states of earlier runs (`process_state`,
  /// kept natively at launch). They name a run's session and build for a
  /// MetricKit record that carries a pid, and say whether it quit cleanly.
  final List<NativeProcessState> processStates;

  /// First observed I/O error in the current run of incomplete MetricKit reads.
  final int? incompleteDiagnosticsSinceMs;

  /// Background `LOW_MEMORY`/`SIGNALED`/... counts for the heartbeat, keyed
  /// `<name>` or `<name>@<build>`.
  final Map<String, int> exitCounts;

  /// Names [exitCounts] (see `HealthStore.applyNativeExitCounts`).
  final int? countBatch;

  /// Native pipeline counters (`native_evicted`, `native_parse_failures`,
  /// `native_write_failures`, `handler_replaced`).
  final Map<String, int> stats;
  final bool? lowMemoryKillReportSupported;
}

/// What Dart has safely written and may now be forgotten natively.
class NativeAck {
  const NativeAck({
    this.files = const [],
    this.exitCounts = const {},
    this.countBatch,
    this.stats = const {},
  });

  final List<String> files;
  final Map<String, int> exitCounts;
  final int? countBatch;
  final Map<String, int> stats;
}

/// A fatal record in the inbox, from its file name only (cheap, at launch).
class NativeFatalHint {
  const NativeFatalHint({
    required this.file,
    required this.type,
    required this.pid,
    required this.timestamp,
    this.reason,
    this.importance,
    this.uptimeMs,
  });

  final String file;
  final String type;
  final int pid;
  final int timestamp;
  final int? reason;
  final int? importance;
  final int? uptimeMs;
}

/// One earlier run's `process_state` (iOS/macOS): what `setProcessState`
/// last wrote, and `clean_exit` once `applicationWillTerminate` ran.
class NativeProcessState {
  const NativeProcessState({
    required this.pid,
    this.sessionId,
    this.build,
    this.version,
    this.foreground,
    this.route,
    this.startedAt,
    this.startTicks,
    this.updatedAt,
    this.cleanExit = false,
  });

  final int pid;
  final String? sessionId;
  final int? build;
  final String? version;
  final bool? foreground;
  final String? route;
  final DateTime? startedAt;
  final String? startTicks;
  final DateTime? updatedAt;
  final bool cleanExit;

  /// The process-state summary shape the mapping reads (`session_id`,
  /// `foreground`, `route`, `build`).
  Map<String, Object?> get summary => <String, Object?>{
    if (sessionId != null) 'session_id': sessionId,
    if (foreground != null) 'foreground': foreground,
    if (route != null) 'route': route,
    if (build != null) 'build': build,
  };

  static NativeProcessState? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final pid = raw['pid'];
    if (pid is! int) return null;
    DateTime? at(Object? value) =>
        value is int && value >= -8640000000000000 && value <= 8640000000000000
        ? DateTime.fromMillisecondsSinceEpoch(value, isUtc: true)
        : null;
    final session = raw['session_id'];
    final build = raw['build'];
    final version = raw['version'];
    final foreground = raw['foreground'];
    final route = raw['route'];
    return NativeProcessState(
      pid: pid,
      sessionId: session is String && session.isNotEmpty ? session : null,
      build: build is int ? build : null,
      version: version is String ? version : null,
      foreground: foreground is bool ? foreground : null,
      route: route is String ? route : null,
      startedAt: at(raw['started_ms']),
      startTicks: raw['start_ticks'] is String
          ? raw['start_ticks'] as String
          : null,
      updatedAt: at(raw['updated_ms']),
      cleanExit: raw['clean_exit'] == true,
    );
  }
}

class NativeProcessInfo {
  const NativeProcessInfo({
    this.bootTime,
    this.debuggerAttached,
    this.userUnlocked,
  });

  final DateTime? bootTime;
  final bool? debuggerAttached;
  final bool? userUnlocked;
}

/// The native diagnostics API. `null` answers mean "not available here" (no
/// channel in this isolate, an old platform, a timeout); callers carry on.
abstract class NativeDiagnostics {
  Future<NativePending?> collectPending();
  Future<bool> ack(NativeAck ack);
  Future<bool> discardPending();
  Future<void> setProcessState(ProcessStateValue value);
  Future<List<NativeFatalHint>> crashLoopHint();
  Future<NativeProcessInfo?> processInfo();
  Future<Map<String, Object?>?> deviceSnapshot();
}

/// `com.aw.huda/diagnostics` (Android in step 4; iOS/macOS/desktop later).
class MethodChannelNativeDiagnostics implements NativeDiagnostics {
  MethodChannelNativeDiagnostics([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel('com.aw.huda/diagnostics');

  final MethodChannel _channel;

  Future<T?> _call<T>(
    String method, [
    Object? arguments,
    Duration timeout = const Duration(seconds: 10),
  ]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments).timeout(timeout);
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<NativePending?> collectPending() async {
    final raw = await _call<Map<Object?, Object?>>(
      'collectPending',
      null,
      const Duration(seconds: 20),
    );
    if (raw == null) return null;
    return parsePending(raw);
  }

  @override
  Future<bool> ack(NativeAck ack) async =>
      await _call<bool>('ack', <String, Object?>{
        'files': ack.files,
        'exit_counts': ack.exitCounts,
        if (ack.countBatch != null) 'count_batch': ack.countBatch,
        'stats': ack.stats,
      }) ==
      true;

  @override
  Future<bool> discardPending() async =>
      await _call<bool>('discardPending') == true;

  @override
  Future<void> setProcessState(ProcessStateValue value) async {
    await _call<int>('setProcessState', <String, Object?>{
      'session_id': value.sessionId,
      'foreground': value.foreground,
      'route': value.route,
    }, const Duration(seconds: 2));
  }

  @override
  Future<List<NativeFatalHint>> crashLoopHint() async {
    final raw = await _call<List<Object?>>(
      'crashLoopHint',
      null,
      const Duration(seconds: 2),
    );
    return parseHints(raw);
  }

  @override
  Future<NativeProcessInfo?> processInfo() async {
    final raw = await _call<Map<Object?, Object?>>(
      'processInfo',
      null,
      const Duration(seconds: 2),
    );
    if (raw == null) return null;
    final boot = raw['boot_time_ms'];
    return NativeProcessInfo(
      // Second resolution: the value moves by milliseconds between calls.
      bootTime: boot is int
          ? DateTime.fromMillisecondsSinceEpoch(
              boot ~/ 1000 * 1000,
              isUtc: true,
            )
          : null,
      debuggerAttached: raw['debugger_attached'] is bool
          ? raw['debugger_attached'] as bool
          : null,
      userUnlocked: raw['user_unlocked'] is bool
          ? raw['user_unlocked'] as bool
          : null,
    );
  }

  @override
  Future<Map<String, Object?>?> deviceSnapshot() async {
    final raw = await _call<Map<Object?, Object?>>(
      'deviceSnapshot',
      null,
      const Duration(seconds: 2),
    );
    if (raw == null) return null;
    return <String, Object?>{
      for (final entry in raw.entries) '${entry.key}': entry.value,
    };
  }
}

/// Parses the `collectPending` answer. Unreadable records (too large to
/// read, or not JSON) keep their file name with `json: null`, so they are
/// acknowledged and counted, not retried forever. A file native couldn't read
/// because of an I/O error is retried. Apple includes the filename hint
/// for an unread exception so its MetricKit partner can wait.
NativePending parsePending(Map<Object?, Object?> raw) {
  final records = <NativeRecord>[];
  final list = raw['records'];
  if (list is List) {
    for (final item in list) {
      if (item is! Map) continue;
      final file = item['file'];
      if (file is! String || file.isEmpty) continue;
      if (item['retry_nsx'] == true) {
        final pid = item['pid'];
        final at = item['timestamp'];
        if (pid is int && at is int) {
          records.add(
            NativeRecord(file, null, unreadException: (pid: pid, at: at)),
          );
        }
        continue;
      }
      Map<String, Object?>? json;
      final text = item['json'];
      if (text is String) {
        try {
          final decoded = jsonDecode(text);
          if (decoded is Map) json = Map<String, Object?>.from(decoded);
        } catch (_) {}
      }
      records.add(NativeRecord(file, json));
    }
  }
  Map<String, int> ints(Object? value) => <String, int>{
    if (value is Map)
      for (final entry in value.entries)
        if (entry.key is String &&
            entry.value is int &&
            (entry.value as int) > 0)
          entry.key as String: entry.value as int,
  };
  final lmk = raw['lmk_report_supported'];
  final batch = raw['count_batch'];
  final states = raw['process_states'];
  return NativePending(
    records: records,
    incompleteDiagnosticsSinceMs: _intOf(
      raw['incomplete_diagnostics_since_ms'],
    ),
    exitCounts: ints(raw['exit_counts']),
    countBatch: batch is int ? batch : null,
    stats: ints(raw['stats']),
    lowMemoryKillReportSupported: lmk is bool ? lmk : null,
    processStates: [
      if (states is List)
        for (final item in states)
          if (NativeProcessState.tryParse(item) case final state?) state,
    ],
  );
}

List<NativeFatalHint> parseHints(List<Object?>? raw) {
  if (raw == null) return const [];
  final out = <NativeFatalHint>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final file = item['file'];
    final type = item['type'];
    final pid = item['pid'];
    final timestamp = item['timestamp'];
    if (file is! String || type is! String || pid is! int) continue;
    if (timestamp is! int) continue;
    int? asInt(Object? value) => value is int ? value : null;
    out.add(
      NativeFatalHint(
        file: file,
        type: type,
        pid: pid,
        timestamp: timestamp,
        reason: asInt(item['reason']),
        importance: asInt(item['importance']),
        uptimeMs: asInt(item['uptime_ms']),
      ),
    );
  }
  return out;
}

// ---------------------------------------------------------------------------
// Crash loop (plan Phase 4 item 9)
// ---------------------------------------------------------------------------

/// A fatal record whose process died less than [window] after it started:
/// the app may crash again right away, so collect and send early.
bool isCrashLoop(
  List<NativeFatalHint> hints, {
  Duration window = const Duration(seconds: 10),
}) {
  for (final hint in hints) {
    final uptime = hint.uptimeMs;
    if (uptime != null && uptime < window.inMilliseconds) return true;
  }
  return false;
}

// ---------------------------------------------------------------------------
// Process-state summary (plan Phase 4 item 6)
// ---------------------------------------------------------------------------

class ProcessStateValue {
  const ProcessStateValue({
    required this.sessionId,
    required this.foreground,
    this.route,
  });

  final String sessionId;
  final bool foreground;
  final String? route;

  @override
  bool operator ==(Object other) =>
      other is ProcessStateValue &&
      other.sessionId == sessionId &&
      other.foreground == foreground &&
      other.route == route;

  @override
  int get hashCode => Object.hash(sessionId, foreground, route);
}

/// At most one `setProcessState` per [interval]; the latest value always
/// goes out (trailing call), and an unchanged value is not sent again.
class ProcessStateThrottle {
  ProcessStateThrottle({
    required this.send,
    DateTime Function()? now,
    Timer Function(Duration delay, void Function() callback)? timer,
    this.interval = const Duration(seconds: 1),
  }) : _now = now ?? DateTime.now,
       _timerFactory = timer ?? Timer.new;

  final Future<void> Function(ProcessStateValue value) send;
  final DateTime Function() _now;
  final Timer Function(Duration delay, void Function() callback) _timerFactory;
  final Duration interval;

  ProcessStateValue? _pending;
  ProcessStateValue? _lastSent;
  DateTime? _lastAt;
  Timer? _timer;
  bool _stopped = false;
  int sends = 0;

  void update(ProcessStateValue value) {
    if (_stopped) return;
    if (_timer == null && value == _lastSent) return;
    _pending = value;
    if (_timer != null) return;
    final last = _lastAt;
    final now = _now();
    if (last == null || now.difference(last) >= interval) {
      _flush();
      return;
    }
    _timer = _timerFactory(interval - now.difference(last), () {
      _timer = null;
      _flush();
    });
  }

  void _flush() {
    final value = _pending;
    _pending = null;
    if (value == null || _stopped || value == _lastSent) return;
    _lastSent = value;
    _lastAt = _now();
    sends += 1;
    unawaited(send(value).catchError((Object _) {}));
  }

  void stop() {
    _stopped = true;
    _timer?.cancel();
    _timer = null;
  }
}

// ---------------------------------------------------------------------------
// Session matching (plan Phase 4 item 8)
// ---------------------------------------------------------------------------

class SessionMatch {
  const SessionMatch(this.session, this.method);
  final SessionRecord session;

  /// `process_summary`, `pid`, `pid_background` or `time_window`.
  final String method;

  /// A foreground UI session (counted in `sessions`, so it can be credited
  /// as crashed).
  bool get foreground => method != 'pid_background';
}

/// Which session a native record belongs to:
/// 1. the session id in the process-state summary (exact);
/// 2. Android pid: the newest foreground session that started before the
///    record, if its pid is the record's pid (an older session with the same
///    pid is pid reuse, not a match); then a headless background run with
///    that pid that was alive shortly before;
/// 3. without a pid: the newest session with
///    `started_at ≤ occurred_at ≤ updated_at + 60 s`.
SessionMatch? matchNativeSession({
  required int? pid,
  required DateTime occurredAt,
  String? summarySessionId,
  required List<SessionRecord> sessions,
  List<SessionRecord> backgroundSessions = const [],
  String? currentSessionId,
}) {
  final candidates = [
    for (final session in sessions)
      if (session.sessionId != currentSessionId && !session.background) session,
  ];
  if (summarySessionId != null) {
    for (final session in candidates) {
      if (session.sessionId == summarySessionId) {
        return SessionMatch(session, 'process_summary');
      }
    }
  }
  const skew = Duration(seconds: 5);
  final limit = occurredAt.add(skew);
  SessionRecord? latest;
  for (final session in candidates) {
    if (session.startedAt.isAfter(limit)) continue;
    if (latest == null || session.startedAt.isAfter(latest.startedAt)) {
      latest = session;
    }
  }
  if (pid != null) {
    if (latest != null && latest.pid == pid) return SessionMatch(latest, 'pid');
    SessionRecord? run;
    for (final session in backgroundSessions) {
      if (session.pid != pid || session.startedAt.isAfter(limit)) continue;
      if (occurredAt.difference(session.updatedAt) >
          const Duration(minutes: 10)) {
        continue;
      }
      if (run == null || session.startedAt.isAfter(run.startedAt)) {
        run = session;
      }
    }
    return run == null ? null : SessionMatch(run, 'pid_background');
  }
  if (latest != null &&
      !occurredAt.isAfter(latest.updatedAt.add(const Duration(seconds: 60)))) {
    return SessionMatch(latest, 'time_window');
  }
  return null;
}

// ---------------------------------------------------------------------------
// Records → envelopes (plan Phase 4 item 8)
// ---------------------------------------------------------------------------

/// One envelope built from one or more inbox files.
class NativeEventOut {
  NativeEventOut({
    required this.envelope,
    required this.files,
    required this.kind,
    this.match,
    this.nonFatal = false,
  });

  final Map<String, Object?> envelope;

  /// Inbox files this event consumes (acknowledged once it is in the
  /// outbox).
  final List<String> files;
  final String kind;
  final SessionMatch? match;

  /// A fatal kind that the process survived (macOS: an exception AppKit
  /// caught and reported, `appkit_caught`): it neither ends nor crashes the
  /// session it matched.
  final bool nonFatal;

  /// A fatal crash that no session file explains. With a summary session id:
  /// that session crashed. Without one, in a visible activity (importance
  /// 100, or a main-thread JVM crash with no exit record): the process died
  /// before Dart wrote a session, so it is one session and one crashed
  /// session of its build and day. `null` otherwise, and always when the
  /// build is unknown.
  UnmatchedCrash? unmatched;

  /// The session to credit as crashed (`fatal` kinds matched to a UI
  /// session).
  SessionRecord? get creditSession =>
      match != null &&
          match!.foreground &&
          !nonFatal &&
          _fatalKinds.contains(kind)
      ? match!.session
      : null;
}

/// See [NativeEventOut.unmatched]. [id] (the event id) keeps the credit
/// idempotent.
class UnmatchedCrash {
  const UnmatchedCrash({
    required this.id,
    required this.at,
    required this.build,
    this.channel,
    this.sessionId,
  });

  final String id;
  final DateTime at;
  final int build;
  final String? channel;

  /// The session the process-state summary names, when its file is missing:
  /// credit that session as crashed (it was counted when it started) instead
  /// of adding a session.
  final String? sessionId;
}

class NativeMapResult {
  const NativeMapResult(
    this.events,
    this.unreadableFiles, [
    this.lockedReminderFiles = const [],
  ]) : exitCountsByFile = const {},
       countFiles = const [],
       absorbedFiles = const [],
       deferredFiles = const {},
       unrecognizedFiles = const [],
       exceptionMemos = const [],
       crashWindowSessions = const [];

  const NativeMapResult.withApple(
    this.events,
    this.unreadableFiles,
    this.lockedReminderFiles, {
    this.exitCountsByFile = const {},
    this.countFiles = const [],
    this.absorbedFiles = const [],
    this.deferredFiles = const {},
    this.unrecognizedFiles = const [],
    this.exceptionMemos = const [],
    this.crashWindowSessions = const [],
  });

  final List<NativeEventOut> events;

  /// iOS/macOS: `exit_counts` from MetricKit (app exit metrics, CPU and disk
  /// write exceptions, launch diagnostics), keyed `<name>[@<build>]`, per
  /// inbox file. Only the files that are acknowledged count (a file whose
  /// event failed is read again, counts and all, at the next launch). Added
  /// to the native count batch, so a repeat after a lost ack adds nothing.
  final Map<String, Map<String, int>> exitCountsByFile;

  /// All of [exitCountsByFile], summed.
  Map<String, int> get exitCounts {
    final out = <String, int>{};
    for (final counts in exitCountsByFile.values) {
      counts.forEach((name, by) => out[name] = (out[name] ?? 0) + by);
    }
    return out;
  }

  /// Files whose only content is [exitCounts]: acknowledged with the batch.
  final List<String> countFiles;

  /// Files whose crash is already covered by a durable NSException event:
  /// acknowledged without rewriting it.
  final List<String> absorbedFiles;

  /// Files waiting for their paired crash record to become readable. Other
  /// events in the same MetricKit file can be written, but its ack must wait.
  final Set<String> deferredFiles;

  /// MetricKit files with no diagnostic this mapping knows: acknowledged,
  /// counted as `mx_unrecognized`.
  final List<String> unrecognizedFiles;

  /// Pairing updates. For an in-batch exception, the reporter supplies its
  /// outbox write result before persisting this state.
  final List<NsExceptionMemo> exceptionMemos;

  /// Suspect sessions inside the time range of a fatal MetricKit crash that
  /// matched no session ([appleCrashWindowSessions]): no `oom` for them.
  final List<String> crashWindowSessions;

  /// Files that can't become an event: acknowledged and counted as
  /// `native_parse_failures`.
  final List<String> unreadableFiles;

  /// Reminder deliveries that failed before the first unlock, where the code
  /// expects to fail (the repair re-arms them): acknowledged and counted as
  /// `native_handled_locked`, not events.
  final List<String> lockedReminderFiles;
}

/// `PrayerDiagnostics` tags whose failure is expected before the first
/// unlock (sinks 11 and 12 of the approved list).
const Set<String> kLockedReminderTags = {
  'reminder_delivery_failed',
  'legacy_reminder_delivery_failed',
};

/// How far apart a JVM record and its exit record (or two exit records of
/// one death) may be.
const int _pairWindowMs = 60000;

const Set<String> _fatalKinds = {
  EventKind.nativeCrash,
  EventKind.jvmCrash,
  EventKind.anr,
  EventKind.oom,
  EventKind.nsException,
  EventKind.watchdog,
};

/// What the mapping needs from this run.
class NativeMapContext {
  const NativeMapContext({
    required this.deviceApp,
    required this.device,
    required this.capturedAt,
    this.sessions = const [],
    this.backgroundSessions = const [],
    this.installId,
    this.currentSessionId,
    this.currentBuild,
    this.currentVersion,
    this.processStates = const [],
    this.incompleteDiagnosticsSinceMs,
    this.recentExceptions = const [],
  });

  /// The current `app` block (channel, installer, build mode, Dart version).
  /// Its `version`/`build` are **never** used for a native event (principle
  /// 7) unless the record's own build equals [currentBuild].
  final Map<String, Object?> deviceApp;
  final Map<String, Object?> device;
  final DateTime capturedAt;
  final List<SessionRecord> sessions;
  final List<SessionRecord> backgroundSessions;
  final String? installId;
  final String? currentSessionId;
  final int? currentBuild;
  final String? currentVersion;

  /// iOS/macOS: earlier runs' process states (see [NativePending]).
  final List<NativeProcessState> processStates;

  /// First observed I/O error in the current run of incomplete MetricKit reads.
  final int? incompleteDiagnosticsSinceMs;

  /// iOS/macOS: recent NSException writes and pending retries.
  final List<NsExceptionMemo> recentExceptions;
}

/// Pairs, maps and folds the records: an exit `CRASH` and the JVM record of
/// the same pid (± 60 s) become one `jvm_crash`; identical `native_handled`
/// records become one event with `occurrences`.
NativeMapResult mapNativeRecords(
  List<NativeRecord> records,
  NativeMapContext context,
) {
  final unreadable = <String>[];
  final lockedReminders = <String>[];
  final jvm = <NativeRecord>[];
  final exits = <NativeRecord>[];
  final handled = <NativeRecord>[];
  final apple = _AppleRecords();
  for (final record in records) {
    if (record.unreadException case final hint?) {
      apple.unreadExceptions.add(hint);
      continue;
    }
    final json = record.json;
    final type = json?['type'];
    // iOS/macOS MetricKit records carry a time range, not a pid/timestamp.
    if (json != null && (type == 'mx_diagnostic' || type == 'mx_metric')) {
      (type == 'mx_metric' ? apple.metrics : apple.diagnostics).add(record);
      continue;
    }
    if (json == null || json['timestamp'] is! int || json['pid'] is! int) {
      unreadable.add(record.file);
      continue;
    }
    switch (type) {
      case 'jvm':
        jvm.add(record);
      case 'exit':
        if (EventKind.all.contains(json['kind'])) {
          exits.add(record);
        } else {
          unreadable.add(record.file);
        }
      case 'ns_exception':
        apple.exceptions.add(record);
      case 'handled':
        if (kLockedReminderTags.contains(json['tag']) &&
            json['user_unlocked'] == false) {
          lockedReminders.add(record.file);
        } else {
          handled.add(record);
        }
      default:
        unreadable.add(record.file);
    }
  }

  final events = <NativeEventOut>[];
  final paired = <NativeRecord>{};
  // An exit `CRASH` with no JVM record of its own, within the 60 s pairing
  // window of another event of the same pid, is the system's echo of that
  // one death (seen on the emulator: a native crash after a lingering crash
  // dialog leaves both CRASH_NATIVE and CRASH; a crashing service start
  // leaves two CRASH records 3 ms apart). Its file is folded into the
  // nearest such event. A process dies once, and the JVM recorder writes one
  // record per crash, so this can't swallow a second, distinct crash of a
  // process that is already gone.
  final echoes = <NativeRecord>[];
  final byPid = <int, List<(int, NativeEventOut)>>{};
  void index(Map<String, Object?> json, NativeEventOut event) => byPid
      .putIfAbsent(json['pid'] as int, () => [])
      .add((json['timestamp'] as int, event));
  for (final exit in exits) {
    final json = exit.json!;
    NativeRecord? partner;
    if (json['kind'] == EventKind.jvmCrash) {
      var best = _pairWindowMs + 1;
      for (final candidate in jvm) {
        if (paired.contains(candidate)) continue;
        final cj = candidate.json!;
        if (cj['pid'] != json['pid']) continue;
        final gap = ((cj['timestamp'] as int) - (json['timestamp'] as int))
            .abs();
        if (gap < best) {
          best = gap;
          partner = candidate;
        }
      }
    }
    if (partner != null) {
      paired.add(partner);
      final event = _jvmEvent(partner, exit, context);
      events.add(event);
      index(json, event);
    } else if (json['kind'] == EventKind.jvmCrash) {
      echoes.add(exit);
    } else {
      final event = _exitEvent(exit, context);
      if (event == null) {
        unreadable.add(exit.file);
      } else {
        events.add(event);
        index(json, event);
      }
    }
  }
  for (final record in jvm) {
    if (paired.contains(record)) continue;
    final event = _jvmEvent(record, null, context);
    events.add(event);
    index(record.json!, event);
  }
  for (final exit in echoes) {
    final json = exit.json!;
    final timestamp = json['timestamp'] as int;
    NativeEventOut? host;
    var nearest = _pairWindowMs + 1;
    for (final (at, event)
        in byPid[json['pid'] as int] ?? const <(int, NativeEventOut)>[]) {
      final gap = (at - timestamp).abs();
      if (gap < nearest) {
        nearest = gap;
        host = event;
      }
    }
    if (host != null) {
      host.files.add(exit.file);
      continue;
    }
    final event = _exitEvent(exit, context);
    if (event == null) {
      unreadable.add(exit.file);
    } else {
      events.add(event);
      // A second CRASH record of the same death folds into this one.
      index(json, event);
    }
  }

  final folded = <String, NativeEventOut>{};
  for (final record in handled) {
    final event = _handledEvent(record, context);
    final fingerprint = event.envelope['fingerprint'] as String;
    final first = folded[fingerprint];
    if (first == null) {
      folded[fingerprint] = event;
    } else {
      first.files.add(record.file);
      first.envelope['occurrences'] =
          (first.envelope['occurrences'] as int) + 1;
    }
  }
  events.addAll(folded.values);
  if (apple.isEmpty) {
    return NativeMapResult(events, unreadable, lockedReminders);
  }
  final mapped = _mapApple(apple, context);
  events.addAll(mapped.events);
  unreadable.addAll(mapped.unreadable);
  return NativeMapResult.withApple(
    events,
    unreadable,
    lockedReminders,
    exitCountsByFile: mapped.exitCounts,
    countFiles: mapped.countFiles,
    absorbedFiles: mapped.absorbedFiles,
    deferredFiles: mapped.deferredFiles,
    unrecognizedFiles: mapped.unrecognized,
    exceptionMemos: mapped.memos,
    crashWindowSessions: mapped.crashWindows.toList(),
  );
}

// ---- shared pieces ----------------------------------------------------------

const String _appPrefix = 'com.aw.huda';

String _nativeEventId(String primaryFile) =>
    const Uuid().v5(Namespace.url.value, 'huda-native:$primaryFile');

class _Attribution {
  _Attribution(this.version, this.build, this.source, this.unknown);
  final String? version;
  final int? build;
  final String source;
  final bool unknown;
}

/// Principle 7: the build that crashed. The record's own build (JVM and
/// handled records are written by the crashing process), else the
/// process-state summary, else the matched session, else unknown. Never the
/// running build.
_Attribution _attribute(
  Map<String, Object?> json,
  Map<String, Object?>? summary,
  SessionRecord? session,
  NativeMapContext context, {
  bool independentBuild = false,
}) {
  String? versionFor(int build) {
    if (session != null && session.build == build) return session.version;
    if (!independentBuild && context.currentBuild == build) {
      return context.currentVersion;
    }
    return null;
  }

  final recordBuild = json['version_code'];
  if (recordBuild is int) {
    final name = json['version_name'];
    return _Attribution(
      name is String ? name : versionFor(recordBuild),
      recordBuild,
      'record',
      false,
    );
  }
  final summaryBuild = summary?['build'];
  if (summaryBuild is int) {
    final version = summary?['version'];
    return _Attribution(
      version is String ? version : versionFor(summaryBuild),
      summaryBuild,
      'process_summary',
      false,
    );
  }
  if (session?.build != null) {
    return _Attribution(session!.version, session.build, 'session', false);
  }
  final version = json['version_name'];
  if (independentBuild && version is String) {
    return _Attribution(version, null, 'record', false);
  }
  return _Attribution(null, null, 'unknown', true);
}

Map<String, Object?>? _map(Object? value) =>
    value is Map ? Map<String, Object?>.from(value) : null;

List<Map<String, Object?>> _maps(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is Map) Map<String, Object?>.from(item),
];

String _firstLine(String? text) {
  if (text == null) return '';
  final newline = text.indexOf('\n');
  return (newline < 0 ? text : text.substring(0, newline)).trim();
}

class _Base {
  _Base({
    required this.json,
    required this.occurredAt,
    required this.summary,
    required this.match,
    required this.attribution,
    this.independentBuild = false,
  });

  final Map<String, Object?> json;
  final DateTime occurredAt;
  final Map<String, Object?>? summary;
  final SessionMatch? match;
  final _Attribution attribution;
  final bool independentBuild;
}

_Base _base(
  Map<String, Object?> json,
  NativeMapContext context, {
  bool independentBuild = false,
  bool summaryOnly = false,
}) {
  final occurredAt = DateTime.fromMillisecondsSinceEpoch(
    json['timestamp'] as int,
    isUtc: true,
  );
  final summary = independentBuild ? null : _map(json['process_state']);
  final summaryId = summary?['session_id'];
  final SessionMatch? match;
  if (independentBuild) {
    match = null;
  } else if (summaryOnly) {
    final session = context.sessions
        .where(
          (session) =>
              !session.background &&
              session.sessionId == summaryId &&
              session.sessionId != context.currentSessionId,
        )
        .singleOrNull;
    match = session == null ? null : SessionMatch(session, 'process_summary');
  } else {
    match = matchNativeSession(
      pid: json['pid'] as int?,
      occurredAt: occurredAt,
      summarySessionId: summaryId is String ? summaryId : null,
      sessions: context.sessions,
      backgroundSessions: context.backgroundSessions,
      currentSessionId: context.currentSessionId,
    );
  }
  return _Base(
    json: json,
    occurredAt: occurredAt,
    summary: summary,
    match: match,
    attribution: _attribute(
      json,
      summary,
      match?.session,
      context,
      independentBuild: independentBuild,
    ),
    independentBuild: independentBuild,
  );
}

/// The envelope around [exception]/[threads] with everything the session and
/// the record know. Scrubs every free-text part.
NativeEventOut _envelope({
  required String primaryFile,
  required List<String> files,
  required _Base base,
  required NativeMapContext context,
  required String kind,
  required String severity,
  required String type,
  required String fingerprintType,
  required List<DiagnosticFrame> fingerprintFrames,
  required String title,
  required String? culprit,
  required Map<String, Object?> exception,
  required List<Map<String, Object?>> threads,
  required List<String> sources,
  Map<String, Object?> process = const {},
  Map<String, Object?> attachments = const {},
  Map<String, Object?>? handledContext,
  int? uptimeMs,
  bool? directBoot,
  bool? mainThread,
  String occurredAtPrecision = 'exact',
  List<String> tags = const <String>[],
  bool nonFatal = false,
  Set<String> scrubbed = const {},
  bool truncated = false,
}) {
  final session = base.match?.session;
  final summary = base.summary;
  final attribution = base.attribution;
  final fired = <String>{...scrubbed};

  final allSources = <String>[
    ...sources,
    if (base.match != null) 'session_match:${base.match!.method}',
    if (attribution.unknown) 'version_unknown',
  ];

  // The running build's own facts (Dart version, build mode, installer) are
  // only true of the crash when it is the same build.
  final sameBuild =
      !base.independentBuild &&
      attribution.build != null &&
      attribution.build == context.currentBuild;
  final app = <String, Object?>{
    'version': attribution.version,
    'build': attribution.build,
    'build_source': attribution.source,
    'previous_build': session?.previousBuild,
    'first_launch_after_update': null,
    'channel': session?.channel ?? context.deviceApp['channel'] ?? 'unknown',
    if (sameBuild)
      for (final key in const ['installer', 'build_mode', 'dart'])
        if (context.deviceApp.containsKey(key)) key: context.deviceApp[key],
    'session_id': session?.sessionId ?? summary?['session_id'],
    if (context.installId != null) 'install_id': context.installId,
  };

  final runtime = <String, Object?>{...?session?.runtime};
  if (session != null) {
    runtime['launch_source'] = session.launchSource;
    if (session.lifecycle != null) runtime['lifecycle'] = session.lifecycle;
  }
  // Only a summary Dart set (it names the session) knows the lifecycle; the
  // native build-only baseline doesn't, and must not override importance.
  final summaryForeground = summary?['foreground'];
  if (summaryForeground is bool && summary?['session_id'] is String) {
    runtime['foreground'] = summaryForeground;
  } else if (process['importance'] is int) {
    runtime['foreground'] = process['importance'] == 100;
  }
  if (uptimeMs != null) {
    runtime['uptime_ms'] = uptimeMs;
    runtime['cold_start'] = uptimeMs < 15000;
  }
  if (directBoot != null) runtime['direct_boot'] = directBoot;

  final appState = <String, Object?>{...?session?.appState};
  final route = summary?['route'] is String
      ? summary!['route'] as String
      : session?.route;
  if (route != null) appState['route'] = route;
  if (session != null && session.routeStack.isNotEmpty) {
    appState['route_stack'] = session.routeStack;
  }

  final crumbs = <Map<String, Object?>>[];
  for (final Breadcrumb crumb in session?.breadcrumbs ?? const <Breadcrumb>[]) {
    crumbs.add(<String, Object?>{
      't_ms': crumb.at.difference(base.occurredAt).inMilliseconds,
      'cat': crumb.category,
      'msg': crumb.message,
    });
  }
  while (crumbs.length > Breadcrumbs.capacity) {
    crumbs.removeAt(0);
  }

  final cleanTitle = scrubText(title);
  fired.addAll(cleanTitle.rules);
  String? cleanCulprit;
  if (culprit != null) {
    final result = scrubText(culprit);
    fired.addAll(result.rules);
    cleanCulprit = capText(result.text, 300);
  }
  final cleanException = scrubTree(exception, fired) as Map<String, Object?>;
  final cleanThreads = [
    for (final thread in threads)
      scrubTree(thread, fired) as Map<String, Object?>,
  ];
  final cleanAttachments =
      scrubTree(attachments, fired) as Map<String, Object?>;
  final cleanHandled = handledContext == null
      ? null
      : scrubTree(handledContext, fired) as Map<String, Object?>;

  final fingerprint = computeFingerprint(
    kind: kind,
    type: fingerprintType,
    message: '',
    frames: fingerprintFrames,
  );

  final event = DiagnosticEvent(
    eventId: _nativeEventId(primaryFile),
    fingerprint: fingerprint,
    kind: kind,
    severity: severity,
    handled: severity == Severity.handled,
    title: capText(
      cleanTitle.text.isEmpty ? type : cleanTitle.text,
      kMaxTitleChars,
    ),
    culprit: cleanCulprit,
    occurredAt: base.occurredAt,
    occurredAtPrecision: occurredAtPrecision,
    capturedAt: context.capturedAt,
    sources: allSources,
    tags: tags,
    occurrences: 1,
    app: app,
    device: context.device,
    runtime: runtime,
    appState: appState,
    process: <String, Object?>{
      'pid': base.json['pid'],
      if (base.json['process'] is String) 'name': base.json['process'],
      ...process,
    },
    exception: cleanException,
    threads: cleanThreads,
    dartStack: null,
    breadcrumbs: crumbs,
    scrubbed: fired.toList()..sort(),
    truncated: truncated,
    handledContext: cleanHandled,
    buildSource: attribution.source,
    attachments: cleanAttachments,
  );
  final importance = process['importance'];
  final out = NativeEventOut(
    envelope: event.toJson(),
    files: <String>[...files],
    kind: kind,
    match: base.match,
    nonFatal: nonFatal,
  );
  final build = attribution.build;
  final summarySession = summary?['session_id'];
  if (base.match == null &&
      build != null &&
      !nonFatal &&
      _fatalKinds.contains(kind)) {
    if (summarySession is String) {
      // Dart named this session, so its own run counted it; only its file
      // is missing (not written yet, or the write failed). Credit that
      // session; don't add one.
      out.unmatched = UnmatchedCrash(
        id: event.eventId,
        at: base.occurredAt,
        build: build,
        channel: app['channel'] as String?,
        sessionId: summarySession,
      );
    } else {
      // No session: a UI process that died before Dart wrote one. The exit
      // record's importance decides (100: the activity was in front; a
      // foreground service, 125, is adhan or audio with no UI session);
      // without an exit record (API < 30) a main-thread JVM crash stands
      // in. Never before the first unlock: no Flutter UI can run then (the
      // JVM record says so, and the baseline summary marks a process that
      // started locked).
      final visible = importance is int
          ? importance == 100
          : mainThread == true;
      if (visible && directBoot != true && summary?['started_locked'] != true) {
        out.unmatched = UnmatchedCrash(
          id: event.eventId,
          at: base.occurredAt,
          build: build,
          channel: app['channel'] as String?,
        );
      }
    }
  }
  return out;
}

Map<String, Object?> _exitProcess(Map<String, Object?> json) {
  final importance = json['importance'];
  return <String, Object?>{
    if (importance is int) 'importance': importance,
    if (json['user_perceptible'] is bool)
      'user_perceptible': json['user_perceptible'],
    if (json['reason_name'] is String) 'exit_reason': json['reason_name'],
    if (json['status'] is int) 'exit_status': json['status'],
    if (json['pss_kb'] is int && json['pss_kb'] != 0) 'pss_kb': json['pss_kb'],
    if (json['rss_kb'] is int && json['rss_kb'] != 0) 'rss_kb': json['rss_kb'],
  };
}

// ---- JVM ------------------------------------------------------------------

List<Map<String, Object?>> _jvmFrames(Object? frames) => [
  for (final frame in _maps(frames))
    <String, Object?>{
      'module': frame['class'],
      'function': frame['method'],
      if (frame['file'] is String) 'file': frame['file'],
      if (frame['line'] is int && (frame['line'] as int) >= 0)
        'line': frame['line'],
      'in_app': '${frame['class']}'.startsWith(_appPrefix),
    },
];

List<DiagnosticFrame> _keyFrames(
  List<Map<String, Object?>> frames, {
  required bool preferInApp,
}) => [
  for (final frame in frames)
    DiagnosticFrame(
      module: frame['module'] as String?,
      function:
          (frame['function'] as String?) ??
          (frame['rel_pc'] == null ? null : '+${frame['rel_pc']}'),
      inApp: preferInApp && frame['in_app'] == true,
    ),
];

String? _jvmCulprit(List<Map<String, Object?>> frames) {
  final top =
      frames.where((f) => f['in_app'] == true).firstOrNull ??
      frames.firstOrNull;
  if (top == null) return null;
  return '${top['module']}.${top['function']}';
}

Map<String, Object?> _jvmException(
  Map<String, Object?> exception,
  String mechanism,
) {
  final chain = <Map<String, Object?>>[
    for (final cause in _maps(exception['causes']))
      <String, Object?>{
        'type': cause['type'],
        'message': cause['message'],
        'frames': _jvmFrames(cause['frames']).take(16).toList(),
      },
    for (final suppressed in _maps(exception['suppressed']))
      <String, Object?>{
        'type': suppressed['type'],
        'message': suppressed['message'],
        'suppressed': true,
        'frames': _jvmFrames(suppressed['frames']).take(16).toList(),
      },
  ];
  final message = exception['message'];
  return <String, Object?>{
    'type': exception['type'],
    'message': message is String ? capText(message, kMaxMessageChars) : null,
    'mechanism': mechanism,
    'causes': [
      for (final cause in chain)
        if (cause['suppressed'] != true) '${cause['type']}',
    ],
    'chain': chain,
  };
}

NativeEventOut _jvmEvent(
  NativeRecord record,
  NativeRecord? exit,
  NativeMapContext context,
) {
  final json = record.json!;
  // The exit record holds the OS-kept summary; the JVM record the in-memory
  // copy. Either names the session.
  final merged = <String, Object?>{...json};
  final exitJson = exit?.json;
  if (merged['process_state'] == null && exitJson?['process_state'] != null) {
    merged['process_state'] = exitJson!['process_state'];
  }
  final base = _base(merged, context);
  final exception = _map(json['exception']) ?? const <String, Object?>{};
  final type = (exception['type'] as String?) ?? 'java.lang.Throwable';
  final frames = _jvmFrames(exception['frames']);
  final message = exception['message'] as String?;
  final firstLine = _firstLine(message);
  final unlocked = json['user_unlocked'];
  final uptime = json['uptime_ms'];
  return _envelope(
    primaryFile: record.file,
    files: [record.file, if (exit != null) exit.file],
    base: base,
    context: context,
    kind: EventKind.jvmCrash,
    severity: Severity.fatal,
    type: type,
    fingerprintType: type,
    fingerprintFrames: _keyFrames(frames, preferInApp: true),
    title: firstLine.isEmpty ? type : '$type: $firstLine',
    culprit: _jvmCulprit(frames),
    exception: _jvmException(exception, 'uncaught_jvm'),
    threads: [
      <String, Object?>{
        'name': json['thread'] ?? 'unknown',
        'crashed': true,
        'main': json['main_thread'] == true,
        'frames': frames,
      },
    ],
    sources: ['jvm_handler', if (exit != null) 'android_exit_info'],
    process: exitJson == null ? const {} : _exitProcess(exitJson),
    uptimeMs: uptime is int ? uptime : null,
    directBoot: unlocked is bool ? !unlocked : null,
    mainThread: json['main_thread'] == true,
  );
}

// ---- exit records ---------------------------------------------------------

const Map<int, String> _signalNames = {
  3: 'SIGQUIT',
  4: 'SIGILL',
  5: 'SIGTRAP',
  6: 'SIGABRT',
  7: 'SIGBUS',
  8: 'SIGFPE',
  9: 'SIGKILL',
  11: 'SIGSEGV',
  13: 'SIGPIPE',
  15: 'SIGTERM',
  31: 'SIGSYS',
};

/// Signal plumbing that says nothing about the bug (plan section 4.3).
bool _noiseFrame(Map<String, Object?> frame) {
  final function = frame['function'];
  if (function is! String) return false;
  return function == 'abort' ||
      function == 'raise' ||
      function.startsWith('__pthread_') ||
      function.startsWith('pthread_kill') ||
      function.startsWith('__libc_') ||
      function == 'tgkill' ||
      (function.startsWith('art::') &&
          (function.contains('Fault') || function.contains('Signal')));
}

List<Map<String, Object?>> _nativeFrames(Object? frames) => [
  for (final frame in _maps(frames))
    <String, Object?>{
      'module': frame['module'],
      if (frame['build_id'] is String) 'build_id': frame['build_id'],
      'rel_pc': frame['rel_pc'],
      if (frame['function'] is String) 'function': frame['function'],
      if (frame['offset'] is int && frame['offset'] != 0)
        'offset': frame['offset'],
      'in_app': frame['module'] == 'libapp.so',
    },
];

NativeEventOut? _exitEvent(NativeRecord record, NativeMapContext context) {
  final json = record.json!;
  final kind = json['kind'] as String;
  final base = _base(json, context);
  final process = _exitProcess(json);
  final description = json['description'] as String?;
  switch (kind) {
    case EventKind.nativeCrash:
      return _nativeCrash(record, base, context, process, description);
    case EventKind.anr:
      return _anr(record, base, context, process, description);
    case EventKind.oom:
      final route =
          (base.summary?['route'] as String?) ??
          base.match?.session.route ??
          'unknown';
      return _envelope(
        primaryFile: record.file,
        files: [record.file],
        base: base,
        context: context,
        kind: EventKind.oom,
        severity: Severity.fatal,
        type: 'OutOfMemory',
        fingerprintType: 'oom:android:$route',
        fingerprintFrames: const [],
        title:
            'OutOfMemory: low-memory kill (importance ${json['importance']})',
        culprit: null,
        exception: <String, Object?>{
          'type': 'OutOfMemory',
          'message': description,
          'mechanism': 'exit_info',
          'causes': const <String>[],
          'chain': const <Object?>[],
        },
        threads: const [],
        sources: const ['android_exit_info'],
        process: process,
      );
    case EventKind.jvmCrash:
      // A JVM crash whose own record is missing (written by a process
      // without our handler, or the write failed): summary only.
      return _envelope(
        primaryFile: record.file,
        files: [record.file],
        base: base,
        context: context,
        kind: EventKind.jvmCrash,
        severity: Severity.fatal,
        type: 'UncaughtJvmException',
        fingerprintType: 'UncaughtJvmException',
        fingerprintFrames: const [],
        title: 'UncaughtJvmException: ${_firstLine(description)}',
        culprit: null,
        exception: <String, Object?>{
          'type': 'UncaughtJvmException',
          'message': description,
          'mechanism': 'uncaught_jvm',
          'causes': const <String>[],
          'chain': const <Object?>[],
        },
        threads: const [],
        sources: const ['android_exit_info', 'no_jvm_record'],
        process: process,
      );
    case EventKind.abnormalExit:
      final reason = (json['reason_name'] as String?) ?? 'UNKNOWN';
      return _envelope(
        primaryFile: record.file,
        files: [record.file],
        base: base,
        context: context,
        kind: EventKind.abnormalExit,
        severity: Severity.error,
        type: reason,
        fingerprintType: reason,
        fingerprintFrames: const [],
        title: '$reason: ${_firstLine(description)}',
        culprit: null,
        exception: <String, Object?>{
          'type': reason,
          'message': description,
          'mechanism': 'exit_info',
          'causes': const <String>[],
          'chain': const <Object?>[],
        },
        threads: const [],
        sources: const ['android_exit_info'],
        process: process,
      );
  }
  return null;
}

NativeEventOut _nativeCrash(
  NativeRecord record,
  _Base base,
  NativeMapContext context,
  Map<String, Object?> process,
  String? description,
) {
  final json = base.json;
  final tombstone = _map(json['tombstone']);
  final signal = _map(tombstone?['signal']);
  final status = json['status'];
  final number = (signal?['number'] as int?) ?? (status is int ? status : 0);
  // Without a tombstone (Android 11) the status is the signal number, when
  // the OS filled it in.
  final name =
      (signal?['name'] as String?) ??
      _signalNames[number] ??
      (number > 0 ? 'SIGNAL_$number' : 'NativeCrash');
  final codeName = signal?['code_name'] as String?;

  final threads = <Map<String, Object?>>[];
  List<Map<String, Object?>> crashingFrames = const [];
  for (final thread in _maps(tombstone?['threads'])) {
    final frames = _nativeFrames(thread['frames']);
    final crashed = thread['crashed'] == true;
    if (crashed) crashingFrames = frames;
    threads.add(<String, Object?>{
      'name': thread['name'],
      'crashed': crashed,
      if (thread['id'] is int) 'tid': thread['id'],
      if (thread['frames_total'] is int) 'frames_total': thread['frames_total'],
      'frames': frames,
      if (crashed && thread['registers'] is Map)
        'registers': thread['registers'],
    });
  }
  final keyFrames = crashingFrames.where((f) => !_noiseFrame(f)).toList();
  final top = keyFrames.firstOrNull;
  String? where(Map<String, Object?>? frame) {
    if (frame == null) return null;
    final function = frame['function'];
    return function is String
        ? '${frame['module']}!$function'
        : '${frame['module']}+${frame['rel_pc']}';
  }

  final causes = [
    for (final cause in (tombstone?['causes'] as List?) ?? const [])
      if (cause is String) cause,
  ];
  final abort = tombstone?['abort_message'] as String?;
  final label = codeName == null ? name : '$name ($codeName)';
  final trace = json['trace'];
  return _envelope(
    primaryFile: record.file,
    files: [record.file],
    base: base,
    context: context,
    kind: EventKind.nativeCrash,
    severity: Severity.fatal,
    type: name,
    fingerprintType: codeName == null ? name : '$name $codeName',
    fingerprintFrames: _keyFrames(keyFrames, preferInApp: false),
    title: top == null ? label : '$label in ${where(top)}',
    culprit: where(top),
    exception: <String, Object?>{
      'type': name,
      'message': abort ?? causes.firstOrNull ?? description,
      'mechanism': 'signal',
      'signal': <String, Object?>{
        'number': number,
        'name': name,
        if (signal?['code'] is int) 'code': signal!['code'],
        'code_name': codeName,
        'fault_address': signal?['fault_address'],
        if (signal?['has_sender'] is bool) 'has_sender': signal!['has_sender'],
      },
      'abort_message': abort == null ? null : capText(abort, 512),
      'causes': causes,
      'chain': const <Object?>[],
    },
    threads: threads,
    sources: [
      'android_exit_info',
      if (tombstone != null) 'tombstone',
      if (trace == 'no_trace') 'no_trace',
      if (trace == 'parse_failed') 'trace_parse_failed',
    ],
    process: process,
    attachments: tombstone == null
        ? const {}
        : <String, Object?>{
            'tombstone': <String, Object?>{
              'arch': tombstone['arch'],
              'build_fingerprint': tombstone['build_fingerprint'],
              'revision': tombstone['revision'],
              'threads_total': tombstone['threads_total'],
              'truncated_input': tombstone['truncated_input'],
              'mappings': tombstone['mappings'],
            },
          },
    uptimeMs: tombstone?['process_uptime_s'] is int
        ? (tombstone!['process_uptime_s'] as int) * 1000
        : null,
  );
}

/// Where a blocked main thread merely waits (plan section 4.3, lead's Q3):
/// left out of the ANR fingerprint, which is `anr` + the first three in-app
/// main-thread frames, else the first three others. Otherwise every ANR
/// stuck in a sleep or a lock wait would be one issue.
bool _anrWaitFrame(Map<String, Object?> frame) {
  final module = frame['module'];
  final function = frame['function'];
  if (module is! String || function is! String) return false;
  return (module == 'java.lang.Thread' && function == 'sleep') ||
      (module == 'java.lang.Object' && function == 'wait') ||
      (module == 'java.util.concurrent.locks.LockSupport' &&
          function.startsWith('park')) ||
      (module == 'android.os.MessageQueue' && function == 'nativePollOnce');
}

/// The ANR fingerprint's frames: the main thread's Java frames without the
/// waits, when it has any (its `native: #NN` frames are the same
/// `syscall`/`__epoll_pwait`/`art::…` in every ANR); else its native frames
/// without libc/libart plumbing. Falls back to the unfiltered frames when
/// nothing is left.
List<Map<String, Object?>> _anrKeyFrames(List<Map<String, Object?>> frames) {
  final java = [
    for (final frame in frames)
      if (!frame.containsKey('rel_pc')) frame,
  ];
  if (java.isNotEmpty) {
    final kept = [
      for (final frame in java)
        if (!_anrWaitFrame(frame)) frame,
    ];
    return kept.isEmpty ? java : kept;
  }
  final kept = [
    for (final frame in frames)
      if (frame['module'] != 'libc.so' && frame['module'] != 'libart.so') frame,
  ];
  return kept.isEmpty ? frames : kept;
}

NativeEventOut _anr(
  NativeRecord record,
  _Base base,
  NativeMapContext context,
  Map<String, Object?> process,
  String? description,
) {
  final anr = _map(base.json['anr']);
  final frames = <Map<String, Object?>>[
    for (final frame in _maps(anr?['main_frames']))
      if (frame['class'] is String)
        <String, Object?>{
          'module': frame['class'],
          'function': frame['method'],
          if (frame['file'] is String) 'file': frame['file'],
          if (frame['line'] is int) 'line': frame['line'],
          'in_app': '${frame['class']}'.startsWith(_appPrefix),
        }
      else
        <String, Object?>{
          'module': frame['module'],
          if (frame['build_id'] is String) 'build_id': frame['build_id'],
          'rel_pc': frame['rel_pc'],
          if (frame['function'] is String) 'function': frame['function'],
          'in_app': false,
        },
  ];
  final firstLine = _firstLine(description);
  final trace = base.json['trace'];
  return _envelope(
    primaryFile: record.file,
    files: [record.file],
    base: base,
    context: context,
    kind: EventKind.anr,
    severity: Severity.fatal,
    type: 'ANR',
    fingerprintType: 'ANR',
    fingerprintFrames: _keyFrames(_anrKeyFrames(frames), preferInApp: true),
    title: firstLine.isEmpty ? 'ANR' : 'ANR: $firstLine',
    culprit: frames.isEmpty ? null : _jvmCulprit(frames),
    exception: <String, Object?>{
      'type': 'ANR',
      'message': description,
      'mechanism': 'anr',
      'causes': const <String>[],
      'chain': const <Object?>[],
    },
    threads: [
      if (frames.isNotEmpty)
        <String, Object?>{
          'name': 'main',
          'crashed': true,
          if (anr?['main_state'] is String) 'state': anr!['main_state'],
          'frames': frames,
        },
    ],
    sources: [
      'android_exit_info',
      if (anr != null) 'anr_trace',
      if (trace == 'parse_failed') 'trace_parse_failed',
    ],
    process: process,
    attachments: anr?['text'] is String
        ? <String, Object?>{'anr_trace': anr!['text']}
        : const {},
  );
}

// ---- native handled (PrayerDiagnostics) -----------------------------------

NativeEventOut _handledEvent(NativeRecord record, NativeMapContext context) {
  final json = record.json!;
  final base = _base(json, context);
  final tag = (json['tag'] as String?) ?? 'native_handled';
  final exception = _map(json['exception']);
  final type = (exception?['type'] as String?) ?? 'none';
  final frames = _jvmFrames(exception?['frames']);
  final firstLine = _firstLine(exception?['message'] as String?);
  final unlocked = json['user_unlocked'];
  final uptime = json['uptime_ms'];
  final extra = _map(json['extra']);
  return _envelope(
    primaryFile: record.file,
    files: [record.file],
    base: base,
    context: context,
    kind: EventKind.nativeHandled,
    severity: Severity.handled,
    type: tag,
    fingerprintType: '$tag:$type',
    fingerprintFrames: _keyFrames(frames, preferInApp: true),
    title: exception == null
        ? tag
        : (firstLine.isEmpty ? '$tag: $type' : '$tag: $type: $firstLine'),
    culprit: _jvmCulprit(frames),
    exception: exception == null
        ? <String, Object?>{
            'type': tag,
            'message': null,
            'mechanism': 'native_handled',
            'causes': const <String>[],
            'chain': const <Object?>[],
          }
        : _jvmException(exception, 'native_handled'),
    threads: [
      if (frames.isNotEmpty)
        <String, Object?>{
          'name': json['thread'] ?? 'unknown',
          'crashed': false,
          'main': json['main_thread'] == true,
          'frames': frames,
        },
    ],
    sources: const ['native_handler'],
    handledContext: <String, Object?>{
      'reason': tag,
      if (extra != null && extra.isNotEmpty) 'extra': extra,
    },
    uptimeMs: uptime is int ? uptime : null,
    directBoot: unlocked is bool ? !unlocked : null,
  );
}

// ---------------------------------------------------------------------------
// iOS/macOS records (plan Phase 5 item 2)
// ---------------------------------------------------------------------------

/// Pairs an NSException with its MetricKit crash across launches. A pending
/// write can reserve a partner, but only a confirmed write justifies an ack.
/// The name and reason are represented by their hash.
class NsExceptionMemo {
  const NsExceptionMemo({
    required this.key,
    required this.at,
    this.build,
    this.pid,
    this.sessionId,
    this.executable,
    this.consumedBy,
    this.pendingWrite = false,
    this.standalone = false,
    this.competingFiles = const {},
    this.eventFile,
    this.rememberedAt,
  });

  final String key;
  final DateTime at;
  final int? build;
  final int? pid;
  final String? sessionId;
  final String? executable;

  /// The only MetricKit crash (`<mx file>#crash<index>`) paired with this
  /// record, including while a failed merged write waits for retry.
  final String? consumedBy;
  final bool pendingWrite;

  /// An observed ambiguity survives a retry with only one candidate visible.
  final bool standalone;

  /// Transient dependencies on saving this decision before native ack.
  final Set<String> competingFiles;

  /// When this record first reserved space in the memo store. MetricKit can
  /// deliver an old crash today: its crash time still drives matching, while
  /// its pairing must survive the next three days of partial reads.
  final DateTime? rememberedAt;

  /// Set only by the mapper for a fresh NSException envelope. Its native
  /// source file identifies that envelope's write result in the reporter.
  /// The filename is unnecessary in the persisted memo.
  final String? eventFile;

  /// Equal exceptions in two processes can be recorded in the same millisecond.
  String get id => '$key@${at.millisecondsSinceEpoch}/$pid/$build';

  // Older readers index pairs by consumed_by. A unique non-MetricKit ref
  // lets them drain each MX crash and keep an unwritten exception pending.
  static const _standalonePrefix = 'standalone:';

  NsExceptionMemo copyWith({
    String? consumedBy,
    bool? pendingWrite,
    bool? standalone,
    Set<String> competingFiles = const {},
    String? eventFile,
    DateTime? rememberedAt,
  }) => NsExceptionMemo(
    key: key,
    at: at,
    build: build,
    pid: pid,
    sessionId: sessionId,
    executable: executable,
    eventFile: eventFile,
    consumedBy: consumedBy ?? this.consumedBy,
    pendingWrite: pendingWrite ?? this.pendingWrite,
    standalone: standalone ?? this.standalone,
    competingFiles: competingFiles,
    rememberedAt: rememberedAt ?? this.rememberedAt,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'key': key,
    'at': at.millisecondsSinceEpoch,
    if (standalone) 'standalone': true,
    if (build != null) 'build': build,
    if (pid != null) 'pid': pid,
    if (sessionId != null) 'session_id': sessionId,
    if (executable != null) 'executable': executable,
    if (consumedBy != null)
      'consumed_by': consumedBy
    else if (standalone)
      'consumed_by': '$_standalonePrefix$id',
    if (rememberedAt != null)
      'remembered_at': rememberedAt!.millisecondsSinceEpoch,
  };

  static NsExceptionMemo? tryParse(Object? raw, {bool pendingWrite = false}) {
    if (raw is! Map) return null;
    final key = raw['key'];
    final at = raw['at'];
    if (key is! String || key.length != 40 || at is! int) return null;
    final build = raw['build'];
    final pid = raw['pid'];
    final ref = raw['consumed_by'];
    final consumedBy = ref is String && ref.length <= 160 ? ref : null;
    // An older writer can retain the marker and drop the standalone field.
    final standaloneRef = consumedBy?.startsWith(_standalonePrefix) ?? false;
    final rememberedAt = raw['remembered_at'];
    return NsExceptionMemo(
      key: key,
      at: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
      build: build is int ? build : null,
      pid: pid is int ? pid : null,
      sessionId: _stringOf(raw['session_id']),
      executable: _stringOf(raw['executable']),
      consumedBy: standaloneRef ? null : consumedBy,
      pendingWrite: pendingWrite,
      standalone: raw['standalone'] == true || standaloneRef,
      rememberedAt: rememberedAt is int
          ? DateTime.fromMillisecondsSinceEpoch(rememberedAt, isUtc: true)
          : null,
    );
  }
}

/// What an NSException and a MetricKit `exceptionReason` (iOS 17+, macOS
/// 14+) have in common: the exception name and the reason text (MetricKit's
/// `composedMessage`), compared on the first 200 characters.
String nsExceptionKey(String name, String reason) {
  final text = reason.trim();
  final head = text.length > 200 ? text.substring(0, 200) : text;
  return sha1.convert(utf8.encode('${name.trim()}\n$head')).toString();
}

/// Which session a MetricKit record belongs to. It has a time range, not a
/// time, and a pid only on iOS 17+/macOS 14+:
/// 1. the session the run's process state names (found by pid);
/// 2. with a pid: the newest session with that pid that was alive in the
///    range;
/// 3. without one (iOS 15/16, macOS 12/13), for a crash: the only *suspect*
///    session alive in the range (last lifecycle `resumed`, no clean exit,
///    not examined yet), which is the one that can have died in front. If
///    there is no suspect at all, the only one that didn't quit cleanly. For
///    a hang: the only session alive in the range. Two or more is
///    ambiguous: no match.
SessionMatch? matchAppleSession({
  required int? pid,
  required DateTime begin,
  required DateTime end,
  String? summarySessionId,
  required List<SessionRecord> sessions,
  String? currentSessionId,
  bool fatal = true,
}) {
  final candidates = [
    for (final session in sessions)
      if (session.sessionId != currentSessionId && !session.background) session,
  ];
  if (summarySessionId != null) {
    for (final session in candidates) {
      if (session.sessionId == summarySessionId) {
        return SessionMatch(session, 'process_summary');
      }
    }
  }
  final alive = [
    for (final session in candidates)
      if (_aliveIn(session, begin, end)) session,
  ];
  if (pid != null) {
    SessionRecord? newest;
    for (final session in alive) {
      if (session.pid != pid) continue;
      if (newest == null || session.startedAt.isAfter(newest.startedAt)) {
        newest = session;
      }
    }
    return newest == null ? null : SessionMatch(newest, 'pid');
  }
  if (fatal) {
    final suspects = alive.where(_isSuspect).toList();
    if (suspects.isNotEmpty) {
      return suspects.length == 1
          ? SessionMatch(suspects.single, 'time_window')
          : null;
    }
  }
  final pool = [
    for (final session in alive)
      if (!fatal || !session.cleanExit) session,
  ];
  return pool.length == 1 ? SessionMatch(pool.single, 'time_window') : null;
}

/// Alive in a MetricKit time range: started before its end and written to
/// (plus a minute) after its begin, with 5 s of clock skew.
bool _aliveIn(SessionRecord session, DateTime begin, DateTime end) {
  const skew = Duration(seconds: 5);
  const grace = Duration(seconds: 60);
  return !session.startedAt.isAfter(end.add(skew)) &&
      !session.updatedAt.add(grace).isBefore(begin.subtract(skew));
}

/// A session the unclean-exit heuristic could still flag: ended in front,
/// no clean exit, not examined.
bool _isSuspect(SessionRecord session) =>
    !session.background &&
    !session.examined &&
    !session.cleanExit &&
    session.lifecycle == 'resumed';

/// The suspect sessions (see [matchAppleSession]) alive in the range of a
/// pid-less fatal MetricKit crash that matched none of them: one of them probably is
/// that crash, so the heuristic must not call any of them an `oom`.
List<String> appleCrashWindowSessions({
  required DateTime begin,
  required DateTime end,
  required List<SessionRecord> sessions,
  String? currentSessionId,
}) => [
  for (final session in sessions)
    if (session.sessionId != currentSessionId &&
        _isSuspect(session) &&
        _aliveIn(session, begin, end))
      session.sessionId,
];

/// MetricKit app exit metrics (a daily aggregate) → `exit_counts`, keyed
/// `mx_<fg|bg>_<reason>[@<build>]`. Non-zero counts only. The build is left
/// off when the payload spans an app update.
Map<String, int> appleExitCounts(Map<String, Object?> record) {
  final out = <String, int>{};
  final metrics =
      _map(record['applicationExitMetrics']) ??
      _map(_map(record['payload'])?['applicationExitMetrics']);
  if (metrics == null) return out;
  final build = record['multiple_versions'] == true
      ? null
      : _intOf(record['app_build']);
  final suffix = build == null ? '' : '@$build';
  for (final (prefix, key) in const [
    ('fg', 'foregroundExitData'),
    ('bg', 'backgroundExitData'),
  ]) {
    final data = _map(metrics[key]);
    if (data == null) continue;
    for (final entry in _appleExitNames.entries) {
      final value = _intOf(data[entry.key]);
      if (value == null || value <= 0) continue;
      final name = 'mx_${prefix}_${entry.value}$suffix';
      out[name] = (out[name] ?? 0) + value;
    }
  }
  return out;
}

const Map<String, String> _appleExitNames = {
  'cumulativeNormalAppExitCount': 'normal',
  'cumulativeMemoryResourceLimitExitCount': 'memory_limit',
  'cumulativeCPUResourceLimitExitCount': 'cpu_limit',
  'cumulativeMemoryPressureExitCount': 'memory_pressure',
  'cumulativeBadAccessExitCount': 'bad_access',
  'cumulativeAbnormalExitCount': 'abnormal',
  'cumulativeIllegalInstructionExitCount': 'illegal_instruction',
  'cumulativeAppWatchdogExitCount': 'watchdog',
  'cumulativeSuspendedWithLockedFileExitCount': 'locked_file',
  'cumulativeBackgroundTaskAssertionTimeoutExitCount': 'task_timeout',
  'cumulativeBackgroundURLSessionCompletionTimeoutExitCount':
      'url_session_timeout',
  'cumulativeBackgroundFetchCompletionTimeoutExitCount': 'fetch_timeout',
};

/// `<mach/exception_types.h>`.
const Map<int, String> _machExceptions = {
  1: 'EXC_BAD_ACCESS',
  2: 'EXC_BAD_INSTRUCTION',
  3: 'EXC_ARITHMETIC',
  4: 'EXC_EMULATION',
  5: 'EXC_SOFTWARE',
  6: 'EXC_BREAKPOINT',
  7: 'EXC_SYSCALL',
  8: 'EXC_MACH_SYSCALL',
  9: 'EXC_RPC_ALERT',
  10: 'EXC_CRASH',
  11: 'EXC_RESOURCE',
  12: 'EXC_GUARD',
  13: 'EXC_CORPSE_NOTIFY',
};

/// Darwin signal numbers (7, 10 and 12 differ from Linux).
const Map<int, String> _darwinSignals = {
  1: 'SIGHUP',
  2: 'SIGINT',
  3: 'SIGQUIT',
  4: 'SIGILL',
  5: 'SIGTRAP',
  6: 'SIGABRT',
  7: 'SIGEMT',
  8: 'SIGFPE',
  9: 'SIGKILL',
  10: 'SIGBUS',
  11: 'SIGSEGV',
  12: 'SIGSYS',
  13: 'SIGPIPE',
  14: 'SIGALRM',
  15: 'SIGTERM',
};

/// `abort()` plumbing, left out of an abort's fingerprint (section 4.3).
const Set<String> _abortModules = {
  'libsystem_kernel.dylib',
  'libsystem_pthread.dylib',
  'libsystem_c.dylib',
  'libc++abi.dylib',
  'libobjc.A.dylib',
};

/// The throw machinery at the top of every NSException stack.
const Set<String> _throwFunctions = {
  '__exceptionPreprocess',
  'objc_exception_throw',
  'objc_exception_rethrow',
  '_objc_terminate',
};

bool _isThrowFrame(Map<String, Object?> frame) {
  final function = frame['function'];
  if (function is! String) return false;
  return _throwFunctions.contains(function) ||
      function.startsWith('-[NSException ') ||
      function.startsWith('+[NSException ');
}

int? _intOf(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

String? _stringOf(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;

/// A string as it is (empty allowed), or `null`. Native records are read
/// with type checks only: a malformed field must not stop the collect.
String? _textOf(Object? value) => value is String ? value : null;

List<Object?> _listOf(Object? value) =>
    value is List ? value : const <Object?>[];

String _hex(int value) => '0x${value.toRadixString(16)}';

bool _appleInApp(String module, String? executable) =>
    module == 'App' || (executable != null && module == executable);

/// `module!function`, or `module+0xoffset` for an unsymbolicated frame.
String _appleWhere(Map<String, Object?> frame) {
  final function = frame['function'];
  if (function is String) return '${frame['module']}!$function';
  final offset = frame['offset'];
  return offset is int
      ? '${frame['module']}+${_hex(offset)}'
      : '${frame['module']}';
}

/// The fingerprint frames (section 4.3, Apple): the first three frames of
/// the attributed thread as `binary+offset` (or the symbol name when the
/// record has one), after the [skipModules] plumbing.
List<DiagnosticFrame> _appleKeyFrames(
  List<Map<String, Object?>> frames, {
  Set<String> skipModules = const {},
  bool skipThrow = false,
}) {
  final kept = [
    for (final frame in frames)
      if (!skipModules.contains(frame['module']) &&
          !(skipThrow && _isThrowFrame(frame)))
        frame,
  ];
  return [
    for (final frame in kept.isEmpty ? frames : kept)
      DiagnosticFrame(
        module: frame['module'] as String?,
        function:
            (frame['function'] as String?) ??
            (frame['offset'] is int
                ? '+${_hex(frame['offset'] as int)}'
                : null),
      ),
  ];
}

class _AppleRecords {
  final unreadExceptions = <({int pid, int at})>[];
  final List<NativeRecord> exceptions = <NativeRecord>[];
  final List<NativeRecord> diagnostics = <NativeRecord>[];
  final List<NativeRecord> metrics = <NativeRecord>[];

  bool get isEmpty =>
      exceptions.isEmpty && diagnostics.isEmpty && metrics.isEmpty;
}

class _AppleMapped {
  final List<NativeEventOut> events = <NativeEventOut>[];
  final List<String> unreadable = <String>[];
  final Map<String, Map<String, int>> exitCounts = <String, Map<String, int>>{};
  final List<String> countFiles = <String>[];
  final List<String> absorbedFiles = <String>[];
  final Set<String> deferredFiles = <String>{};
  final List<String> unrecognized = <String>[];
  final List<NsExceptionMemo> memos = <NsExceptionMemo>[];
  final Set<String> crashWindows = <String>{};

  void count(String file, String name, int by) {
    final counts = exitCounts[file] ??= <String, int>{};
    counts[name] = (counts[name] ?? 0) + by;
  }
}

/// macOS: an exception AppKit caught on the main thread and reported
/// (`-[NSApplication reportException:]`); the app kept running.
bool _isAppKitCaught(Map<String, Object?> json) => json['caught'] == 'appkit';

/// One MetricKit diagnostic (`crash` or `hang`) inside an `mx-*.json` file.
/// [meta] holds the typed values native read from the Swift objects
/// (`applicationVersion`, `metaData.applicationBuildVersion`, `pid`, ...);
/// they win over the JSON, whose key names are Apple's to change.
class _MxDiag {
  _MxDiag({
    required this.file,
    required this.kind,
    required this.index,
    required this.diag,
    required this.meta,
    required this.begin,
    required this.end,
    this.executable,
    this.hash,
  });

  final String file;
  final String kind;
  final int index;
  final Map<String, Object?> diag;
  final Map<String, Object?> meta;
  final DateTime begin;
  final DateTime end;
  final String? executable;
  final String? hash;

  /// Set when this crash has an NSException partner, including a pending one.
  bool merged = false;

  /// Names this diagnostic for [NsExceptionMemo.consumedBy].
  String get ref => '$file#$kind$index';

  Map<String, Object?> get _dm =>
      _map(diag['diagnosticMetaData']) ?? const <String, Object?>{};

  String? get version =>
      _stringOf(meta['app_version']) ??
      _stringOf(_dm['appVersion']) ??
      _stringOf(_dm['applicationVersion']);

  int? get build =>
      _intOf(meta['app_build']) ??
      _intOf(_dm['appBuildVersion']) ??
      _intOf(_dm['applicationBuildVersion']);

  int? get pid {
    final value = _intOf(meta['pid']) ?? _intOf(_dm['pid']);
    return value != null && value > 0 ? value : null;
  }

  int? get exceptionType =>
      _intOf(meta['exception_type']) ?? _intOf(_dm['exceptionType']);
  int? get exceptionCode =>
      _intOf(meta['exception_code']) ?? _intOf(_dm['exceptionCode']);
  int? get signal => _intOf(meta['signal']) ?? _intOf(_dm['signal']);
  String? get terminationReason {
    final text =
        _stringOf(meta['termination_reason']) ??
        _stringOf(_dm['terminationReason']);
    return text;
  }

  bool get watchdog =>
      terminationReason?.toLowerCase().contains('0x8badf00d') ?? false;

  /// A crash an uncaught NSException ends in (`abort()`: SIGABRT).
  bool get isAbort =>
      !watchdog && (signal == 6 || (signal == null && exceptionType == 10));

  /// iOS 17+/macOS 14+: the Objective-C exception behind the crash.
  ({String name, String message, String? className})? get objcException {
    final typed = _map(meta['exception_reason']);
    final json =
        _map(_dm['exceptionReason']) ?? _map(_dm['objectiveCexceptionReason']);
    final name =
        _stringOf(typed?['exception_name']) ??
        _stringOf(json?['exceptionName']);
    if (name == null) return null;
    return (
      name: name,
      message:
          _textOf(typed?['composed_message']) ??
          _textOf(json?['composedMessage']) ??
          '',
      // The raw text: [nsExceptionKey] compares it with the record's.
      className:
          _stringOf(typed?['class_name']) ?? _stringOf(json?['className']),
    );
  }

  int? get hangMs {
    final typed = _intOf(meta['hang_ms']);
    if (typed != null) return typed;
    final text = _dm['hangDuration'];
    if (text is! String) return null;
    final match = RegExp(
      r'([\d.,]+)\s*(ms|sec|s|min)',
    ).firstMatch(text.replaceAll(',', ''));
    if (match == null) return null;
    final value = double.tryParse(match.group(1)!);
    if (value == null) return null;
    final unit = match.group(2);
    final ms = unit == 'ms'
        ? value
        : (unit == 'min' ? value * 60000 : value * 1000);
    return ms.round();
  }

  Map<String, Object?> get info => <String, Object?>{
    if (hash != null) 'payload_hash': hash,
    'window_begin': begin.toUtc().toIso8601String(),
    'window_end': end.toUtc().toIso8601String(),
    if (_stringOf(meta['os_version'] ?? _dm['osVersion']) case final os?)
      'os_version': os,
    if (_stringOf(meta['device_type'] ?? _dm['deviceType']) case final type?)
      'device_type': type,
    if (_stringOf(meta['arch'] ?? _dm['platformArchitecture']) case final arch?)
      'arch': arch,
    // iOS 17+/macOS 14+: `MXMetaData.isTestFlightApp`.
    if (meta['testflight'] is bool) 'testflight': meta['testflight'],
    if (exceptionType != null) 'exception_type': exceptionType,
    if (exceptionCode != null) 'exception_code': exceptionCode,
    if (signal != null) 'signal': signal,
    if (terminationReason != null) 'termination_reason': terminationReason,
    if (_stringOf(_dm['virtualMemoryRegionInfo']) case final region?)
      'virtual_memory_region_info': capText(region, 2048),
  };
}

/// One thread's frames: `callStackRootFrames` is the top of the stack and
/// each `subFrames` the caller below it.
List<Map<String, Object?>> _mxThreadFrames(
  Map<String, Object?> stack,
  String? executable,
  int limit,
) {
  final out = <Map<String, Object?>>[];
  var level = stack['callStackRootFrames'];
  while (level is List && level.isNotEmpty && out.length < limit) {
    final frame = level.first;
    if (frame is! Map) break;
    final module = frame['binaryName'] is String
        ? frame['binaryName'] as String
        : '?';
    final offset = _intOf(frame['offsetIntoBinaryTextSegment']);
    final address = _intOf(frame['address']);
    out.add(<String, Object?>{
      'module': module,
      if (frame['binaryUUID'] is String) 'uuid': frame['binaryUUID'],
      'offset': ?offset,
      if (address != null) 'address': _hex(address),
      'in_app': _appleInApp(module, executable),
    });
    level = frame['subFrames'];
  }
  return out;
}

/// The attributed thread first (`crashed: true`), then the others (16
/// frames each), at most 32 threads (section 4.5).
List<Map<String, Object?>> _mxThreads(_MxDiag d, {bool othersOnly = false}) {
  final tree = _map(d.diag['callStackTree']);
  final stacks = _maps(tree?['callStacks']);
  if (stacks.isEmpty) return const [];
  var attributed = stacks.indexWhere((s) => s['threadAttributed'] == true);
  if (attributed < 0) attributed = 0;
  final out = <Map<String, Object?>>[];
  if (!othersOnly) {
    out.add(<String, Object?>{
      'name': 'thread $attributed',
      'crashed': true,
      'frames': _mxThreadFrames(stacks[attributed], d.executable, 64),
    });
  }
  for (var i = 0; i < stacks.length && out.length < 32; i++) {
    if (i == attributed) continue;
    out.add(<String, Object?>{
      'name': 'thread $i',
      'crashed': false,
      'frames': _mxThreadFrames(stacks[i], d.executable, 16),
    });
  }
  return out;
}

_Base _mxBase(_MxDiag d, NativeMapContext context, {required bool fatal}) {
  final pid = d.pid;
  NativeProcessState? state;
  if (pid != null) {
    for (final candidate in context.processStates) {
      if (candidate.pid == pid) state = candidate;
    }
  }
  final summary = state?.summary;
  final match = matchAppleSession(
    pid: pid,
    begin: d.begin,
    end: d.end,
    summarySessionId: state?.sessionId,
    sessions: context.sessions,
    currentSessionId: context.currentSessionId,
    fatal: fatal,
  );
  final json = <String, Object?>{
    'pid': pid,
    'timestamp': d.end.millisecondsSinceEpoch,
    if (d.build != null) 'version_code': d.build,
    if (d.version != null) 'version_name': d.version,
  };
  return _Base(
    json: json,
    occurredAt: d.end,
    summary: summary == null || summary.isEmpty ? null : summary,
    match: match,
    attribution: _attribute(json, summary, match?.session, context),
  );
}

/// MetricKit can report both endpoints at the start of the crash minute.
bool _isMinuteWindow(_MxDiag d) =>
    d.begin == d.end &&
    d.end.millisecondsSinceEpoch % Duration.millisecondsPerMinute == 0;

bool _mergeable(_MxDiag d, NsExceptionMemo memo) {
  if (d.build != null && memo.build != null && d.build != memo.build) {
    return false;
  }
  if (d.pid != null && memo.pid != null && d.pid != memo.pid) return false;
  if (memo.executable != null &&
      d.executable != null &&
      memo.executable != d.executable) {
    return false;
  }
  final objc = d.objcException;
  if (objc != null) {
    if (d.watchdog ||
        (d.signal != null && d.signal != 6) ||
        nsExceptionKey(objc.name, objc.message) != memo.key) {
      return false;
    }
  } else if (!d.isAbort || (d.pid != null && d.pid != memo.pid)) {
    return false;
  }
  return _fitsExceptionTime(
    d,
    memo.at.millisecondsSinceEpoch,
    minute:
        d.pid != null &&
        d.pid == memo.pid &&
        d.build != null &&
        d.build == memo.build,
  );
}

bool _fitsExceptionTime(_MxDiag d, int at, {required bool minute}) {
  final begin = d.begin.millisecondsSinceEpoch;
  final end = d.end.millisecondsSinceEpoch;
  const slack = 10000;
  return (at >= begin - slack && at <= end + slack) ||
      (minute &&
          _isMinuteWindow(d) &&
          at >= begin &&
          at < end + Duration.millisecondsPerMinute);
}

bool _mayBeUnreadPartner(_MxDiag d, ({int pid, int at}) hint) {
  if (d.watchdog || (d.signal != null && d.signal != 6)) return false;
  if (!d.isAbort && d.objcException == null) return false;
  if (d.pid != null && d.pid != hint.pid) return false;
  // The native filename supplies the PID and time, never an assumed build.
  return _fitsExceptionTime(
    d,
    hint.at,
    minute: d.pid == hint.pid && d.build != null,
  );
}

enum _AppleRunMatch { compatible, uncertain, excluded }

/// A PID belongs to at most one process at a time. A known start between
/// the exception and the entire diagnostic window rules out that candidate,
/// even if it falls inside the clock-skew allowance.
_AppleRunMatch _historicalRun(
  _MxDiag d,
  NsExceptionMemo memo,
  NativeMapContext context,
) {
  if (d.pid == null) return _AppleRunMatch.compatible;
  final end = _isMinuteWindow(d)
      ? d.end.add(const Duration(milliseconds: 59999))
      : d.end;
  final history = context.processStates.where((state) => state.pid == d.pid);
  DateTime? startAtBegin;
  for (final state in history) {
    final start = state.startedAt;
    if (start == null) continue;
    if (!start.isAfter(d.begin)) {
      if (memo.at.isBefore(start)) return _AppleRunMatch.excluded;
      if (startAtBegin == null || start.isAfter(startAtBegin)) {
        startAtBegin = start;
      }
    } else if (start.isAfter(end) && !memo.at.isBefore(start)) {
      return _AppleRunMatch.excluded;
    }
  }

  final earliestUpdate = d.begin.subtract(const Duration(minutes: 1));
  final currentStart = startAtBegin;
  // Runs before the last known PID reuse have already ended at window begin.
  final states = history.where(
    (state) =>
        (d.build == null || state.build == null || d.build == state.build) &&
        state.startedAt?.isAfter(end) != true &&
        (currentStart == null ||
            (state.startedAt ?? state.updatedAt)?.isBefore(currentStart) !=
                true) &&
        state.updatedAt?.isBefore(earliestUpdate) != true,
  );
  final starts = {
    for (final state in states)
      if (state.startedAt case final start?) start,
  };
  final sessions = {
    for (final state in states)
      if (state.sessionId case final id?) id,
    for (final session in context.sessions)
      if (session.pid == d.pid &&
          (d.build == null ||
              session.build == null ||
              d.build == session.build) &&
          (currentStart == null || !session.startedAt.isBefore(currentStart)) &&
          _aliveIn(session, d.begin, end))
        session.sessionId,
  };
  if (starts.length > 1 ||
      starts.any((start) => start.isAfter(memo.at)) ||
      sessions.length > 1) {
    return _AppleRunMatch.uncertain;
  }
  if (sessions.isNotEmpty &&
      memo.sessionId != null &&
      !sessions.contains(memo.sessionId)) {
    return _AppleRunMatch.excluded;
  }
  return _AppleRunMatch.compatible;
}

_AppleMapped _mapApple(_AppleRecords apple, NativeMapContext context) {
  final out = _AppleMapped();

  final items = <NsExceptionMemo, NativeRecord>{};
  final caught = <NativeRecord>[];
  for (final record in apple.exceptions) {
    final json = record.json!;
    if (_isAppKitCaught(json)) {
      caught.add(record);
      continue;
    }
    final exception = _map(json['exception']) ?? const <String, Object?>{};
    final name = _stringOf(exception['name']) ?? 'NSException';
    final reason = _textOf(exception['reason']) ?? '';
    final summary = _map(json['process_state']);
    items[NsExceptionMemo(
          key: nsExceptionKey(name, reason),
          at: DateTime.fromMillisecondsSinceEpoch(
            json['timestamp'] as int,
            isUtc: true,
          ),
          build: _intOf(json['version_code']),
          pid: json['pid'] as int,
          sessionId: _stringOf(summary?['session_id']),
          executable: _stringOf(json['executable']),
        )] =
        record;
  }

  final crashes = <_MxDiag>[];
  final hangs = <_MxDiag>[];
  final recognized = <String>{};
  for (final record in apple.diagnostics) {
    final wrapper = record.json!;
    final beginMs = _intOf(wrapper['begin_ms']);
    final endMs = _intOf(wrapper['end_ms']);
    if (beginMs == null || endMs == null) {
      out.unreadable.add(record.file);
      continue;
    }
    final begin = DateTime.fromMillisecondsSinceEpoch(beginMs, isUtc: true);
    final end = DateTime.fromMillisecondsSinceEpoch(endMs, isUtc: true);
    final payload = _map(wrapper['payload']) ?? const <String, Object?>{};
    final metaAll = _map(wrapper['meta']) ?? const <String, Object?>{};
    List<_MxDiag> each(String kind, String key) {
      final list = _maps(payload[key]);
      final metas = _maps(metaAll[kind]);
      // Typed values line up with the JSON array by index; if the lengths
      // differ, the JSON alone is used. Without a payload (too large to
      // keep), the typed values alone.
      final aligned = list.isEmpty || list.length == metas.length;
      final count = list.isEmpty ? metas.length : list.length;
      if (count > 0) recognized.add(record.file);
      return [
        for (var i = 0; i < count; i++)
          _MxDiag(
            file: record.file,
            kind: kind,
            index: i,
            diag: i < list.length ? list[i] : const <String, Object?>{},
            meta: aligned && i < metas.length
                ? metas[i]
                : const <String, Object?>{},
            begin: begin,
            end: end,
            executable: _stringOf(wrapper['executable']),
            hash: _stringOf(wrapper['hash']),
          ),
      ];
    }

    crashes.addAll(each('crash', 'crashDiagnostics'));
    hangs.addAll(each('hang', 'hangDiagnostics'));
    // CPU and disk-write exceptions and slow launches are not crashes: they
    // are counted for the heartbeat (`exit_counts`), per build, and only
    // once their file is acknowledged.
    for (final (kind, key, name) in const [
      ('cpu', 'cpuExceptionDiagnostics', 'mx_cpu_exception'),
      ('disk', 'diskWriteExceptionDiagnostics', 'mx_disk_write_exception'),
      ('launch', 'appLaunchDiagnostics', 'mx_launch_diagnostic'),
    ]) {
      for (final d in each(kind, key)) {
        final build = d.build;
        out.count(record.file, build == null ? name : '$name@$build', 1);
      }
    }
  }

  // Honor an existing pair before matching a new NSException. If both
  // files survived a failed write or ack, reconstruct the same merged event.
  final partnerOf = <NsExceptionMemo, _MxDiag>{};
  final inBatch = {for (final item in items.keys) item.id: item};
  final pairsByRef = {
    for (final memo in context.recentExceptions)
      if (memo.consumedBy case final ref?) ref: memo,
  };
  final pairsById = {for (final memo in pairsByRef.values) memo.id: memo};
  final candidates = [
    for (final item in items.keys)
      if (!pairsById.containsKey(item.id)) item,
    for (final memo in context.recentExceptions)
      if (memo.consumedBy == null && !inBatch.containsKey(memo.id)) memo,
  ];
  final standaloneIds = {
    for (final memo in context.recentExceptions)
      if (memo.standalone) memo.id,
  };
  final singleCandidate = <_MxDiag, NsExceptionMemo>{};
  final waiting = <_MxDiag>{};
  final unread = apple.unreadExceptions.where(
    (hint) => !context.recentExceptions.any(
      (memo) =>
          memo.pid == hint.pid && memo.at.millisecondsSinceEpoch == hint.at,
    ),
  );
  final matches = <NsExceptionMemo, List<_MxDiag>>{};
  final competing = <NsExceptionMemo, Set<String>>{};
  for (final d in crashes) {
    final pair = pairsByRef[d.ref];
    if (pair != null) {
      final paired = inBatch[pair.id];
      if (paired != null) {
        partnerOf[paired] = d;
      } else if (pair.pendingWrite) {
        out.deferredFiles.add(d.file);
      }
      d.merged = true;
      continue;
    }
    final fits = <NsExceptionMemo, _AppleRunMatch>{};
    for (final memo in candidates) {
      if (!_mergeable(d, memo)) continue;
      final run = _historicalRun(d, memo, context);
      if (run == _AppleRunMatch.excluded) continue;
      fits[memo] = run;
      (matches[memo] ??= []).add(d);
    }
    if (unread.any((hint) => _mayBeUnreadPartner(d, hint))) {
      out.deferredFiles.add(d.file);
      waiting.add(d);
      d.merged = true;
    }
    if (fits.length == 1 &&
        fits.values.single == _AppleRunMatch.compatible &&
        (d.pid != null ||
            d.objcException != null ||
            crashes.where((c) => c.file == d.file && c.isAbort).length == 1)) {
      singleCandidate[d] = fits.keys.single;
    }
  }

  final incompleteSince = context.incompleteDiagnosticsSinceMs;
  final prolonged =
      incompleteSince != null &&
      context.capturedAt.millisecondsSinceEpoch - incompleteSince >=
          const Duration(days: 3).inMilliseconds;
  for (final entry in matches.entries) {
    final memo = entry.key;
    final d = entry.value.singleOrNull;
    if (d == null ||
        singleCandidate[d] != memo ||
        standaloneIds.contains(memo.id) ||
        prolonged) {
      // Re-reading only one participant after a failed standalone write
      // must not convert a known ambiguity into permission to absorb it.
      final files = {for (final crash in entry.value) crash.file};
      competing[memo] = files;
      if (!items.containsKey(memo) && !memo.standalone) {
        out.memos.add(memo.copyWith(standalone: true, competingFiles: files));
      }
      continue;
    }
    // An unavailable candidate may prove unrelated when we can read it.
    // Preserve the provisional match for reconsideration on that collection.
    if (waiting.contains(d)) continue;
    if (incompleteSince != null) {
      // An unread diagnostic has no PID or time in its filename. A unique
      // visible candidate may have a competitor in that file.
      d.merged = true;
      out.deferredFiles.add(d.file);
      continue;
    }
    if (items.containsKey(memo)) {
      partnerOf[memo] = d;
    } else {
      final used = memo.copyWith(consumedBy: d.ref);
      out.memos.add(used);
      if (used.pendingWrite) out.deferredFiles.add(d.file);
    }
    d.merged = true;
  }

  for (final entry in items.entries) {
    final item = entry.key;
    final record = entry.value;
    final partner = partnerOf[item];
    final pair = pairsById[item.id];
    if (partner == null && pair != null) {
      // A partial read must not write a standalone event over a merged one.
      if (pair.pendingWrite) {
        out.deferredFiles.add(record.file);
      } else {
        out.absorbedFiles.add(record.file);
      }
      continue;
    }
    out.events.add(_nsxEvent(record, partner, context));
    out.memos.add(
      item.copyWith(
        consumedBy: partner?.ref,
        eventFile: record.file,
        standalone:
            standaloneIds.contains(item.id) || competing.containsKey(item),
        competingFiles: competing[item] ?? const {},
      ),
    );
  }
  for (final record in caught) {
    out.events.add(_nsxEvent(record, null, context, appKitCaught: true));
  }
  for (final d in crashes) {
    if (d.merged) continue;
    final event = _mxCrashEvent(d, context);
    out.events.add(event);
    if (event.match == null && d.pid == null) {
      out.crashWindows.addAll(
        appleCrashWindowSessions(
          begin: d.begin,
          end: d.end,
          sessions: context.sessions,
          currentSessionId: context.currentSessionId,
        ),
      );
    }
  }
  for (final d in hangs) {
    out.events.add(_mxHangEvent(d, context));
  }

  for (final record in apple.metrics) {
    appleExitCounts(
      record.json!,
    ).forEach((name, by) => out.count(record.file, name, by));
    out.countFiles.add(record.file);
  }
  final used = <String>{for (final event in out.events) ...event.files};
  for (final record in apple.diagnostics) {
    final file = record.file;
    if (used.contains(file) ||
        out.deferredFiles.contains(file) ||
        out.unreadable.contains(file)) {
      continue;
    }
    if (!recognized.contains(file)) {
      out.unrecognized.add(file);
    } else if (out.exitCounts.containsKey(file)) {
      out.countFiles.add(file);
    } else {
      out.absorbedFiles.add(file);
    }
  }
  return out;
}

/// Frames from the return addresses, located in the recorded binary images
/// (`offset` from the image's load address, the same as MetricKit's
/// `offsetIntoBinaryTextSegment`), named from `callStackSymbols` when the
/// symbol is real.
List<Map<String, Object?>> _nsxFrames(Map<String, Object?> json) {
  final executable = _stringOf(json['executable']);
  final images = _maps(json['binary_images']);
  final symbols = [
    for (final item in _listOf(json['call_stack_symbols']))
      item is String ? item : '',
  ];
  final addresses = [
    for (final item in _listOf(json['call_stack_return_addresses']))
      ?_intOf(item),
  ];
  final pattern = RegExp(r'^\s*\d+\s+(\S+)\s+0x[0-9a-fA-F]+\s+(.*?)\s*$');
  final out = <Map<String, Object?>>[];
  for (var i = 0; i < addresses.length && i < 64; i++) {
    final address = addresses[i];
    Map<String, Object?>? image;
    for (final candidate in images) {
      final load = _intOf(candidate['load_address']);
      final size = _intOf(candidate['size']);
      if (load == null || size == null || size <= 0) continue;
      if (address >= load && address < load + size) {
        image = candidate;
        break;
      }
    }
    final line = i < symbols.length ? pattern.firstMatch(symbols[i]) : null;
    final module = _stringOf(image?['name']) ?? line?.group(1) ?? '?';
    String? function = line?.group(2)?.replaceFirst(RegExp(r'\s\+\s\d+$'), '');
    if (function != null &&
        (function.isEmpty ||
            function == module ||
            function == '<redacted>' ||
            function.startsWith('0x'))) {
      function = null;
    }
    final load = _intOf(image?['load_address']);
    out.add(<String, Object?>{
      'module': module,
      if (_stringOf(image?['uuid']) case final uuid?) 'uuid': uuid,
      if (load != null) 'offset': address - load,
      'address': _hex(address),
      'function': ?function,
      'in_app': _appleInApp(module, executable),
    });
  }
  return out;
}

/// An uncaught NSException (fatal; [partner] is its MetricKit crash), or,
/// with [appKitCaught], one AppKit caught and reported on macOS: severity
/// `error`, tag `appkit_caught`, and the session goes on (not session-ending,
/// no crash credit, never merged with a MetricKit crash).
NativeEventOut _nsxEvent(
  NativeRecord record,
  _MxDiag? partner,
  NativeMapContext context, {
  bool appKitCaught = false,
}) {
  final json = record.json!;
  final base = _base(json, context);
  final exception = _map(json['exception']) ?? const <String, Object?>{};
  final type = _stringOf(exception['name']) ?? 'NSException';
  final reason = _textOf(exception['reason']) ?? '';
  final frames = _nsxFrames(json);
  final key = _appleKeyFrames(frames, skipThrow: true);
  final top = frames.where((f) => !_isThrowFrame(f)).firstOrNull;
  final firstLine = _firstLine(reason);
  final keys = [
    for (final item in _listOf(exception['user_info_keys']))
      if (item is String) item,
  ];
  final uptime = json['uptime_ms'];
  return _envelope(
    primaryFile: record.file,
    files: [record.file, if (partner != null) partner.file],
    base: base,
    context: context,
    kind: EventKind.nsException,
    severity: appKitCaught ? Severity.error : Severity.fatal,
    type: type,
    fingerprintType: type,
    fingerprintFrames: key,
    title: firstLine.isEmpty ? type : '$type: $firstLine',
    culprit: top == null ? null : _appleWhere(top),
    exception: <String, Object?>{
      'type': type,
      'message': capText(reason, kMaxMessageChars),
      'mechanism': appKitCaught
          ? 'appkit_report_exception'
          : 'uncaught_nsexception',
      if (keys.isNotEmpty) 'user_info_keys': keys,
      if (partner != null) ...{
        'termination_reason': partner.terminationReason,
        if (partner.signal != null)
          'signal': <String, Object?>{
            'number': partner.signal,
            'name': _darwinSignals[partner.signal],
          },
        if (partner.exceptionType != null)
          'mach_exception': <String, Object?>{
            'type': partner.exceptionType,
            'name': _machExceptions[partner.exceptionType],
            'code': partner.exceptionCode,
          },
      },
      'causes': const <String>[],
      'chain': const <Object?>[],
    },
    threads: [
      <String, Object?>{
        'name': json['thread'] ?? 'unknown',
        'crashed': true,
        'main': json['main_thread'] == true,
        'frames': frames,
      },
      if (partner != null) ..._mxThreads(partner, othersOnly: true).take(31),
    ],
    sources: [
      appKitCaught ? 'appkit_report_exception' : 'ns_exception_handler',
      if (partner != null) 'metrickit',
    ],
    attachments: <String, Object?>{
      'binary_images': [
        for (final image in _maps(json['binary_images']))
          <String, Object?>{
            'name': image['name'],
            if (image['uuid'] is String) 'uuid': image['uuid'],
            if (_intOf(image['load_address']) case final load?)
              'load_address': _hex(load),
            if (_intOf(image['size']) case final size?) 'size': size,
            if (image['arch'] is String) 'arch': image['arch'],
          },
      ],
      if (partner != null) 'metrickit': partner.info,
    },
    uptimeMs: uptime is int ? uptime : null,
    tags: appKitCaught ? const ['appkit_caught'] : const <String>[],
    nonFatal: appKitCaught,
  );
}

NativeEventOut _mxCrashEvent(_MxDiag d, NativeMapContext context) {
  final base = _mxBase(d, context, fatal: true);
  final watchdog = d.watchdog;
  final type = d.exceptionType;
  final signal = d.signal;
  final exc = type == null ? null : (_machExceptions[type] ?? 'EXC_$type');
  final sig = signal == null
      ? null
      : (_darwinSignals[signal] ?? 'SIGNAL_$signal');
  final name = exc ?? sig ?? 'NativeCrash';
  final label = watchdog
      ? 'Watchdog (0x8badf00d)'
      : (exc != null && sig != null ? '$exc ($sig)' : name);
  final threads = _mxThreads(d);
  final crashedFrames = threads.isEmpty
      ? const <Map<String, Object?>>[]
      : (threads.first['frames'] as List).cast<Map<String, Object?>>();
  final skip = d.isAbort ? _abortModules : const <String>{};
  final key = _appleKeyFrames(crashedFrames, skipModules: skip);
  final top =
      crashedFrames.where((f) => !skip.contains(f['module'])).firstOrNull ??
      crashedFrames.firstOrNull;
  final objc = d.objcException;
  return _envelope(
    primaryFile: '${d.file}#crash${d.index}',
    files: [d.file],
    base: base,
    context: context,
    kind: watchdog ? EventKind.watchdog : EventKind.nativeCrash,
    severity: Severity.fatal,
    type: name,
    fingerprintType: watchdog
        ? 'watchdog 0x8badf00d'
        : [?exc, ?sig].join(' ').ifEmpty('NativeCrash'),
    fingerprintFrames: key,
    title: top == null ? label : '$label in ${_appleWhere(top)}',
    culprit: top == null ? null : _appleWhere(top),
    exception: <String, Object?>{
      'type': name,
      'message': capText(
        objc == null
            ? (d.terminationReason ?? '')
            : '${objc.name}: ${objc.message}',
        kMaxMessageChars,
      ),
      'mechanism': 'signal',
      if (signal != null)
        'signal': <String, Object?>{
          'number': signal,
          'name': sig,
          'code_name': null,
          'fault_address': null,
        },
      if (type != null)
        'mach_exception': <String, Object?>{
          'type': type,
          'name': exc,
          'code': d.exceptionCode,
        },
      'termination_reason': d.terminationReason,
      'abort_message': null,
      if (objc != null)
        'objc_exception': <String, Object?>{
          'name': objc.name,
          'message': capText(objc.message, kMaxMessageChars),
          'class_name': objc.className,
        },
      'causes': const <String>[],
      'chain': const <Object?>[],
    },
    threads: threads,
    sources: const ['metrickit'],
    attachments: <String, Object?>{'metrickit': d.info},
    occurredAtPrecision: 'window',
  );
}

NativeEventOut _mxHangEvent(_MxDiag d, NativeMapContext context) {
  final base = _mxBase(d, context, fatal: false);
  final threads = _mxThreads(d);
  final frames = threads.isEmpty
      ? const <Map<String, Object?>>[]
      : (threads.first['frames'] as List).cast<Map<String, Object?>>();
  const skip = {'libsystem_kernel.dylib'};
  final top =
      frames.where((f) => !skip.contains(f['module'])).firstOrNull ??
      frames.firstOrNull;
  final ms = d.hangMs;
  final duration = ms == null
      ? null
      : '${(ms / 1000).toStringAsFixed(ms < 10000 ? 1 : 0)} s';
  final label = duration == null ? 'Hang' : 'Hang $duration';
  return _envelope(
    primaryFile: '${d.file}#hang${d.index}',
    files: [d.file],
    base: base,
    context: context,
    kind: EventKind.hang,
    severity: Severity.hang,
    type: 'Hang',
    fingerprintType: 'Hang',
    fingerprintFrames: _appleKeyFrames(frames, skipModules: skip),
    title: top == null ? label : '$label in ${_appleWhere(top)}',
    culprit: top == null ? null : _appleWhere(top),
    exception: <String, Object?>{
      'type': 'Hang',
      'message': duration == null
          ? 'main thread hang'
          : 'main thread hang of $duration',
      'mechanism': 'hang',
      'hang_duration_ms': ms,
      'causes': const <String>[],
      'chain': const <Object?>[],
    },
    threads: threads,
    sources: const ['metrickit'],
    attachments: <String, Object?>{'metrickit': d.info},
    occurredAtPrecision: 'window',
  );
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

// ---------------------------------------------------------------------------
// Live device values for Dart events (plan Phase 4 item 7, section 4.1)
// ---------------------------------------------------------------------------

/// Adds the native snapshot's live values to a Dart event's `runtime` block:
/// available memory, the OS low-memory flag, thermal state, power saving and
/// free disk.
void mergeLiveDevice(
  Map<String, Object?> runtime,
  Map<String, Object?>? snapshot,
) {
  if (snapshot == null) return;
  final memory = <String, Object?>{
    ...?(runtime['memory'] is Map
        ? Map<String, Object?>.from(runtime['memory'] as Map)
        : null),
  };
  if (snapshot['mem_avail_mb'] is int) {
    memory['avail_mb'] = snapshot['mem_avail_mb'];
  }
  if (snapshot['low_memory'] == true) memory['low_memory'] = true;
  runtime['memory'] = memory;
  if (snapshot['thermal'] is String) runtime['thermal'] = snapshot['thermal'];
  if (snapshot['power_save'] is bool) {
    runtime['power_save'] = snapshot['power_save'];
  }
  if (snapshot['disk_free_mb'] is int) {
    runtime['disk_free_mb'] = snapshot['disk_free_mb'];
  }
}
