import 'dart:collection';
import 'dart:math';

class RenderEta {
  RenderEta({
    this.prior,
    this.priorOverhead,
    this.warmup = 8,
    this.minSamples = 45,
    this.window = 150,
    this.priorWeight = 60,
    this.settle = const Duration(seconds: 3),
    this.drift = .015,
  });

  final double? prior;

  final double? priorOverhead;

  final int warmup, minSamples, window;

  final int priorWeight;

  final Duration settle;

  final double drift;

  final _recent = ListQueue<double>();
  double _settling = 0;

  final _blocks = <double>[];
  static const _block = 45;
  double _blockSum = 0;
  int _blockCount = 0;
  double? _smoothed;
  double? _previousGap;
  int _seen = 0;
  int _counted = 0;
  double _countedSum = 0;
  final _overheads = <double>[];

  int get samples => _counted;

  double? get measured => _recent.length >= minSamples ? _steadyMean() : null;

  double? get rate => _smoothed ?? prior;

  double _steadyMean() {
    final sorted = _recent.toList()..sort();
    final trim = sorted.length ~/ 10;
    return sorted
            .skip(trim)
            .take(sorted.length - trim * 2)
            .reduce((a, b) => a + b) /
        (sorted.length - trim * 2);
  }

  double? get average => _counted >= minSamples ? _countedSum / _counted : null;

  double? get typical {
    if (_blocks.length < 3) return average;
    final sorted = [..._blocks]..sort();
    final cap = sorted[sorted.length ~/ 2] * 1.5;
    return _blocks.fold<double>(0, (a, b) => a + min(b, cap)) / _blocks.length;
  }

  double? get learned {
    final now = typical, before = prior;
    if (now == null || before == null) return now;
    return before * .4 + now * .6;
  }

  double? get overhead => _overheads.isEmpty
      ? priorOverhead
      : _overheads.reduce((a, b) => a + b) / _overheads.length;

  void frame(double ms, {bool interrupted = false}) {
    if (interrupted) {
      rewarm();
      _undo();
      _settling = settle.inMicroseconds / 1000;
      return;
    }
    if (_settling > 0) {
      if (ms.isFinite && ms > 0) _settling -= ms;
      return;
    }
    _seen++;
    if (_seen <= warmup || !ms.isFinite || ms <= 0) return;
    final baseline = rate;
    if (baseline != null && ms > max(1500, baseline * 8)) {
      final gap = _previousGap;
      _previousGap = ms;
      if (gap == null || (ms - gap).abs() > gap * .25) return;
    } else {
      _previousGap = null;
    }

    _counted++;
    _countedSum += ms;
    _blockSum += ms;
    if (++_blockCount == _block) {
      _blocks.add(_blockSum / _block);
      _blockSum = 0;
      _blockCount = 0;
    }
    _recent.addLast(ms);
    if (_recent.length > window) _recent.removeFirst();

    final n = _recent.length;
    if (prior == null && n < minSamples) return;
    final mean = _steadyMean();
    final weight = prior == null ? 0.0 : priorWeight * (1 - n / window);
    final target = (mean * n + (prior ?? 0) * weight) / (n + weight);
    final previous = rate;
    final step = _counted <= window * 1.5
        ? .025
        : min(.025, drift * ms / 1000);
    _smoothed = previous == null
        ? target
        : previous +
              ((target - previous) * .08).clamp(
                -previous * step,
                previous * step,
              );
    _sinceMark += ms;
    if (_sinceMark >= _markEvery) {
      _marks = (_marks.$2, (_counted, _smoothed!));
      _sinceMark = 0;
    }
  }

  ((int, double)?, (int, double)?) _marks = (null, null);
  double _sinceMark = 0;
  static const _markEvery = 5000.0;

  void _undo() {
    final mark = _marks.$1;
    if (mark == null) return;
    final (counted, rate) = mark;
    for (var i = _counted - counted; i > 0 && _recent.length > 1; i--) {
      _recent.removeLast();
    }
    _smoothed = rate;
    _marks = (null, null);
    _sinceMark = 0;
  }

  void partOverhead(double ms) {
    if (ms.isFinite && ms >= 0) _overheads.add(ms);
  }

  void rewarm({int frames = 3}) {
    _seen = min(_seen, max(0, warmup - frames));
    _previousGap = null;
  }

  Duration? remaining({required int frames, int parts = 0}) {
    final r = rate;
    if (r == null) return null;
    final o = overhead ?? 1500;
    final ms = frames * r + parts * o;
    return Duration(milliseconds: max(0, ms.round()));
  }
}
