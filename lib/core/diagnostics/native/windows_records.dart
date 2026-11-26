// Windows capture is deliberately split: the runner persists a small, typed
// XML projection of the Event Log. Dart groups the evidence; the shared native
// bridge owns envelope creation, session matching, privacy and event IDs.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:path/path.dart' as p;

import '../atomic_file.dart';
import '../classify.dart';
import '../dart_stack.dart';

const windowsRunner = 'huda.exe';
const windowsTaskbar = 'Huda.PrayerTaskbar.exe';
const _fileTimeEpoch = 116444736000000000;
final _guid = RegExp(
  r'^\{?([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\}?$',
  caseSensitive: false,
);
final _identifier = RegExp(r'^[a-zA-Z0-9_.+-]{1,160}$');
final _version = RegExp(r'^\d+(?:\.\d+){1,3}(?:\+\d+)?$');

String? _token(Object? v) => v is String && _identifier.hasMatch(v) ? v : null;
String? _guidOf(Object? v) =>
    v is String ? _guid.firstMatch(v)?.group(1)?.toLowerCase() : null;
int? _hex(Object? raw) {
  if (raw is! String) return null;
  final digits = raw.replaceFirst(RegExp('^0[xX]'), '');
  if (!RegExp(r'^[a-fA-F\d]{1,16}$').hasMatch(digits)) return null;
  final n = int.tryParse(digits, radix: 16);
  return n != null && n >= 0 ? n : null;
}

String? _address(Object? x) {
  final n = _hex(x);
  return n == null ? null : '0x${n.toRadixString(16)}';
}

int? _epoch(int? ticks) => ticks != null && ticks >= _fileTimeEpoch
    ? (ticks - _fileTimeEpoch) ~/ 10000
    : null;
int? _pid(Object? n) => n is int && n > 0 && n <= 0xffffffff ? n : null;
int? _time(Object? t) => t is int && t > 0 && t <= 8640000000000000 ? t : null;
String? _process(Object? raw) =>
    switch (raw is String ? raw.toLowerCase() : '') {
      'huda.exe' => windowsRunner,
      'huda.prayertaskbar.exe' => windowsTaskbar,
      _ => null,
    };

enum WindowsSource { seh, watchdog, error1000, hang1002, runtime1026, wer1001 }

class WindowsRecord {
  const WindowsRecord._(
    this.file,
    this.source,
    this.process,
    this.timestampMs, {
    this.pid,
    this.startTicks,
    this.tid,
    this.durationMs,
    this.exceptionCode,
    this.module,
    this.moduleVersion,
    this.offset,
    this.reportId,
    this.werKind,
    this.managedType,
    this.frames = const [],
    this.version,
    this.build,
  });

  final String file, process;
  final int timestampMs;
  final WindowsSource source;
  final int? pid, startTicks, tid, durationMs, build;
  final String? exceptionCode,
      module,
      moduleVersion,
      offset,
      reportId,
      werKind,
      managedType,
      version;
  final List<Map<String, Object?>> frames;
  int? get startedMs => _epoch(startTicks);
  String? get _deathKey =>
      (source == WindowsSource.seh || source == WindowsSource.error1000) &&
          pid != null &&
          startTicks != null
      ? 'windows-death-$process-$pid-$startTicks'
      : null;
  bool get isHang =>
      source == WindowsSource.watchdog ||
      source == WindowsSource.hang1002 ||
      werKind == 'AppHangB1';

  /// Retain only fields already vetted by the capture projection and parser.
  Map<String, Object?> toReceipt() => {
    'source': source.name,
    'process': process,
    'timestamp': timestampMs,
    'pid': pid,
    'start_ticks': startTicks?.toString(),
    'tid': tid,
    'duration_ms': durationMs,
    'exception_code': exceptionCode,
    'module': module,
    'module_version': moduleVersion,
    'offset': offset,
    'report_id': reportId,
    'wer_kind': werKind,
    'managed_type': managedType,
    'frames': frames,
    'version': version,
    'build': build,
  };

  static WindowsRecord fromReceipt(String file, Map<String, Object?> json) =>
      WindowsRecord._(
        file,
        WindowsSource.values.byName(json['source'] as String),
        json['process'] as String,
        json['timestamp'] as int,
        pid: json['pid'] as int?,
        startTicks: int.tryParse(json['start_ticks'] as String? ?? ''),
        tid: json['tid'] as int?,
        durationMs: json['duration_ms'] as int?,
        exceptionCode: json['exception_code'] as String?,
        module: json['module'] as String?,
        moduleVersion: json['module_version'] as String?,
        offset: json['offset'] as String?,
        reportId: json['report_id'] as String?,
        werKind: json['wer_kind'] as String?,
        managedType: json['managed_type'] as String?,
        frames: (json['frames'] as List).cast<Map<String, Object?>>(),
        version: json['version'] as String?,
        build: json['build'] as int?,
      );

  static bool owns(String file) =>
      file.startsWith('seh-') ||
      file.startsWith('winevt-') ||
      file.startsWith('hang-');

  static WindowsRecord? tryParse(String file, Map<String, Object?>? json) {
    if (json == null || !owns(file)) return null;
    final type = json['type'];
    if (type == 'windows_event' && file.startsWith('winevt-')) {
      final xml = json['xml'];
      if (xml is! String ||
          xml.length > 128 * 1024 ||
          xml.contains('<!DOCTYPE')) {
        return null;
      }
      return _event(file, xml);
    }
    final seh = type == 'windows_seh' && file.startsWith('seh-');
    if (!seh && !(type == 'windows_hang' && file.startsWith('hang-'))) {
      return null;
    }
    final at = _time(json['timestamp']), pid = _pid(json['pid']);
    if (at == null ||
        pid == null ||
        _process(json['process']) != windowsRunner) {
      return null;
    }
    final ticks = seh
        ? _hex(json['start_ticks'])
        : int.tryParse('${json['start_ticks_decimal']}');
    final code = _address(json['exception_code']);
    final duration = json['duration_ms'];
    if (seh ? code == null : duration is! int || duration < 5000) return null;
    final rawFrames = json['frames'];
    return WindowsRecord._(
      file,
      seh ? WindowsSource.seh : WindowsSource.watchdog,
      windowsRunner,
      at,
      pid: pid,
      startTicks: _epoch(ticks) == null ? null : ticks,
      tid: _pid(json['tid']),
      exceptionCode: code,
      durationMs: duration is int ? duration : null,
      build: json['build'] is int && (json['build'] as int) > 0
          ? json['build'] as int
          : null,
      version:
          json['version'] is String &&
              _version.hasMatch(json['version'] as String)
          ? json['version'] as String
          : null,
      frames: [
        if (rawFrames is List)
          for (final f in rawFrames.whereType<Map>().take(64))
            if (_address(f['pc']) case final address?)
              {
                'address': address,
                if (_token(f['module']) case final m?) 'module': m,
                if (_address(f['rva']) case final rva?) 'rva': rva,
                if (_address(f['alloc_base']) case final base?)
                  'alloc_base': base,
                if (_guidOf(f['pdb_guid']) case final guid?)
                  if (f['pdb_age'] case final int age
                      when age >= 0 && age <= 0xffffffff) ...{
                    'pdb_guid': guid,
                    'pdb_age': age,
                  },
              },
      ],
    );
  }
}

// Read only the runner's bounded Event/System/EventData subset. This isn't a
// general XML reader. Values crossing this boundary are scalars with restricted
// alphabets: no markup, entities, attributes from Computer, or rendered text.
WindowsRecord? _event(String file, String xml) {
  String? attr(String tag, String name) => RegExp(
    '<$tag\\b[^>]*?\\b$name\\s*=\\s*["\']([^"\']*)["\']',
  ).firstMatch(xml)?[1];
  final data = <String, List<String>>{};
  for (final m in RegExp(
    r'''<Data\s+Name=["']([a-zA-Z0-9_]+)["']\s*>([^<>]*)</Data>''',
  ).allMatches(xml).take(96)) {
    (data[m[1]!] ??= []).add(m[2]!.trim());
  }
  String? get(String k) => data[k]?.firstOrNull;
  final id = RegExp(
    r'<EventID(?:\s+[^>]*)?>(\d+)</EventID>',
  ).firstMatch(xml)?[1];
  final source = switch ((id, attr('Provider', 'Name'))) {
    ('1000', 'Application Error') => WindowsSource.error1000,
    ('1002', 'Application Hang') => WindowsSource.hang1002,
    ('1026', '.NET Runtime') => WindowsSource.runtime1026,
    ('1001', 'Windows Error Reporting') => WindowsSource.wer1001,
    _ => null,
  };
  if (source == null) return null;
  final process = _process(get('AppName') ?? get('P1'));
  final time = attr('TimeCreated', 'SystemTime');
  final at = time == null || !time.endsWith('Z')
      ? null
      : DateTime.tryParse(time)?.millisecondsSinceEpoch;
  if (process == null || _time(at) == null) return null;
  final runtime = source == WindowsSource.runtime1026;
  final wer = source == WindowsSource.wer1001;
  final werKind = get('EventName');
  if (wer &&
      !const {'APPCRASH', 'BEX64', 'CLR20r3', 'AppHangB1'}.contains(werKind)) {
    return null;
  }
  final ticks = _hex(get('ProcessCreationTime') ?? get('StartTime'));
  final version = get('AppVersion') ?? get('P2');
  final parts = version != null && _version.hasMatch(version)
      ? version.split('.')
      : const <String>[];
  final build = process == windowsRunner && parts.length == 4
      ? int.tryParse(parts.last)
      : null;
  final pid = runtime
      ? int.tryParse(
          get('ExecutionPid') ?? attr('Execution', 'ProcessID') ?? '',
        )
      : _hex(get('ProcessId'));
  return WindowsRecord._(
    file,
    source,
    process,
    at!,
    pid: _pid(pid),
    startTicks: _epoch(ticks) == null ? null : ticks,
    exceptionCode: _address(get('ExceptionCode')),
    module: _token(get('ModuleName')),
    moduleVersion: _token(get('ModuleVersion')),
    offset: _address(get('FaultingOffset')),
    reportId: _guidOf(get('ReportId') ?? get('IntegratorReportId')),
    werKind: werKind,
    managedType: _token(get('ExceptionType')),
    version: parts.length == 4
        ? parts.take(3).join('.')
        : parts.isEmpty
        ? null
        : version,
    build: build != null && build > 0 ? build : null,
    frames: [
      if (runtime)
        for (final f in (data['ManagedFrame'] ?? const <String>[]).take(32))
          if (_token(f) case final name?)
            {'function': name, 'in_app': name.startsWith('Huda.')},
    ],
  );
}

class WindowsIncident {
  WindowsIncident._(this.records, this._primaryFile);
  final List<WindowsRecord> records;
  List<String> get files => [for (final r in records) r.file];
  String _primaryFile;
  String get primaryFile => _primaryFile;

  /// Previously reserved members absent from this physical collection.
  List<String> _missingFiles = const [];
  List<String> get missingFiles => _missingFiles;

  String get process => records.first.process;
  bool get companion => process == windowsTaskbar;
  bool get hang => records.any((r) => r.isHang);
  WindowsRecord? _from(WindowsSource s) =>
      records.where((r) => r.source == s).firstOrNull;
  bool get provesDeath =>
      !hang && (_from(WindowsSource.error1000) != null || managed != null);
  String? get version => records.map((r) => r.version).nonNulls.firstOrNull;
  WindowsRecord? get managed => _from(WindowsSource.runtime1026);
  int? get pid => records.map((r) => r.pid).nonNulls.firstOrNull;
  int? get startTicks => records.map((r) => r.startTicks).nonNulls.firstOrNull;
  int? get startedMs => _epoch(startTicks);
  int get timestampMs => records.first.timestampMs;
  String? get exceptionType => managed?.managedType;
  String get kind => hang
      ? EventKind.hang
      : companion
      ? EventKind.dotnetCrash
      : EventKind.nativeCrash;
  String get severity => hang ? Severity.hang : Severity.fatal;
  String get type => hang
      ? 'Hang'
      : exceptionType ??
            exceptionCode ??
            (companion ? 'ManagedCrash' : 'NativeCrash');
  String? get exceptionCode =>
      records.map((r) => r.exceptionCode).nonNulls.firstOrNull;
  WindowsRecord? get _fault =>
      _from(WindowsSource.error1000) ?? _from(WindowsSource.wer1001);
  List<Map<String, Object?>> get _frames =>
      _from(WindowsSource.seh)?.frames ?? managed?.frames ?? const [];
  List<DiagnosticFrame> get fingerprintFrames => [
    for (final frame
        in _frames
            .where(
              (f) => !const {
                'ntdll.dll',
                'kernelbase.dll',
              }.contains((f['module'] as String?)?.toLowerCase()),
            )
            .where((f) => f['function'] != null || f['rva'] != null)
            .take(3))
      DiagnosticFrame(
        module:
            frame['module'] as String? ??
            (frame.containsKey('alloc_base') ? 'allocation' : null),
        function: (frame['function'] ?? frame['rva']) as String?,
        relPc: frame['rva'] as String?,
      ),
  ];
  String get fingerprintType {
    if (hang) return 'Windows platform hang';
    if (fingerprintFrames.isNotEmpty) return type;
    return [
      type,
      ?_fault?.module?.toLowerCase(),
      ?_fault?.moduleVersion,
      ?_fault?.offset,
    ].join(' ');
  }

  String? get culprit {
    final top = fingerprintFrames.firstOrNull;
    if (top != null) {
      return top.module == null
          ? top.function
          : '${top.module}+${top.function}';
    }
    return _fault?.module;
  }

  String get title => hang
      ? 'Windows application unresponsive'
      : culprit == null
      ? type
      : '$type in $culprit';
  List<String> get sources => [
    for (final r in records)
      switch (r.source) {
        WindowsSource.seh => 'windows_seh',
        WindowsSource.watchdog => 'windows_watchdog',
        WindowsSource.error1000 => 'windows_event_1000',
        WindowsSource.hang1002 => 'windows_event_1002',
        WindowsSource.runtime1026 => 'windows_event_1026',
        WindowsSource.wer1001 => 'windows_event_1001',
      },
  ];
  Map<String, Object?> get exception => {
    'type': type,
    'message': '',
    'mechanism': hang
        ? 'hang'
        : _from(WindowsSource.seh) != null
        ? 'seh'
        : 'wer_event',
    if (exceptionCode case final code?) 'exception_code': code,
    if (_fault?.module case final module?) 'faulting_module': module,
    if (_fault?.moduleVersion case final v?) 'module_version': v,
    if (_fault?.offset case final rva?) 'fault_offset': rva,
    if (_from(WindowsSource.watchdog)?.durationMs case final ms?)
      'hang_duration_ms': ms,
  };
  List<Map<String, Object?>> get threads => [
    if (_frames.isNotEmpty)
      {
        'name': managed != null ? 'managed' : 'faulting',
        'crashed': !hang,
        if (_from(WindowsSource.seh)?.tid case final tid?) 'id': tid,
        'frames': _frames,
      },
  ];

  /// PID and the OS process start must both match. The taskbar is a distinct
  /// executable even when Windows recycles a Flutter PID. 5b-wire must also
  /// disable implicit session matching in the shared builder for companions.
  Map<String, Object?> baseFor(Iterable<Map<String, Object?>> processStates) {
    Map<String, Object?>? state;
    final ticks = startTicks;
    if (!companion && pid != null && ticks != null) {
      final samePid = <Map<String, Object?>>[];
      for (final row in processStates.where((s) => s['pid'] == pid)) {
        if (!samePid.any((existing) => mapEquals(existing, row))) {
          samePid.add(row);
        }
      }
      // Native stores FILETIME as a decimal string to preserve all 64 bits.
      final exact = samePid.where((s) {
        final raw = s['start_ticks'];
        return raw == ticks ||
            (raw is String && int.tryParse(raw, radix: 10) == ticks);
      });
      if (exact.isNotEmpty) {
        state = exact.singleOrNull;
      } else {
        final sameMs = samePid
            .where((s) => s['started_ms'] == startedMs)
            .singleOrNull;
        if (sameMs != null && !sameMs.containsKey('start_ticks')) {
          state = sameMs;
        }
      }
    }
    final withBuild = records.where((r) => r.build != null).firstOrNull;
    return {
      'timestamp': timestampMs,
      'process': process,
      if (!companion && pid != null) 'pid': pid,
      if (withBuild != null) ...{
        'version_code': withBuild.build,
        'version_name': withBuild.version,
      },
      if (state != null)
        'process_state': {
          for (final k in [
            'session_id',
            'build',
            'version',
            'route',
            'foreground',
          ])
            if (state[k] != null) k: state[k],
        },
    };
  }
}

/// Every file appears in exactly one incident or in [supplements]. A WER
/// status report without a unique matching report GUID is supplementary.
/// It doesn't prove a second death or itself identify a Flutter session.
Future<({List<WindowsIncident> incidents, List<String> supplements})>
groupWindowsRecords(
  Iterable<WindowsRecord> input, {
  required Directory diagnosticsDir,
  Set<String> unreadableFiles = const {},
  Set<String>? reservedUnreadable,
}) async {
  final rs = input.toList()..sort((a, b) => a.file.compareTo(b.file));
  final memberFile = File(
    p.join(diagnosticsDir.path, 'windows_incident_members.json'),
  );
  final members = await _readClaims(memberFile);
  reservedUnreadable?.addAll(unreadableFiles.where(members.containsKey));
  // Each reservation records the source as well as the assigned UUID seed.
  // An absent member keeps its slot when new candidates arrive on a retry.
  final byId = <String, Map<WindowsSource, String>>{};
  final prior = <String, String>{};
  for (final entry in members.entries) {
    final separator = entry.value.indexOf('|');
    if (separator < 1) {
      throw const FormatException('Invalid Windows incident member');
    }
    final source = WindowsSource.values.byName(
      entry.value.substring(0, separator),
    );
    final id = entry.value.substring(separator + 1);
    (byId[id] ??= {})[source] = entry.key;
    prior[entry.key] = id;
  }
  final seeds = await _deathSeeds(rs, diagnosticsDir);
  WindowsIncident group(WindowsRecord r) =>
      WindowsIncident._([r], prior[r.file] ?? seeds[r.file] ?? r.file);
  final groups = [
    for (final r in rs.where(
      (r) =>
          r.source == WindowsSource.seh || r.source == WindowsSource.watchdog,
    ))
      group(r),
  ];
  void join(
    WindowsSource source,
    bool Function(WindowsIncident, WindowsRecord) matches,
  ) {
    final incoming = <WindowsRecord>[];
    for (final r in rs.where((r) => r.source == source)) {
      final id = prior[r.file];
      final bound = id == null
          ? null
          : groups
                .where(
                  (g) =>
                      g.process == r.process &&
                      g.primaryFile == id &&
                      g.records.any((member) => prior[member.file] == id),
                )
                .singleOrNull;
      if (bound != null) {
        bound.records.add(r);
      } else {
        incoming.add(r);
      }
    }
    bool compatible(WindowsIncident g, WindowsRecord r) {
      if (g.process != r.process || g._from(source) != null || !matches(g, r)) {
        return false;
      }
      final reserved = {
        for (final member in [...g.records, r]) ?prior[member.file],
      };
      if (reserved.length > 1) return false;
      final slots = byId[reserved.singleOrNull];
      return slots == null ||
          [...g.records, r].every(
            (member) =>
                !slots.containsKey(member.source) ||
                slots[member.source] == member.file,
          );
    }

    final pairs = {
      for (final r in incoming)
        r: groups.where((g) => compatible(g, r)).toList(),
    };
    for (final r in incoming) {
      final candidates = pairs[r]!;
      if (candidates.length == 1 &&
          pairs.values.where((p) => p.contains(candidates.single)).length ==
              1) {
        candidates.single.records.add(r);
        if (prior[r.file] case final id?) candidates.single._primaryFile = id;
      } else if (source != WindowsSource.wer1001 || prior.containsKey(r.file)) {
        groups.add(group(r));
      }
    }
  }

  join(
    WindowsSource.error1000,
    (g, r) =>
        g._from(WindowsSource.seh) != null &&
        r.pid != null &&
        g.pid == r.pid &&
        seeds[g._from(WindowsSource.seh)!.file] != null &&
        seeds[g._from(WindowsSource.seh)!.file] == seeds[r.file],
  );
  join(
    WindowsSource.hang1002,
    (g, r) =>
        g._from(WindowsSource.watchdog) != null &&
        r.pid != null &&
        g.pid == r.pid &&
        (r.startTicks == null || g.records.first.startTicks == r.startTicks) &&
        (g.timestampMs - r.timestampMs).abs() <= 30000,
  );
  join(
    WindowsSource.runtime1026,
    (g, r) =>
        g.companion &&
        g._fault != null &&
        r.pid != null &&
        g.pid == r.pid &&
        (g.startTicks == null ||
            r.startTicks == null ||
            g.startTicks == r.startTicks) &&
        (g.timestampMs - r.timestampMs).abs() <= 10000 &&
        (g.startedMs == null || r.timestampMs >= g.startedMs!),
  );
  join(
    WindowsSource.wer1001,
    (g, r) =>
        r.reportId != null &&
        g.hang == r.isHang &&
        g.records.any((e) => e.reportId == r.reportId),
  );
  final used = groups.expand((g) => g.files).toSet();
  var changed = false;
  for (final g in groups) {
    final slots = byId[g.primaryFile] ??= {};
    for (final r in g.records) {
      slots[r.source] = r.file;
      final claim = '${r.source.name}|${g.primaryFile}';
      if (members[r.file] != claim) {
        members[r.file] = claim;
        changed = true;
      }
    }
    g._missingFiles = List.unmodifiable(
      slots.values.where((f) => !g.files.contains(f)),
    );
  }
  if (changed) {
    if (members.length > 256) {
      final active = await _activeFiles(diagnosticsDir, rs, members);
      final activeIds = {for (final f in active) members[f]?.split('|').last};
      for (final f in members.keys.toList()) {
        if (members.length <= 256) break;
        if (!activeIds.contains(members[f]!.split('|').last)) members.remove(f);
      }
    }
    await writeJsonAtomic(memberFile, members);
  }
  return (
    incidents: groups,
    supplements: [
      for (final r in rs)
        if (!used.contains(r.file)) r.file,
    ],
  );
}

Future<Map<String, String>> _readClaims(File file) async {
  try {
    if (await file.length() > 256 * 1024) {
      throw const FormatException('Oversized Windows incident history');
    }
    return Map<String, String>.from(
      jsonDecode(await file.readAsString()) as Map,
    );
  } on PathNotFoundException {
    return {};
  }
}

Future<Set<String>> _activeFiles(
  Directory dir,
  List<WindowsRecord> rs,
  Map<String, String> claims,
) async {
  final active = {for (final r in rs) r.file};
  await for (final f in Directory(
    p.join(dir.path, 'inbox'),
  ).list(followLinks: false)) {
    final name = p.basename(f.path);
    if (claims.containsKey(name)) active.add(name);
  }
  return active;
}

// The serial native collection is the only writer. Reserve IDs before exposing
// incidents to the outbox. A partial ack, a late 1000 or a sharing violation
// can change which files Dart sees on its next run.
Future<Map<String, String>> _deathSeeds(
  List<WindowsRecord> rs,
  Directory dir,
) async {
  final byRun = <String, List<WindowsRecord>>{};
  for (final r in rs) {
    if (r._deathKey case final key?) (byRun[key] ??= []).add(r);
  }
  final seeds = <String, String>{};
  if (byRun.isEmpty) return seeds;
  final file = File(p.join(dir.path, 'windows_death_claims.json'));
  final claims = await _readClaims(file);
  var changed = false;
  for (final entry in byRun.entries) {
    final key = entry.key;
    // Two records of the same source cannot both claim the shared UUID. A
    // leading ! remembers that a filename keeps its own ID on every replay.
    final prior = {
      for (final c in claims.entries)
        if (c.value == key || c.value == '!$key') c.key,
    };
    final files = {...prior, for (final r in entry.value) r.file};
    final split =
        prior.any((f) => claims[f] == '!$key') ||
        files.where((f) => f.startsWith('seh-')).length > 1 ||
        files.where((f) => f.startsWith('winevt-')).length > 1;
    for (final r in entry.value) {
      if (!claims.containsKey(r.file)) {
        claims[r.file] = split ? '!$key' : key;
        changed = true;
      }
      seeds[r.file] = claims[r.file] == key ? key : r.file;
    }
  }
  if (changed) {
    // Keep recent acknowledged witnesses for late OS deliveries. Always
    // retain reservations for files still in the inbox, even if a read failed.
    if (claims.length > 256) {
      final active = await _activeFiles(dir, rs, claims);
      String runOf(String claim) =>
          claim.startsWith('!') ? claim.substring(1) : claim;
      final activeRuns = active
          .map((name) => claims[name])
          .nonNulls
          .map(runOf)
          .toSet();
      final rememberedSplit = <String>{};
      // A pending source can have an already-acknowledged mate. Preserve its
      // two canonical filenames and one witness of any previous ambiguity.
      for (final c in claims.entries) {
        final run = runOf(c.value);
        if (activeRuns.contains(run) &&
            (c.value == run || rememberedSplit.add(run))) {
          active.add(c.key);
        }
      }
      for (final name in claims.keys.toList()) {
        if (claims.length <= 256) break;
        if (!active.contains(name)) claims.remove(name);
      }
    }
    await writeJsonAtomic(file, claims);
  }
  return seeds;
}
