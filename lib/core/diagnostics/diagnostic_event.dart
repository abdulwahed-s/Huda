import 'dart:convert';

import 'breadcrumbs.dart';
import 'classify.dart';
import 'dart_stack.dart';

export 'dart_stack.dart';

/// What the synchronous part of `report()` captured: nothing parsed, nothing
/// scrubbed, no I/O.
class RawReport {
  RawReport({
    required this.eventId,
    required this.error,
    required this.stack,
    required this.occurredAt,
    required this.mechanism,
    this.flutterLibrary,
    this.flutterContext,
    this.route,
    this.lifecycle,
    this.reason,
    this.extra,
  });

  final String eventId;
  final Object? error;
  final StackTrace? stack;
  final DateTime occurredAt;
  final String mechanism;
  final String? flutterLibrary;
  final String? flutterContext;
  final String? route;
  final String? lifecycle;

  /// `recordHandled` only.
  final String? reason;
  final Map<String, Object?>? extra;
}

/// Everything the reporter collects asynchronously, outside the frame.
class DiagnosticContext {
  const DiagnosticContext({
    this.app = const {},
    this.device = const {},
    this.runtime = const {},
    this.appState = const {},
    this.process = const {},
    this.installId,
    this.sessionId,
    this.isMainIsolate = true,
  });

  final Map<String, Object?> app;
  final Map<String, Object?> device;
  final Map<String, Object?> runtime;
  final Map<String, Object?> appState;
  final Map<String, Object?> process;
  final String? installId;
  final String? sessionId;
  final bool isMainIsolate;
}

const int kEnvelopeSchema = 2;
const int kMaxEnvelopeBytes = 128 * 1024;
const int kRetruncateBytes = 64 * 1024;
const int kMaxMessageChars = 1000;
const int kMaxTitleChars = 200;
const int kMaxDartStackChars = 32 * 1024;
const int kMaxCrashingFrames = 64;

/// Message and stack text are cut to these lengths before they are scrubbed
/// and parsed: both end up far shorter ([kMaxMessageChars],
/// [kMaxDartStackChars]), and a huge `toString()` must not stall the isolate.
const int kMaxRawMessageChars = 16 * 1024;
const int kMaxRawStackChars = 64 * 1024;
const int kMaxExtraKeys = 20;

/// A schema 2 envelope for a Dart-side event.
class DiagnosticEvent {
  DiagnosticEvent({
    required this.eventId,
    required this.fingerprint,
    required this.kind,
    required this.severity,
    required this.handled,
    required this.title,
    required this.culprit,
    required this.occurredAt,
    required this.capturedAt,
    required this.sources,
    required this.tags,
    required this.occurrences,
    required this.app,
    required this.device,
    required this.runtime,
    required this.appState,
    required this.process,
    required this.exception,
    required this.threads,
    required this.dartStack,
    required this.breadcrumbs,
    required this.scrubbed,
    this.handledContext,
    this.buildSource,
    this.truncated = false,
    this.occurredAtPrecision = 'exact',
    this.attachments = const <String, Object?>{},
  });

  final String eventId;
  final String fingerprint;
  final String kind;
  final String severity;
  final bool handled;
  final String title;
  final String? culprit;
  final DateTime occurredAt;
  final DateTime capturedAt;
  final List<String> sources;
  final List<String> tags;
  final int occurrences;
  final Map<String, Object?> app;
  final Map<String, Object?> device;
  final Map<String, Object?> runtime;
  final Map<String, Object?> appState;
  final Map<String, Object?> process;
  final Map<String, Object?> exception;
  final List<Map<String, Object?>> threads;
  final String? dartStack;
  final List<Map<String, Object?>> breadcrumbs;
  final List<String> scrubbed;
  final Map<String, Object?>? handledContext;
  final String? buildSource;
  final bool truncated;

  /// `exact`, or `window` when the time is the last moment the app was seen
  /// alive (the unclean-exit heuristic).
  final String occurredAtPrecision;

  /// Trimmed native extras (ANR trace text, tombstone metadata); empty for
  /// Dart events. The first thing [shrinkEnvelope] drops.
  final Map<String, Object?> attachments;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': kEnvelopeSchema,
    'event_id': eventId,
    'fingerprint': fingerprint,
    'fingerprint_version': kFingerprintVersion,
    'kind': kind,
    'severity': severity,
    'handled': handled,
    'title': title,
    'culprit': culprit,
    'occurred_at': occurredAt.toUtc().toIso8601String(),
    'occurred_at_precision': occurredAtPrecision,
    'captured_at': capturedAt.toUtc().toIso8601String(),
    'sources': sources,
    'tags': tags,
    'occurrences': occurrences,
    'app': app,
    'device': device,
    'runtime': runtime,
    'app_state': appState,
    'process': process,
    'exception': exception,
    'threads': threads,
    'dart_stack': dartStack,
    'breadcrumbs': breadcrumbs,
    'attachments': attachments,
    'scrubbed': scrubbed,
    'truncated': truncated,
    if (handledContext != null) 'handled_context': handledContext,
  };
}

/// Builds the envelope for one raw report. Pure: no I/O, no clock, no plugins,
/// so it runs the same in tests and in a background isolate.
DiagnosticEvent buildDartEvent({
  required RawReport raw,
  required DiagnosticContext context,
  required DateTime capturedAt,
  int occurrences = 1,
  List<String> sources = const ['dart'],
  List<Breadcrumb>? breadcrumbs,
}) {
  final fired = <String>{};

  final description = describeError(raw.error);
  final stackText = _stackText(raw.stack);
  final frames = parseDartStack(stackText, limit: kMaxCrashingFrames);

  final classification = classify(
    mechanism: raw.mechanism,
    error: description,
    frames: frames,
    flutterLibrary: raw.flutterLibrary,
  );

  // Everything that leaves the device is built from scrubbed frames: a
  // `file:///C:/Users/John/...` module must not reach `culprit` or `threads`.
  final safeFrames = [for (final frame in frames) _scrubFrame(frame, fired)];

  final message = scrubText(capText(description.message, kMaxRawMessageChars));
  fired.addAll(message.rules);
  final typeText = scrubText(description.type);
  fired.addAll(typeText.rules);

  final fingerprint = computeFingerprint(
    kind: classification.kind,
    type: typeText.text,
    message: message.text,
    frames: safeFrames,
    flutterLibrary: raw.flutterLibrary,
  );

  final firstLine = capText(
    message.text.split('\n').first.trim(),
    kMaxTitleChars,
  );
  final title = capText('${typeText.text}: $firstLine', kMaxTitleChars);

  final topInApp = safeFrames.where((f) => f.inApp).firstOrNull;
  final culpritFrame = topInApp ?? safeFrames.firstOrNull;
  final culprit = culpritFrame == null
      ? null
      : '${culpritFrame.module ?? '?'}!${culpritFrame.function ?? '?'}';

  final scrubbedStack = stackText == null ? null : scrubText(stackText);
  if (scrubbedStack != null) fired.addAll(scrubbedStack.rules);

  final crumbs = <Map<String, Object?>>[];
  for (final crumb in breadcrumbs ?? Breadcrumbs.snapshot()) {
    final offset = crumb.at.difference(raw.occurredAt).inMilliseconds;
    if (offset > 1000) continue;
    crumbs.add(<String, Object?>{
      't_ms': offset,
      'cat': crumb.category,
      'msg': crumb.message,
    });
  }
  while (crumbs.length > Breadcrumbs.capacity) {
    crumbs.removeAt(0);
  }

  final exception = <String, Object?>{
    'type': typeText.text,
    'message': capText(message.text, kMaxMessageChars),
    'mechanism': raw.mechanism,
    if (raw.flutterLibrary != null) 'flutter_library': raw.flutterLibrary,
    if (raw.flutterContext != null)
      'flutter_context': scrubTree(raw.flutterContext, fired),
    'causes': const <String>[],
    'chain': const <Object?>[],
  };

  final app = <String, Object?>{...context.app};
  if (context.installId != null) app['install_id'] = context.installId;
  if (context.sessionId != null) app['session_id'] = context.sessionId;

  final runtime = <String, Object?>{...context.runtime};
  if (raw.lifecycle != null) runtime['lifecycle'] = raw.lifecycle;

  final appState = <String, Object?>{...context.appState};
  if (raw.route != null) appState['route'] = raw.route;

  Map<String, Object?>? handledContext;
  if (raw.mechanism == Mechanism.handled) {
    handledContext = <String, Object?>{
      if (raw.reason != null) 'reason': scrubTree(raw.reason, fired),
      if (raw.extra != null && raw.extra!.isNotEmpty)
        'extra': scrubTree(_jsonSafeMap(raw.extra!), fired),
    };
  }

  final event = DiagnosticEvent(
    eventId: raw.eventId,
    fingerprint: fingerprint,
    kind: classification.kind,
    severity: classification.severity,
    handled: raw.mechanism == Mechanism.handled,
    title: title,
    culprit: culprit == null ? null : capText(culprit, 300),
    occurredAt: raw.occurredAt,
    capturedAt: capturedAt,
    sources: sources,
    tags: classification.tags,
    occurrences: occurrences,
    app: app,
    device: context.device,
    runtime: runtime,
    appState: appState,
    process: context.process,
    exception: exception,
    threads: [
      <String, Object?>{
        'name': context.isMainIsolate ? 'main' : 'background',
        'crashed': true,
        'frames': [for (final frame in safeFrames) frame.toJson()],
      },
    ],
    dartStack: scrubbedStack == null
        ? null
        : capText(scrubbedStack.text, kMaxDartStackChars),
    breadcrumbs: crumbs,
    scrubbed: fired.toList()..sort(),
    handledContext: handledContext,
  );
  return event;
}

DiagnosticFrame _scrubFrame(DiagnosticFrame frame, Set<String> fired) {
  String? clean(String? value) {
    if (value == null) return null;
    final result = scrubText(value);
    fired.addAll(result.rules);
    return result.text;
  }

  return DiagnosticFrame(
    module: clean(frame.module),
    function: clean(frame.function),
    line: frame.line,
    column: frame.column,
    relPc: frame.relPc,
    inApp: frame.inApp,
  );
}

String? _stackText(StackTrace? stack) {
  if (stack == null) return null;
  try {
    final text = stack.toString();
    return text.isEmpty ? null : capText(text, kMaxRawStackChars);
  } catch (_) {
    return null;
  }
}

/// Keeps only JSON-safe, small values from `recordHandled(extra:)`.
Map<String, Object?> _jsonSafeMap(Map<String, Object?> input) {
  Object? safe(Object? value, int depth) {
    if (value == null || value is bool || value is num) return value;
    if (value is String) return capText(value, 200);
    if (depth >= 2) return capText(value.toString(), 200);
    if (value is Map) {
      return <String, Object?>{
        for (final entry in value.entries.take(kMaxExtraKeys))
          entry.key.toString(): safe(entry.value, depth + 1),
      };
    }
    if (value is Iterable) {
      return [
        for (final item in value.take(kMaxExtraKeys)) safe(item, depth + 1),
      ];
    }
    return capText(value.toString(), 200);
  }

  return <String, Object?>{
    for (final entry in input.entries.take(kMaxExtraKeys))
      entry.key: safe(entry.value, 0),
  };
}

int envelopeBytes(Map<String, Object?> json) =>
    utf8.encode(jsonEncode(json)).length;

/// Trims [json] in place until it fits in [limit] bytes (plan section 4.5):
/// attachments first, then non-crashing threads, then breadcrumbs older than
/// 60 s, then the rest of the breadcrumbs, then long text. Returns whether
/// anything was trimmed; sets `truncated: true` when it was.
bool shrinkEnvelope(
  Map<String, Object?> json, {
  int limit = kMaxEnvelopeBytes,
}) {
  if (envelopeBytes(json) <= limit) return false;

  bool fits() => envelopeBytes(json) <= limit;
  void done() => json['truncated'] = true;

  json['attachments'] = <String, Object?>{};
  if (fits()) return _mark(json);

  final threads = json['threads'];
  if (threads is List) {
    json['threads'] = [
      for (final thread in threads)
        if (thread is Map && thread['crashed'] == true) thread,
    ];
  }
  if (fits()) return _mark(json);

  final crumbs = json['breadcrumbs'];
  if (crumbs is List) {
    json['breadcrumbs'] = [
      for (final crumb in crumbs)
        if (crumb is Map && ((crumb['t_ms'] as num?) ?? 0) >= -60000) crumb,
    ];
  }
  if (fits()) return _mark(json);

  json['breadcrumbs'] = const <Object?>[];
  if (fits()) return _mark(json);

  for (final cap in const [16 * 1024, 4 * 1024, 0]) {
    final stack = json['dart_stack'];
    if (stack is String && stack.length > cap) {
      json['dart_stack'] = cap == 0 ? null : capText(stack, cap);
    }
    if (fits()) return _mark(json);
  }

  final exception = json['exception'];
  if (exception is Map) {
    final message = exception['message'];
    if (message is String) exception['message'] = capText(message, 300);
  }
  if (!fits() && threads is List) {
    for (final thread in json['threads'] as List) {
      if (thread is Map && thread['frames'] is List) {
        final frames = thread['frames'] as List;
        if (frames.length > 16) thread['frames'] = frames.sublist(0, 16);
      }
    }
  }
  done();
  return true;
}

bool _mark(Map<String, Object?> json) {
  json['truncated'] = true;
  return true;
}

// ---------------------------------------------------------------------------
// Validation (the client-side mirror of the server rules, plan section 4.7)
// ---------------------------------------------------------------------------

/// Why an envelope would be rejected, and whether the rejection is permanent
/// (malformed: retrying can never help).
class EnvelopeProblem {
  const EnvelopeProblem(this.reason, {this.permanent = true});
  final String reason;
  final bool permanent;

  @override
  String toString() => 'EnvelopeProblem($reason, permanent: $permanent)';
}

final RegExp _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);
final RegExp _fingerprintPattern = RegExp(r'^[0-9a-f]{40}$');

const Set<String> kPlatforms = {
  'android',
  'ios',
  'macos',
  'windows',
  'linux',
  'web',
};

/// Reasons are stable strings: the fixtures pin them
/// (`tools/crash/fixtures/envelopes/invalid`). Unknown extra fields and newer
/// schema versions are accepted, never rejected (plan section 5, Phase 3).
EnvelopeProblem? validateEnvelope(Object? json) {
  if (json is! Map) return const EnvelopeProblem('not_an_object');

  final schema = json['schema'];
  if (schema is! int || schema < kEnvelopeSchema) {
    return const EnvelopeProblem('invalid:schema');
  }
  final eventId = json['event_id'];
  if (eventId is! String || !_uuidPattern.hasMatch(eventId)) {
    return const EnvelopeProblem('invalid:event_id');
  }
  final fingerprint = json['fingerprint'];
  if (fingerprint is! String || !_fingerprintPattern.hasMatch(fingerprint)) {
    return const EnvelopeProblem('invalid:fingerprint');
  }
  final kind = json['kind'];
  if (kind is! String || !EventKind.all.contains(kind)) {
    return const EnvelopeProblem('invalid:kind');
  }
  final severity = json['severity'];
  if (severity is! String || !Severity.all.contains(severity)) {
    return const EnvelopeProblem('invalid:severity');
  }
  final title = json['title'];
  if (title is! String || title.isEmpty) {
    return const EnvelopeProblem('missing:title');
  }
  for (final field in const ['occurred_at', 'captured_at']) {
    final value = json[field];
    if (value is! String || DateTime.tryParse(value) == null) {
      return EnvelopeProblem('invalid:$field');
    }
  }
  final app = json['app'];
  if (app is! Map) return const EnvelopeProblem('missing:app');
  final channel = app['channel'];
  if (channel is! String || channel.isEmpty) {
    return const EnvelopeProblem('missing:app.channel');
  }
  final installId = app['install_id'];
  if (installId != null &&
      (installId is! String || !_uuidPattern.hasMatch(installId))) {
    return const EnvelopeProblem('invalid:app.install_id');
  }
  final device = json['device'];
  if (device is! Map) return const EnvelopeProblem('missing:device');
  final platform = device['platform'];
  if (platform is! String || !kPlatforms.contains(platform)) {
    return const EnvelopeProblem('invalid:device.platform');
  }
  if (envelopeBytes(Map<String, Object?>.from(json)) > kMaxEnvelopeBytes) {
    return const EnvelopeProblem('too_large');
  }
  return null;
}
