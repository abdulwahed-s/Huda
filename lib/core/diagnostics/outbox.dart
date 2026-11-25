import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'atomic_file.dart';
import 'classify.dart';
import 'pipeline_stats.dart';

enum OutboxItemType { event, counts, feedback }

/// Limits from plan section 4.5.
class OutboxCaps {
  const OutboxCaps({
    this.maxFiles = 100,
    this.maxBytes = 5 * 1024 * 1024,
    this.ttl = const Duration(days: 30),
  });

  final int maxFiles;
  final int maxBytes;
  final Duration ttl;
}

/// One file in the outbox, parsed.
class OutboxItem {
  OutboxItem({
    required this.type,
    required this.file,
    required this.json,
    required this.bytes,
    required this.modified,
  });

  final OutboxItemType type;
  final File file;
  final Map<String, Object?> json;
  final int bytes;
  final DateTime modified;

  /// The id the server echoes in `accepted` / `rejected`.
  String get ackId => switch (type) {
    OutboxItemType.event => json['event_id'] as String,
    OutboxItemType.counts => json['batch_seq'] as String,
    OutboxItemType.feedback => json['feedback_id'] as String,
  };

  String get severity => (json['severity'] as String?) ?? Severity.error;
  String? get fingerprint => json['fingerprint'] as String?;
}

class _Listed {
  _Listed(this.type, this.file, this.bytes, this.modified);
  final OutboxItemType type;
  final File file;
  final int bytes;
  final DateTime modified;
}

/// One JSON file per item in `<diagnostics>/outbox/`.
///
/// Files are written atomically under unique names, so two isolates or two
/// processes can use the same directory. The only way out is the sender
/// deleting after a server answer, the 30-day TTL, or eviction when full
/// (benign first, then handled, then the oldest). Every drop is counted.
class Outbox {
  Outbox(
    Directory root, {
    this.caps = const OutboxCaps(),
    this.stats,
    this.mutation,
    DateTime Function()? now,
  }) : directory = Directory(p.join(root.path, 'outbox')),
       _now = now ?? DateTime.now;

  final Directory directory;
  final OutboxCaps caps;
  final PipelineStats? stats;
  final StorageMutation? mutation;
  final DateTime Function() _now;

  static const String feedbackPrefix = 'feedback-';
  static const String countsPrefix = 'counts-';
  static const Duration staleTempAge = Duration(hours: 1);

  Future<void> _ensure() => directory.create(recursive: true);

  File _eventFile(String eventId) =>
      File(p.join(directory.path, '$eventId.json'));
  File _countsFile(String eventId) =>
      File(p.join(directory.path, '$countsPrefix$eventId.json'));
  File _feedbackFile(String id) =>
      File(p.join(directory.path, '$feedbackPrefix$id.json'));

  Future<bool> hasEvent(String eventId) => _eventFile(eventId).exists();

  Future<String?> eventDigest(String eventId) async {
    try {
      return sha256.convert(await _eventFile(eventId).readAsBytes()).toString();
    } on PathNotFoundException {
      return null;
    }
  }

  /// Writes an event and applies the caps, or reuses its richer native copy.
  /// Returns whether the event reached the outbox.
  Future<bool> writeEvent(Map<String, Object?> envelope) async {
    final id = envelope['event_id'];
    if (id is! String) return false;
    try {
      final written = await mutateStorage(mutation, () async {
        await _ensure();
        final target = _eventFile(id);
        final sources = envelope['sources'];
        if (envelope['kind'] == EventKind.nsException &&
            sources is List &&
            sources.contains('ns_exception_handler') &&
            !sources.contains('metrickit')) {
          // The pairing memo can expire while its merged event is still queued.
          // A standalone replay must preserve the MetricKit attachment and TTL.
          try {
            final stored = jsonDecode(await target.readAsString());
            if (stored is Map &&
                stored['event_id'] == id &&
                stored['kind'] == EventKind.nsException &&
                stored['sources'] is List &&
                (stored['sources'] as List).contains('metrickit')) {
              return false; // A richer native copy already exists.
            }
          } on PathNotFoundException {
            // First write for this ID. Other read errors leave the input for retry.
          }
        }
        await writeJsonAtomic(target, envelope);
        return true;
      });
      if (written == null) return false;
      if (!written) return true;
      unawaited(stats?.increment(PipelineStats.queued));
      await enforceCaps();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Queues the person's note for an event. The sender posts it to
  /// `crash-ingest`; it may arrive before or after the event itself.
  Future<String?> writeFeedback({
    required String eventId,
    required String message,
    String? contactEmail,
  }) async {
    final feedbackId = const Uuid().v4();
    try {
      final written = await mutateStorage(mutation, () async {
        await _ensure();
        await writeJsonAtomic(_feedbackFile(feedbackId), <String, Object?>{
          'feedback_id': feedbackId,
          'event_id': eventId,
          'message': capText(message, 4000),
          if (contactEmail != null && contactEmail.isNotEmpty)
            'contact_email': capText(contactEmail, 320),
          'created_at': _now().toUtc().toIso8601String(),
        });
        return true;
      });
      if (written != true) return null;
      await enforceCaps();
      return feedbackId;
    } catch (_) {
      return null;
    }
  }

  /// Folds [add] repeats into the event. While its file is unsent the file's
  /// `occurrences` grows; once it has gone, the repeats accumulate in a
  /// `counts` entry for the next batch (plan Phase 1 item 5).
  Future<void> addOccurrences(String eventId, int add) async {
    if (add <= 0) return;
    try {
      await mutateStorage(mutation, () async {
        await _ensure();
        final eventFile = _eventFile(eventId);
        final event = await readJsonObject(eventFile);
        if (event != null) {
          final current = event['occurrences'];
          event['occurrences'] = (current is int ? current : 1) + add;
          // Keep the original modified time: TTL and eviction order measure the
          // age of the event, and a repeating error must not stay alive forever.
          final originalTime = (await eventFile.stat()).modified;
          await writeJsonAtomic(eventFile, event);
          await eventFile.setLastModified(originalTime);
          return;
        }
        final countsFile = _countsFile(eventId);
        final existing = await readJsonObject(countsFile);
        final total = existing == null
            ? add
            : ((existing['add'] as int?) ?? 0) + add;
        final originalTime = existing == null
            ? null
            : (await countsFile.stat()).modified;
        await writeJsonAtomic(countsFile, <String, Object?>{
          'event_id': eventId,
          'add': total,
          'batch_seq': existing?['batch_seq'] ?? const Uuid().v4(),
        });
        if (originalTime != null) {
          await countsFile.setLastModified(originalTime);
        }
      });
    } catch (_) {}
  }

  OutboxItemType? _typeOf(String name) {
    if (!name.endsWith('.json') || isAtomicTemp(name)) return null;
    if (name.startsWith(feedbackPrefix)) return OutboxItemType.feedback;
    if (name.startsWith(countsPrefix)) return OutboxItemType.counts;
    return OutboxItemType.event;
  }

  Future<List<_Listed>> _list() async {
    final listed = <_Listed>[];
    if (!await directory.exists()) return listed;
    try {
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) continue;
        final type = _typeOf(p.basename(entity.path));
        if (type == null) continue;
        try {
          final stat = await entity.stat();
          listed.add(_Listed(type, entity, stat.size, stat.modified));
        } catch (_) {}
      }
    } catch (_) {}
    return listed;
  }

  Future<int> count() async => (await _list()).length;

  /// Every readable item, oldest first. Unreadable files are skipped (and age
  /// out through the TTL); they are never sent.
  Future<List<OutboxItem>> pending() async {
    final items = <OutboxItem>[];
    for (final entry in await _list()) {
      final json = await readJsonObject(entry.file);
      if (json == null || !_hasAckId(entry.type, json)) {
        unawaited(stats?.increment(PipelineStats.corruptFiles));
        continue;
      }
      items.add(
        OutboxItem(
          type: entry.type,
          file: entry.file,
          json: json,
          bytes: entry.bytes,
          modified: entry.modified,
        ),
      );
    }
    items.sort((a, b) => a.modified.compareTo(b.modified));
    return items;
  }

  bool _hasAckId(OutboxItemType type, Map<String, Object?> json) =>
      switch (type) {
        OutboxItemType.event => json['event_id'] is String,
        OutboxItemType.counts => json['batch_seq'] is String,
        OutboxItemType.feedback => json['feedback_id'] is String,
      };

  Future<void> delete(OutboxItem item) => deleteFile(item.file);

  Future<void> deleteFile(File file) async {
    try {
      await mutateStorage(mutation, file.delete);
    } catch (_) {
      // Already gone, or held open on Windows: the next sweep gets it.
    }
  }

  /// Rewrites an event in place (used to re-truncate an oversize event).
  Future<void> rewrite(OutboxItem item, Map<String, Object?> json) async {
    try {
      await mutateStorage(mutation, () => writeJsonAtomic(item.file, json));
    } catch (_) {}
  }

  /// TTL, stale temp files, then the size caps. Safe to call from any isolate.
  Future<void> sweep() async {
    await _expire();
    await enforceCaps();
  }

  Future<void> _expire() async {
    final cutoff = _now().subtract(caps.ttl);
    try {
      if (!await directory.exists()) return;
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        FileStat stat;
        try {
          stat = await entity.stat();
        } catch (_) {
          continue;
        }
        if (isAtomicTemp(name)) {
          if (_now().difference(stat.modified) > staleTempAge) {
            await deleteFile(entity);
          }
          continue;
        }
        if (_typeOf(name) == null) continue;
        if (stat.modified.isBefore(cutoff)) {
          await deleteFile(entity);
          await stats?.increment(PipelineStats.ttlExpired);
        }
      }
    } catch (_) {}
  }

  static int _evictionClass(OutboxItem item) {
    switch (item.type) {
      case OutboxItemType.feedback:
        return 4;
      case OutboxItemType.counts:
        return 3;
      case OutboxItemType.event:
        return switch (item.severity) {
          Severity.benign => 0,
          Severity.handled => 1,
          _ => 2,
        };
    }
  }

  /// Evicts until the file and byte caps hold: benign, then handled, then the
  /// oldest. Counts each eviction.
  Future<void> enforceCaps() async {
    final listed = await _list();
    var files = listed.length;
    var bytes = listed.fold<int>(0, (sum, e) => sum + e.bytes);
    if (files <= caps.maxFiles && bytes <= caps.maxBytes) return;

    final items = await pending();
    items.sort((a, b) {
      final byClass = _evictionClass(a).compareTo(_evictionClass(b));
      return byClass != 0 ? byClass : a.modified.compareTo(b.modified);
    });
    for (final item in items) {
      if (files <= caps.maxFiles && bytes <= caps.maxBytes) break;
      await deleteFile(item.file);
      files -= 1;
      bytes -= item.bytes;
      await stats?.increment(PipelineStats.evicted);
    }
  }

  /// Removes everything (consent withdrawn).
  Future<void> clear() async {
    try {
      await mutateStorage(mutation, () async {
        if (await directory.exists()) await directory.delete(recursive: true);
      });
    } catch (_) {}
  }
}

/// `<diagnostics>/install_id` (plan D1): a random UUID, permanent for this
/// install, outside backups, reset by a reinstall. Never the prayer-push id.
abstract final class InstallId {
  static const String fileName = 'install_id';
  static final RegExp _valid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static Future<String> getOrCreate(Directory root, {String? fixedId}) async {
    final file = File(p.join(root.path, fileName));
    final existing = await _read(file);
    if (existing != null && (fixedId == null || fixedId == existing)) {
      return existing;
    }
    await root.create(recursive: true);
    final id = fixedId ?? const Uuid().v4();
    if (fixedId != null) {
      await writeStringAtomic(file, id);
      return id;
    }
    try {
      // Exclusive create: of several isolates racing here, one wins.
      await file.create(exclusive: true);
      await file.writeAsString(id, flush: true);
      return id;
    } on FileSystemException {
      for (var attempt = 0; attempt < 5; attempt++) {
        final winner = await _read(file);
        if (winner != null) return winner;
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
      // The creator died between create and write: replace the empty file.
      try {
        await writeStringAtomic(file, id);
      } catch (_) {}
      return id;
    }
  }

  static Future<String?> _read(File file) async {
    try {
      final text = (await file.readAsString()).trim();
      return _valid.hasMatch(text) ? text.toLowerCase() : null;
    } catch (_) {
      return null;
    }
  }

  static Future<DateTime?> createdAt(Directory root) async {
    try {
      final stat = await File(p.join(root.path, fileName)).stat();
      return stat.type == FileSystemEntityType.notFound ? null : stat.modified;
    } catch (_) {
      return null;
    }
  }
}

/// The body encoding used for sizing: what actually goes on the wire.
int jsonBytes(Object? json) => utf8.encode(jsonEncode(json)).length;
