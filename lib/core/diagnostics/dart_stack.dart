class DiagnosticFrame {
  const DiagnosticFrame({
    this.module,
    this.function,
    this.line,
    this.column,
    this.relPc,
    this.inApp = false,
  });

  final String? module;
  final String? function;
  final int? line;
  final int? column;

  final String? relPc;
  final bool inApp;

  String get fingerprintKey {
    final base = (module ?? '?').split(RegExp(r'[\\/]')).last;
    return '$base:${function ?? '?'}';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'module': module,
    'function': function,
    if (line != null) 'line': line,
    if (column != null) 'column': column,
    if (relPc != null) 'rel_pc': relPc,
    'in_app': inApp,
  };

  static DiagnosticFrame fromJson(Map<String, Object?> json) => DiagnosticFrame(
    module: json['module'] as String?,
    function: json['function'] as String?,
    line: json['line'] as int?,
    column: json['column'] as int?,
    relPc: json['rel_pc'] as String?,
    inApp: json['in_app'] == true,
  );
}

const String kAppPackagePrefix = 'package:huda/';

final RegExp _vmFrame = RegExp(r'^\s*#(\d+)\s+(.*?)\s+\((.+)\)\s*$');

final RegExp _vmFrameNoLocation = RegExp(r'^\s*#(\d+)\s+(\S.*?)\s*$');

final RegExp _traceFrame = RegExp(r'^(\S+)\s+(\d+):(\d+)\s+(.+)$');

final RegExp _nonSymbolic = RegExp(
  r'^\s*#(\d+)\s+abs\s+([0-9a-fA-F]+)(?:\s+virt\s+([0-9a-fA-F]+))?\s*(\S.*)?$',
);

final RegExp _locationTail = RegExp(r'^(.*?)(?::(\d+):(\d+)|:(\d+))?$');

const int _maxFrameLineChars = 1024;

List<DiagnosticFrame> parseDartStack(String? stackText, {int limit = 64}) {
  if (stackText == null || stackText.isEmpty) return const [];
  final frames = <DiagnosticFrame>[];
  try {
    for (final raw in stackText.split('\n')) {
      if (frames.length >= limit) break;
      final line = raw.trimRight();
      if (line.length > _maxFrameLineChars) continue;
      if (line.isEmpty ||
          line.contains('<asynchronous suspension>') ||
          line.startsWith('***') ||
          line.startsWith('pid:') ||
          line.startsWith('Version:') ||
          line.startsWith('build_id:') ||
          line.startsWith('isolate_dso_base') ||
          line.startsWith('os:') ||
          line.startsWith('isolate_instructions')) {
        continue;
      }
      final frame = _parseLine(line);
      if (frame != null) frames.add(frame);
    }
  } catch (_) {
  }
  return frames;
}

DiagnosticFrame? _parseLine(String line) {
  final abs = _nonSymbolic.firstMatch(line);
  if (abs != null) {
    final virt = abs.group(3) ?? abs.group(2)!;
    final symbol = abs.group(4)?.trim();
    return DiagnosticFrame(
      module: 'libapp.so',
      function: symbol == null || symbol.isEmpty ? null : symbol,
      relPc: '0x${virt.toLowerCase()}',
    );
  }

  final vm = _vmFrame.firstMatch(line);
  if (vm != null) {
    return _frameFrom(function: vm.group(2)!, location: vm.group(3)!);
  }

  final trace = _traceFrame.firstMatch(line);
  if (trace != null) {
    return _frameFrom(
      function: trace.group(4)!,
      location: trace.group(1)!,
      line: int.tryParse(trace.group(2)!),
      column: int.tryParse(trace.group(3)!),
    );
  }

  final bare = _vmFrameNoLocation.firstMatch(line);
  if (bare != null) {
    return DiagnosticFrame(function: bare.group(2));
  }
  return null;
}

DiagnosticFrame _frameFrom({
  required String function,
  required String location,
  int? line,
  int? column,
}) {
  var module = location.trim();
  var lineNumber = line;
  var columnNumber = column;
  if (lineNumber == null) {
    final tail = _locationTail.firstMatch(module);
    if (tail != null) {
      module = tail.group(1)!;
      if (tail.group(2) != null) {
        lineNumber = int.tryParse(tail.group(2)!);
        columnNumber = int.tryParse(tail.group(3)!);
      } else if (tail.group(4) != null) {
        lineNumber = int.tryParse(tail.group(4)!);
      }
    }
  }
  final fn = function.trim();
  return DiagnosticFrame(
    module: module,
    function: fn.isEmpty ? null : fn,
    line: lineNumber,
    column: columnNumber,
    inApp: module.startsWith(kAppPackagePrefix),
  );
}
