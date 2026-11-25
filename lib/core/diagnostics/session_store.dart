import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'atomic_file.dart';
import 'breadcrumbs.dart';

/// One run of the app, as written to `<diagnostics>/sessions/<id>.json`
/// (plan Phase 2 item 1). Everything in it is an enum, bool, int, a route name
/// or an already-scrubbed breadcrumb.
class SessionRecord {
  SessionRecord({
    required this.sessionId,
    required this.pid,
    required this.startedAt,
    required this.updatedAt,
    this.version,
    this.build,
    this.previousBuild,
    this.platform,
    this.channel,
    this.osBuild,
    this.bootTime,
    this.launchSource = 'unknown',
    this.lifecycle,
    this.route,
    this.routeStack = const [],
    this.breadcrumbs = const [],
    this.appState = const {},
    this.runtime = const {},
    this.debug = false,
    this.debuggerAttached,
    this.cleanExit = false,
    this.examined = false,
    this.verdict,
    this.background = false,
    this.deferredBy,
  });

  static const int schema = 1;

  final String sessionId;
  final int pid;
  final DateTime startedAt;
  DateTime updatedAt;
  final String? version;
  final int? build;
  final int? previousBuild;
  final String? platform;
  final String? channel;

  /// `device.os_build`: an OS update changes it (not an OOM).
  final String? osBuild;

  /// Seconds-resolution boot time. `null` = unknown (native supplies it in
  /// steps 4 to 5b); the heuristic never flags on `null`.
  final DateTime? bootTime;

  String launchSource;
  String? lifecycle;
  String? route;
  List<String> routeStack;
  List<Breadcrumb> breadcrumbs;
  Map<String, Object?> appState;
  Map<String, Object?> runtime;

  /// A debug build wrote this session (never an OOM candidate).
  final bool debug;

  /// `null` = unknown (native supplies it later).
  final bool? debuggerAttached;
  bool cleanExit;

  /// The collector has looked at this session (flagged it or not). Examined
  /// sessions may be deleted by the rotation.
  bool examined;

  /// Why the heuristic decided what it decided (`suspected`, or the first
  /// rule that failed). For evidence and tests only.
  String? verdict;

  /// Written by a headless background engine (`sessions/bg/`).
  final bool background;

  /// iOS/macOS: the session (launch) that first found this one a suspected
  /// `oom` and held it for one more launch, in case MetricKit's crash record
  /// arrives late. `null` until then.
  String? deferredBy;

  bool get foreground => lifecycle == 'resumed';

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schema,
    'session_id': sessionId,
    'pid': pid,
    'started_at': startedAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
    'app': <String, Object?>{
      'version': version,
      'build': build,
      'previous_build': previousBuild,
      'channel': channel,
    },
    'platform': platform,
    'os_build': osBuild,
    'boot_time': bootTime?.toUtc().toIso8601String(),
    'launch_source': launchSource,
    'foreground': foreground,
    'lifecycle': lifecycle,
    'route': route,
    'route_stack': routeStack,
    'breadcrumbs': [
      for (final crumb in breadcrumbs)
        <String, Object?>{
          'at': crumb.at.toUtc().millisecondsSinceEpoch,
          'cat': crumb.category,
          'msg': crumb.message,
        },
    ],
    'app_state': appState,
    'runtime': runtime,
    'debug': debug,
    'debugger_attached': debuggerAttached,
    'clean_exit': cleanExit,
    'examined': examined,
    'verdict': verdict,
    'background': background,
    if (deferredBy != null) 'deferred_by': deferredBy,
  };

  /// `null` for anything that isn't a usable session file.
  static SessionRecord? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['session_id'];
    final started = DateTime.tryParse('${json['started_at']}');
    final updated = DateTime.tryParse('${json['updated_at']}');
    final pidValue = json['pid'];
    if (id is! String || id.isEmpty || id.length > 64) return null;
    if (started == null || updated == null || pidValue is! int) return null;
    final app = json['app'] is Map ? json['app'] as Map : const {};
    Map<String, Object?> map(Object? value) =>
        value is Map ? Map<String, Object?>.from(value) : <String, Object?>{};
    final stack = json['route_stack'];
    return SessionRecord(
      sessionId: id,
      pid: pidValue,
      startedAt: started,
      updatedAt: updated,
      version: app['version'] is String ? app['version'] as String : null,
      build: app['build'] is int ? app['build'] as int : null,
      previousBuild: app['previous_build'] is int
          ? app['previous_build'] as int
          : null,
      channel: app['channel'] is String ? app['channel'] as String : null,
      platform: json['platform'] is String ? json['platform'] as String : null,
      osBuild: json['os_build'] is String ? json['os_build'] as String : null,
      bootTime: DateTime.tryParse('${json['boot_time']}'),
      launchSource: json['launch_source'] is String
          ? json['launch_source'] as String
          : 'unknown',
      lifecycle: json['lifecycle'] is String
          ? json['lifecycle'] as String
          : null,
      route: json['route'] is String ? json['route'] as String : null,
      routeStack: stack is List
          ? [
              for (final entry in stack)
                if (entry is String) entry,
            ]
          : const [],
      breadcrumbs: Breadcrumbs.fromSessionJson(json['breadcrumbs']),
      appState: map(json['app_state']),
      runtime: map(json['runtime']),
      debug: json['debug'] == true,
      debuggerAttached: json['debugger_attached'] is bool
          ? json['debugger_attached'] as bool
          : null,
      cleanExit: json['clean_exit'] == true,
      examined: json['examined'] == true,
      verdict: json['verdict'] is String ? json['verdict'] as String : null,
      background: json['background'] == true,
      deferredBy: json['deferred_by'] is String
          ? json['deferred_by'] as String
          : null,
    );
  }
}

/// The `sessions/` directory: atomic writes, listing, rotation.
///
/// Only the main isolate's UI session writes `sessions/`. Headless background
/// engines write `sessions/bg/` with their own rotation, so frequent
/// background runs can never evict the foreground session that crashed.
class SessionStore {
  SessionStore(Directory root, {DateTime Function()? now, this.mutation})
    : foregroundDir = Directory(p.join(root.path, 'sessions')),
      backgroundDir = Directory(p.join(root.path, 'sessions', 'bg')),
      _now = now ?? DateTime.now;

  final StorageMutation? mutation;
  final Directory foregroundDir;
  final Directory backgroundDir;
  final DateTime Function() _now;

  /// Newest foreground sessions kept whatever their state.
  static const int keepRecent = 5;

  /// Hard cap on foreground files: unexamined unclean sessions are kept past
  /// [keepRecent], but never more than this many files in total, so a
  /// collector that never runs can't grow the folder without bound.
  static const int hardCap = 20;

  /// Background sessions kept.
  static const int keepBackground = 10;

  /// Nothing is kept longer than this, examined or not.
  static const Duration maxAge = Duration(days: 30);

  static const Duration staleTempAge = Duration(hours: 1);

  Directory _dirFor(bool background) =>
      background ? backgroundDir : foregroundDir;

  File fileFor(String sessionId, {bool background = false}) =>
      File(p.join(_dirFor(background).path, '$sessionId.json'));

  Future<void> write(SessionRecord record) async {
    await mutateStorage(mutation, () async {
      final dir = _dirFor(record.background);
      await dir.create(recursive: true);
      await writeJsonAtomic(
        fileFor(record.sessionId, background: record.background),
        record.toJson(),
      );
    });
  }

  /// Parsed sessions, oldest first. Files that can't be parsed are deleted and
  /// counted in [corrupt] (when given).
  Future<List<SessionRecord>> list({
    bool background = false,
    void Function()? onCorrupt,
  }) async {
    final dir = _dirFor(background);
    final out = <SessionRecord>[];
    try {
      if (!await dir.exists()) return out;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (isAtomicTemp(name) || !name.endsWith('.json')) continue;
        // Only a file that was read and is not a valid session is deleted. A
        // read that failed (a transient IO error) leaves the file alone.
        String text;
        try {
          text = await entity.readAsString();
        } catch (_) {
          continue;
        }
        Object? decoded;
        try {
          decoded = jsonDecode(text);
        } catch (_) {
          decoded = null;
        }
        final record = SessionRecord.tryParse(decoded);
        if (record == null) {
          onCorrupt?.call();
          try {
            await mutateStorage(mutation, entity.delete);
          } catch (_) {}
          continue;
        }
        out.add(record);
      }
    } catch (_) {}
    out.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    return out;
  }

  /// Applies the rotation. [currentId] is never deleted. Returns how many
  /// **unexamined unclean** sessions were evicted by a cap (the pipeline
  /// counts those: it is the only way evidence is ever lost here).
  Future<int> prune({String? currentId, bool background = false}) async {
    var evicted = 0;
    try {
      final all = await list(background: background);
      final cutoff = _now().subtract(maxAge);
      final newestFirst = all.reversed.toList();
      final keep = <String>{if (currentId != null) currentId};

      if (background) {
        for (final record in newestFirst) {
          if (keep.length >= keepBackground) break;
          keep.add(record.sessionId);
        }
        for (final record in all) {
          if (!keep.contains(record.sessionId)) await _delete(record);
        }
        await _sweepTemps(backgroundDir);
        return 0;
      }

      // The newest ones always stay.
      for (final record in newestFirst) {
        if (keep.length >= keepRecent) break;
        keep.add(record.sessionId);
      }
      // Older ones stay only while they hold evidence nobody has looked at
      // (ended uncleanly, not examined), newest first, up to the hard cap.
      for (final record in newestFirst) {
        if (keep.contains(record.sessionId)) continue;
        if (record.cleanExit || record.examined) continue;
        if (keep.length < hardCap && record.updatedAt.isAfter(cutoff)) {
          keep.add(record.sessionId);
        } else {
          evicted += 1;
        }
      }
      for (final record in all) {
        if (!keep.contains(record.sessionId)) await _delete(record);
      }
      await _sweepTemps(foregroundDir);
    } catch (_) {}
    return evicted;
  }

  Future<void> _delete(SessionRecord record) async {
    try {
      final file = fileFor(record.sessionId, background: record.background);
      await mutateStorage(mutation, () async {
        if (await file.exists()) await file.delete();
      });
    } catch (_) {}
  }

  Future<void> _sweepTemps(Directory dir) async {
    try {
      if (!await dir.exists()) return;
      final limit = _now().subtract(staleTempAge);
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File || !isAtomicTemp(p.basename(entity.path))) continue;
        final stat = await entity.stat();
        if (stat.modified.isBefore(limit)) {
          try {
            await mutateStorage(mutation, entity.delete);
          } catch (_) {}
        }
      }
    } catch (_) {}
  }
}

/// Keeps the current session's file up to date while the app runs.
///
/// Write frequency (plan Phase 2 item 1): a route or lifecycle change is
/// written at most 1 s later, anything else (a new breadcrumb) at most 5 s
/// later, and `paused`/`detached` immediately. At most one write is in flight;
/// changes that arrive meanwhile are folded into one follow-up write.
class SessionRecorder {
  SessionRecorder({
    required this.store,
    required this.record,
    required this.collect,
    required this.allowed,
    DateTime Function()? now,
    this.urgentDelay = const Duration(seconds: 1),
    this.relaxedDelay = const Duration(seconds: 5),
    this.onWriteFailure,
    Timer Function(Duration delay, void Function() callback)? timer,
  }) : _now = now ?? DateTime.now,
       _timerFactory = timer ?? Timer.new;

  final SessionStore store;
  final SessionRecord record;

  /// Refreshes the record's mutable fields (crumbs, route, state) just before
  /// each write.
  final void Function(SessionRecord record) collect;

  /// Consent and epoch: checked before every write, so a withdrawn consent
  /// can never recreate a file after the wipe.
  final bool Function() allowed;
  final DateTime Function() _now;
  final Duration urgentDelay;
  final Duration relaxedDelay;
  final void Function()? onWriteFailure;

  /// The clock behind `_due` and the timer must be the same one; tests
  /// inject both.
  final Timer Function(Duration delay, void Function() callback) _timerFactory;

  Timer? _timer;
  DateTime? _due;
  Future<void>? _writing;
  bool _again = false;
  bool _stopped = false;
  int writes = 0;

  /// Schedules a write. [urgent] for route/lifecycle changes.
  void markDirty({bool urgent = false}) {
    if (_stopped) return;
    final delay = urgent ? urgentDelay : relaxedDelay;
    final due = _now().add(delay);
    final current = _due;
    if (current != null && !current.isAfter(due)) return;
    _timer?.cancel();
    _due = due;
    _timer = _timerFactory(delay, () {
      _timer = null;
      _due = null;
      unawaited(writeNow());
    });
  }

  /// Completes when no write is running or queued (for tests and shutdown).
  Future<void> settle() async {
    while (_writing != null) {
      try {
        await _writing;
      } catch (_) {}
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// Writes now (cancels any scheduled write). Safe to call concurrently.
  Future<void> writeNow() {
    if (_stopped) return Future<void>.value();
    _timer?.cancel();
    _timer = null;
    _due = null;
    final running = _writing;
    if (running != null) {
      _again = true;
      return running;
    }
    final run = _write().whenComplete(() {
      _writing = null;
      if (_again && !_stopped) {
        _again = false;
        unawaited(writeNow());
      }
    });
    _writing = run;
    return run;
  }

  Future<void> _write() async {
    try {
      if (!allowed()) return;
      collect(record);
      record.updatedAt = _now();
      await store.write(record);
      writes += 1;
    } catch (_) {
      onWriteFailure?.call();
    }
  }

  /// Stops all writing (consent withdrawn, or the reporter is being reset).
  /// Completes once a write that was already in flight has ended, so the
  /// caller can wipe the folder afterwards.
  Future<void> stop() async {
    _stopped = true;
    _timer?.cancel();
    _timer = null;
    _due = null;
    try {
      await _writing;
    } catch (_) {}
  }
}
