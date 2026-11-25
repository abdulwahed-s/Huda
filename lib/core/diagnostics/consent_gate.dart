import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'consent_lock_stub.dart' if (dart.library.ffi) 'consent_lock.dart';

/// The Android FOSS decision shared by vanilla Dart, WorkManager and the
/// device-protected native recorder. Only the native recorder promotes a
/// pending grant after it retires the previous inbox and exit history.
enum ConsentMode { off, pending, granted }

class ConsentDecision {
  const ConsentDecision(this.mode, this.generation);

  final ConsentMode mode;
  final String generation;
  bool get enabled => mode != ConsentMode.off;

  String get encoded => '${mode.name}:$generation';
}

/// Serializes Dart disk operations and request dispatch with consent changes.
/// The lock has a permanent path outside the directories withdrawal wipes.
/// BSD flock belongs to an open file description, so independent Flutter
/// engines contend even when they share a process.
class ConsentGate {
  ConsentGate(this.directory);

  final Directory directory;

  File get _decision => File(p.join(directory.path, 'decision'));
  File get _lock => File(p.join(directory.path, 'dart.lock'));

  Future<ConsentDecision?> read() async {
    String encoded;
    try {
      encoded = await _decision.readAsString();
    } on PathNotFoundException {
      return null;
    }
    final parts = encoded.split(':');
    if (parts.length != 2 || !RegExp(r'^[0-9a-f-]{36}$').hasMatch(parts[1])) {
      throw const FormatException('Invalid diagnostics consent decision');
    }
    return ConsentDecision(ConsentMode.values.byName(parts[0]), parts[1]);
  }

  Future<T> locked<T>(FutureOr<T> Function() action) async {
    await _lock.create(recursive: true);
    final lease = ConsentLock(_lock.path);
    try {
      final wait = Stopwatch()..start();
      while (!lease.tryAcquire()) {
        if (wait.elapsed >= const Duration(seconds: 5)) {
          throw TimeoutException('Diagnostics consent lock unavailable');
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return await action();
    } finally {
      lease.close();
    }
  }
}
