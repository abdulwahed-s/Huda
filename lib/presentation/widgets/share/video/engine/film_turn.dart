import 'dart:async';

abstract final class FilmTurn {
  static int _making = 0;
  static final _wanted = <Completer<void>>[];
  static Completer<void>? _pause;

  static void begin() => _making++;
  static void end() {
    _making--;
    _open();
  }

  static void _open() {
    _pause?.complete();
    _pause = null;
  }

  static Future<T> take<T>(Future<T> Function() work) async {
    final done = Completer<void>();
    _wanted.add(done);
    try {
      if (_making > 0) {
        await (_pause ??= Completer<void>()).future.timeout(
          const Duration(milliseconds: 600),
          onTimeout: () {},
        );
      }
      return await work();
    } finally {
      _wanted.remove(done);
      done.complete();
    }
  }

  static Future<void> give([Duration most = const Duration(seconds: 2)]) async {
    if (_wanted.isEmpty) return;
    final until = Stopwatch()..start();
    while (_wanted.isNotEmpty && until.elapsed < most) {
      _open();
      await _wanted.first.future.timeout(
        most - until.elapsed,
        onTimeout: () {},
      );
    }
  }
}
