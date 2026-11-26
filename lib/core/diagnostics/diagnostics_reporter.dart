import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'app_state.dart';
import 'atomic_file.dart';
import 'breadcrumbs.dart';
import 'classify.dart';
import 'consent_gate.dart';
import 'device_info.dart';
import 'diagnostic_event.dart';
import 'diagnostics_paths.dart';
import 'health.dart';
import 'legacy_queue.dart';
import 'live_state.dart';
import 'native_bridge.dart';
import 'outbox.dart';
import 'pipeline_stats.dart';
import 'runtime_snapshot.dart';
import 'sender.dart';
import 'session_store.dart';
import 'unclean_exit.dart';

/// A change in where an event is on its way to the server.
class DeliveryUpdate {
  const DeliveryUpdate(this.eventId, this.state);
  final String eventId;
  final DeliveryState state;
}

/// Row for the legacy `error_reports` table (plan D10 shadow write).
typedef LegacyInsert = Future<void> Function(Map<String, Object?> row);

typedef TestQueueSnapshot = ({
  List<OutboxItem> outbox,
  List<SessionRecord> sessions,
  Map<String, Object?> stats,
});

/// Everything the reporter needs from the outside, so tests can replace each
/// piece. `CrashReporter` wires the production versions.
class ReporterEnvironment {
  const ReporterEnvironment({
    required this.directory,
    required this.requiresConsent,
    required this.loadConsent,
    required this.endpoint,
    required this.apiKey,
    this.wipeStorage,
    this.consentGate,
    this.persistConsent,
    this.discardConsent,
    this.isDebug = false,
    this.isOnline,
    this.deviceSnapshot,
    this.legacyInsert,
    this.consentLegacyInsert,
    this.shadowLegacy = false,
    this.testScope,
    this.clientFactory,
    this.now,
    this.lifecycle,
    this.frameStamp,
    this.preferences,
    this.flushDebounce = const Duration(seconds: 5),
    this.repeatDebounce = const Duration(seconds: 2),
    this.tuning = const SenderTuning(),
    this.caps = const OutboxCaps(),
    this.sessionEventCap = 50,
    this.maxHeld = 20,
    this.appPreferences,
    this.bootTime,
    this.debuggerAttached,
    this.nativeCleanExitSignal = false,
    this.deferUncleanExitOneLaunch = false,
    this.sessionUrgentDelay = const Duration(seconds: 1),
    this.sessionRelaxedDelay = const Duration(seconds: 5),
    this.nativeDiagnostics,
  });

  /// `null` means diagnostics are unavailable here.
  final Future<Directory?> Function() directory;
  final Future<void> Function()? wipeStorage;

  /// Production Android FOSS shares its consent decision between engines.
  final Future<ConsentGate> Function()? consentGate;
  final Future<ConsentDecision> Function(ConsentGate, bool)? persistConsent;
  final Future<bool> Function(ConsentDecision?)? discardConsent;

  /// FOSS builds: nothing is written or sent until the person opts in.
  final bool requiresConsent;
  final Future<bool> Function() loadConsent;
  final Uri endpoint;
  final String apiKey;

  /// Debug builds don't report; profile and release do.
  final bool isDebug;
  final Future<bool> Function()? isOnline;
  final Future<DeviceSnapshot> Function()? deviceSnapshot;
  final LegacyInsert? legacyInsert;
  final Future<void> Function(
    DiagnosticsSender sender,
    Map<String, Object?> row,
  )?
  consentLegacyInsert;
  final bool shadowLegacy;

  /// An isolated test queue that only sends on explicit request.
  final ({String channel, String installId})? testScope;
  final HttpClientFactory? clientFactory;
  final DateTime Function()? now;
  final String? Function()? lifecycle;
  final Duration? Function()? frameStamp;
  final Future<SharedPreferences> Function()? preferences;
  final Duration flushDebounce;
  final Duration repeatDebounce;
  final SenderTuning tuning;
  final OutboxCaps caps;
  final int sessionEventCap;
  final int maxHeld;

  /// Settings by SharedPreferences key, for `app_state`/`runtime` (may throw
  /// before preferences exist; that yields an empty block).
  final PreferenceReader? appPreferences;

  /// This boot's time, and whether a debugger is attached. Native supplies
  /// both in steps 4 to 5b; `null` (the default) means unknown, which keeps
  /// the unclean-exit heuristic from flagging anything.
  final Future<DateTime?> Function()? bootTime;
  final Future<bool?> Function()? debuggerAttached;

  /// Whether a native `clean_exit` hook exists on this platform (macOS, step
  /// 5), which makes the heuristic eligible there.
  final bool nativeCleanExitSignal;

  /// iOS/macOS: MetricKit delivers a crash at the next launch, at a time of
  /// its choosing (often after the collector ran). A session the heuristic
  /// would flag is therefore held for one more launch, so a crash record
  /// that arrives late explains it instead of a false `oom`.
  final bool deferUncleanExitOneLaunch;

  final Duration sessionUrgentDelay;
  final Duration sessionRelaxedDelay;

  /// The native crash records and process-state summary (Android from step
  /// 4). `null` where there is no native side yet.
  final NativeDiagnostics? nativeDiagnostics;
}

class _Entry {
  _Entry(this.id);
  final String id;
  String? fingerprint;
  bool written = false;

  /// Repeats seen but not yet recorded in the outbox.
  int unpersisted = 0;
  Timer? repeatTimer;
  final Completer<String?> done = Completer<String?>();
}

class _Held {
  _Held(this.raw, this.entry, this.quickKey);
  final RawReport raw;
  final _Entry entry;
  final String quickKey;

  /// Completes when the job scheduled before this one has passed its claim
  /// step (or ended). Waiting for it makes the fingerprint claim happen in
  /// report order, whatever order the async work finishes in.
  Future<void> turn = Future<void>.value();

  /// Completed by this job right after its claim step (or when it ends).
  final Completer<void> claimed = Completer<void>();
}

/// The reporter (plan Phase 1 item 5). `report()` is synchronous at the call
/// site and does almost nothing there; parsing, scrubbing, encoding and the
/// file write run in `Timer.run`, inside a guarded zone so anything that goes
/// wrong in there is counted and never re-enters the reporter.
class DiagnosticsReporter {
  DiagnosticsReporter(this.env)
    : _now = env.now ?? DateTime.now,
      _consent = env.requiresConsent ? null : true;

  final ReporterEnvironment env;
  final DateTime Function() _now;

  static const Symbol _zoneKey = #hudaDiagnosticsReporter;

  bool? _consent;
  Future<bool>? _consentLoad;
  Future<void>? _wipePending;
  Future<void> _persistConsent = Future<void>.value();
  int _consentRevision = 0;
  bool _nativeNeedsDiscard = false;
  String? _consentGeneration;
  bool _inReport = false;

  /// Bumped when consent is withdrawn, so work that started before it can
  /// tell it must not write.
  int _epoch = 0;
  Future<SendReport>? _activeFlush;

  final Map<String, _Entry> _byQuickKey = <String, _Entry>{};
  final Map<String, _Entry> _byId = <String, _Entry>{};
  final Map<String, _Entry> _byFingerprint = <String, _Entry>{};
  final Map<String, String> _aliases = <String, String>{};
  final List<_Held> _held = <_Held>[];
  Expando<String> _ids = Expando<String>('huda.eventId');
  final Set<Future<void>> _inflight = <Future<void>>{};
  final Set<Future<void>> _otherWrites = <Future<void>>{};

  final Stopwatch _uptime = Stopwatch()..start();
  final _uuid = const Uuid();
  String? _sessionId;
  int _stored = 0;

  // Session, health (plan Phase 2).
  SessionStore? _sessions;
  SessionRecorder? _recorder;
  HealthStore? _health;
  Future<void>? _sessionStart;

  /// The running session start and examine, so `clearPending` can wait for
  /// them (they re-check consent before each write, so they end quickly).
  Future<void>? _startFuture;
  Future<int>? _examining;

  // Native records (plan Phase 4 item 8).
  Future<Set<String>>? _nativeRun;
  bool _desktopDrainActive = false;
  final Set<String> _nativeMatched = <String>{};

  /// iOS/macOS: sessions whose run quit through `applicationWillTerminate`
  /// (native `clean_exit`), for [examineSessions].
  final Set<String> _nativeCleanExits = <String>{};

  /// iOS/macOS: suspect sessions inside the time range of a fatal MetricKit
  /// crash that matched no session (probably that crash), for
  /// [examineSessions]: no `oom` for them, and no credit.
  final Set<String> _nativeCrashWindows = <String>{};
  ProcessStateThrottle? _processState;
  DateTime? _sessionStartedAt;
  bool _sessionCounted = false;
  bool _foregroundCounted = false;
  bool _uiErrorCounted = false;
  int? _currentBuild;
  int? _previousBuild;
  bool? _firstLaunchAfterUpdate;
  String? _installAgeBucket;

  String? _lastUiId;
  Duration? _lastUiFrame;
  int _lastUiAtMs = 0;

  final LinkedHashMap<String, DeliveryState> _delivery =
      LinkedHashMap<String, DeliveryState>();
  final StreamController<DeliveryUpdate> _updates =
      StreamController<DeliveryUpdate>.broadcast();

  Directory? _root;
  Outbox? _outbox;
  PipelineStats? _stats;
  DiagnosticsSender? _sender;
  Timer? _flushTimer;
  bool _isMainIsolate = false;
  bool _supabaseReady = false;
  final List<Map<String, Object?>> _shadowQueue = <Map<String, Object?>>[];

  // ---- public surface ------------------------------------------------------

  Stream<DeliveryUpdate> get deliveryUpdates => _updates.stream;

  bool get isMainIsolate => _isMainIsolate;

  /// The consent answer, or `null` until it has loaded.
  bool? get consentIfKnown => _consent;

  Future<PipelineStats?> get stats async {
    await _storage();
    return _stats;
  }

  DeliveryState? deliveryOf(String eventId) =>
      _delivery[_aliases[eventId] ?? eventId];

  void markMainIsolate() => _isMainIsolate = true;

  /// Returns the event id, or `null` when nothing will be recorded.
  String? report(
    Object? error,
    StackTrace? stack, {
    String mechanism = Mechanism.dartZone,
    String? flutterLibrary,
    String? flutterContext,
    String? reason,
    Map<String, Object?>? extra,
  }) {
    final entry = _report(
      error,
      stack,
      mechanism: mechanism,
      flutterLibrary: flutterLibrary,
      flutterContext: flutterContext,
      reason: reason,
      extra: extra,
    );
    return entry?.id;
  }

  /// Like [report], but completes after the event reached the outbox
  /// (background isolates must not exit before that).
  Future<String?> reportAndWait(
    Object? error,
    StackTrace? stack, {
    String mechanism = Mechanism.backgroundIsolate,
    String? flutterLibrary,
    String? reason,
    Map<String, Object?>? extra,
  }) async {
    final entry = _report(
      error,
      stack,
      mechanism: mechanism,
      flutterLibrary: flutterLibrary,
      reason: reason,
      extra: extra,
    );
    if (entry == null) return null;
    try {
      return await entry.done.future.timeout(const Duration(seconds: 5));
    } catch (_) {
      return entry.id;
    }
  }

  String? recordHandled(
    Object error,
    StackTrace? stack, {
    String reason = '',
    Map<String, Object?> extra = const {},
  }) {
    // Every handled failure leaves a crumb, even when nothing is recorded
    // (debug build, no consent): later events show it.
    try {
      final type = error.runtimeType.toString();
      Breadcrumbs.add('handled', reason.isEmpty ? type : '$reason ($type)');
    } catch (_) {}
    return report(
      error,
      stack,
      mechanism: Mechanism.handled,
      reason: reason,
      extra: extra,
    );
  }

  /// The event that was already created for [exception] (plan Phase 1 item 5).
  ///
  /// `FlutterError.onError` runs before `ErrorWidget.builder`, so the error
  /// screen can find the event here. `Expando` throws for String, num, bool,
  /// null and records, so those (and any `Expando` failure) fall back to the
  /// last UI event recorded in the same frame.
  String? eventIdFor(Object? exception) {
    try {
      if (_consent == false || _wipePending != null) return null;
      String? id;
      try {
        id = _ids[exception!];
      } catch (_) {
        id = null;
      }
      id ??= _recentUiEventId();
      if (id == null) return null;
      return _aliases[id] ?? id;
    } catch (_) {
      return null;
    }
  }

  bool _allows(int epoch) =>
      epoch == _epoch && _consent == true && _wipePending == null;

  Future<bool> canReport() async {
    if (_wipePending != null) return false;
    if (env.consentGate != null && !_isMainIsolate) {
      return _readConsent();
    }
    final known = _consent;
    if (known != null) return known;
    return _loadConsent();
  }

  /// Waits (bounded) for events that are still being written, so a restart
  /// doesn't lose the report.
  Future<void> awaitPendingWrites({
    Duration timeout = const Duration(milliseconds: 500),
  }) async {
    if (_inflight.isEmpty) return;
    try {
      await Future.wait(_inflight.toList()).timeout(timeout);
    } catch (_) {}
  }

  Future<void> setConsent(
    bool enabled, {
    Future<void> Function()? persist,
  }) async {
    final revision = ++_consentRevision;
    if (env.consentGate != null) {
      return _setSharedConsent(enabled, revision);
    }
    Future<void> saved = _persistConsent;
    if (persist != null) {
      saved = saved.then((_) async {
        if (enabled) {
          await _wipePending;
          if (revision != _consentRevision) return;
        }
        await persist();
      });
      // A failed write is visible to its caller but doesn't block later choices.
      _persistConsent = saved.then<void>((_) {}, onError: (Object _) {});
    }
    if (!enabled) {
      // Close the in-memory gate immediately, before SharedPreferences I/O.
      _consent = false;
      _consentLoad = Future<bool>.value(false);
      await Future.wait([saved, clearPending()]);
      return;
    }
    await saved;
    await _wipePending;
    if (revision != _consentRevision) return;
    if (_consent != true) {
      _nativeNeedsDiscard = true;
      Breadcrumbs.clear();
    }
    _consent = true;
    _consentLoad = Future<bool>.value(true);
    unawaited(_startup());
  }

  Future<void> _setSharedConsent(bool enabled, int revision) {
    if (!enabled) {
      _consent = false;
      _consentLoad = Future<bool>.value(false);
      _sender?.cancel();
    }
    final saved = _persistConsent.then((_) async {
      final gate = await env.consentGate!();
      if (!enabled) {
        var withdrawn = false;
        try {
          await gate.locked(() async {
            await env.persistConsent!(gate, false);
            withdrawn = true;
            await _wipeStorage(strict: true);
          });
        } finally {
          if (withdrawn) {
            await _startClearPending(wipeStorage: false);
          } else if (revision == _consentRevision) {
            // Keep the existing grant if the platform rejected the decision.
            // Its sender was stopped when withdrawal was requested.
            _sender = null;
            final current = await _readConsent();
            _consentLoad = Future<bool>.value(current);
          }
        }
        return;
      }
      if (revision != _consentRevision) return;
      final decision = await gate.locked(() async {
        final current = await gate.read();
        if (current != null && current.enabled) return current;
        // A previous process may have died after persisting withdrawal,
        // or a file may have been unavailable when it tried to erase it.
        await _wipeStorage(strict: true);
        return env.persistConsent!(gate, true);
      });
      if (revision != _consentRevision) return;
      if (_consent != true) Breadcrumbs.clear();
      _consentGeneration = decision.generation;
      _nativeNeedsDiscard = decision.mode == ConsentMode.pending;
      _consent = true;
      _consentLoad = Future<bool>.value(true);
      unawaited(_startup());
    });
    _persistConsent = saved.then<void>((_) {}, onError: (Object _) {});
    return saved;
  }

  /// Delete everything we hold and forget this session's in-memory state.
  Future<void> clearPending() => _startClearPending();

  Future<void> _startClearPending({bool wipeStorage = true}) {
    final active = _wipePending;
    if (active != null) return active;
    _epoch += 1;
    _nativeNeedsDiscard = true;
    _sender?.cancel();
    final run = _clearPending(wipeStorage: wipeStorage);
    _wipePending = run;
    return run.whenComplete(() => _wipePending = null);
  }

  Future<void> _clearPending({required bool wipeStorage}) async {
    _flushTimer?.cancel();
    final ending = _endSession();
    // Let events that are being built finish, and a send that is already in
    // flight (both bounded, so the Settings toggle never hangs), and the
    // statistics and health writes that are queued, so none of them recreates
    // a file after the wipe. Jobs that start from here on see consent
    // withdrawn.
    final health = _health;
    final stats = _stats;
    Future<bool> settle(Duration limit) async {
      try {
        await Future.wait<void>([
          ending,
          ..._inflight,
          ..._otherWrites,
          if (_activeFlush != null) _activeFlush!.then((_) {}),
          if (_startFuture != null) _startFuture!.then((_) {}, onError: (_) {}),
          if (_examining != null) _examining!.then((_) {}, onError: (_) {}),
          if (_nativeRun != null) _nativeRun!.then((_) {}, onError: (_) {}),
          if (health != null) health.snapshot().then((_) {}),
          if (stats != null) stats.snapshot().then((_) {}),
        ]).timeout(limit);
        return true;
      } catch (_) {
        return false;
      }
    }

    _forgetReports();
    final settled = await settle(const Duration(seconds: 3));
    if (wipeStorage) await _wipeStorage();
    await _discardNative(onlyOff: !wipeStorage);
    if (!settled && wipeStorage) {
      // An I/O operation already past its consent check may finish late.
      await settle(const Duration(seconds: 1));
      await _wipeStorage();
      await _discardNative(onlyOff: !wipeStorage);
    }
    _forgetReports();
    _forgetStorage();
  }

  void _forgetReports() {
    for (final entry in _byId.values) {
      entry.repeatTimer?.cancel();
      if (!entry.done.isCompleted) entry.done.complete(null);
    }
    _byQuickKey.clear();
    _byId.clear();
    _byFingerprint.clear();
    _aliases.clear();
    _held.clear();
    _shadowQueue.clear();
    _delivery.clear();
    _ids = Expando<String>('huda.eventId');
    _lastUiId = null;
    _lastUiFrame = null;
    _lastUiAtMs = 0;
    _lastClaim = Future<void>.value();
    _stored = 0;
    _sessionId = null;
    _backgroundId = null;
    _backgroundRecord = null;
    _backgroundEpoch = null;
    _nativeMatched.clear();
    _nativeCleanExits.clear();
    _nativeCrashWindows.clear();
    _currentBuild = null;
    _previousBuild = null;
    _firstLaunchAfterUpdate = null;
    _installAgeBucket = null;
    Breadcrumbs.clear();
  }

  void _forgetStorage() {
    // The next opt-in must build fresh storage and session state.
    _root = null;
    _outbox = null;
    _stats = null;
    _sender = null;
    _sessions = null;
    _health = null;
    _startFuture = null;
    _examining = null;
    _sessionStart = null;
    _activeFlush = null;
  }

  Future<void> _wipeStorage({bool strict = false}) async {
    final scope = env.testScope;
    if (scope != null && !env.requiresConsent) {
      final base = await env.directory();
      await DiagnosticsPaths.deleteContents(
        base == null ? null : Directory(p.join(base.path, scope.channel)),
        strict: strict,
      );
      return;
    }
    try {
      final wipe = env.wipeStorage;
      if (wipe == null) {
        await DiagnosticsPaths.deleteContents(
          await env.directory(),
          strict: strict,
        );
      } else {
        await wipe();
      }
    } catch (_) {
      if (strict) rethrow;
    }
    try {
      final preferences =
          await (env.preferences ?? SharedPreferences.getInstance)();
      if (strict) await preferences.reload();
      if (preferences.containsKey(kLegacyQueueKey)) {
        final removed = await preferences.remove(kLegacyQueueKey);
        if (strict && !removed) {
          throw StateError('Could not remove the old diagnostics queue');
        }
      }
    } catch (_) {
      if (strict) rethrow;
    }
  }

  Future<T> _trackWrite<T>(Future<T> work) {
    final settled = work.then<void>((_) {}, onError: (Object _) {});
    _otherWrites.add(settled);
    unawaited(settled.whenComplete(() => _otherWrites.remove(settled)));
    return work;
  }

  /// Sends now. [force] ignores the backoff (the person tapped retry).
  /// Returns `null` when nothing was attempted.
  Future<SendReport?> flush({bool force = false, Duration? budget}) async {
    if (env.testScope != null) return null;
    return _flush(force: force, budget: budget);
  }

  Future<SendReport?> sendTestQueue() async {
    if (env.testScope == null) return null;
    await awaitPendingWrites();
    return _flush(force: true);
  }

  Future<TestQueueSnapshot?> inspectTestQueue() async {
    if (env.testScope == null || !await canReport()) return null;
    await _storage();
    final outbox = _outbox;
    final sessions = _sessions;
    final stats = _stats;
    if (outbox == null || sessions == null || stats == null) return null;
    return (
      outbox: await outbox.pending(),
      sessions: [...await sessions.list(), ...await sessions.list(background: true)],
      stats: await stats.snapshot(),
    );
  }

  /// Build twelve isolated, near-limit, schema-valid envelopes for the
  /// sender's byte-budget test. The fixed payload contains no app/user data.
  Future<int> queueTestBatch() async {
    final scope = env.testScope;
    if (scope == null || !await canReport()) return 0;
    final epoch = _epoch;
    await _storage();
    final outbox = _outbox;
    if (outbox == null || !_allows(epoch)) return 0;
    final snapshot = await _device();
    var written = 0;
    for (var i = 0; i < 12 && _allows(epoch); i++) {
      final id = _uuid.v4();
      final event = buildDartEvent(
        raw: RawReport(
          eventId: id,
          error: StateError('Synthetic batch event ${i + 1}'),
          stack: null,
          occurredAt: _now(),
          mechanism: Mechanism.dartZone,
        ),
        context: DiagnosticContext(
          app: snapshot.app,
          device: {'platform': snapshot.device['platform']},
          installId: scope.installId,
          sessionId: sessionId,
        ),
        capturedAt: _now(),
        sources: const ['dart'],
        breadcrumbs: const [],
      ).toJson();
      final padding = kMaxEnvelopeBytes - envelopeBytes(event) - 64;
      event['attachments'] = {'padding': 'a' * padding};
      if (validateEnvelope(event) == null && await outbox.writeEvent(event)) {
        written++;
      }
    }
    return written;
  }

  Future<SendReport?> _flush({bool force = false, Duration? budget}) async {
    if (kIsWeb || env.isDebug) return null;
    try {
      final epoch = _epoch;
      if (!await canReport() || !_allows(epoch)) return null;
      final sender = await _senderOrNull();
      if (sender == null || !_allows(epoch)) return null;
      // Nothing queued: no lease file, no connectivity check, no request.
      if (await _outbox?.count() == 0 && !(await _hasHeartbeatDue())) {
        return const SendReport(SendStatus.idle);
      }
      final online = env.isOnline;
      if (online != null && !await online()) {
        if (_allows(epoch)) _markWaiting();
        return null;
      }
      if (_desktopDrainActive) await _nativeRun;
      if (!_allows(epoch) || !identical(_sender, sender)) return null;
      final run = _trackWrite(sender.flush(force: force, budget: budget));
      _activeFlush = run;
      final SendReport report;
      try {
        report = await run;
      } finally {
        if (identical(_activeFlush, run)) _activeFlush = null;
      }
      if (!_allows(epoch)) return null;
      if (report.status != SendStatus.complete &&
          report.status != SendStatus.idle &&
          report.status != SendStatus.leaseHeld) {
        _markWaiting();
      }
      return report;
    } catch (_) {
      return null;
    }
  }

  /// Writes the person's note for [eventId]; the sender posts it.
  Future<bool> submitFeedback(
    String eventId,
    String message, {
    String? contactEmail,
  }) => _trackWrite(_submitFeedback(eventId, message, contactEmail));

  Future<bool> _submitFeedback(
    String eventId,
    String message,
    String? contactEmail,
  ) async {
    final epoch = _epoch;
    try {
      if (!await canReport() || !_allows(epoch)) return false;
      final canonical = _aliases[eventId] ?? eventId;
      await _storage();
      final outbox = _outbox;
      if (outbox == null || !_allows(epoch)) return false;
      final id = await outbox.writeFeedback(
        eventId: canonical,
        message: message,
        contactEmail: contactEmail,
      );
      if (id == null || !_allows(epoch)) return false;
      _scheduleFlush();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// App start: migrate the legacy queue, then flush.
  Future<void> startup() => _startup();

  /// Resume trigger.
  void onResume() {
    if (_wipePending == null && _isMainIsolate) {
      if (_consent == false) {
        unawaited(collectNative());
        return;
      }
      if (!env.isDebug &&
          _consent == true &&
          env.consentGate != null &&
          _nativeNeedsDiscard) {
        unawaited(collectNative());
      }
    }
    _scheduleFlush();
  }

  /// D10: the main isolate may write to legacy `error_reports` from now on.
  void supabaseReady() {
    _supabaseReady = true;
    final queued = List<Map<String, Object?>>.of(_shadowQueue);
    _shadowQueue.clear();
    for (final row in queued) {
      unawaited(_shadowInsert(row));
    }
  }

  // ---- report path ---------------------------------------------------------

  _Entry? _report(
    Object? error,
    StackTrace? stack, {
    required String mechanism,
    String? flutterLibrary,
    String? flutterContext,
    String? reason,
    Map<String, Object?>? extra,
  }) {
    if (kIsWeb || env.isDebug) return null;
    // Anything raised from inside the reporter's own zone must never come
    // back as a report.
    if (Zone.current[_zoneKey] == true) return null;
    if (_inReport) return null;
    _inReport = true;
    try {
      if (_consent == false || _wipePending != null) return null;

      final key = quickDedupKey(error, stack);
      final existing = _byQuickKey[key];
      if (existing != null) {
        _remember(error, existing.id);
        _noteUi(existing.id, flutterLibrary);
        _countRepeat(existing);
        return existing;
      }
      if (_byQuickKey.length >= env.sessionEventCap * 4) {
        // Storm of distinct errors: bounded memory, counted once we can.
        _count(PipelineStats.droppedCap);
        return null;
      }

      final entry = _Entry(_uuid.v4());
      final raw = RawReport(
        eventId: entry.id,
        error: error,
        stack: stack,
        occurredAt: _now(),
        mechanism: mechanism,
        flutterLibrary: flutterLibrary,
        flutterContext: flutterContext,
        route: LiveState.route,
        lifecycle: _lifecycle(),
        reason: reason,
        extra: extra,
      );
      _byQuickKey[key] = entry;
      _byId[entry.id] = entry;
      _remember(error, entry.id);
      _noteUi(entry.id, flutterLibrary);
      _setDelivery(entry.id, DeliveryState.saved);

      final held = _Held(raw, entry, key);
      if (_consent == null) {
        if (_held.length < env.maxHeld) {
          _held.add(held);
        } else {
          // Over the cap: forget it entirely, so the same error can still be
          // reported later (once consent is known).
          _byQuickKey.remove(key);
          _byId.remove(entry.id);
          _delivery.remove(entry.id);
          entry.done.complete(null);
        }
        unawaited(_loadConsent().then((_) => _drainHeld()));
      } else {
        _schedule(held);
      }
      return entry;
    } catch (_) {
      return null;
    } finally {
      _inReport = false;
    }
  }

  void _remember(Object? error, String id) {
    try {
      _ids[error!] = id;
    } catch (_) {
      // String, num, bool, null, records: the same-frame fallback covers them.
    }
  }

  void _noteUi(String id, String? flutterLibrary) {
    if (!isUiLibrary(flutterLibrary)) return;
    _lastUiId = id;
    _lastUiFrame = _currentFrame();
    _lastUiAtMs = _uptime.elapsedMilliseconds;
  }

  Duration? _currentFrame() {
    try {
      return env.frameStamp?.call();
    } catch (_) {
      return null;
    }
  }

  String? _recentUiEventId() {
    final id = _lastUiId;
    if (id == null) return null;
    final now = _currentFrame();
    final recorded = _lastUiFrame;
    if (now != null && recorded != null) return now == recorded ? id : null;
    return _uptime.elapsedMilliseconds - _lastUiAtMs <= 1000 ? id : null;
  }

  String? _lifecycle() {
    try {
      return env.lifecycle?.call();
    } catch (_) {
      return null;
    }
  }

  /// Notes one more repeat of [entry] (or, with [counted], schedules the
  /// persistence of repeats already added to `unpersisted`).
  void _countRepeat(_Entry entry, {bool counted = false}) {
    if (!counted) entry.unpersisted += 1;
    if (!entry.written) return;
    entry.repeatTimer ??= Timer(env.repeatDebounce, () {
      entry.repeatTimer = null;
      _persistRepeats(entry);
    });
  }

  void _persistRepeats(_Entry entry) {
    final add = entry.unpersisted;
    if (add <= 0) return;
    entry.unpersisted = 0;
    final epoch = _epoch;
    _guarded(() async {
      if (!_allows(epoch)) return;
      final outbox = _outbox;
      if (outbox != null) {
        await _trackWrite(outbox.addOccurrences(entry.id, add));
      }
    });
  }

  Future<void> _lastClaim = Future<void>.value();

  /// How long a job waits for the job before it to claim (see `_Held.turn`).
  static const Duration _claimTurnTimeout = Duration(seconds: 3);

  void _schedule(_Held held) {
    held.turn = _lastClaim;
    _lastClaim = held.claimed.future;
    final work = Completer<void>();
    _inflight.add(work.future);
    final epoch = _epoch;
    _guarded(
      () async {
        try {
          if (epoch == _epoch) await _process(held);
        } finally {
          if (!held.entry.done.isCompleted) {
            held.entry.done.complete(held.entry.id);
          }
        }
      },
      onDone: () {
        _inflight.remove(work.future);
        if (!work.isCompleted) work.complete();
        if (!held.entry.done.isCompleted) held.entry.done.complete(null);
      },
    );
  }

  /// Runs [job] off the call stack in a zone that swallows (and counts) its
  /// own failures.
  void _guarded(Future<void> Function() job, {void Function()? onDone}) {
    runZonedGuarded(
      () {
        Timer.run(() {
          job().whenComplete(() => onDone?.call());
        });
      },
      (error, stack) {
        _count(PipelineStats.reporterErrors);
        onDone?.call();
      },
      zoneValues: <Symbol, Object?>{_zoneKey: true},
    );
  }

  void _count(String name) {
    final stats = _stats;
    if (stats == null || _consent != true || _wipePending != null) return;
    unawaited(stats.increment(name));
  }

  Future<void> _drainHeld() async {
    final held = List<_Held>.of(_held);
    _held.clear();
    for (final item in held) {
      if (_consent == true) {
        _schedule(item);
      } else {
        item.entry.done.complete(null);
        _byQuickKey.remove(item.quickKey);
        _byId.remove(item.entry.id);
        _delivery.remove(item.entry.id);
      }
    }
  }

  Future<void> _process(_Held held) async {
    try {
      await _processInner(held);
    } finally {
      if (!held.claimed.isCompleted) held.claimed.complete();
    }
  }

  Future<void> _processInner(_Held held) async {
    final epoch = _epoch;
    if (!await canReport()) return;
    final root = await _storage();
    final outbox = _outbox;
    if (root == null || outbox == null) {
      _setDelivery(held.entry.id, DeliveryState.rejected);
      return;
    }

    final snapshot = await _device();
    // Consent may have been withdrawn while the device lookup ran.
    if (!await canReport() || !_allows(epoch)) return;
    final installId = await _installId(root, epoch);
    if (installId == null) return;
    final runtime = _runtime();
    mergeLiveDevice(runtime, await _liveDevice());
    if (!_allows(epoch)) return;

    // Claim in report order: the first-reported event of a fingerprint is the
    // survivor, however long each job's async work took. Every job completes
    // `claimed` (in `_process`'s finally at the latest); the timeout covers a
    // job stuck in a platform call that never answers, so one stalled job
    // can't hold up every later claim for the rest of the session.
    await held.turn.timeout(_claimTurnTimeout, onTimeout: () {});
    if (!await canReport() || !_allows(epoch)) return;
    final context = DiagnosticContext(
      app: _appBlock(snapshot.app),
      device: snapshot.device,
      runtime: runtime,
      appState: _appState(),
      process: <String, Object?>{'pid': pid},
      installId: installId,
      sessionId: _sessionId ??= _uuid.v4(),
      isMainIsolate: _isMainIsolate,
    );

    final entry = held.entry;
    final occurrences = 1 + entry.unpersisted;
    final event = buildDartEvent(
      raw: held.raw,
      context: context,
      capturedAt: _now(),
      occurrences: occurrences,
    );

    // From here to the claim below there is no `await`, so two events of the
    // same fingerprint can never both pass as "first" and the session cap
    // can't be overshot by concurrent jobs.
    //
    // Same bug reached by a different quick key (different numbers in the
    // message, say): fold into the first event of the session.
    final first = _byFingerprint[event.fingerprint];
    if (first != null && !identical(first, entry)) {
      _aliases[entry.id] = first.id;
      _byId[entry.id] = first;
      first.unpersisted += occurrences;
      entry.unpersisted = 0;
      if (first.written) _countRepeat(first, counted: true);
      final state = _delivery[first.id];
      if (state != null) _setDelivery(entry.id, state);
      held.claimed.complete();
      return;
    }
    entry.unpersisted = 0;
    if (_stored >= env.sessionEventCap) {
      await _stats?.increment(PipelineStats.droppedCap);
      _setDelivery(entry.id, DeliveryState.rejected);
      return;
    }
    _stored += 1;
    entry.fingerprint = event.fingerprint;
    _byFingerprint[event.fingerprint] = entry;
    held.claimed.complete();
    if (event.kind == EventKind.flutterUiError) _countUiErrorSession();

    void release() {
      // `clearPending` already reset the count and the fingerprint map for a
      // withdrawn epoch: releasing into the new one would undercount it.
      if (epoch != _epoch) return;
      if (_stored > 0) _stored -= 1;
      if (identical(_byFingerprint[event.fingerprint], entry)) {
        _byFingerprint.remove(event.fingerprint);
      }
    }

    final sender = await _senderOrNull();
    final config = (await sender?.loadState())?.config;
    if (!_allows(epoch)) return;
    if (config != null &&
        config.isFresh(_now()) &&
        config.dropFingerprints.contains(event.fingerprint)) {
      release();
      await _stats?.increment(PipelineStats.droppedConfig);
      _setDelivery(entry.id, DeliveryState.rejected);
      return;
    }

    final json = event.toJson();
    shrinkEnvelope(json);
    if (validateEnvelope(json) != null) {
      await _stats?.increment(PipelineStats.reporterErrors);
    }
    if (!_allows(epoch)) {
      // Consent was withdrawn while this event was being built.
      release();
      return;
    }
    final written = await outbox.writeEvent(json);
    if (!_allows(epoch)) return;
    if (!written) {
      release();
      _setDelivery(entry.id, DeliveryState.rejected);
      return;
    }
    entry.written = true;
    if (entry.unpersisted > 0) _countRepeat(entry, counted: true);
    _scheduleFlush();
    _shadow(event);
  }

  /// The native live values (memory, thermal, power, disk) for a Dart event;
  /// `null` off the main isolate or when native doesn't answer in time.
  Future<Map<String, Object?>?> _liveDevice() async {
    final bridge = env.nativeDiagnostics;
    if (bridge == null || !_isMainIsolate) return null;
    try {
      return await bridge.deviceSnapshot().timeout(
        const Duration(milliseconds: 500),
      );
    } catch (_) {
      return null;
    }
  }

  Future<DeviceSnapshot> _device() async {
    DeviceSnapshot snapshot;
    try {
      snapshot = await (env.deviceSnapshot ?? DeviceInfoCollector.collect)()
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      snapshot = DeviceInfoCollector.minimal();
    }
    final channel = env.testScope?.channel;
    return channel == null
        ? snapshot
        : DeviceSnapshot(
            app: {...snapshot.app, 'channel': channel},
            device: snapshot.device,
          );
  }

  Map<String, Object?> _runtime() {
    final runtime = RuntimeSnapshot.collect(
      lifecycle: LiveState.lifecycle ?? _lifecycle(),
      preferences: env.appPreferences,
    );
    // This reporter's own clock (tests, background isolates) wins.
    runtime['uptime_ms'] = _uptime.elapsedMilliseconds;
    if (_installAgeBucket != null) {
      runtime['install_age_bucket'] = _installAgeBucket;
    }
    return runtime;
  }

  Map<String, Object?> _appState() {
    final read = env.appPreferences;
    if (read == null) return <String, Object?>{};
    return AppStateSnapshot.collect(read);
  }

  /// `app` block plus what this run knows about updates.
  Map<String, Object?> _appBlock(Map<String, Object?> base) {
    final app = <String, Object?>{...base};
    if (_previousBuild != null) app['previous_build'] = _previousBuild;
    if (_firstLaunchAfterUpdate != null) {
      app['first_launch_after_update'] = _firstLaunchAfterUpdate;
    }
    return app;
  }

  // ---- sessions, health (plan Phase 2) --------------------------------------

  /// The main isolate's session id (also on every event).
  String get sessionId => _sessionId ??= _uuid.v4();

  /// Only the main isolate owns the health counters: a headless background
  /// engine neither counts nor sends a heartbeat (it would race the main
  /// isolate's read-modify-write of the same file).
  HealthStore? get _mainHealth => _isMainIsolate ? _health : null;

  Future<bool> _hasHeartbeatDue() async {
    try {
      return await _mainHealth?.hasDue() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Starts the session file, once per consent epoch. Main isolate only,
  /// consent first: without it nothing is written, and breadcrumbs stay in
  /// memory. Everything here is off the startup path (it runs after the first
  /// frame) and none of it throws.
  Future<void> beginSession() {
    if (!_isMainIsolate || kIsWeb) return Future<void>.value();
    return _sessionStart ??= (_startFuture = _beginSession());
  }

  Future<void> _beginSession() async {
    try {
      final epoch = _epoch;
      bool alive() => _allows(epoch);
      if (!await canReport()) {
        _sessionStart = null;
        return;
      }
      final root = await _storage();
      final store = _sessions;
      final health = _mainHealth;
      if (root == null || store == null || health == null) {
        _sessionStart = null;
        return;
      }
      final snapshot = await _device();
      // Every step below that writes is preceded by this check: a consent
      // withdrawal mid-start must not bring a file back after the wipe.
      if (!alive()) {
        _sessionStart = null;
        return;
      }
      final app = snapshot.app;
      _currentBuild = app['build'] is int ? app['build'] as int : null;

      await _loadBuildHistory(root, epoch);
      if (!alive()) return;
      try {
        await _installId(root, epoch);
        final created = await InstallId.createdAt(root);
        if (created != null) {
          _installAgeBucket = installAgeBucket(_now().difference(created));
        }
      } catch (_) {}

      DateTime? boot;
      bool? traced;
      try {
        boot = await env.bootTime?.call();
      } catch (_) {}
      try {
        traced = await env.debuggerAttached?.call();
      } catch (_) {}
      if (!alive()) return;

      _sessionStartedAt = _now();
      final record = SessionRecord(
        sessionId: sessionId,
        pid: pid,
        startedAt: _sessionStartedAt!,
        updatedAt: _now(),
        version: app['version'] as String?,
        build: _currentBuild,
        previousBuild: _previousBuild,
        platform: snapshot.device['platform'] as String?,
        channel: app['channel'] as String?,
        osBuild: snapshot.device['os_build'] as String?,
        bootTime: boot,
        launchSource: LiveState.launchSource,
        lifecycle: _lifecycle() ?? LiveState.lifecycle,
        debug: env.isDebug,
        debuggerAttached: traced,
      );
      final recorder = SessionRecorder(
        store: store,
        record: record,
        collect: _collectSession,
        allowed: alive,
        now: _now,
        urgentDelay: env.sessionUrgentDelay,
        relaxedDelay: env.sessionRelaxedDelay,
        onWriteFailure: () => _count(PipelineStats.reporterErrors),
      );
      _recorder = recorder;
      Breadcrumbs.onAdded = (_) => recorder.markDirty();
      _resetProcessState(epoch);
      LiveState.onRouteOrLifecycleChanged = () {
        recorder.markDirty(urgent: true);
        _pushProcessState();
      };
      // The session file first, then the summary naming it, then the count:
      // a native crash in between is matched to this session (file or
      // summary), so it is never counted as a session a second time.
      await recorder.writeNow();
      if (!alive()) return;
      _pushProcessState();

      if (!_sessionCounted) {
        _sessionCounted = true;
        await health.sessionStarted(
          at: _sessionStartedAt,
          build: _currentBuild,
          previousBuild: _previousBuild,
          platform: record.platform,
          channel: record.channel,
        );
      }
      if (!alive()) return;
      if (record.foreground) await _countForeground();
      final evicted = await store.prune(currentId: record.sessionId);
      if (evicted > 0) {
        await _stats?.increment(PipelineStats.sessionsEvicted, evicted);
      }
    } catch (_) {
      _sessionStart = null;
    }
  }

  void _resetProcessState(int epoch) {
    final bridge = env.nativeDiagnostics;
    _processState?.stop();
    _processState = bridge == null
        ? null
        : ProcessStateThrottle(
            send: (value) async {
              await mutateStorage(
                _mutation(epoch),
                () => bridge.setProcessState(value),
              );
            },
            now: _now,
          );
  }

  /// The process-state summary (plan Phase 4 item 6): build (added natively),
  /// session, foreground, route. On the session triggers, throttled to 1/s.
  void _pushProcessState() {
    try {
      final throttle = _processState;
      if (throttle == null || _consent != true) return;
      throttle.update(
        ProcessStateValue(
          sessionId: sessionId,
          foreground: (LiveState.lifecycle ?? _lifecycle()) == 'resumed',
          route: LiveState.route,
        ),
      );
    } catch (_) {}
  }

  void _collectSession(SessionRecord record) {
    record
      ..launchSource = LiveState.launchSource
      ..lifecycle = LiveState.lifecycle ?? _lifecycle()
      ..route = LiveState.route
      ..routeStack = List<String>.of(LiveState.routeStack)
      ..breadcrumbs = Breadcrumbs.snapshot()
      ..appState = _appState()
      ..runtime = _runtime();
  }

  Future<void> _countForeground() async {
    if (_foregroundCounted) return;
    _foregroundCounted = true;
    await _mainHealth?.foregroundReached(
      at: _sessionStartedAt,
      build: _currentBuild,
    );
  }

  void _countUiErrorSession() {
    if (_uiErrorCounted || _mainHealth == null) return;
    _uiErrorCounted = true;
    unawaited(
      _mainHealth?.uiErrorSession(at: _sessionStartedAt, build: _currentBuild),
    );
  }

  /// Lifecycle change from the app (see `CrashReporter`). `paused` and
  /// `detached` are written immediately; `detached` is the clean exit.
  void noteLifecycle(String state) {
    try {
      LiveState.noteLifecycle(state);
      final recorder = _recorder;
      if (recorder == null) return;
      recorder.record.cleanExit = state == 'detached';
      if (state == 'resumed') unawaited(_countForeground());
      if (state == 'paused' || state == 'detached') {
        unawaited(recorder.writeNow());
      }
    } catch (_) {}
  }

  Future<void> _endSession() async {
    final recorder = _recorder;
    _recorder = null;
    _sessionStart = null;
    _sessionStartedAt = null;
    _sessionCounted = false;
    _foregroundCounted = false;
    _uiErrorCounted = false;
    Breadcrumbs.onAdded = null;
    LiveState.onRouteOrLifecycleChanged = null;
    _processState?.stop();
    _processState = null;
    if (recorder != null) {
      try {
        await recorder.stop().timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
  }

  Future<void> _loadBuildHistory(Directory root, int epoch) async {
    try {
      final file = File(p.join(root.path, 'build_history.json'));
      final stored = await readJsonObject(file);
      final storedBuild = stored?['build'] is int
          ? stored!['build'] as int
          : null;
      final storedPrevious = stored?['previous_build'] is int
          ? stored!['previous_build'] as int
          : null;
      final current = _currentBuild;
      if (current == null) {
        _previousBuild = storedPrevious;
        _firstLaunchAfterUpdate = null;
        return;
      }
      if (storedBuild == null) {
        _previousBuild = null;
        _firstLaunchAfterUpdate = false;
      } else if (storedBuild != current) {
        _previousBuild = storedBuild;
        _firstLaunchAfterUpdate = true;
      } else {
        _previousBuild = storedPrevious;
        _firstLaunchAfterUpdate = false;
      }
      if (storedBuild != current && _allows(epoch)) {
        await mutateStorage(
          _mutation(epoch),
          () => writeJsonAtomic(file, <String, Object?>{
            'build': current,
            'previous_build': _previousBuild,
          }),
        );
      }
    } catch (_) {}
  }

  /// Looks at the sessions earlier runs left behind: applies the unclean-exit
  /// heuristic to each one nobody has examined, emits `oom` (suspected) for
  /// the ones that qualify, credits `crashed_sessions`, and marks every one
  /// examined so the rotation may delete it.
  ///
  /// [nativeMatched] lets steps 4 to 5b pass the ids of sessions a native
  /// record already explained (they run the native collector first).
  ///
  /// [nativeCleanExits] names sessions whose run quit cleanly by the native
  /// `clean_exit` hook (iOS/macOS `applicationWillTerminate`).
  ///
  /// [nativeCrashWindows] names suspect sessions an unmatched MetricKit crash
  /// may explain (see [nativeCrashWindows]).
  Future<int> examineSessions({
    Set<String> nativeMatched = const {},
    Set<String> nativeCleanExits = const {},
    Set<String> nativeCrashWindows = const {},
  }) {
    final run = _examineSessions(
      nativeMatched,
      nativeCleanExits,
      nativeCrashWindows,
    );
    _examining = run;
    return run;
  }

  /// The native clean exits seen by [collectNative] so far.
  Set<String> get nativeCleanExits => _nativeCleanExits;

  /// Suspect sessions inside an unmatched fatal MetricKit crash's time range,
  /// seen by [collectNative] so far.
  Set<String> get nativeCrashWindows => _nativeCrashWindows;

  Future<int> _examineSessions(
    Set<String> nativeMatched,
    Set<String> nativeCleanExits,
    Set<String> nativeCrashWindows,
  ) async {
    var flagged = 0;
    try {
      if (!_isMainIsolate || !await canReport()) return 0;
      final epoch = _epoch;
      bool alive() => _allows(epoch);
      await _storage();
      final store = _sessions;
      final outbox = _outbox;
      final health = _mainHealth;
      if (store == null || outbox == null || health == null) return 0;
      final snapshot = await _device();
      if (!alive()) return 0;

      DateTime? boot;
      bool? traced;
      try {
        boot = await env.bootTime?.call();
      } catch (_) {}
      try {
        traced = await env.debuggerAttached?.call();
      } catch (_) {}
      if (!alive()) return 0;
      final build = snapshot.app['build'] is int
          ? snapshot.app['build'] as int
          : null;
      final current = CurrentRun(
        platform: (snapshot.device['platform'] as String?) ?? '',
        build: build,
        osBuild: snapshot.device['os_build'] as String?,
        bootTime: boot,
        debug: env.isDebug,
        debuggerAttached: traced,
        nativeCleanExitSignal: env.nativeCleanExitSignal,
      );

      final previous = await store.list(
        onCorrupt: () => _count(PipelineStats.corruptFiles),
      );
      String? installId;
      for (final session in previous) {
        if (session.sessionId == _sessionId || session.examined) continue;
        if (!alive()) return flagged;
        if (nativeCleanExits.contains(session.sessionId)) {
          session.cleanExit = true;
        }
        final matched = nativeMatched.contains(session.sessionId);
        final inCrashWindow = nativeCrashWindows.contains(session.sessionId);
        // Held by an earlier launch, which already compared that launch's
        // run with this session: only a clean exit or a crash record that
        // arrived since can clear it now (fix round 1, M1).
        final deferredEarlier =
            session.deferredBy != null && session.deferredBy != sessionId;
        var verdict = deferredEarlier
            ? resolveDeferredUncleanExit(
                previous: session,
                nativeMatched: matched,
                nativeCrashWindow: inCrashWindow,
              )
            : evaluateUncleanExit(
                previous: session,
                nativeMatched: matched,
                current: current,
              );
        if (!deferredEarlier && verdict.suspected && inCrashWindow) {
          verdict = const UncleanExitVerdict(false, 'native_crash_window');
        }
        if (!deferredEarlier &&
            verdict.suspected &&
            env.deferUncleanExitOneLaunch) {
          // First launch to see it: wait one launch for a late crash record.
          session.deferredBy = sessionId;
          try {
            if (alive()) await store.write(session);
          } catch (_) {}
          continue;
        }
        if (verdict.suspected) {
          installId ??= await _installId(_root!, epoch);
          if (installId == null || !alive()) return flagged;
          // The id comes from the session id: if the `examined` rewrite below
          // fails and the next launch emits this event again, it is the same
          // event (same outbox file, same server row).
          final event = buildSuspectedOomEvent(
            session: session,
            eventId: _uuid.v5(
              Namespace.url.value,
              'huda-oom:${session.sessionId}',
            ),
            capturedAt: _now(),
            deviceApp: snapshot.app,
            device: snapshot.device,
            installId: installId,
          );
          final json = event.toJson();
          shrinkEnvelope(json);
          if (!await outbox.writeEvent(json)) {
            // Keep the evidence: not examined, so the next launch retries.
            continue;
          }
          flagged += 1;
          await health.crashedSession(
            sessionId: session.sessionId,
            sessionStart: session.startedAt,
            build: session.build,
            platform: session.platform,
            channel: session.channel,
          );
        }
        session
          ..examined = true
          ..verdict = verdict.reason;
        try {
          if (alive()) await store.write(session);
        } catch (_) {}
      }
      if (!alive()) return flagged;
      final evicted = await store.prune(currentId: _sessionId);
      if (evicted > 0) {
        await _stats?.increment(PipelineStats.sessionsEvicted, evicted);
      }
    } catch (_) {}
    return flagged;
  }

  /// A headless background engine: one small file under `sessions/bg/` when
  /// the task starts and one when it ends (own rotation, last 10). Never
  /// touches `sessions/`, and the health counters don't count it.
  String? _backgroundId;
  SessionRecord? _backgroundRecord;
  int? _backgroundEpoch;

  Future<void> beginBackgroundSession(String task) =>
      _trackWrite(_beginBackgroundSession(task));

  Future<void> _beginBackgroundSession(String task) async {
    try {
      if (_isMainIsolate || kIsWeb) return;
      LiveState.noteLaunchSource(LaunchSource.backgroundTask);
      if (!await canReport()) return;
      final epoch = _epoch;
      await _storage();
      final store = _sessions;
      if (store == null) return;
      // A background task has seconds, not a device lookup: whatever the
      // snapshot has not produced within 300 ms is left out.
      final snapshot = await _device().timeout(
        const Duration(milliseconds: 300),
        onTimeout: DeviceInfoCollector.minimal,
      );
      if (!await canReport() || !_allows(epoch)) return;
      final id = _backgroundId ??= _uuid.v4();
      final record = SessionRecord(
        sessionId: id,
        pid: pid,
        startedAt: _now(),
        updatedAt: _now(),
        version: snapshot.app['version'] as String?,
        build: snapshot.app['build'] is int
            ? snapshot.app['build'] as int
            : null,
        platform: snapshot.device['platform'] as String?,
        channel: env.testScope?.channel ?? snapshot.app['channel'] as String?,
        osBuild: snapshot.device['os_build'] as String?,
        launchSource: LaunchSource.backgroundTask,
        lifecycle: 'background',
        debug: env.isDebug,
        background: true,
        runtime: _runtime(),
      );
      _backgroundRecord = record;
      _backgroundEpoch = epoch;
      await store.write(record);
      await store.prune(currentId: id, background: true);
    } catch (_) {}
  }

  Future<void> endBackgroundSession(bool ok) =>
      _trackWrite(_endBackgroundSession(ok));

  Future<void> _endBackgroundSession(bool ok) async {
    try {
      final record = _backgroundRecord;
      final store = _sessions;
      final epoch = _backgroundEpoch;
      if (record == null ||
          store == null ||
          epoch == null ||
          !await canReport() ||
          !_allows(epoch)) {
        return;
      }
      record
        ..cleanExit = true
        ..updatedAt = _now()
        ..breadcrumbs = Breadcrumbs.snapshot()
        ..verdict = ok ? 'task_ok' : 'task_failed';
      await store.write(record);
    } catch (_) {}
  }

  /// Bumps the day's `exit_counts` (native collectors in steps 4/5 use it).
  /// Counted against today and the running build ([build] when the caller
  /// knows it before the session has started): background kills are read at
  /// the next launch, and today's row is the one that has sessions.
  Future<void> countExit(String name, {int by = 1, int? build}) async {
    try {
      if (!await canReport()) return;
      await _storage();
      await _mainHealth?.addExit(name, build: build ?? _currentBuild, by: by);
    } catch (_) {}
  }

  // ---- native records (plan Phase 4 item 8) ---------------------------------

  /// Collects the native inbox: maps every record to an envelope (matched to
  /// the session it ended, attributed to the build that crashed), writes the
  /// outbox, credits crashed sessions and exit counts, then acknowledges
  /// (two-phase: only what reached the outbox is acknowledged). Returns the
  /// ids of the sessions a native record explained, for [examineSessions].
  ///
  /// Main isolate only. Without consent (or in debug) native records are
  /// discarded, never stored.
  Future<Set<String>> collectNative() {
    final running = _nativeRun;
    if (running != null) return running;
    final run = _collectNative();
    _nativeRun = run;
    run.whenComplete(() {
      if (identical(_nativeRun, run)) {
        _desktopDrainActive = false;
        _nativeRun = null;
      }
    });
    return run;
  }

  Future<Set<String>> _collectNative() async {
    final bridge = env.nativeDiagnostics;
    if (bridge == null || !_isMainIsolate || kIsWeb) return _nativeMatched;
    try {
      final epoch = _epoch;
      if (env.isDebug || !await canReport()) {
        if (_wipePending == null) await _discardNative(onlyOff: !env.isDebug);
        return _nativeMatched;
      }
      // Drain records made while reporting was disabled before collecting
      // again. A failed or missing method must not expose those records.
      if (!await _nativeReady(epoch, retry: true)) return _nativeMatched;
      if (!_allows(epoch)) return _nativeMatched;
      bool alive() => _allows(epoch);
      final root = await _storage();
      final store = _sessions;
      final outbox = _outbox;
      if (root == null || store == null || outbox == null) {
        return _nativeMatched;
      }
      final pending = await bridge.collectPending();
      if (pending == null || !alive()) return _nativeMatched;
      for (final state in pending.processStates) {
        final id = state.sessionId;
        if (state.cleanExit && id != null) _nativeCleanExits.add(id);
      }
      final snapshot = await _device();
      if (!alive()) return _nativeMatched;
      final build = snapshot.app['build'] is int
          ? snapshot.app['build'] as int
          : null;
      final desktop = switch (snapshot.device['platform']) {
        'windows' => 'windows',
        'linux' => 'linux',
        _ => null,
      };
      if (desktop != null) {
        _desktopDrainActive = true;
        await _activeFlush;
        if (!alive()) return _nativeMatched;
      }
      final windowsReceipts = desktop == 'windows'
          ? WindowsNativeReceipts(root, _now())
          : null;
      DesktopNativeMapping? desktopMapping;

      final acked = <String>[];
      // A file is acknowledged only if every event built from it reached the
      // outbox (one MetricKit payload can hold several diagnostics).
      final failed = <String>{};
      final exitCounts = <String, int>{...pending.exitCounts};
      final countFiles = <String>[];
      if (pending.records.isNotEmpty) {
        final sessions = await store.list(
          onCorrupt: () => _count(PipelineStats.corruptFiles),
        );
        final background = await store.list(background: true);
        if (!alive()) return _nativeMatched;
        final installId = await _installId(root, epoch);
        if (installId == null) return _nativeMatched;
        final memos = desktop == null
            ? await _readExceptionMemos(root)
            : const <NsExceptionMemo>[];
        if (!alive()) return _nativeMatched;
        final context = NativeMapContext(
          deviceApp: snapshot.app,
          device: snapshot.device,
          capturedAt: _now(),
          sessions: sessions,
          backgroundSessions: background,
          installId: installId,
          currentSessionId: _sessionId,
          currentBuild: build,
          currentVersion: snapshot.app['version'] as String?,
          processStates: pending.processStates,
          incompleteDiagnosticsSinceMs: pending.incompleteDiagnosticsSinceMs,
          recentExceptions: memos,
        );
        if (desktop != null) {
          desktopMapping = await mapDesktopNativeRecords(
            pending.records,
            context,
            platform: desktop,
            root: root,
            outbox: outbox,
            receipts: windowsReceipts,
          );
          if (!alive()) return _nativeMatched;
          acked.addAll(desktopMapping.retire);
        }
        final mapped = desktopMapping == null
            ? mapNativeRecords(pending.records, context)
            : NativeMapResult(desktopMapping.events, const []);
        countFiles.addAll(mapped.countFiles);
        acked.addAll(mapped.absorbedFiles);
        failed.addAll(mapped.deferredFiles);
        // Whether or not the crash event reaches the outbox: its file stays
        // in the inbox until it does, and these sessions are not an `oom`.
        _nativeCrashWindows.addAll(mapped.crashWindowSessions);
        if (mapped.unrecognizedFiles.isNotEmpty) {
          acked.addAll(mapped.unrecognizedFiles);
          await _stats?.increment(
            PipelineStats.mxUnrecognized,
            mapped.unrecognizedFiles.length,
          );
        }
        if (mapped.unreadableFiles.isNotEmpty) {
          acked.addAll(mapped.unreadableFiles);
          await _stats?.increment(
            PipelineStats.nativeParseFailures,
            mapped.unreadableFiles.length,
          );
        }
        if (mapped.lockedReminderFiles.isNotEmpty) {
          acked.addAll(mapped.lockedReminderFiles);
          await _stats?.increment(
            PipelineStats.nativeHandledLocked,
            mapped.lockedReminderFiles.length,
          );
        }
        // The outbox replaces by stable event ID. Reserve the pair before
        // the first write so a partial read after an interruption cannot
        // overwrite its merged envelope with the exception alone.
        if (!alive()) return _nativeMatched;
        final updates = mapped.exceptionMemos;
        final reservations = _reserveExceptionMemos(memos, updates);
        final eventMemos = {
          for (final memo in updates)
            if (memo.eventFile case final file?) file: memo,
        };
        final unreservedCompetingFiles = <String>{};
        if (updates.isNotEmpty) {
          final saved = await _writeExceptionMemos(
            root,
            reservations.values,
            epoch,
          );
          if (!alive()) return _nativeMatched;
          for (final memo in updates) {
            if (saved && reservations.containsKey(memo.id)) continue;
            unreservedCompetingFiles.addAll(memo.competingFiles);
            failed.addAll(memo.competingFiles);
            if (memo.eventFile case final file?) failed.add(file);
            if (memo.consumedBy case final ref?) {
              failed.add(ref.split('#').first);
            }
          }
        }
        final toConfirm = <NativeEventOut>[];
        final linuxReceipts = desktop == 'linux'
            ? await _mainHealth?.desktopReceipts() ?? const <String>{}
            : const <String>{};
        var written = 0;
        for (final out in mapped.events) {
          if (!alive()) return _nativeMatched;
          if (unreservedCompetingFiles.contains(out.files.first)) continue;
          final memo = eventMemos[out.files.first];
          if (memo != null && failed.contains(memo.eventFile)) continue;
          final json = out.envelope;
          final channel = env.testScope?.channel;
          if (channel != null && json['app'] is Map<String, Object?>) {
            json['app'] = <String, Object?>{...json['app'] as Map<String, Object?>, 'channel': channel};
          }
          shrinkEnvelope(json);
          if (validateEnvelope(json) != null) {
            await _stats?.increment(PipelineStats.reporterErrors);
            if (!alive()) return _nativeMatched;
          }
          // Not written: keep the native files, the next launch retries
          // with the same event id.
          final windowsWrite = desktopMapping?.windowsWrites[out.files.first];
          final persisted =
              linuxReceipts.contains(out.files.first) ||
              (windowsWrite == null
                  ? await outbox.writeEvent(json)
                  : await windowsReceipts!.persist(windowsWrite, outbox, json));
          if (!persisted) {
            failed.addAll(out.files);
            continue;
          }
          if (!alive()) return _nativeMatched;
          if (memo != null && reservations[memo.id]!.pendingWrite) {
            reservations[memo.id] = reservations[memo.id]!.copyWith(
              pendingWrite: false,
            );
            toConfirm.add(out);
          }
          written += 1;
          acked.addAll(out.files);
          final match = out.match;
          // Only a death explains a session's end: a handled failure in it
          // must not keep the unclean-exit heuristic from looking at it.
          if (match != null &&
              !out.nonFatal &&
              _sessionEndingKinds.contains(out.kind)) {
            _nativeMatched.add(match.session.sessionId);
          }
          final credit = out.creditSession;
          if (credit != null && alive()) {
            await _mainHealth?.crashedSession(
              sessionId: credit.sessionId,
              sessionStart: credit.startedAt,
              build: credit.build,
              platform: credit.platform,
              channel: env.testScope?.channel ?? credit.channel,
            );
          }
          final unmatched = out.unmatched;
          if (unmatched != null && alive()) {
            final session = unmatched.sessionId;
            if (session != null) {
              await _mainHealth?.crashedSession(
                sessionId: session,
                sessionStart: unmatched.at,
                build: unmatched.build,
                platform: snapshot.device['platform'] as String?,
                channel: env.testScope?.channel ?? unmatched.channel,
              );
            } else {
              await _mainHealth?.unmatchedCrashSession(
                id: unmatched.id,
                at: unmatched.at,
                build: unmatched.build,
                platform: snapshot.device['platform'] as String?,
                channel: env.testScope?.channel ?? unmatched.channel,
              );
            }
          }
        }
        if (!alive()) return _nativeMatched;
        if (toConfirm.isNotEmpty) {
          final confirmed = await _writeExceptionMemos(
            root,
            reservations.values,
            epoch,
          );
          if (!alive()) return _nativeMatched;
          if (!confirmed) {
            for (final out in toConfirm) {
              failed.addAll(out.files);
            }
          }
        }
        if (written > 0) _scheduleFlush();
        // Counts of a file whose event failed wait for that file's next
        // collect (fix round 1, m4).
        mapped.exitCountsByFile.forEach((file, counts) {
          if (failed.contains(file)) return;
          counts.forEach(
            (name, by) => exitCounts[name] = (exitCounts[name] ?? 0) + by,
          );
        });
      }
      if (!alive()) return _nativeMatched;
      final batch = pending.countBatch;
      final health = _mainHealth;
      if (desktop != null) {
        final retire = acked.toSet().difference(failed);
        final desktopCounts = desktopMapping?.counts ?? const {};
        final written = await health?.applyDesktopBatch(
          batch: batch,
          stats: pending.stats,
          files: {
            for (final entry in desktopCounts.entries)
              if (retire.contains(entry.key)) entry.key: entry.value,
          },
          currentBuild: build,
          platform: desktop,
          channel: snapshot.app['channel'] as String?,
          nativeExitCounts: pending.exitCounts,
        );
        if (written != true) return _nativeMatched;
      } else if (batch != null && health != null) {
        // Counts and stats are one native batch: a repeat after a lost ack
        // adds only what grew (fix round 2 #5).
        final statsDelta = await health.applyNativeBatch(
          batch: batch,
          counts: exitCounts,
          stats: pending.stats,
          currentBuild: build,
          platform: snapshot.device['platform'] as String?,
          channel: snapshot.app['channel'] as String?,
        );
        for (final entry in statsDelta.entries) {
          await _stats?.increment(entry.key, entry.value);
        }
      } else {
        for (final entry in exitCounts.entries) {
          await countExit(entry.key, by: entry.value, build: build);
        }
        for (final entry in pending.stats.entries) {
          await _stats?.increment(entry.key, entry.value);
        }
      }
      final lmk = pending.lowMemoryKillReportSupported;
      if (lmk != null && alive()) {
        await _mainHealth?.setExitValue(
          'lmk_report_supported',
          lmk ? 1 : 0,
          build: build,
        );
      }
      if (!alive()) return _nativeMatched;
      acked.addAll(countFiles);
      await bridge.ack(
        NativeAck(
          files: [
            for (final file in acked)
              if (!failed.contains(file)) file,
          ],
          exitCounts: exitCounts,
          countBatch: batch,
          stats: pending.stats,
        ),
      );
    } catch (_) {
      _count(PipelineStats.reporterErrors);
    }
    return _nativeMatched;
  }

  /// Native kinds that end the session they matched (the process died), for
  /// [examineSessions]' `nativeMatched`. Not `native_handled`.
  static const Set<String> _sessionEndingKinds = {
    EventKind.nativeCrash,
    EventKind.jvmCrash,
    EventKind.anr,
    EventKind.oom,
    EventKind.abnormalExit,
    EventKind.nsException,
    EventKind.watchdog,
  };

  /// iOS/macOS: NSException pairing state, bounded to 3 days and 16 records
  /// across both confirmed writes and pending retries.
  static const String _memoFile = 'native_memos.json';
  static const Duration _memoAge = Duration(days: 3);

  Future<List<NsExceptionMemo>> _readExceptionMemos(Directory root) async {
    final String contents;
    try {
      contents = await File(p.join(root.path, _memoFile)).readAsString();
    } on PathNotFoundException {
      return const [];
    }
    // Let other I/O failures stop this collect. The file may contain a
    // pending pair, so treating it as absent could undo its reservation.
    try {
      final json = jsonDecode(contents);
      if (json is! Map) return const [];
      final cutoff = _now().subtract(_memoAge);
      return [
        for (final (list, pending) in [
          (json['ns_exceptions'], false),
          (json['pending_ns_exceptions'], true),
        ])
          if (list is List)
            for (final item in list)
              if (NsExceptionMemo.tryParse(item, pendingWrite: pending)
                  case final memo?)
                if ((memo.rememberedAt ?? memo.at).isAfter(cutoff)) memo,
      ];
    } catch (_) {
      return const [];
    }
  }

  Map<String, NsExceptionMemo> _reserveExceptionMemos(
    List<NsExceptionMemo> kept,
    List<NsExceptionMemo> updates,
  ) {
    const limit = 16;
    final previous = {for (final memo in kept) memo.id: memo};
    // Hold pending reservations until they succeed or expire. Reserve space
    // for this batch before filling the remaining slots with recent history.
    // Inputs beyond the cap stay in the native inbox for a later collect.
    final reserved = {
      for (final memo in kept)
        if (memo.pendingWrite) memo.id: memo,
    };
    final now = _now();
    for (final memo in updates) {
      if (reserved.length == limit && !reserved.containsKey(memo.id)) continue;
      final old = previous[memo.id];
      final alreadyWritten =
          old != null && !old.pendingWrite && old.consumedBy == memo.consumedBy;
      reserved[memo.id] = memo.copyWith(
        pendingWrite:
            (memo.eventFile != null || memo.pendingWrite) && !alreadyWritten,
        rememberedAt: old?.rememberedAt ?? now,
      );
    }
    final history = kept.toList()
      ..sort(
        (a, b) => (b.rememberedAt ?? b.at).compareTo(a.rememberedAt ?? a.at),
      );
    for (final memo in history) {
      if (reserved.length == limit) break;
      reserved.putIfAbsent(memo.id, () => memo);
    }
    return reserved;
  }

  Future<bool> _writeExceptionMemos(
    Directory root,
    Iterable<NsExceptionMemo> memos,
    int epoch,
  ) async {
    try {
      return await mutateStorage(_mutation(epoch), () async {
            await writeJsonAtomic(File(p.join(root.path, _memoFile)), {
              'ns_exceptions': [
                for (final memo in memos)
                  if (!memo.pendingWrite) memo.toJson(),
              ],
              'pending_ns_exceptions': [
                for (final memo in memos)
                  if (memo.pendingWrite) memo.toJson(),
              ],
            });
            return true;
          }) ??
          false;
    } catch (_) {
      _count(PipelineStats.reporterErrors);
      return false;
    }
  }

  /// FOSS without consent (and debug builds): native records are
  /// acknowledged and discarded (principle 6).
  Future<bool> _discardNative({
    ConsentDecision? preparing,
    bool onlyOff = false,
  }) async {
    try {
      final bridge = env.nativeDiagnostics;
      if (bridge == null || !_isMainIsolate) return true;
      final epoch = _epoch;
      final loadGate = env.consentGate;
      final discard = env.discardConsent;
      Future<bool> retire() async {
        if (loadGate == null || discard == null) return bridge.discardPending();
        final current = preparing ?? await (await loadGate()).read();
        if (onlyOff && current?.enabled == true) return false;
        return discard(current);
      }

      final discarded = await retire().timeout(
        const Duration(seconds: 2),
        onTimeout: () => false,
      );
      if (loadGate == null && discarded && _allows(epoch)) {
        _nativeNeedsDiscard = false;
      }
      return discarded;
    } catch (_) {
      return false;
    }
  }

  /// Crash-loop safety (plan Phase 4 item 9): if a fatal native record shows
  /// the previous process died within 10 s of starting, collect and send now
  /// instead of 3 s after the first frame, so the report gets out even if
  /// this launch crashes the same way. Bounded to 2 s; never awaited by the
  /// startup path.
  Future<bool> crashLoopCheck({
    Duration budget = const Duration(seconds: 2),
  }) async {
    final bridge = env.nativeDiagnostics;
    if (bridge == null || !_isMainIsolate || kIsWeb || env.isDebug) {
      return false;
    }
    try {
      return await _crashLoopCheck(
        bridge,
        budget,
      ).timeout(budget, onTimeout: () => false);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _crashLoopCheck(
    NativeDiagnostics bridge,
    Duration budget,
  ) async {
    final epoch = _epoch;
    if (!await canReport() || !await _nativeReady(epoch)) {
      return false;
    }
    final hints = await bridge.crashLoopHint();
    if (!_allows(epoch) || !isCrashLoop(hints)) return false;
    Breadcrumbs.add(
      'diagnostics',
      env.testScope == null ? 'crash loop: early send' : 'crash loop: early collect',
    );
    await collectNative();
    if (!_allows(epoch)) return false;
    await flush(budget: budget);
    return true;
  }

  Future<bool> _nativeReady(int epoch, {bool retry = false}) async {
    if (!_allows(epoch)) return false;
    final loadGate = env.consentGate;
    if (loadGate == null) {
      return !_nativeNeedsDiscard || (retry && await _discardNative());
    }
    final gate = await loadGate();
    final decision = await gate.read();
    if (!_allows(epoch) || decision?.generation != _consentGeneration) {
      return false;
    }
    void markReady() {
      final refreshSummary = _nativeNeedsDiscard && _processState != null;
      _nativeNeedsDiscard = false;
      if (refreshSummary) {
        // Android ignored the first process summary while discard was pending.
        _resetProcessState(epoch);
        _pushProcessState();
      }
    }

    if (decision?.mode == ConsentMode.granted) {
      markReady();
      return true;
    }
    if (decision?.mode != ConsentMode.pending) return false;
    _nativeNeedsDiscard = true;
    if (!retry) return false;
    await _discardNative(preparing: decision);
    final retired = await gate.read();
    final ready =
        _allows(epoch) &&
        retired?.generation == decision?.generation &&
        retired?.mode == ConsentMode.granted;
    if (ready) markReady();
    return ready;
  }

  // ---- storage, sender, consent -------------------------------------------

  StorageMutation? _mutation(int epoch) {
    final loadGate = env.consentGate;
    if (loadGate == null) return null;
    final generation = _consentGeneration;
    return <T>(FutureOr<T> Function() action) async {
      if (generation == null || !_allows(epoch)) return null;
      final gate = await loadGate();
      return gate.locked(() async {
        final current = await gate.read();
        if (!_allows(epoch) ||
            current?.enabled != true ||
            current?.generation != generation) {
          return null;
        }
        return action();
      });
    };
  }

  Future<String?> _installId(Directory root, int epoch) =>
      mutateStorage(
        _mutation(epoch),
        () => InstallId.getOrCreate(root, fixedId: env.testScope?.installId),
      );

  Future<Directory?> _storage() async {
    final epoch = _epoch;
    if (!_allows(epoch)) return null;
    if (_root != null) return _root;
    try {
      final base = await env.directory();
      if (base == null || !_allows(epoch)) return null;
      if (_root != null) return _root;
      final scope = env.testScope;
      final root = scope == null
          ? base
          : Directory(p.join(base.path, scope.channel));
      _root = root;
      final mutation = _mutation(epoch);
      _stats = PipelineStats(root, now: _now, mutation: mutation);
      _outbox = Outbox(
        root,
        caps: env.caps,
        stats: _stats,
        now: _now,
        mutation: mutation,
      );
      _sessions = SessionStore(root, now: _now, mutation: mutation);
      _health = HealthStore(
        root,
        now: _now,
        stats: _stats,
        allowed: () => _allows(epoch),
        mutation: mutation,
      );
      return root;
    } catch (_) {
      return null;
    }
  }

  Future<DiagnosticsSender?> _senderOrNull() async {
    if (_sender != null) return _sender;
    final epoch = _epoch;
    final root = await _storage();
    final outbox = _outbox;
    if (root == null || outbox == null || !_allows(epoch)) return null;
    if (_sender != null) return _sender;
    final mutation = _mutation(epoch);
    final loadGate = env.consentGate;
    final generation = _consentGeneration;
    return _sender = DiagnosticsSender(
      root: root,
      outbox: outbox,
      endpoint: env.endpoint,
      apiKey: env.apiKey,
      clientFactory: env.clientFactory,
      allowed: () => _allows(epoch),
      mutation: mutation,
      confirmAllowed: loadGate == null
          ? null
          : () async {
              final decision = await (await loadGate()).read();
              return decision?.enabled == true &&
                  decision?.generation == generation;
            },
      now: _now,
      stats: _stats,
      tuning: env.tuning,
      heartbeat: _isMainIsolate
          ? _HeartbeatBridge(this, epoch, _mainHealth, _stats)
          : null,
      onDelivery: (ids, state) {
        if (!_allows(epoch)) return;
        for (final id in ids) {
          _setDelivery(id, state);
        }
      },
    );
  }

  Future<bool> _loadConsent() => _consentLoad ??= _readConsent();

  Future<bool> _readConsent() async {
    final revision = _consentRevision;
    var saved = false;
    ConsentDecision? shared;
    try {
      final loadGate = env.consentGate;
      if (loadGate == null) {
        saved = await env.loadConsent();
      } else {
        final gate = await loadGate();
        shared = await gate.read();
        if (shared == null) {
          await env.loadConsent(); // Migrate a preexisting FOSS choice.
          shared = await gate.read();
        }
        saved = shared?.enabled == true;
      }
    } catch (_) {
      saved = false;
    }
    if (revision == _consentRevision) {
      if (_consentGeneration != null &&
          _consentGeneration != shared?.generation) {
        // A reused headless engine still has the old generation's stores.
        // Any operation already awaiting I/O keeps those guarded objects.
        _epoch += 1;
        _sender?.cancel();
        _forgetReports();
        _forgetStorage();
      }
      if (_consent == false && saved && env.consentGate != null) {
        Breadcrumbs.clear();
      }
      _consentGeneration = shared?.generation;
      if (env.consentGate != null) {
        _nativeNeedsDiscard = shared?.mode == ConsentMode.pending;
      }
      _consent = saved;
    }
    return _consent == true && _wipePending == null;
  }

  Future<void> _startup() async {
    try {
      final epoch = _epoch;
      if (!await canReport()) {
        // Recover if the app was killed after saving the off decision but
        // before deleting the old queue.
        if (_consent == false && _epoch == epoch) {
          final loadGate = env.consentGate;
          if (loadGate != null) {
            final gate = await loadGate();
            await gate.locked(() async {
              if ((await gate.read())?.enabled != true) {
                await _wipeStorage(strict: true);
              }
            });
            if (_isMainIsolate && _consent == false) {
              await _discardNative(onlyOff: true);
            }
          } else if (_isMainIsolate) {
            await clearPending();
          } else {
            await _wipeStorage();
          }
        }
        return;
      }
      if (!_allows(epoch)) return;
      await migrateLegacy();
      if (!_allows(epoch)) return;
      if (_isMainIsolate) {
        await beginSession();
        if (!_allows(epoch)) return;
        // Native records first, so a session they explain is not judged by
        // the unclean-exit heuristic (plan Phase 2 item 2).
        final matched = await collectNative();
        if (!_allows(epoch)) return;
        await examineSessions(
          nativeMatched: matched,
          nativeCleanExits: _nativeCleanExits,
          nativeCrashWindows: _nativeCrashWindows,
        );
      }
      if (_allows(epoch)) await flush();
    } catch (_) {}
  }

  /// Wraps the legacy SharedPreferences queue into schema 2 events (once).
  Future<int> migrateLegacy() =>
      env.testScope == null ? _trackWrite(_migrateLegacy()) : Future.value(0);

  Future<int> _migrateLegacy() async {
    final epoch = _epoch;
    try {
      if (!await canReport() || !_allows(epoch)) return 0;
      final preferences =
          await (env.preferences ?? SharedPreferences.getInstance)();
      // Nothing queued by an older version: no device lookup, no install id,
      // no files. This is the case on every start after the first.
      if (!preferences.containsKey(kLegacyQueueKey)) return 0;
      final root = await _storage();
      final outbox = _outbox;
      if (root == null || outbox == null) return 0;
      final snapshot = await _device();
      if (!_allows(epoch)) return 0;
      final installId = await _installId(root, epoch);
      if (installId == null || !_allows(epoch)) return 0;
      return await migrateLegacyQueue(
        preferences: preferences,
        outbox: outbox,
        now: _now(),
        allowed: () => _allows(epoch),
        build: (raw, index, entry) {
          final device = <String, Object?>{...snapshot.device};
          final legacyDevice = entry['device'];
          if (legacyDevice is Map) {
            final model = legacyDevice['model'];
            final version = legacyDevice['version'];
            final maker = legacyDevice['manufacturer'];
            if (model is String && model != 'Unknown') device['model'] = model;
            if (version is String && version != 'Unknown') {
              device['os_version'] = version;
            }
            if (maker is String && maker != 'Unknown') {
              device['manufacturer'] = maker;
            }
          }
          return buildDartEvent(
            raw: raw,
            context: DiagnosticContext(
              app: snapshot.app,
              device: device,
              installId: installId,
              sessionId: _sessionId ??= _uuid.v4(),
              isMainIsolate: _isMainIsolate,
            ),
            capturedAt: _now(),
            sources: const ['legacy_queue'],
            breadcrumbs: const [],
          );
        },
      );
    } catch (_) {
      return 0;
    }
  }

  void _scheduleFlush() {
    if (env.testScope != null ||
        env.isDebug ||
        _consent == false ||
        _wipePending != null) {
      return;
    }
    _flushTimer?.cancel();
    _flushTimer = Timer(env.flushDebounce, () {
      _guarded(() async {
        await flush();
      });
    });
  }

  void _setDelivery(String eventId, DeliveryState state) {
    final canonical = _aliases[eventId] ?? eventId;
    final previous = _delivery[canonical];
    // `sent` is final; never fall back from it.
    if (previous == DeliveryState.sent && state != DeliveryState.sent) return;
    _delivery[canonical] = state;
    if (_delivery.length > 200) _delivery.remove(_delivery.keys.first);
    if (!_updates.isClosed) _updates.add(DeliveryUpdate(canonical, state));
    for (final entry in _aliases.entries) {
      if (entry.value == canonical && !_updates.isClosed) {
        _updates.add(DeliveryUpdate(entry.key, state));
      }
    }
  }

  /// Events still waiting when a send was skipped show as "will retry".
  void _markWaiting() {
    for (final entry in _delivery.entries.toList()) {
      if (entry.value == DeliveryState.saved ||
          entry.value == DeliveryState.sending) {
        _setDelivery(entry.key, DeliveryState.retryLater);
      }
    }
  }

  // ---- D10 shadow write ----------------------------------------------------

  void _shadow(DiagnosticEvent event) {
    if (env.testScope != null || !env.shadowLegacy || !_isMainIsolate) return;
    final hasTransport = env.consentGate == null
        ? env.legacyInsert != null
        : env.consentLegacyInsert != null;
    if (!hasTransport) return;
    if (event.severity != Severity.fatal &&
        event.severity != Severity.ui &&
        event.severity != Severity.error) {
      return;
    }
    final app = event.app;
    final device = event.device;
    final stack = event.dartStack;
    final row = <String, Object?>{
      'error':
          '[${event.exception['mechanism']}] ${event.title}'
          '${stack == null ? '' : '\n\n$stack'}',
      'user_message': '',
      'device': <String, Object?>{
        'model': device['model'] ?? 'Unknown',
        'version': device['os_version'] ?? 'Unknown',
        'manufacturer': device['manufacturer'] ?? 'Unknown',
        'platform': device['platform'],
        'event_id': event.eventId,
        'shadow': true,
      },
      'app_version': '${app['version']}+${app['build']}',
    };
    if (!_supabaseReady) {
      if (_shadowQueue.length < 50) _shadowQueue.add(row);
      return;
    }
    unawaited(_shadowInsert(row));
  }

  Future<void> _shadowInsert(Map<String, Object?> row) async {
    final epoch = _epoch;
    if (!_allows(epoch)) return;
    try {
      if (env.consentGate == null) {
        await env.legacyInsert!(row);
      } else {
        final sender = await _senderOrNull();
        if (sender != null && _allows(epoch)) {
          await env.consentLegacyInsert!(sender, row);
        }
      }
    } catch (_) {
      // Never surfaced; counted so the comparison after a week is honest.
      if (_allows(epoch)) await _stats?.increment(PipelineStats.shadowFailed);
    }
  }

  Future<void> dispose() async {
    _flushTimer?.cancel();
    for (final entry in _byId.values) {
      entry.repeatTimer?.cancel();
    }
    await _updates.close();
  }
}

/// Hands the daily heartbeat to the sender and takes its outcome back.
class _HeartbeatBridge implements HeartbeatSource {
  _HeartbeatBridge(this._reporter, this._epoch, this._health, this._stats);

  final DiagnosticsReporter _reporter;
  final int _epoch;
  final HealthStore? _health;
  final PipelineStats? _stats;

  @override
  Future<Heartbeat?> next() async {
    final health = _health;
    final root = _reporter._root;
    if (health == null || root == null || !_reporter._allows(_epoch)) {
      return null;
    }
    String? installId;
    try {
      installId = await _reporter._installId(root, _epoch);
    } catch (_) {}
    final pipeline = await _stats?.snapshot() ?? const {};
    return health.nextDue(installId: installId, pipeline: pipeline);
  }

  @override
  Future<void> resolve(Heartbeat heartbeat, HealthAnswer answer) async {
    await _health?.resolve(heartbeat, answer);
  }
}

/// `<1d | 1-7d | 7-30d | 30-90d | >90d`: bucketed, never a date.
String installAgeBucket(Duration age) {
  final days = age.inHours / 24;
  if (days < 1) return '<1d';
  if (days < 7) return '1-7d';
  if (days < 30) return '7-30d';
  if (days < 90) return '30-90d';
  return '>90d';
}
