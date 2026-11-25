import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

final class ConsentLock implements Finalizable {
  ConsentLock(String path) {
    final bytes = utf8.encode(path);
    final buffer = _malloc(bytes.length + 3);
    if (buffer == nullptr) throw StateError('Cannot allocate lock path');
    try {
      buffer.asTypedList(bytes.length + 3)
        ..setAll(0, bytes)
        ..setAll(bytes.length, const [0, 114, 0]); // NUL and fopen mode "r".
      _file = _fopen(buffer, buffer + bytes.length + 1);
    } finally {
      _free(buffer);
    }
    if (_file == nullptr) throw FileSystemException('Cannot open lock', path);
    // Closing the stream releases flock on engine teardown and process exit.
    _closeOnExit.attach(this, _file, detach: this);
  }

  late final Pointer<Void> _file;

  static final _libc = DynamicLibrary.process();
  static final _malloc = _libc
      .lookupFunction<
        Pointer<Uint8> Function(IntPtr),
        Pointer<Uint8> Function(int)
      >('malloc');
  static final _free = _libc
      .lookupFunction<
        Void Function(Pointer<Uint8>),
        void Function(Pointer<Uint8>)
      >('free');
  static final _fopen = _libc
      .lookupFunction<
        Pointer<Void> Function(Pointer<Uint8>, Pointer<Uint8>),
        Pointer<Void> Function(Pointer<Uint8>, Pointer<Uint8>)
      >('fopen');
  static final _fileno = _libc
      .lookupFunction<Int Function(Pointer<Void>), int Function(Pointer<Void>)>(
        'fileno',
      );
  static final _flock = _libc
      .lookupFunction<Int Function(Int, Int), int Function(int, int)>('flock');
  static final _close = _libc
      .lookupFunction<Int Function(Pointer<Void>), int Function(Pointer<Void>)>(
        'fclose',
      );
  // fclose has the required pointer argument. Its C int return is ignored.
  static final _closeOnExit = NativeFinalizer(
    _libc.lookup<NativeFunction<Void Function(Pointer<Void>)>>('fclose'),
  );

  bool tryAcquire() => _flock(_fileno(_file), 2 | 4) == 0; // LOCK_EX | LOCK_NB

  void close() {
    _closeOnExit.detach(this);
    _close(_file);
  }
}
