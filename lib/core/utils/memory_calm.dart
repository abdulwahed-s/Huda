import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/scheduler.dart';

class MemoryCalm {
  MemoryCalm({int Function()? used, void Function(DartPerformanceMode mode)? tell})
    : room = 200 << 20,
      _used = used ?? _resident,
      _tell = tell ?? PlatformDispatcher.instance.requestDartPerformanceMode;

  MemoryCalm.brief()
    : room = null,
      _used = _resident,
      _tell = PlatformDispatcher.instance.requestDartPerformanceMode;

  static const every = Duration(milliseconds: 500);

  static int _resident() => kIsWeb ? 0 : ProcessInfo.currentRss;

  final int? room;

  final int Function() _used;
  final void Function(DartPerformanceMode mode) _tell;

  PerformanceModeRequestHandle? _held;
  Timer? _looks;
  int _least = 0;
  bool _cleans = false;

  void hold() {
    if (_held != null) return;
    _held = SchedulerBinding.instance.requestPerformanceMode(DartPerformanceMode.latency);
    if (_held == null) return;
    _tell(DartPerformanceMode.latency);
    if (room == null) return;
    _least = _used();
    _looks = Timer.periodic(every, (_) => _look(room!));
  }

  void _look(int room) {
    final used = _used();
    if (_cleans) {
      _cleans = false;
      _least = used;
      _tell(DartPerformanceMode.latency);
    } else if (used < _least) {
      _least = used;
    } else if (used > _least + room) {
      _cleans = true;
      _tell(DartPerformanceMode.balanced);
    }
  }

  void release() {
    _looks?.cancel();
    _looks = null;
    if (_cleans) _tell(DartPerformanceMode.latency);
    _cleans = false;
    _held?.dispose();
    _held = null;
  }
}
