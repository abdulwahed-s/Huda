import 'dart:io';

import 'package:flutter/services.dart';
import 'package:huda/core/diagnostics/consent_gate.dart';
import 'package:huda/core/utils/distribution_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

abstract final class CrashReportingConsent {
  static const _preferenceKey = 'foss_crash_reporting_enabled';
  static const _channel = MethodChannel('com.aw.huda/diagnostics_consent');

  static bool get requiresExplicitConsent => DistributionChannel.isFoss;

  static ConsentGate? _gate;

  static Future<ConsentGate> gate() async {
    final cached = _gate;
    if (cached != null) return cached;
    final path = await _channel.invokeMethod<String>('directory');
    if (path == null) throw StateError('Diagnostics consent unavailable');
    return _gate ??= ConsentGate(Directory(path));
  }

  static Future<bool?> getDecision() async {
    if (!requiresExplicitConsent) return true;
    try {
      final store = await gate();
      final decision = await store.read();
      if (decision != null) return decision.enabled;
      return await store.locked(() async {
        final current = await store.read();
        if (current != null) return current.enabled;
        // The first build with the device-protected decision honors an old
        // choice once. A migrated opt-in must still discard native history.
        final preferences = await SharedPreferences.getInstance();
        await preferences.reload();
        final old = preferences.getBool(_preferenceKey);
        if (old == null) return null;
        await persist(store, old);
        return old;
      });
    } catch (_) {
      return false;
    }
  }

  static Future<bool> canReport() async => await getDecision() == true;

  static Future<bool> discard(ConsentDecision? expected) async =>
      await _channel.invokeMethod<bool>('discard', expected?.encoded) == true;

  /// Called with the Dart consent lock, so all engines observe a single
  /// transaction order for the decision and their diagnostics files.
  static Future<ConsentDecision> persist(ConsentGate gate, bool enabled) async {
    final decision = ConsentDecision(
      enabled ? ConsentMode.pending : ConsentMode.off,
      const Uuid().v4(),
    );
    final saved = await _channel.invokeMethod<bool>('set', decision.encoded);
    if (saved != true ||
        (await gate.read())?.generation != decision.generation) {
      throw StateError('Could not persist diagnostics consent');
    }
    return decision;
  }
}
