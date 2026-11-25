import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'classify.dart';
import 'diagnostic_event.dart';
import 'outbox.dart';

/// The error behind a legacy queue entry: only its text survived.
class LegacyReportedError implements Exception {
  const LegacyReportedError(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Key of the old SharedPreferences queue (`CrashReporter` before schema 2).
const String kLegacyQueueKey = 'crash_reporter_pending';

/// Deterministic id, so migrating the same entry twice (a crash between the
/// outbox write and the key removal) overwrites instead of duplicating.
String legacyEventId(String raw) =>
    const Uuid().v5(Namespace.url.value, 'huda-legacy-crash-queue:$raw');

typedef LegacyEventBuilder =
    DiagnosticEvent Function(
      RawReport raw,
      int index,
      Map<String, Object?> entry,
    );

/// One-time migration of the legacy queue (plan Phase 1 item 3): each entry
/// becomes a minimal schema 2 `dart_error` with `sources: ["legacy_queue"]`
/// and `build_source: "current"`, then the key is deleted.
///
/// Returns how many entries were migrated. Idempotent.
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
      // An entry that can't be parsed is deliberately skipped: it never could
      // be sent. (Entries that could not be written are counted above.)
    }
  }
  // Keep the queue when something valid could not be written (disk full,
  // directory unavailable): the next start tries again. Writes are idempotent.
  if (unwritten == 0 && allowed?.call() != false) {
    await preferences.remove(kLegacyQueueKey);
  }
  return migrated;
}

// Legacy text: `[source] message\n\nstack`.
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
