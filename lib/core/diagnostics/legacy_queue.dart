import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'classify.dart';
import 'diagnostic_event.dart';
import 'outbox.dart';

class LegacyReportedError implements Exception {
  const LegacyReportedError(this.message);
  final String message;

  @override
  String toString() => message;
}

const String kLegacyQueueKey = 'crash_reporter_pending';

String legacyEventId(String raw) =>
    const Uuid().v5(Namespace.url.value, 'huda-legacy-crash-queue:$raw');

typedef LegacyEventBuilder =
    DiagnosticEvent Function(
      RawReport raw,
      int index,
      Map<String, Object?> entry,
    );

Future<int> migrateLegacyQueue({
  required SharedPreferences preferences,
  required Outbox outbox,
  required LegacyEventBuilder build,
  required DateTime now,
  bool Function()? allowed,
}) async {
  final queued = preferences.getStringList(kLegacyQueueKey);
  if (queued == null) return 0;
  var migrated = 0;
  var unwritten = 0;
  for (var index = 0; index < queued.length; index++) {
    if (allowed?.call() == false) return migrated;
    final raw = queued[index];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) continue;
      final entry = Map<String, Object?>.from(decoded);
      final text = '${entry['error'] ?? ''}';
      if (text.isEmpty) continue;
      final report = RawReport(
        eventId: legacyEventId(raw),
        error: LegacyReportedError(_legacyMessage(text)),
        stack: _legacyStack(text),
        occurredAt: DateTime.tryParse('${entry['ts']}') ?? now,
        mechanism: _legacyMechanism(text),
      );
      final event = build(report, index, entry);
      if (await outbox.writeEvent(event.toJson())) {
        migrated += 1;
      } else {
        unwritten += 1;
      }
    } catch (_) {
    }
  }
  if (unwritten == 0 && allowed?.call() != false) {
    await preferences.remove(kLegacyQueueKey);
  }
  return migrated;
}

final RegExp _legacyHeader = RegExp(r'^\[([a-z_]+)\]\s?');

String _legacyMessage(String text) {
  final withoutSource = text.replaceFirst(_legacyHeader, '');
  final split = withoutSource.indexOf('\n\n');
  return split < 0
      ? withoutSource.trim()
      : withoutSource.substring(0, split).trim();
}

StackTrace? _legacyStack(String text) {
  final split = text.indexOf('\n\n');
  if (split < 0) return null;
  final stack = text.substring(split + 2).trim();
  return stack.isEmpty ? null : StackTrace.fromString(stack);
}

String _legacyMechanism(String text) {
  final source = _legacyHeader.firstMatch(text)?.group(1);
  return source == null ? Mechanism.dartZone : Mechanism.fromSource(source);
}
