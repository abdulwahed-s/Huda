import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'atomic_file.dart';
import 'breadcrumbs.dart';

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

  final String? osBuild;

  final DateTime? bootTime;

  String launchSource;
  String? lifecycle;
  String? route;
  List<String> routeStack;
  List<Breadcrumb> breadcrumbs;
  Map<String, Object?> appState;
  Map<String, Object?> runtime;

  final bool debug;

  final bool? debuggerAttached;
  bool cleanExit;

  bool examined;

  String? verdict;

  final bool background;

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

class SessionStore {
  SessionStore(Directory root, {DateTime Function()? now, this.mutation})
    : foregroundDir = Directory(p.join(root.path, 'sessions')),
      backgroundDir = Directory(p.join(root.path, 'sessions', 'bg')),
      _now = now ?? DateTime.now;

  final StorageMutation? mutation;
  final Directory foregroundDir;
  final Directory backgroundDir;
  final DateTime Function() _now;

  static const int keepRecent = 5;

  static const int hardCap = 20;

  static const int keepBackground = 10;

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

      for (final record in newestFirst) {
        if (keep.length >= keepRecent) break;
        keep.add(record.sessionId);
      }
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

  final void Function(SessionRecord record) collect;

  final bool Function() allowed;
  final DateTime Function() _now;
  final Duration urgentDelay;
  final Duration relaxedDelay;
  final void Function()? onWriteFailure;

  final Timer Function(Duration delay, void Function() callback) _timerFactory;

  Timer? _timer;
  DateTime? _due;
  Future<void>? _writing;
  bool _again = false;
  bool _stopped = false;
  int writes = 0;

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

  Future<void> settle() async {
    while (_writing != null) {
      try {
        await _writing;
      } catch (_) {}
      await Future<void>.delayed(Duration.zero);
    }
  }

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
