import 'breadcrumbs.dart';
import 'classify.dart';
import 'diagnostic_event.dart';
import 'session_store.dart';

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

  final String platform;
  final int? build;
  final String? osBuild;

  final DateTime? bootTime;

  final bool debug;

  final bool? debuggerAttached;

  final bool nativeCleanExitSignal;
}

class UncleanExitVerdict {
  const UncleanExitVerdict(this.suspected, this.reason);

  final bool suspected;

  final String reason;

  @override
  String toString() => 'UncleanExitVerdict($suspected, $reason)';
}

const Duration kBootTimeTolerance = Duration(seconds: 30);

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
