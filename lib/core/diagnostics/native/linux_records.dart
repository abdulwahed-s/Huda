// Linux run evidence. The monitor publishes the wait status and this child's
// private sidecars together, by atomic rename. Only the complete outer file
// is collected/acked. No raw maps, paths, or handler blobs leave this mapper.
import 'dart:convert';

import '../classify.dart';
import '../dart_stack.dart';

/// The desktop wire step passes [base] to the shared native _base and these
/// fields to _envelope. That path owns session matching, scrubbing, envelope
/// size limits, UUIDs and fingerprint hashing for all native platforms.
class LinuxEvent {
  const LinuxEvent({
    required this.base,
    required this.kind,
    required this.severity,
    required this.type,
    required this.fingerprintType,
    required this.title,
    required this.exception,
    required this.sources,
    this.culprit,
    this.fingerprintFrames = const [],
    this.threads = const [],
    this.tags = const [],
    this.uptimeMs,
  });

  final Map<String, Object?> base;
  final String kind, severity, type, fingerprintType, title;
  final String? culprit;
  final List<DiagnosticFrame> fingerprintFrames;
  final Map<String, Object?> exception;
  final List<Map<String, Object?>> threads;
  final List<String> sources, tags;
  final int? uptimeMs;
}

/// Pipeline stats are tied to this immutable record's ack. An unreadable
/// sidecar may coexist with a good event witnessed by the monitor.
class LinuxMapping {
  const LinuxMapping({
    this.event,
    this.stats = const {},
    this.unreadable = false,
  });
  final LinuxEvent? event;
  final Map<String, int> stats;
  final bool unreadable;
}

const _signals = <int, String>{
  1: 'SIGHUP',
  2: 'SIGINT',
  3: 'SIGQUIT',
  4: 'SIGILL',
  5: 'SIGTRAP',
  6: 'SIGABRT',
  7: 'SIGBUS',
  8: 'SIGFPE',
  9: 'SIGKILL',
  10: 'SIGUSR1',
  11: 'SIGSEGV',
  12: 'SIGUSR2',
  13: 'SIGPIPE',
  14: 'SIGALRM',
  15: 'SIGTERM',
  24: 'SIGXCPU',
  25: 'SIGXFSZ',
  31: 'SIGSYS',
};

Map<String, Object?>? _sidecar(Object? data) {
  if (data is! String || data.length > 128 * 1024) return null;
  try {
    final value = jsonDecode(data);
    return value is Map<String, Object?> ? value : null;
  } on FormatException {
    return null;
  }
}

int? _address(Object? value) => value is String && value.startsWith('0x')
    ? int.tryParse(value.substring(2), radix: 16)
    : null;
String _hex(int value) => '0x${value.toRadixString(16)}';
bool _time(Object? value) =>
    value is int && value > 0 && value <= 8640000000000000;

final _mapsLine = RegExp(
  r'^([a-fA-F\d]+)-([a-fA-F\d]+)\s+[-rwxps]{4}\s+([a-fA-F\d]+)\s+\S+\s+\d+\s+(.+)$',
);
final _buildId = RegExp(r'^(?:[a-fA-F0-9]{2}){1,64}$');

List<Map<String, Object?>> _frames(
  Map<String, Object?> handler,
  Map<String, Object?>? modules,
) {
  final images = modules?['images'];
  final maps = handler['maps'];
  // backtrace() starts in our handler, then the signal trampoline. The
  // interrupted PC from ucontext identifies the first *application* frame.
  final pc = _address(handler['pc']);
  final bt = handler['backtrace'];
  final trace = bt is List
      ? bt.take(64).map(_address).whereType<int>().toList()
      : <int>[];
  final index = pc == null ? -1 : trace.indexOf(pc);
  final addresses = <int>[?pc, if (index >= 0) ...trace.skip(index + 1)];
  final out = <Map<String, Object?>>[];
  for (final address in addresses.take(64)) {
    String? name, buildId;
    int? offset;
    if (images is List) {
      for (final image in images.take(192).whereType<Map>()) {
        final lo = _address(image['lo']),
            hi = _address(image['hi']),
            bias = _address(image['base']);
        if (lo == null ||
            hi == null ||
            bias == null ||
            address < lo ||
            address >= hi ||
            address < bias) {
          continue;
        }
        if (image['name'] case final String module) {
          name = module.split('/').last;
        }
        if (image['build_id'] case final String id when _buildId.hasMatch(id)) {
          buildId = id.toLowerCase();
        }
        offset = address - bias;
        break;
      }
    }
    if (name == null && maps is List) {
      for (final line in maps.take(512).whereType<String>()) {
        final match = _mapsLine.firstMatch(line);
        if (match == null) continue;
        final lo = int.tryParse(match[1]!, radix: 16);
        final hi = int.tryParse(match[2]!, radix: 16);
        final fileOffset = int.tryParse(match[3]!, radix: 16);
        if (lo == null ||
            hi == null ||
            fileOffset == null ||
            address < lo ||
            address >= hi) {
          continue;
        }
        name = match[4]!.split('/').last;
        offset = fileOffset + address - lo;
        break;
      }
    }
    out.add({
      'address': _hex(address),
      'module': name ?? '?',
      if (offset != null) 'offset': offset,
      if (buildId != null) 'build_id': buildId,
      'in_app': name == 'huda' || name == 'libapp.so',
    });
  }
  return out;
}

/// Null means a different platform/companion owns [file]. Filenames are
/// stable acknowledgement IDs, and no other records may confirm this run.
LinuxMapping? mapLinuxRecord(String file, Map<String, Object?>? json) {
  if (!file.startsWith('exit-') &&
      !file.startsWith('handler-') &&
      !file.startsWith('hang-')) {
    return null;
  }
  const bad = LinuxMapping(unreadable: true);
  if (json == null) return bad;
  final pid = json['pid'], start = json['started_at'];
  if (pid is! int || pid <= 0 || !_time(start)) return bad;
  final type = json['type'];
  if (type == 'linux_unconfirmed' && file.startsWith('handler-')) {
    return const LinuxMapping(stats: {'unconfirmed_native': 1});
  }
  final hang = type == 'linux_hang' && file.startsWith('hang-');
  if (!hang && (type != 'linux_exit' || !file.startsWith('exit-'))) return bad;
  final at = json[hang ? 'timestamp' : 'ended_at'];
  if (!_time(at)) return bad;
  final stats = <String, int>{};
  Map<String, Object?>? sidecar(String key) {
    final raw = json[key];
    final parsed = _sidecar(raw);
    if (raw != null && parsed == null) stats['native_parse_failures'] = 1;
    return parsed;
  }

  final confirmedImage = json['image_confirmed'] != false;
  final state = confirmedImage ? sidecar('state_json') : null;
  final matchedState = state?['pid'] == pid && state?['started_ms'] == start
      ? state
      : null;
  final build = matchedState?['build'];
  if (matchedState != null && (build is! int || build <= 0)) {
    matchedState.remove('build');
  }
  final recordedBuild = confirmedImage ? json['build'] : null;
  final base = <String, Object?>{
    'pid': pid,
    'timestamp': at,
    // The same PID can span execs. The shared envelope path must keep both
    // session and build unknown when no executable identified this image.
    if (!confirmedImage) 'image_confirmed': false,
    if (matchedState != null) 'process_state': matchedState,
    // Before the first session summary the monitor still knows the version
    // compiled into the witnessed child. Never read the collecting build.
    if (build is! int || build <= 0)
      if (recordedBuild is int && recordedBuild > 0) ...{
        'version_code': recordedBuild,
        if (json['version'] case final String v) 'version_name': v,
      },
  };
  if (hang) {
    final duration = json['duration_ms'];
    if (duration is! int || duration < 5000) return bad;
    return LinuxMapping(
      stats: stats,
      event: LinuxEvent(
        base: base,
        kind: EventKind.hang,
        severity: Severity.hang,
        type: 'Hang',
        fingerprintType: 'GTK main loop hang',
        title: 'GTK main loop unresponsive',
        exception: {
          'type': 'Hang',
          'mechanism': 'hang',
          'message': 'GTK main loop unresponsive',
          'hang_duration_ms': duration,
        },
        sources: const ['linux_watchdog'],
      ),
    );
  }
  final sig = json['signal'],
      code = json['exit_code'],
      uptime = json['uptime_ms'];
  if (sig is! int ||
      sig < 0 ||
      sig > 64 ||
      code is! int ||
      uptime is! int ||
      uptime < 0) {
    return bad;
  }
  if (sig == 0 && (code <= 0 || code > 255 || uptime >= 10000)) return bad;
  final handler = confirmedImage ? sidecar('handler_json') : null;
  final modules = handler == null ? null : sidecar('modules_json');
  final previous = modules?['previous_handlers'];
  // A custom or ignored disposition can recover, even milliseconds before a
  // second fatal delivery of the very same signal. waitpid witnesses only
  // the last delivery. Attach the first handler's stack only for SIG_DFL.
  final defaultAction = previous is Map && previous['$sig'] == 'default';
  final handlerAt = handler?['timestamp'];
  final confirmed =
      sig != 0 &&
      sig != 9 &&
      defaultAction &&
      handler != null &&
      handler['pid'] == pid &&
      handler['signal'] == sig &&
      handler['si_code'] is int &&
      handlerAt is int &&
      ((at as int) - handlerAt).abs() <= 5000;
  if (handler != null && !confirmed) stats['unconfirmed_native'] = 1;
  final frames = confirmed
      ? _frames(handler, modules)
      : <Map<String, Object?>>[];
  final signame = _signals[sig] ?? 'SIGNAL_$sig';
  final abnormal = sig == 0 || sig == 9;
  final typeName = sig == 0 ? 'StartupExit' : signame;
  final siCode = confirmed ? handler['si_code'] as int : null;
  // Without symbols, only leading libc frames in the SIGABRT raise/abort
  // path can be identified as plumbing. Other libc faults retain their PC.
  final located = frames.where((f) => f['offset'] is int);
  final keys = sig == 6
      ? located.skipWhile((f) => f['module'] == 'libc.so.6')
      : located;
  final top = keys.firstOrNull;
  final where = top == null
      ? null
      : "${top['module']}+${_hex(top['offset'] as int)}";
  return LinuxMapping(
    stats: stats,
    event: LinuxEvent(
      base: base,
      kind: abnormal ? EventKind.abnormalExit : EventKind.nativeCrash,
      severity: abnormal ? Severity.error : Severity.fatal,
      type: typeName,
      title: sig == 0
          ? 'Startup exit $code'
          : where == null
          ? signame
          : '$signame in $where',
      culprit: where,
      fingerprintType: sig == 0
          ? 'startup_exit $code'
          : siCode == null
          ? '$signame no_stack'
          : '$signame $siCode',
      fingerprintFrames: [
        for (final frame in keys.take(3))
          DiagnosticFrame(
            module: "${frame['module']}@${frame['build_id'] ?? '?'}",
            function: _hex(frame['offset'] as int),
          ),
      ],
      exception: {
        'type': typeName,
        'message': '',
        'mechanism': sig == 0 ? 'exit_status' : 'signal',
        if (sig != 0)
          'signal': {
            'number': sig,
            'name': signame,
            if (siCode != null) 'code': siCode,
            if (confirmed && _address(handler['si_addr']) != null)
              'fault_address': handler['si_addr'],
          },
        if (sig == 0) 'exit_code': code,
        'core_dumped': json['core_dumped'] == true,
      },
      threads: [
        if (confirmed)
          {
            'name': handler['thread'] is String ? handler['thread'] : 'unknown',
            if (handler['tid'] case final int tid) 'id': tid,
            'main': handler['tid'] == pid,
            'crashed': true,
            'frames': frames,
            if (_address(handler['sp']) != null) 'sp': handler['sp'],
          },
      ],
      tags: [if (sig == 9) 'sigkill'],
      sources: ['linux_exit_monitor', if (confirmed) 'linux_signal_handler'],
      uptimeMs: uptime,
    ),
  );
}
