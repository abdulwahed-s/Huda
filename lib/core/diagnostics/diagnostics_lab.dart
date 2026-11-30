import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:huda/core/diagnostics/iphone_lab_network.dart';
import 'package:shared_preferences/shared_preferences.dart';

const diagnosticsLabEnabled =
    kProfileMode && bool.fromEnvironment('HUDA_DIAGNOSTICS_LAB');

abstract final class DiagnosticsLabConfig {
  static const scope = (
    channel: 'lab',
    installId: 'b81b11fd-24ff-4f94-82f4-7694db35bbb6',
  );
  static const stubPort = int.fromEnvironment('HUDA_DIAGNOSTICS_LAB_STUB_PORT');
  static Uri? get stubEndpoint => stubPort == 0
      ? null
      : Uri(scheme: 'http', host: '127.0.0.1', port: stubPort, path: '/');
  static const task = 'huda_diagnostics_lab_task';
  static const asyncTask = 'huda_diagnostics_lab_async_task';
  static const _startupKey = 'huda_diagnostics_lab_startup_remaining';
  static const _channel = MethodChannel('com.aw.huda/diagnostics');

  static Future<bool> nativeTrigger(String mode) async =>
      await _channel.invokeMethod<bool>('labTrigger', {'mode': mode}) ?? false;

  static Future<void> armStartupTrigger() async {
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setInt(_startupKey, 2)) {
      throw StateError('Could not arm the startup trigger');
    }
  }

  static Future<void> runStartupTrigger({
    Future<bool> Function()? retryEarlyCollection,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      // AudioService may start and cache this engine before MainActivity
      // attaches. Keep the trigger armed until the engine can render its UI.
      await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
      final preferences = await SharedPreferences.getInstance();
      final remaining = preferences.getInt(_startupKey) ?? 0;
      if (remaining <= 0) return;
      if (await _channel.invokeMethod<bool>('labStartupReady') != true) return;
      // A cached engine's first check may have run before the Activity channel
      // was available. Give the reporter another chance before the next crash.
      await retryEarlyCollection?.call();
      // Persist before the crash so a third launch leaves the app usable.
      if (!await preferences.setInt(_startupKey, remaining - 1)) return;
      try {
        if (await nativeTrigger('jvm_main')) return;
      } on MissingPluginException {
        // The activity channel disappeared after the readiness check.
      }
      if (!await preferences.setInt(_startupKey, remaining)) {
        throw StateError('Could not restore the startup trigger');
      }
    } on MissingPluginException {
      // No dispatch attempted. Leave the saved countdown alone.
    } catch (error) {
      debugPrint('Startup trigger failed: $error');
    }
  }

  static void scheduleIPhoneJetsam() {
    if (!diagnosticsLabEnabled || !iPhoneLabNetworkEnabled) return;
    IPhoneJetsamLaunch(WidgetsBinding.instance).schedule();
  }

  static Future<String> runIPhoneJetsam({required bool fromLaunch}) async {
    try {
      return await _channel.invokeMethod<String>('labRunIPhoneJetsam', {
            'fromLaunch': fromLaunch,
          }) ??
          'Allocation unavailable';
    } on MissingPluginException {
      return 'Allocation unavailable';
    } on PlatformException catch (error) {
      return 'Allocation failed: ${error.code}';
    }
  }

  static Future<void> stopIPhoneJetsam({required bool fromLaunch}) async {
    try {
      await _channel.invokeMethod<void>('labStopIPhoneJetsam', {
        'fromLaunch': fromLaunch,
      });
    } on MissingPluginException {
      // The Profile lab channel is unavailable.
    } on PlatformException catch (error) {
      debugPrint('HUDA_LAB iPhone jetsam stop failed: ${error.code}');
    }
  }

  static Future<bool> throwAsync() async {
    await Future<void>.delayed(Duration.zero);
    throw StateError('Lab asynchronous WorkManager failure');
  }
}

final class DiagnosticsLabAllocation {
  static const blockSizeMiB = 16;
  static const interval = Duration(milliseconds: 100);
  final _memory = <Uint8List>[];
  Timer? _timer;

  bool get isRunning => _timer != null;

  void start({int? maxBlocks, VoidCallback? onLimit}) {
    if (isRunning) return;
    _timer = Timer.periodic(interval, (_) {
      final block = Uint8List(blockSizeMiB * 1024 * 1024);
      // Touch every page and retain the blocks so the OS sees resident memory.
      for (var offset = 0; offset < block.length; offset += 4096) {
        block[offset] = 1;
      }
      _memory.add(block);
      if (_memory.length == maxBlocks) {
        stop();
        onLimit?.call();
      }
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _memory.clear();
  }
}

@visibleForTesting
final class IPhoneJetsamLaunch with WidgetsBindingObserver {
  IPhoneJetsamLaunch(this._binding);

  final WidgetsBinding _binding;
  Duration? _delay;
  bool _allocating = false;
  Timer? _delayTimer;
  bool _wasResumed = false;
  bool _stopped = false;

  void schedule() {
    final state = _binding.lifecycleState;
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      return;
    }
    _wasResumed = state == AppLifecycleState.resumed;
    _binding.addObserver(this);
    unawaited(_readLaunchDelay());
  }

  Future<void> _readLaunchDelay() async {
    await _binding.waitUntilFirstFrameRasterized;
    if (_stopped) return;
    try {
      final seconds = await DiagnosticsLabConfig._channel.invokeMethod<int>(
        'labIPhoneJetsamDelay',
      );
      if (_stopped) return;
      if (seconds == null || seconds < 1 || seconds > 60) {
        _stop();
        return;
      }
      _delay = Duration(seconds: seconds);
      _armIfForeground();
    } on MissingPluginException {
      _stop();
    } on PlatformException catch (error) {
      debugPrintSynchronously('HUDA_LAB iPhone jetsam argument error: $error');
      _stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // The binding can emit a synthetic resumed before the initial inactive.
      // Check the final state after the entire platform transition is applied.
      scheduleMicrotask(() {
        if (_stopped || _binding.lifecycleState != AppLifecycleState.resumed) {
          return;
        }
        _wasResumed = true;
        _armIfForeground();
      });
    } else if (state != AppLifecycleState.inactive || _wasResumed) {
      // Allow the initial inactive state while UIKit makes the scene visible.
      // After the first resume, cancel even while the argument read is pending.
      _stop();
    }
  }

  void _armIfForeground() {
    final delay = _delay;
    if (_stopped ||
        delay == null ||
        _delayTimer != null ||
        _binding.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    debugPrintSynchronously(
      'HUDA_LAB iPhone jetsam armed for ${delay.inSeconds}s',
    );
    _delayTimer = Timer(delay, () async {
      if (_binding.lifecycleState != AppLifecycleState.resumed) {
        _stop();
        return;
      }
      _allocating = true;
      final status = await DiagnosticsLabConfig.runIPhoneJetsam(fromLaunch: true);
      _allocating = false;
      debugPrintSynchronously('HUDA_LAB iPhone jetsam: $status');
      _stop();
    });
  }

  void _stop() {
    if (_stopped) return;
    _stopped = true;
    _delayTimer?.cancel();
    _binding.removeObserver(this);
    if (_allocating) {
      unawaited(DiagnosticsLabConfig.stopIPhoneJetsam(fromLaunch: true));
    }
  }
}
