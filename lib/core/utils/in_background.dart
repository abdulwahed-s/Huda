import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

Future<T> inBackground<T>(FutureOr<T> Function() work) => Isolate.run(() async {
  final own = _Priority.lower();
  try {
    return await work();
  } finally {
    _Priority.restore(own);
  }
});

abstract final class _Priority {
  static const _background = 10, _default = 0;

  static final _get = DynamicLibrary.process()
      .lookupFunction<
        Int Function(Int, UnsignedInt),
        int Function(int, int)
      >('getpriority');
  static final _set = DynamicLibrary.process()
      .lookupFunction<
        Int Function(Int, UnsignedInt, Int),
        int Function(int, int, int)
      >('setpriority');

  static int? lower() {
    if (!Platform.isAndroid) return null;
    try {
      _others();
      final own = _get(0, 0);
      return own < _background && _set(0, 0, _background) == 0 ? own : null;
    } on Object {
      return null;
    }
  }

  static void _others() {
    for (final thread in Directory('/proc/self/task').listSync()) {
      try {
        final name = File('${thread.path}/comm').readAsStringSync().trim();
        final id = int.parse(thread.path.split('/').last);
        if (name == 'DartWorker' && _get(0, id) < _default) {
          _set(0, id, _default);
        }
      } on FileSystemException {
      }
    }
  }

  static void restore(int? own) {
    if (own != null) _set(0, 0, own < _default ? _default : own);
  }
}
