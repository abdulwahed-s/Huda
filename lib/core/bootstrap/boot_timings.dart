/// How long each step of the critical startup took, and which one still runs.
/// It only measures: a start that times out can then name the slow step in
/// its log and crash report.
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

  /// `cache 84ms, prayer_location 7913ms running`, in the order they began.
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
