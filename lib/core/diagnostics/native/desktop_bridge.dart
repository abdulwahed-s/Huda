part of '../native_bridge.dart';

/// Counters committed together with their receipt in the health store.
class DesktopNativeCounts {
  const DesktopNativeCounts({
    this.stats = const {},
    this.exit,
    this.at,
    this.build,
    this.receiptKey,
  });

  final Map<String, int> stats;
  final String? exit;
  final DateTime? at;
  final int? build;
  final String? receiptKey;
}

class DesktopNativeMapping {
  final events = <NativeEventOut>[];
  final retire = <String>{};
  final counts = <String, DesktopNativeCounts>{};
  final windowsWrites = <String, WindowsNativeWrite>{};
}

Future<DesktopNativeMapping> mapDesktopNativeRecords(
  List<NativeRecord> records,
  NativeMapContext context, {
  required String platform,
  required Directory root,
  required Outbox outbox,
  required WindowsNativeReceipts? receipts,
}) async {
  final mapped = DesktopNativeMapping();
  if (platform == 'windows') {
    await _mapWindows(records, context, root, outbox, receipts!, mapped);
    return mapped;
  }

  for (final record in records) {
    final file = record.file;
    if (file.startsWith('dotnet-')) {
      final companion = DotnetRecord.tryParse(file, record.json);
      if (companion == null || companion.process != dotnetTrayExecutable) {
        _unreadable(mapped, file);
      } else {
        mapped.events.add(_dotnetEvent(companion, context));
        mapped.counts[file] = DesktopNativeCounts(
          exit: companion.fatal
              ? 'dotnet_crash'
              : companion.restartCount == null
              ? null
              : 'tray_restart',
        );
      }
      continue;
    }

    final linux = mapLinuxRecord(file, record.json);
    if (linux == null || linux.unreadable) {
      _unreadable(mapped, file);
      continue;
    }
    final event = linux.event;
    if (event == null) {
      mapped.retire.add(file);
      mapped.counts[file] = DesktopNativeCounts(stats: linux.stats);
      continue;
    }
    final unknownImage = event.base['image_confirmed'] == false;
    final base = _base(event.base, context, independentBuild: unknownImage);
    mapped.events.add(
      _envelope(
        primaryFile: file,
        files: [file],
        base: base,
        context: context,
        kind: event.kind,
        severity: event.severity,
        type: event.type,
        fingerprintType: event.fingerprintType,
        title: event.title,
        culprit: event.culprit,
        fingerprintFrames: event.fingerprintFrames,
        exception: event.exception,
        threads: event.threads,
        tags: event.tags,
        sources: event.sources,
        uptimeMs: event.uptimeMs,
      ),
    );
    mapped.counts[file] = DesktopNativeCounts(
      stats: linux.stats,
      exit: event.kind == EventKind.hang
          ? null
          : _map(event.exception['signal'])?['name'] as String? ??
                'startup_exit',
      at: base.occurredAt,
      build: base.attribution.build,
    );
  }
  return mapped;
}

void _unreadable(DesktopNativeMapping mapped, String file) {
  mapped.retire.add(file);
  mapped.counts[file] = const DesktopNativeCounts(
    stats: {PipelineStats.nativeParseFailures: 1},
  );
}

NativeEventOut _dotnetEvent(
  DotnetRecord record,
  NativeMapContext context, {
  WindowsIncident? incident,
  String? seed,
  List<String>? files,
}) {
  final event = record.forEnvelope(
    confirmedWindowsDeath: incident?.provesDeath == true,
  );
  return _envelope(
    primaryFile: seed ?? record.file,
    files: files ?? [record.file],
    base: _base(
      {
        'pid': record.pid,
        'process': record.process,
        'timestamp': record.timestampMs,
        'version_name': record.version ?? incident?.version,
        'version_code': record.build,
      },
      context,
      independentBuild: true,
    ),
    context: context,
    kind: event.kind,
    severity: event.severity,
    type: event.type,
    fingerprintType: event.type,
    title: event.title,
    culprit: event.culprit,
    fingerprintFrames: event.fingerprintFrames,
    exception: {...?incident?.exception, ...event.exception},
    threads: [
      ...event.threads,
      if (event.threads.isEmpty) ...?incident?.threads,
    ],
    sources: [...event.sources, ...?incident?.sources],
    process: {
      if (record.restartCount case final count?) 'restart_count': count,
    },
    scrubbed: record.scrubbed,
    truncated: record.truncated,
    nonFatal: event.nonFatal,
    occurredAtPrecision: event.occurredAtPrecision,
  );
}

NativeEventOut _windowsEvent(
  WindowsIncident incident,
  NativeMapContext context,
  List<String> files,
) {
  final base = incident.baseFor([
    for (final state in context.processStates)
      {
        ...state.summary,
        'pid': state.pid,
        if (state.startTicks case final ticks?) 'start_ticks': ticks,
        if (state.startedAt case final at?)
          'started_ms': at.millisecondsSinceEpoch,
        if (state.version case final version?) 'version': version,
      },
  ]);
  if (incident.companion) {
    base['pid'] = incident.pid;
    base['version_name'] = incident.version;
  }
  return _envelope(
    primaryFile: incident.primaryFile,
    files: files,
    base: _base(
      base,
      context,
      independentBuild: incident.companion,
      summaryOnly: true,
    ),
    context: context,
    kind: incident.kind,
    severity: incident.severity,
    type: incident.type,
    fingerprintType: incident.fingerprintType,
    fingerprintFrames: incident.fingerprintFrames,
    title: incident.title,
    culprit: incident.culprit,
    exception: incident.exception,
    threads: incident.threads,
    sources: incident.sources,
  );
}

bool _sameCompanionDeath(WindowsIncident incident, DotnetRecord record) {
  if (!incident.provesDeath ||
      incident.process != record.process ||
      incident.pid != record.pid ||
      !(record.fatal || record.canConfirmWithWindowsDeath)) {
    return false;
  }
  final started = incident.startedMs;
  final companionStarted = record.startedMs;
  final death = incident.managed?.timestampMs ?? incident.timestampMs;
  if ((death - record.timestampMs).abs() > 10000 ||
      (started != null && record.timestampMs < started) ||
      (companionStarted != null && death < companionStarted) ||
      (started != null &&
          companionStarted != null &&
          started != companionStarted)) {
    return false;
  }
  if (incident.exceptionType case final type?) {
    return type == record.exceptionType;
  }
  // Without a managed subtype, the fault code must establish a managed
  // exception. A WinUI callback alone can describe a recovered exception.
  return incident.exceptionCode == '0xc000027b' ||
      (record.fatal && incident.exceptionCode == '0xe0434352');
}

Future<void> _mapWindows(
  List<NativeRecord> records,
  NativeMapContext context,
  Directory root,
  Outbox outbox,
  WindowsNativeReceipts receipts,
  DesktopNativeMapping mapped,
) async {
  final active = records.map((r) => r.file).toSet();
  final history = await receipts.confirmed(outbox, active);
  final windows = <String, WindowsRecord>{};
  final companions = <String, DotnetRecord>{};
  final prior = <String, WindowsNativeWrite>{};
  for (final receipt in history) {
    for (final (file, json) in receipt.evidence) {
      if (!receipt.supplement) prior[file] = receipt;
      if (file.startsWith('dotnet-')) {
        companions[file] = DotnetRecord.tryParse(file, json)!;
      } else {
        windows[file] = WindowsRecord.fromReceipt(file, json);
      }
    }
  }
  for (final record in records) {
    final file = record.file;
    if (prior.containsKey(file)) continue;
    if (file.startsWith('dotnet-')) {
      final companion = DotnetRecord.tryParse(file, record.json);
      if (companion?.process == dotnetTaskbarExecutable) {
        companions[file] = companion!;
        continue;
      }
    } else {
      final parsed = WindowsRecord.tryParse(file, record.json);
      if (parsed != null) {
        windows[file] = parsed;
        continue;
      }
    }
    // A physically present but unreadable Windows member can still be part
    // of an outstanding incident. Decide after grouping its readable mates.
  }

  final unreadable = active.difference({...windows.keys, ...companions.keys});
  final held = receipts.incompleteFiles(active.difference(unreadable));
  final grouped = await groupWindowsRecords(
    windows.values,
    diagnosticsDir: root,
    unreadableFiles: unreadable,
    reservedUnreadable: held,
  );
  final incidents = grouped.incidents;
  final pairs = <WindowsIncident, DotnetRecord>{};
  // A confirmed association remains bound during a partial replay or when
  // another candidate arrives later.
  for (final incident in incidents) {
    final receipt = incident.files
        .map((file) => prior[file])
        .nonNulls
        .firstOrNull;
    final bound = companions.values
        .where((record) => receipt != null && prior[record.file] == receipt)
        .singleOrNull;
    if (bound != null && _sameCompanionDeath(incident, bound)) {
      pairs[incident] = bound;
    }
  }
  final sentNonFatal = <String>{};
  for (final record in companions.values) {
    final receipt = prior[record.file];
    if (receipt != null &&
        receipt.nonFatal &&
        !await outbox.hasEvent(receipt.id)) {
      sentNonFatal.add(record.file);
    }
  }
  final candidates = {
    for (final record in companions.values)
      if (!pairs.containsValue(record) && !sentNonFatal.contains(record.file))
        record: incidents
            .where(
              (incident) =>
                  !pairs.containsKey(incident) &&
                  _sameCompanionDeath(incident, record) &&
                  {
                        for (final file in [...incident.files, record.file])
                          if (prior[file] case final receipt?) receipt.id,
                      }.length <=
                      1,
            )
            .toList(),
  };
  for (final entry in candidates.entries) {
    if (entry.value.length != 1) continue;
    final incident = entry.value.single;
    if (candidates.values.where((other) => other.contains(incident)).length ==
        1) {
      pairs[incident] = entry.key;
    }
  }

  for (final incident in incidents) {
    final companion = pairs[incident];
    final allFiles = [...incident.files, if (companion != null) companion.file];
    final files = allFiles.where(active.contains).toList();
    if (files.isEmpty || files.any(held.contains)) continue;
    final absent = incident.missingFiles;
    if (absent.isNotEmpty) {
      held.addAll(absent);
      continue;
    }
    final old = allFiles.map((file) => prior[file]).nonNulls.firstOrNull;
    final event = companion == null
        ? _windowsEvent(incident, context, files)
        : _dotnetEvent(
            companion,
            context,
            incident: incident,
            seed: old?.seed ?? incident.primaryFile,
            files: files,
          );
    mapped.events.add(event);
    mapped.windowsWrites[files.first] = WindowsNativeWrite(
      seed: old?.seed ?? incident.primaryFile,
      id: event.envelope['event_id'] as String,
      at: context.capturedAt,
      previous: old,
      evidence: [
        for (final record in incident.records)
          (record.file, record.toReceipt()),
        if (companion != null) (companion.file, companion.toReceipt()),
      ],
    );
    if (!incident.hang) {
      final app = _map(event.envelope['app'])!;
      mapped.counts[files.first] = DesktopNativeCounts(
        exit: incident.companion ? 'dotnet_crash' : 'windows_crash',
        receiptKey: 'event:${event.envelope['event_id']}',
        at: DateTime.fromMillisecondsSinceEpoch(
          incident.timestampMs,
          isUtc: true,
        ),
        build: app['build'] as int?,
      );
    }
  }

  for (final record in companions.values) {
    if (!active.contains(record.file) ||
        held.contains(record.file) ||
        pairs.containsValue(record)) {
      continue;
    }
    final event = _dotnetEvent(record, context);
    mapped.events.add(event);
    mapped.windowsWrites[record.file] = WindowsNativeWrite(
      seed: record.file,
      id: event.envelope['event_id'] as String,
      at: context.capturedAt,
      previous: prior[record.file],
      evidence: [(record.file, record.toReceipt())],
      nonFatal: !record.fatal,
    );
    if (record.fatal) {
      mapped.counts[record.file] = DesktopNativeCounts(
        exit: 'dotnet_crash',
        receiptKey: 'event:${event.envelope['event_id']}',
      );
    }
  }

  final supplements = grouped.supplements
      .where((file) => active.contains(file) && !held.contains(file))
      .toList();
  await receipts.preserveSupplements(supplements.map((file) => windows[file]!));
  mapped.retire.addAll(supplements);
  for (final file in active) {
    if (!windows.containsKey(file) &&
        !companions.containsKey(file) &&
        !held.contains(file)) {
      _unreadable(mapped, file);
    }
  }
}

/// Projected evidence and proof that the whole incident reached the outbox.
class WindowsNativeWrite {
  WindowsNativeWrite({
    required this.seed,
    required this.id,
    required this.at,
    required this.evidence,
    this.previous,
    this.digest,
    this.supplement = false,
    this.nonFatal = false,
  });

  final String seed;
  final String id;
  final DateTime at;
  final List<(String, Map<String, Object?>)> evidence;
  final WindowsNativeWrite? previous;
  final bool supplement;
  final bool nonFatal;

  /// Set while outbox persistence has yet to be confirmed in the receipt.
  String? digest;

  Map<String, Object?> toJson() => {
    'seed': seed,
    'id': id,
    'at': at.millisecondsSinceEpoch,
    'evidence': {for (final (file, json) in evidence) file: json},
    if (digest != null) 'digest': digest,
    if (supplement) 'supplement': true,
    if (nonFatal) 'non_fatal': true,
  };

  static WindowsNativeWrite fromJson(Map<String, Object?> json) =>
      WindowsNativeWrite(
        seed: json['seed'] as String,
        id: json['id'] as String,
        at: DateTime.fromMillisecondsSinceEpoch(json['at'] as int, isUtc: true),
        evidence: [
          for (final entry in _map(json['evidence'])!.entries)
            (entry.key, _map(entry.value)!),
        ],
        digest: json['digest'] as String?,
        supplement: json['supplement'] == true,
        nonFatal: json['non_fatal'] == true,
      );
}

/// A pending receipt names the precise outbox write that can confirm it. The
/// previous confirmed evidence remains available while an enrichment retries.
class WindowsNativeReceipts {
  WindowsNativeReceipts(Directory root, this.now)
    : _file = File(p.join(root.path, 'windows_outbox_receipts.json'));

  final File _file;
  final DateTime now;
  final _saved = <String, WindowsNativeWrite>{};
  final _pending = <String, WindowsNativeWrite>{};
  final _active = <String>{};
  static const _ttl = Duration(days: 3);
  static const _maxEntries = 128;
  static const _maxBytes = 2 * 1024 * 1024;

  Future<List<WindowsNativeWrite>> confirmed(
    Outbox outbox,
    Set<String> active,
  ) async {
    try {
      if (await _file.length() > _maxBytes) {
        throw const FormatException('Oversized Windows outbox receipts');
      }
      final raw = await _file.readAsString();
      final contents = jsonDecode(raw) as Map;
      final cutoff = now.subtract(_ttl);
      for (final (key, target) in [
        ('confirmed', _saved),
        ('pending', _pending),
      ]) {
        for (final item in contents[key] as List) {
          final receipt = WindowsNativeWrite.fromJson(_map(item)!);
          if (_nativeEventId(receipt.seed) != receipt.id) {
            throw const FormatException('Invalid Windows outbox receipt ID');
          }
          final collecting = receipt.evidence.any(
            (entry) => active.contains(entry.$1),
          );
          if (collecting) _active.add(receipt.id);
          if (collecting ||
              receipt.at.isAfter(cutoff) ||
              await outbox.hasEvent(receipt.id)) {
            target[receipt.id] = receipt;
          }
        }
      }
    } on PathNotFoundException {
      // First collection.
    }
    String? recovered;
    for (final item in _pending.values.toList()) {
      if (item.digest != null &&
          item.digest == await outbox.eventDigest(item.id)) {
        _confirm(item);
        recovered = item.id;
      }
    }
    if (recovered != null) await _save(preserve: recovered);
    return _saved.values.toList();
  }

  Set<String> incompleteFiles(Set<String> active) => {
    for (final receipt in _pending.values)
      if (receipt.evidence.any(
        (entry) =>
            !active.contains(entry.$1) &&
            !(_saved[receipt.id]?.evidence.any((old) => old.$1 == entry.$1) ??
                false),
      ))
        ...receipt.evidence.map((entry) => entry.$1),
  };

  // A WER status alone cannot prove a death. Keep its vetted report ID in
  // the receipt ledger before acknowledging it so later Event Log pages can
  // still associate it without blocking native cursor advancement.
  Future<void> preserveSupplements(Iterable<WindowsRecord> records) async {
    String? last;
    for (final record in records) {
      final id = _nativeEventId(record.file);
      if (_saved.containsKey(id)) continue;
      _saved[id] = WindowsNativeWrite(
        seed: record.file,
        id: id,
        at: now,
        evidence: [(record.file, record.toReceipt())],
        supplement: true,
      );
      _active.add(id);
      last = id;
    }
    if (last != null) await _save(preserve: last);
  }

  void _confirm(WindowsNativeWrite item) {
    _pending.remove(item.id);
    for (final (file, _) in item.evidence) {
      final supplement = _nativeEventId(file);
      if (_saved[supplement]?.supplement == true) _saved.remove(supplement);
    }
    _saved[item.id] = item..digest = null;
  }

  Future<bool> persist(
    WindowsNativeWrite item,
    Outbox outbox,
    Map<String, Object?> envelope,
  ) async {
    _active.add(item.id);
    final old = item.previous;
    if (old != null) {
      final oldFiles = old.evidence.map((entry) => entry.$1).toSet();
      if (item.evidence.every((entry) => oldFiles.contains(entry.$1))) {
        return true;
      }
      if (!await outbox.hasEvent(old.id)) {
        // The confirmed event already left the outbox. A later OS record
        // supplements the same incident and must not produce a new event.
        _confirm(item);
        await _save(preserve: item.id);
        return true;
      }
    }

    item.digest = sha256.convert(utf8.encode(jsonEncode(envelope))).toString();
    _pending[item.id] = item;
    await _save(preserve: item.id);
    if (!await outbox.writeEvent(envelope)) return false;
    _confirm(item);
    await _save(preserve: item.id);
    return true;
  }

  Future<void> _save({required String preserve}) async {
    String encode() => jsonEncode({
      'confirmed': _saved.values.map((receipt) => receipt.toJson()).toList(),
      'pending': _pending.values.map((receipt) => receipt.toJson()).toList(),
    });
    var text = encode();
    while (_saved.length + _pending.length > _maxEntries ||
        utf8.encode(text).length > _maxBytes) {
      final trim = _saved.keys
          .where(
            (id) =>
                id != preserve &&
                !_active.contains(id) &&
                !_pending.containsKey(id),
          )
          .firstOrNull;
      if (trim == null) throw const FileSystemException('Windows receipt cap');
      _saved.remove(trim);
      text = encode();
    }
    await writeStringAtomic(_file, text);
  }
}
