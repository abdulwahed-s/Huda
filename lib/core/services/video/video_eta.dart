import 'dart:collection';
import 'dart:math';

/// Measures how fast this device really renders and turns it into a time
/// left. Times are wall clock per written frame (painting, rasterising,
/// reading back and the encoder's backpressure together), so the estimate
/// includes whatever else the device is doing.
///
/// - The first [warmup] frames of a job aren't counted: static layers are
///   baked, shaders compiled and caches filled there.
/// - The recent window drops its shortest and longest tenths, then smooths
///   sustained rate changes. Pauses and readback recovery aren't samples,
///   nor are the few seconds after one ([settle]): leaving for Home slows
///   the frames around it, which says nothing about the rest of the video.
/// - Once the first window is measured the rate moves by at most [drift] a
///   second, so a slow moment can't add minutes to a long video while a
///   real slowdown still shows.
/// - Each part also costs a fixed overhead (prepare, encoder open, finish),
///   measured per part and averaged.
/// - Until [minSamples] frames have been counted the estimate uses [prior],
///   the rate an earlier job measured on this device (blended out as
///   measurements arrive), or is null ("estimating…") when there is none.
class RenderEta {
  /// Cold prior only. Phase 6 measured 86 s vs 65 s for one short
  /// reading. Fade the correction to zero by a 30 s film.
  static double shortPrior(double ms, double seconds) =>
      ms * (1 + .30 * ((30 - seconds) / 14).clamp(0.0, 1.0));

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

  /// Milliseconds per frame from earlier jobs on this device, if any.
  final double? prior;

  /// Milliseconds per part (prepare + open + finish) from earlier jobs.
  final double? priorOverhead;

  final int warmup, minSamples, window;

  /// How many measured frames [prior] counts as while blending.
  final int priorWeight;

  /// Frames this soon after an interruption aren't samples.
  final Duration settle;

  /// The most the rate changes per second of rendering, once measured.
  final double drift;

  final _recent = ListQueue<double>();
  double _settling = 0;

  /// Means of [_block] frames in a row, for [typical].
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

  /// Frames timed so far (after warm-up).
  int get samples => _counted;

  /// The measured rate (ms per frame), or null before [minSamples].
  double? get measured => _recent.length >= minSamples ? _steadyMean() : null;

  /// The recent steady rate, smoothed and blended with the prior at startup.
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

  /// Mean ms per frame over every counted frame.
  double? get average => _counted >= minSamples ? _countedSum / _counted : null;

  /// The rate to store for next time: the mean, with stretches far slower
  /// than usual (another app, a hot moment) counted as only half as slow
  /// again as the median stretch, so one bad minute doesn't inflate the
  /// next video's first estimate.
  double? get typical {
    if (_blocks.length < 3) return average;
    final sorted = [..._blocks]..sort();
    final cap = sorted[sorted.length ~/ 2] * 1.5;
    return _blocks.fold<double>(0, (a, b) => a + min(b, cap)) / _blocks.length;
  }

  /// [typical] joined with what earlier videos stored ([prior]).
  double? get learned {
    final now = typical, before = prior;
    if (now == null || before == null) return now;
    return before * .4 + now * .6;
  }

  /// Mean measured part overhead, else [priorOverhead].
  double? get overhead => _overheads.isEmpty
      ? priorOverhead
      : _overheads.reduce((a, b) => a + b) / _overheads.length;

  /// One frame took [ms] from the end of the previous one. Frames that
  /// waited on a pause must not be recorded (see [VideoRenderJobs]).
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
    // An isolated scheduler/readback gap can succeed without a retry. Two
    // consecutive, similar timings can indicate a real shift in throughput.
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
    // Quick around the first window (a prior can be far off), then bounded
    // by time.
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

  /// The rate a few seconds back (5–10 s), twice.
  ((int, double)?, (int, double)?) _marks = (null, null);
  double _sinceMark = 0;
  static const _markEvery = 5000.0;

  /// Leaving for Home already slows the seconds before the app hears of it:
  /// go back to the rate before them.
  void _undo() {
    final mark = _marks.$1;
    if (mark == null) return;
    final (counted, rate) = mark;
    for (var i = _counted - counted; i > 0 && _recent.length > 1; i--) {
      _recent.removeLast();
    }
    _smoothed = rate;
    // One interruption, one step back.
    _marks = (null, null);
    _sinceMark = 0;
  }

  /// A part's fixed cost: prepare + open + finish, in ms.
  void partOverhead(double ms) {
    if (ms.isFinite && ms >= 0) _overheads.add(ms);
  }

  /// Starts counting warm-up again (after a pause or a part restart, the
  /// GPU caches may be cold).
  void rewarm({int frames = 3}) {
    _seen = min(_seen, max(0, warmup - frames));
    _previousGap = null;
  }

  /// Time left for [frames] more frames plus [parts] more part overheads
  /// (prepare/open/finish not yet done). Null while estimating.
  Duration? remaining({required int frames, int parts = 0}) {
    final r = rate;
    if (r == null) return null;
    final o = overhead ?? 1500;
    final ms = frames * r + parts * o;
    return Duration(milliseconds: max(0, ms.round()));
  }
}
