import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

class HudaBeat {
  HudaBeat(this._onBeat, {required int Function() this.every}) : _slowest = null, _motion = null;

  HudaBeat.fitting(this._onBeat, {required Object this._motion, required Duration this._slowest})
    : every = null;

  final void Function(Duration elapsed) _onBeat;

  final int Function()? every;

  final Duration? _slowest;
  final Object? _motion;
  static final _paces = <Object, int>{};
  int _pace = 1, _counted = 0;
  Duration _last = Duration.zero;
  final _gaps = <int>[];

  void _fit(int gap) {
    const warm = 6, count = 10, many = 3;
    if (_counted++ <= warm) return;
    _gaps.add(gap);
    if (_gaps.length < count) return;
    _gaps.sort();
    if (_gaps[count - many] > _pace) {
      _pace = math.max(_pace + 1, _gaps[count ~/ 2]).clamp(1, math.max(_pace, refreshes(_slowest!)));
      _paces[_motion!] = _pace;
    }
    _gaps.clear();
  }

  static double get hz {
    final views = SchedulerBinding.instance.platformDispatcher.views;
    final told = views.isEmpty ? 60.0 : views.first.display.refreshRate;
    if (told != _told) {
      _told = told;
      _seen = 0;
    }
    if (_seen > 0) return _seen;
    return told >= 30 ? told : 60;
  }

  static double _told = 0, _seen = 0;

  static void _see(Duration gap) {
    final seconds = gap.inMicroseconds / 1e6;
    if (seconds < .004 || seconds > .05) return;
    bool fits(double rate) {
      final n = seconds * rate;
      return n > .9 && (n - n.round()).abs() < .08;
    }

    if (fits(hz)) return;
    for (final rate in const [60.0, 90.0, 120.0, 144.0]) {
      if (fits(rate)) {
        _seen = rate;
        return;
      }
    }
  }

  static int refreshes(Duration step) => math.max(1, (step.inMicroseconds * hz / 1e6).round());

  static final _waiting = <HudaBeat>{};
  Duration _due = Duration.zero;

  Duration _dueAt = Duration.zero;
  static final _clock = Stopwatch()..start();

  static Duration? get nextIn {
    Duration? next;
    for (final beat in _waiting) {
      if (next == null || beat._dueAt < next) next = beat._dueAt;
    }
    if (next == null) return null;
    final left = next - _clock.elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  static final _guests = <FrameCallback>{};

  static bool ride(FrameCallback guest) {
    final next = nextIn;
    if (next == null || next > const Duration(milliseconds: 60)) return false;
    _guests.add(guest);
    return true;
  }

  static void alight(FrameCallback guest) => _guests.remove(guest);

  static void _take(Duration now) {
    final guests = _guests.toList();
    _guests.clear();
    for (final guest in guests) {
      guest(now);
    }
  }

  Duration? _from;
  int? _callback;
  Timer? _pause;
  bool _active = false;

  bool get isActive => _active;

  void start() {
    if (_active) return;
    _active = true;
    _from = null;
    _pace = _paces[_motion] ?? 1;
    _counted = 0;
    _gaps.clear();
    _ask();
  }

  void stop() {
    _active = false;
    _rest();
    if (_callback case final id?) SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    _callback = null;
    if (_waiting.isEmpty && _guests.isNotEmpty) SchedulerBinding.instance.scheduleFrameCallback(_take);
  }

  void _rest() {
    _pause?.cancel();
    _pause = null;
    _waiting.remove(this);
  }

  void _ask() => _callback = SchedulerBinding.instance.scheduleFrameCallback(_beat);

  void _beat(Duration now) {
    _callback = null;
    final work = Stopwatch()..start(), at = _clock.elapsed;
    if (_from != null) _see(now - _last);
    if (_slowest != null) _fit(refreshes(now - _last));
    _last = now;
    _onBeat(now - (_from ??= now));
    if (_guests.isNotEmpty) _take(now);
    if (!_active || _callback != null) return;
    final skipped = (every?.call() ?? _pace) - 1;
    final wait = Duration(microseconds: ((skipped + .3) * 1e6 / hz).round()) - work.elapsed;
    if (skipped < 1 || wait <= Duration.zero) return _ask();
    final gap = Duration(microseconds: ((skipped + 1) * 1e6 / hz).round());
    _due = now + gap;
    _dueAt = at + gap;
    _waiting.add(this);
    _pause = Timer(wait, () {
      _rest();
      _ask();
    });
    _call(now);
  }

  void _call(Duration now) {
    final soon = now + Duration(microseconds: (1.5 * 1e6 / hz).round());
    for (final other in _waiting.where((b) => b != this && b._due < soon).toList()) {
      if (!other._active || other._pause == null) continue;
      other._rest();
      other._beat(now);
    }
  }
}

Future<void> letFramesPass() => Future.delayed(betweenFrames);

Duration get betweenFrames =>
    Duration(milliseconds: SchedulerBinding.instance.hasScheduledFrame ? 7 : 1);

Duration get pieceOfWork =>
    Duration(milliseconds: SchedulerBinding.instance.hasScheduledFrame ? 3 : 8);
