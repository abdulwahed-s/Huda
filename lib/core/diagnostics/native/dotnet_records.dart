import '../classify.dart';
import '../dart_stack.dart';

const dotnetTaskbarExecutable = 'Huda.PrayerTaskbar.exe';
const dotnetTrayExecutable = 'huda-prayer-tray';

/// Validated companion data for desktop pairing and the shared native
/// envelope builder. These process IDs identify companions, so they may be
/// paired with OS evidence but should never be matched to Flutter sessions.
class DotnetRecord {
  const DotnetRecord._({
    required this.file,
    required this.process,
    required this.pid,
    required this.timestampMs,
    required this.source,
    required this.fatal,
    required _ManagedException? exception,
    required this.scrubbed,
    required this.truncated,
    this.startedMs,
    this.version,
    this.build,
    this.restartCount,
  }) : _exception = exception;

  final String file;
  final String process;
  final int pid;
  final int? startedMs;
  final int timestampMs;
  final String source;
  final bool fatal;
  final String? version;
  final int? build;
  final int? restartCount;
  final Set<String> scrubbed;
  final bool truncated;
  final _ManagedException? _exception;

  String? get exceptionType => _exception?.type;

  bool get canConfirmWithWindowsDeath =>
      process == dotnetTaskbarExecutable && source == 'winui';

  /// Preserve just the parsed exception and method names for Windows pairing.
  Map<String, Object?> toReceipt() {
    final rules = {...scrubbed};
    Map<String, Object?> managed(_ManagedException error) {
      final message = error.message == null ? null : scrubText(error.message!);
      if (message != null) rules.addAll(message.rules);
      return {
        'type': error.type,
        'message': message?.text,
        'stack': error.frames
            .map((frame) => 'at ${frame.fingerprintKey}()')
            .join('\n'),
        'inner': error.inner.map(managed).toList(),
      };
    }

    return {
      'record_type': restartCount == null ? 'dotnet' : 'abnormal_exit',
      'process': process,
      'pid': pid,
      'started_ms': startedMs,
      'timestamp_ms': timestampMs,
      'source': source,
      'fatal': fatal,
      'version': version,
      'build': build,
      'restart_count': restartCount,
      if (_exception != null) 'exception': managed(_exception),
      'scrubbed': rules.toList(),
      'truncated': truncated,
    };
  }

  static DotnetRecord? tryParse(String file, Map<String, Object?>? json) {
    if (json == null || !file.startsWith('dotnet-')) return null;
    final process = json['process'];
    if (process != dotnetTaskbarExecutable && process != dotnetTrayExecutable) {
      return null;
    }
    final pid = json['pid'];
    final timestamp = _timestamp(json['timestamp_ms']);
    final source = json['source'];
    if (pid is! int || pid <= 0 || timestamp == null || source is! String) {
      return null;
    }

    final restart = json['restart_count'];
    int? restartCount;
    _ManagedException? exception;
    final recordType = json['record_type'];
    if (recordType == 'abnormal_exit' &&
        process == dotnetTrayExecutable &&
        source == 'tray_restart' &&
        restart is int &&
        restart > 0) {
      restartCount = restart;
    } else if (recordType == 'dotnet' &&
        (source == 'app_domain' ||
            source == 'unobserved_task' ||
            (process == dotnetTaskbarExecutable &&
                (source == 'winui' || source == 'process_exit')))) {
      exception = _ManagedException.tryParse(json['exception'], root: true);
      if (exception == null) return null;
    } else {
      return null;
    }

    final rawVersion = json['version'];
    final rawBuild = json['build'];
    final started = _timestamp(json['started_ms']);
    return DotnetRecord._(
      file: file,
      process: process as String,
      pid: pid,
      timestampMs: timestamp,
      startedMs: started != null && started <= timestamp ? started : null,
      source: source,
      fatal:
          (source == 'app_domain' || source == 'process_exit') &&
          json['fatal'] == true,
      version: rawVersion is String && _version.hasMatch(rawVersion)
          ? rawVersion
          : null,
      build: rawBuild is int && rawBuild > 0 ? rawBuild : null,
      restartCount: restartCount,
      scrubbed: {
        if (json['scrubbed'] case final List rules)
          for (final rule in rules)
            if (_scrubRules.contains(rule)) rule as String,
      },
      truncated: json['truncated'] == true,
      exception: exception,
    );
  }

  /// [confirmedWindowsDeath] is for a WinUI record matched to a 1026/1000
  /// death. An unobserved task can never become a death record.
  DotnetEventData forEnvelope({bool confirmedWindowsDeath = false}) {
    final error = _exception;
    if (error == null) {
      const type = 'CompanionUncleanExit';
      return const DotnetEventData(
        kind: EventKind.abnormalExit,
        severity: Severity.error,
        type: type,
        title: 'Prayer tray stopped unexpectedly',
        sources: ['tray_restart_marker'],
        exception: {
          'type': type,
          'message': 'The previous prayer tray run did not shut down cleanly.',
          'mechanism': 'unclean_exit',
        },
        occurredAtPrecision: 'window',
        threads: [],
        fingerprintFrames: [],
        nonFatal: false,
      );
    }

    final death =
        fatal || (confirmedWindowsDeath && canConfirmWithWindowsDeath);
    final top =
        error.frames.where((frame) => frame.inApp).firstOrNull ??
        error.frames.firstOrNull;
    final firstLine = error.message?.split('\n').first.trim() ?? '';
    return DotnetEventData(
      kind: EventKind.dotnetCrash,
      severity: death ? Severity.fatal : Severity.error,
      type: error.type,
      title: firstLine.isEmpty ? error.type : '${error.type}: $firstLine',
      culprit: top?.fingerprintKey,
      sources: ['dotnet_handler', 'dotnet_$source'],
      exception: {
        ...error.toJson(withFrames: false),
        'mechanism': death
            ? 'uncaught_dotnet'
            : switch (source) {
                'unobserved_task' => 'unobserved_task',
                'winui' => 'winui_unhandled',
                _ => 'dotnet_unhandled',
              },
        'causes': [for (final cause in error.inner) cause.type],
        'chain': [for (final cause in error.inner) cause.toJson()],
      },
      threads: [
        if (error.frames.isNotEmpty)
          {
            'name': 'managed',
            'crashed': death,
            'frames': [for (final frame in error.frames) frame.toJson()],
          },
      ],
      fingerprintFrames: error.frames,
      nonFatal: !death,
    );
  }
}

/// Inputs for the common envelope builder, which adds attribution,
/// deterministic event ID, scrubbing and the final size cap.
class DotnetEventData {
  const DotnetEventData({
    required this.kind,
    required this.severity,
    required this.type,
    required this.title,
    required this.sources,
    required this.exception,
    required this.threads,
    required this.fingerprintFrames,
    required this.nonFatal,
    this.culprit,
    this.occurredAtPrecision = 'exact',
  });

  final String kind;
  final String severity;
  final String type;
  final String title;
  final String? culprit;
  final List<String> sources;
  final Map<String, Object?> exception;
  final List<Map<String, Object?>> threads;
  final List<DiagnosticFrame> fingerprintFrames;
  final bool nonFatal;
  final String occurredAtPrecision;
}

const _scrubRules = {
  'app_path',
  'coordinate',
  'credential',
  'email',
  'home_path',
  'jwt',
  'query_string',
  'sid',
  'user_file',
};

final _version = RegExp(r'^\d{1,10}(?:\.\d{1,10}){1,3}$');
final _symbol = RegExp(r'^[\p{L}\p{N}_.$+<>\x60-]+$', unicode: true);
final _frame = RegExp(r'^\s*at ([^(\r\n]{1,256})\(');

int? _timestamp(Object? value) =>
    value is int && value > 0 && value <= 8640000000000000 ? value : null;

class _ManagedException {
  const _ManagedException(this.type, this.message, this.frames, this.inner);

  final String type;
  final String? message;
  final List<DiagnosticFrame> frames;
  final List<_ManagedException> inner;

  static _ManagedException? tryParse(Object? raw, {required bool root}) {
    if (raw is! Map) return null;
    final type = raw['type'];
    if (type is! String || type.length > 256 || !_symbol.hasMatch(type)) {
      return null;
    }

    final message = raw['message'];
    final stack = raw['stack'];
    final inner = raw['inner'];
    return _ManagedException(
      type,
      message is String && message.length <= 16 * 1024 ? message : null,
      stack is String ? parseDotnetFrames(stack, limit: root ? 64 : 12) : [],
      [
        if (root && inner is List)
          for (final cause in inner.take(5))
            if (tryParse(cause, root: false) case final item?) item,
      ],
    );
  }

  Map<String, Object?> toJson({bool withFrames = true}) => {
    'type': type,
    'message': message,
    if (withFrames) 'frames': [for (final frame in frames) frame.toJson()],
  };
}

/// Parses the scrubbed companion stack, and can also consume Event 1026
/// managed stack text. Signatures and line numbers are not grouping keys.
List<DiagnosticFrame> parseDotnetFrames(String stack, {int limit = 64}) {
  final bounded = capText(stack, 64 * 1024);
  final frames = <DiagnosticFrame>[];
  for (final line in bounded.split('\n')) {
    if (frames.length >= limit) break;
    final symbol = _frame.firstMatch(line)?.group(1);
    if (symbol == null || !_symbol.hasMatch(symbol)) continue;
    var separator = symbol.lastIndexOf('.');
    if (separator < 1 || separator == symbol.length - 1) continue;
    // .ctor and .cctor begin with a dot.
    if (symbol[separator - 1] == '.') separator--;
    if (separator < 1) continue;
    final type = symbol.substring(0, separator);
    frames.add(_DotnetFrame(type, symbol.substring(separator + 1)));
  }
  return frames;
}

class _DotnetFrame extends DiagnosticFrame {
  _DotnetFrame(String type, String method)
    : super(module: type, function: method, inApp: type.startsWith('Huda.'));

  @override
  String get fingerprintKey => '$module.$function';
}
