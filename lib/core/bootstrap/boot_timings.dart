class BootTimings {
  BootTimings({Duration Function()? elapsed}) {
    final clock = Stopwatch()..start();
    _now = elapsed ?? () => clock.elapsed;
  }

  static final BootTimings critical = BootTimings();

  late final Duration Function() _now;
  final _steps = <String, ({Duration start, Duration? end, bool failed})>{};

  Future<T> time<T>(String name, Future<T> Function() step) async {
    final start = _now();
    void set({bool ended = false, bool failed = false}) => _steps[name] = (
      start: start,
      end: ended ? _now() : null,
      failed: failed,
    );
    set();
    try {
      final value = await step();
      set(ended: true);
      return value;
    } catch (_) {
      set(ended: true, failed: true);
      rethrow;
    }
  }

  String get summary => [
    for (final MapEntry(key: name, value: step) in _steps.entries)
      '$name ${((step.end ?? _now()) - step.start).inMilliseconds}ms'
          '${step.end == null
              ? ' running'
              : step.failed
              ? ' failed'
              : ''}',
  ].join(', ');
}
