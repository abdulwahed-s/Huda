import 'package:flutter/foundation.dart';
import 'package:huda/presentation/widgets/design/huda_beat.dart';

class HudaCalmLoop {
  HudaCalmLoop(this._move, {this.step = const Duration(milliseconds: 42)});

  final Duration step;

  final ValueChanged<double> _move;

  Duration _last = Duration.zero;
  late final _beat = HudaBeat((elapsed) {
    final passed = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (passed > 0) _move(passed.clamp(0, .1));
  }, every: () => HudaBeat.refreshes(step));

  bool get moving => _beat.isActive;

  void run(bool on) {
    if (on == moving) return;
    if (!on) return _beat.stop();
    _last = Duration.zero;
    _beat.start();
  }

  void dispose() => _beat.stop();
}
