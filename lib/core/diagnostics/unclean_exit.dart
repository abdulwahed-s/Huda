import 'breadcrumbs.dart';
import 'classify.dart';
import 'diagnostic_event.dart';
import 'session_store.dart';

/// What the collector knows about *this* run, to compare with the previous
/// session (plan Phase 2 item 2).
class CurrentRun {
  const CurrentRun({
    required this.platform,
    required this.build,
    required this.osBuild,
    this.bootTime,
    this.debug = false,
    this.debuggerAttached,
    this.nativeCleanExitSignal = false,
  });

  /// `android | ios | macos | windows | linux`.
  final String platform;
  final int? build;
  final String? osBuild;

  /// `null` = unknown (native supplies it in steps 4 to 5b): never flag.
  final DateTime? bootTime;

  /// This run is a debug build.
  final bool debug;

  /// `null` = unknown (native supplies it later): never flag.
  final bool? debuggerAttached;

  /// Whether a native `clean_exit` hook exists for [platform]. Without one, a
  /// normal quit can't be told from a kill, so macOS (until step 5) is not
  /// eligible. iOS always is: leaving the app goes through `inactive` and
  /// `paused`, which the recorder writes immediately.
  final bool nativeCleanExitSignal;
}

class UncleanExitVerdict {
  const UncleanExitVerdict(this.suspected, this.reason);

  final bool suspected;

  /// `suspected`, or the first rule that stopped it.
  final String reason;

  @override
  String toString() => 'UncleanExitVerdict($suspected, $reason)';
}

/// How far apart two boot-time readings of the same boot may be (the OS
/// reports it with second resolution and a little jitter).
const Duration kBootTimeTolerance = Duration(seconds: 30);

/// The unclean-foreground-exit rules, as a **pure function** of the previous
/// session, whether a native record matched it, and the current run. The
/// first rule that fails decides the reason.
///
/// Flags `oom` (suspected) only if **all** hold:
/// 1. the platform can show it (iOS; macOS once a native clean-exit hook
///    exists; never Android, which has ExitInfo, nor Windows/Linux, which
///    have OS records or the exit monitor);
/// 2. the session wasn't examined already;
/// 3. its last lifecycle was `resumed`;
/// 4. `clean_exit` is false;
/// 5. no native record matched it;
/// 6. the build is unchanged (an update is not an OOM);
/// 7. the OS build is unchanged;
/// 8. the boot time is unchanged (not a reboot), both readings known;
/// 9. the previous session was not a debug build, and neither run had a
///    debugger attached (unknown counts as "don't flag").
///
/// Anything unknown (`null` build, OS build, boot time, debugger flag) means
/// "don't flag": a false `oom` is worse than a missed one.
UncleanExitVerdict evaluateUncleanExit({
  required SessionRecord previous,
  required bool nativeMatched,
  required CurrentRun current,
}) {
  const no = UncleanExitVerdict.new;

  final platform = current.platform;
  final eligible =
      platform == 'ios' ||
      (platform == 'macos' && current.nativeCleanExitSignal);
  if (!eligible) return no(false, 'platform_not_eligible');
  if (previous.platform != null && previous.platform != platform) {
    return no(false, 'platform_changed');
  }
  if (previous.background) return no(false, 'background_session');
  if (previous.examined) return no(false, 'already_examined');
  if (previous.lifecycle != 'resumed') return no(false, 'not_foreground');
  if (previous.cleanExit) return no(false, 'clean_exit');
  if (nativeMatched) return no(false, 'native_record_matched');

  final before = previous.build;
  final now = current.build;
  if (before == null || now == null) return no(false, 'build_unknown');
  if (before != now) return no(false, 'build_changed');

  final osBefore = previous.osBuild;
  final osNow = current.osBuild;
  if (osBefore == null || osNow == null) return no(false, 'os_build_unknown');
  if (osBefore != osNow) return no(false, 'os_build_changed');

  final bootBefore = previous.bootTime;
  final bootNow = current.bootTime;
  if (bootBefore == null || bootNow == null) {
    return no(false, 'boot_time_unknown');
  }
  if (bootBefore.difference(bootNow).abs() > kBootTimeTolerance) {
    return no(false, 'rebooted');
  }

  if (previous.debug || current.debug) return no(false, 'debug_build');
  final tracedBefore = previous.debuggerAttached;
  final tracedNow = current.debuggerAttached;
  if (tracedBefore == null || tracedNow == null) {
    return no(false, 'debugger_unknown');
  }
  if (tracedBefore || tracedNow) return no(false, 'debugger_attached');

  return const UncleanExitVerdict(true, 'suspected');
}

/// The second look at a session an **earlier** launch found suspected and
/// held for one more launch (iOS/macOS, [SessionRecord.deferredBy]). That
/// launch already compared build, OS build, boot time and debugger with the
/// run that followed the session; this launch's run may differ (an update, a
/// reboot or an OS update in between) and says nothing about how the session
/// ended, so it is not compared again. Only what arrived since counts:
/// - a native `clean_exit` for the session's run → `clean_exit`;
/// - a native crash record matched to it → `native_record_matched`;
/// - an unmatched MetricKit crash whose time range covers it
///   ([nativeCrashWindow]) → `native_crash_window` (probably that crash, so
///   not an `oom`, and no credit either: it can't be told apart);
/// - otherwise it stays suspected.
UncleanExitVerdict resolveDeferredUncleanExit({
  required SessionRecord previous,
  required bool nativeMatched,
  bool nativeCrashWindow = false,
}) {
  const no = UncleanExitVerdict.new;
  if (previous.examined) return no(false, 'already_examined');
  if (previous.cleanExit) return no(false, 'clean_exit');
  if (nativeMatched) return no(false, 'native_record_matched');
  if (nativeCrashWindow) return no(false, 'native_crash_window');
  return const UncleanExitVerdict(true, 'suspected');
}

/// Builds the suspected-`oom` envelope for [session]: its breadcrumbs, memory,
/// route and app state, attributed to the build that **ran** (principle 7).
///
/// [deviceApp] and [device] are the current device snapshot blocks (same
/// device); the app version and build come from the session.
DiagnosticEvent buildSuspectedOomEvent({
  required SessionRecord session,
  required String eventId,
  required DateTime capturedAt,
  required Map<String, Object?> deviceApp,
  required Map<String, Object?> device,
  String? installId,
}) {
  final platform = (device['platform'] as String?) ?? session.platform ?? '';
  final occurredAt = session.updatedAt;

  final type = 'SuspectedOutOfMemory';
  const message = 'foreground session ended without a clean exit';
  final fingerprint = computeFingerprint(
    kind: EventKind.oom,
    type: '${type}_$platform',
    message: message,
    frames: const [],
  );

  final crumbs = <Map<String, Object?>>[];
  for (final Breadcrumb crumb in session.breadcrumbs) {
    crumbs.add(<String, Object?>{
      't_ms': crumb.at.difference(occurredAt).inMilliseconds,
      'cat': crumb.category,
      'msg': crumb.message,
    });
  }
  while (crumbs.length > Breadcrumbs.capacity) {
    crumbs.removeAt(0);
  }

  final app = <String, Object?>{
    ...deviceApp,
    'version': session.version,
    'build': session.build,
    'build_source': 'session',
    'previous_build': session.previousBuild,
    if (session.channel != null) 'channel': session.channel,
    'session_id': session.sessionId,
    if (installId != null) 'install_id': installId,
  };

  final appState = <String, Object?>{...session.appState};
  if (session.route != null) appState['route'] = session.route;
  if (session.routeStack.isNotEmpty) {
    appState['route_stack'] = session.routeStack;
  }

  return DiagnosticEvent(
    eventId: eventId,
    fingerprint: fingerprint,
    kind: EventKind.oom,
    severity: Severity.fatal,
    handled: false,
    title: '$type: $message',
    culprit: null,
    occurredAt: occurredAt,
    occurredAtPrecision: 'window',
    capturedAt: capturedAt,
    sources: const ['session_heuristic'],
    tags: const ['suspected'],
    occurrences: 1,
    app: app,
    device: device,
    runtime: <String, Object?>{...session.runtime},
    appState: appState,
    process: <String, Object?>{'pid': session.pid},
    exception: <String, Object?>{
      'type': type,
      'message': message,
      'mechanism': Mechanism.uncleanExit,
      'causes': const <String>[],
      'chain': const <Object?>[],
    },
    threads: const <Map<String, Object?>>[],
    dartStack: null,
    breadcrumbs: crumbs,
    scrubbed: const <String>[],
  );
}
