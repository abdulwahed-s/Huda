import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart' show visibleForTesting;

abstract final class FirstMoments {
  static const _longest = Duration(seconds: 4);
  static const _apart = Duration(milliseconds: 100);

  static bool _on = false;
  static Timer? _timer;
  static final _line = ListQueue<void Function()>();

  static bool get running => _on;

  static void begin() {
    if (_on) return;
    _on = true;
    _timer?.cancel();
    _timer = Timer(_longest, end);
  }

  static void end() {
    if (!_on) return;
    _on = false;
    _next();
  }

  static void endAtOnce() {
    _on = false;
    _timer?.cancel();
    _timer = null;
    while (_line.isNotEmpty) {
      _line.removeFirst()();
    }
  }

  static void _next() {
    _timer?.cancel();
    _timer = null;
    if (_line.isEmpty) return;
    final work = _line.removeFirst();
    if (_line.isNotEmpty) _timer = Timer(_apart, _next);
    work();
  }

  static void after(void Function() work) => _on ? _line.add(work) : work();

  static Future<void>? get over {
    if (!_on) return null;
    final turn = Completer<void>();
    _line.add(turn.complete);
    return turn.future;
  }

  @visibleForTesting
  static int get waiting => _line.length;
}
