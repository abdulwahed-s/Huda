import 'dart:async';
import 'dart:io' show Platform;

import 'package:bloc/bloc.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../cache/cache_helper.dart';
import '../keys/hadith_key.dart';
import '../services/crash_reporting_consent.dart';
import 'breadcrumbs.dart';
import 'classify.dart';
import 'device_info.dart';
import 'diagnostics_paths.dart';
import 'diagnostics_lab.dart';
import 'diagnostics_reporter.dart';
import 'live_state.dart';
import 'native_bridge.dart';
import 'sender.dart';

export 'classify.dart' show Mechanism;
export 'diagnostics_reporter.dart' show DeliveryUpdate;
export 'live_state.dart' show LaunchSource, bootReason;
export 'nav_observer.dart' show DiagnosticsNavigatorObserver;
export 'sender.dart' show DeliveryState, SendReport, SendStatus;

/// Plan D10: for the first release with the new pipeline, also write
/// `fatal`/`ui`/`error` events to legacy `error_reports`, then compare counts
/// after a week. Remove this flag (and `_legacyInsert`) in the next release.
const bool _shadowLegacy = true;

/// The app-wide entry point. The public API stays source-compatible with the
/// old reporter: `report(error, stack, source: ...)`, `flushPending()`,
/// `setFossConsent()`, `clearPending()`.
///
/// All of the logic lives in [DiagnosticsReporter]; this class only wires the
/// production pieces (paths, consent, Supabase endpoint, connectivity).
class CrashReporter {
  CrashReporter._();

  static DiagnosticsReporter? _instance;

  static DiagnosticsReporter get instance =>
      _instance ??= DiagnosticsReporter(_environment());

  @visibleForTesting
  static void debugReplaceInstance(DiagnosticsReporter? reporter) =>
      _instance = reporter;

  static final NativeDiagnostics? _native =
      DiagnosticsPaths.currentPlatform != null
      ? MethodChannelNativeDiagnostics()
      : null;

  static final bool _apple = !kIsWeb && (Platform.isIOS || Platform.isMacOS);

  static ReporterEnvironment _environment() => ReporterEnvironment(
    directory: DiagnosticsPaths.resolve,
    wipeStorage: CrashReportingConsent.requiresExplicitConsent
        ? () => DiagnosticsPaths.wipe(strict: true)
        : DiagnosticsPaths.wipe,
    consentGate: CrashReportingConsent.requiresExplicitConsent
        ? CrashReportingConsent.gate
        : null,
    persistConsent: CrashReportingConsent.persist,
    discardConsent: CrashReportingConsent.discard,
    nativeDiagnostics: _native,
    // macOS: `applicationWillTerminate` writes the native `clean_exit`, so a
    // normal quit can be told from a kill (iOS is eligible without it).
    nativeCleanExitSignal: !kIsWeb && Platform.isMacOS,
    // MetricKit crash records can arrive after the collector ran.
    deferUncleanExitOneLaunch: _apple,
    bootTime: _native == null
        ? null
        : () async => (await _native?.processInfo())?.bootTime,
    debuggerAttached: _native == null
        ? null
        : () async => (await _native?.processInfo())?.debuggerAttached,
    requiresConsent: CrashReportingConsent.requiresExplicitConsent,
    loadConsent: CrashReportingConsent.canReport,
    endpoint: (diagnosticsLabEnabled ? DiagnosticsLabConfig.stubEndpoint : null) ??
        Uri.parse('$supabaseUrl/functions/v1/crash-ingest'),
    apiKey: diagnosticsLabEnabled && DiagnosticsLabConfig.stubPort != 0
        ? ''
        : supabaseAnonKey,
    testScope: diagnosticsLabEnabled ? DiagnosticsLabConfig.scope : null,
    isDebug: kDebugMode,
    isOnline: diagnosticsLabEnabled && DiagnosticsLabConfig.stubPort != 0
        ? null
        : _isOnline,
    shadowLegacy: !diagnosticsLabEnabled && _shadowLegacy,
    legacyInsert: _legacyInsert,
    consentLegacyInsert: _consentLegacyInsert,
    appPreferences: (key) => CacheHelper.sharedPreferences.get(key),
    lifecycle: () {
      try {
        return WidgetsBinding.instance.lifecycleState?.name;
      } catch (_) {
        return null;
      }
    },
    frameStamp: () {
      try {
        return SchedulerBinding.instance.currentFrameTimeStamp;
      } catch (_) {
        return null;
      }
    },
  );

  static Future<bool> _isOnline() async {
    try {
      final results = await Connectivity().checkConnectivity().timeout(
        const Duration(seconds: 3),
      );
      return !results.contains(ConnectivityResult.none);
    } catch (_) {
      // Unknown is not offline: try, and let the backoff handle failure.
      return true;
    }
  }

  static Future<void> _legacyInsert(Map<String, Object?> row) async {
    await Supabase.instance.client.from('error_reports').insert(row);
  }

  static Future<void> _consentLegacyInsert(
    DiagnosticsSender sender,
    Map<String, Object?> row,
  ) async {
    final client = Supabase.instance.client;
    final auth = client.auth;
    if (auth.currentSession?.isExpired ?? false) {
      try {
        await auth.refreshSession();
      } catch (_) {
        final expiresAt = auth.currentSession?.expiresAt;
        if (expiresAt != null &&
            DateTime.now().millisecondsSinceEpoch > expiresAt * 1000) {
          rethrow;
        }
      }
    }
    final headers = <String, String>{
      ...client.rest.headers,
      ...client.headers,
      'Content-Profile': 'public',
      'Prefer': 'return=minimal',
    };
    headers.putIfAbsent('apikey', () => supabaseAnonKey);
    headers.putIfAbsent(
      'Authorization',
      () => 'Bearer ${auth.currentSession?.accessToken ?? supabaseAnonKey}',
    );
    await sender.postLegacy(
      Uri.parse('$supabaseUrl/rest/v1/error_reports'),
      row,
      headers: headers,
    );
  }

  // ---- reporting -----------------------------------------------------------

  /// Reports an error. Synchronous at the call site; returns the event id (or
  /// `null` when nothing will be recorded: debug build, no consent, storm cap).
  ///
  /// [source] is the legacy label from `main.dart` (`flutter`, `platform`,
  /// `zone`); [mechanism] overrides it.
  static String? report(
    Object? error,
    StackTrace? stack, {
    String source = 'dart',
    String? mechanism,
    String? flutterLibrary,
    String? flutterContext,
  }) {
    try {
      return instance.report(
        error,
        stack,
        mechanism: mechanism ?? Mechanism.fromSource(source),
        flutterLibrary: flutterLibrary,
        flutterContext: flutterContext,
      );
    } catch (_) {
      return null;
    }
  }

  /// For background isolates: completes once the event is in the outbox.
  static Future<String?> reportAndWait(
    Object? error,
    StackTrace? stack, {
    String mechanism = Mechanism.backgroundIsolate,
  }) async {
    try {
      return await instance.reportAndWait(error, stack, mechanism: mechanism);
    } catch (_) {
      return null;
    }
  }

  /// A failure that was caught and handled but still matters (plan Phase 1
  /// item 5). Only at chosen critical paths.
  static String? recordHandled(
    Object error,
    StackTrace? stack, {
    String reason = '',
    Map<String, Object?> extra = const {},
  }) {
    try {
      return instance.recordHandled(error, stack, reason: reason, extra: extra);
    } catch (_) {
      return null;
    }
  }

  /// The id of the event already created for [exception], so the error screen
  /// doesn't create a second one. `null` when there's no consent.
  static String? eventIdFor(Object? exception) {
    try {
      return instance.eventIdFor(exception);
    } catch (_) {
      return null;
    }
  }

  static Stream<DeliveryUpdate> get deliveryUpdates => instance.deliveryUpdates;

  static DeliveryState? deliveryOf(String eventId) =>
      instance.deliveryOf(eventId);

  static Future<bool> canReport() => instance.canReport();

  // ---- lifecycle -----------------------------------------------------------

  /// Called from `main()` after the binding exists. No I/O: it marks this as
  /// the main isolate, listens for lifecycle changes and memory pressure,
  /// starts the session file as soon as the first frame is out (consent
  /// permitting), and schedules the first flush for 3 s after the first frame.
  static void initializeMain() {
    try {
      instance.markMainIsolate();
      DeviceInfoCollector.nativeSnapshot = _native?.deviceSnapshot;
      // Crash loop (plan Phase 4 item 9): right after `runApp`, bounded to
      // 2 s, never awaited, so it can't hold up the first frame.
      unawaited(
        Future<void>(() async {
          final collected = await instance.crashLoopCheck();
          if (diagnosticsLabEnabled) {
            await DiagnosticsLabConfig.runStartupTrigger(
              retryEarlyCollection: collected ? null : instance.crashLoopCheck,
            );
          }
        }),
      );
      WidgetsBinding.instance.addObserver(_LifecycleObserver());
      if (Bloc.observer is! _BlocErrorObserver) {
        Bloc.observer = _BlocErrorObserver(Bloc.observer);
      }
      unawaited(
        WidgetsBinding.instance.waitUntilFirstFrameRasterized.then((_) {
          unawaited(instance.beginSession());
          Timer(const Duration(seconds: 3), () {
            unawaited(instance.startup());
            _watchConnectivity();
          });
        }),
      );
    } catch (_) {}
  }

  static StreamSubscription<List<ConnectivityResult>>? _connectivity;

  /// Connectivity changes become breadcrumbs (and `runtime.network`).
  static void _watchConnectivity() {
    try {
      if (_connectivity != null) return;
      final connectivity = Connectivity();
      unawaited(
        connectivity.checkConnectivity().then(
          (results) => LiveState.noteNetwork(_networkName(results)),
          onError: (Object _) {},
        ),
      );
      _connectivity = connectivity.onConnectivityChanged.listen(
        (results) => LiveState.noteNetwork(_networkName(results)),
        onError: (Object _) {},
      );
    } catch (_) {}
  }

  static String _networkName(List<ConnectivityResult> results) {
    for (final (kind, name) in const [
      (ConnectivityResult.wifi, 'wifi'),
      (ConnectivityResult.ethernet, 'ethernet'),
      (ConnectivityResult.mobile, 'cellular'),
      (ConnectivityResult.vpn, 'vpn'),
      (ConnectivityResult.bluetooth, 'other'),
      (ConnectivityResult.other, 'other'),
    ]) {
      if (results.contains(kind)) return name;
    }
    return 'none';
  }

  // ---- context hooks (one-liners at the call sites) -------------------------

  /// A bootstrap `_guard` step started. Sets `runtime.boot_phase` until it
  /// ends.
  static void bootStepStarted(String name) {
    try {
      // No crumb yet: one crumb per step, when it ends (with its duration).
      // `boot_phase` still names the step while it runs.
      LiveState.bootPhaseStarted(name);
    } catch (_) {}
  }

  /// The step ended: [result] is `ok`, `timeout` or `failed`. Clears its part
  /// of `boot_phase`.
  static void bootStepEnded(String name, String result) {
    try {
      final ms = LiveState.bootPhaseEnded(name);
      Breadcrumbs.add('boot', '$name $result ${ms}ms');
    } catch (_) {}
  }

  /// The app was entered from [source] (`LaunchSource.*`). The first one in
  /// the first seconds names the launch; every one leaves a crumb. [detail] is
  /// a short fixed label, never user data.
  static void noteLaunch(String source, String detail) {
    try {
      LiveState.noteLaunchSource(source);
      Breadcrumbs.add('launch', detail);
    } catch (_) {}
  }

  /// A link was received: only scheme, host and path are kept (no query,
  /// fragment, user info or port).
  static void noteDeepLink(Uri? uri, {String source = LaunchSource.deepLink}) {
    try {
      noteLaunch(source, 'link ${linkLabel(uri)}');
    } catch (_) {}
  }

  /// Mushaf pack state transition (`pack` = `hafs`/`tajweed`/`indopak`).
  static void noteMushafPack(String pack, String status) {
    try {
      LiveState.noteMushafPack(pack, status);
    } catch (_) {}
  }

  /// A headless background run (WorkManager/BGTask) started or ended.
  /// Bounded (500 ms) and never throws: the task must always complete.
  static Future<void> backgroundSessionStarted(String task) async {
    try {
      await instance
          .beginBackgroundSession(task)
          .timeout(const Duration(milliseconds: 500));
    } catch (_) {}
  }

  static Future<void> backgroundSessionEnded(bool ok) async {
    try {
      await instance
          .endBackgroundSession(ok)
          .timeout(const Duration(milliseconds: 500));
    } catch (_) {}
  }

  static bool get isMainIsolate => instance.isMainIsolate;

  /// Called after `Supabase.initialize` (D10 shadow writes wait for it).
  static void supabaseReady() {
    try {
      instance.supabaseReady();
    } catch (_) {}
  }

  static Future<void> flushPending() async {
    await instance.flush();
  }

  /// Sends now; [force] ignores the backoff (the person tapped retry).
  static Future<SendReport?> flushNow({bool force = false}) =>
      instance.flush(force: force);

  /// Background tasks: send with a bounded budget.
  static Future<void> flushWithBudget([
    Duration budget = const Duration(seconds: 5),
  ]) async {
    await instance.flush(budget: budget);
  }

  /// Waits (at most [timeout]) for pending outbox writes. Call before a
  /// restart so the report survives it.
  static Future<void> awaitPendingWrites({
    Duration timeout = const Duration(milliseconds: 500),
  }) => instance.awaitPendingWrites(timeout: timeout);

  static Future<bool> submitFeedback(
    String eventId,
    String message, {
    String? contactEmail,
  }) => instance.submitFeedback(eventId, message, contactEmail: contactEmail);

  // ---- consent -------------------------------------------------------------

  static Future<void> setFossConsent(bool enabled) async {
    // Only FOSS asks. Other flavors report by default and have no switch.
    if (!CrashReportingConsent.requiresExplicitConsent) return;
    await instance.setConsent(enabled);
  }

  static Future<void> clearPending() => instance.clearPending();
}

class _LifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    CrashReporter.instance.noteLifecycle(state.name);
    if (state == AppLifecycleState.resumed) {
      CrashReporter.instance.onResume();
    }
  }

  @override
  void didHaveMemoryPressure() => LiveState.noteMemoryPressure();
}

/// Logs `onError` only (plan Phase 2 item 3): no per-state-change crumbs.
class _BlocErrorObserver extends BlocObserver {
  _BlocErrorObserver(this._previous);

  final BlocObserver _previous;

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    Breadcrumbs.add('bloc', '${bloc.runtimeType} error ${error.runtimeType}');
    _previous.onError(bloc, error, stackTrace);
    super.onError(bloc, error, stackTrace);
  }
}
