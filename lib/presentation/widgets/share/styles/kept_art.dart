import 'dart:async';
import 'dart:ui';

import 'package:flutter/rendering.dart' show CustomPainter;

import '../../design/huda_beat.dart' show letFramesPass, pieceOfWork;

abstract class KeptPainter extends CustomPainter {
  const KeptPainter();

  Object key(Size size);

  Iterable<void> draw(Canvas canvas, Size size);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPicture(KeptArt._of(this, size));
}

abstract final class KeptArt {
  static const _most = 6;
  static final _kept = <Object, Picture>{};
  static final _coming = <Object, Future<void>>{};

  static Picture _of(KeptPainter art, Size size) {
    final key = art.key(size);
    return _keep(key, _kept.remove(key) ?? _drawn(art, size));
  }

  static Picture _drawn(KeptPainter art, Size size) {
    final recorder = PictureRecorder();
    for (final _ in art.draw(Canvas(recorder), size)) {}
    return recorder.endRecording();
  }

  static Picture _keep(Object key, Picture picture) {
    _kept[key] = picture;
    if (_kept.length > _most) _kept.remove(_kept.keys.first)!.dispose();
    return picture;
  }

  static bool has(KeptPainter art, Size size) => _kept.containsKey(art.key(size));

  static Future<void> prepare(KeptPainter art, Size size) {
    final key = art.key(size);
    if (_kept.containsKey(key)) return Future.value();
    return _coming[key] ??= _prepare(key, art, size).whenComplete(() {
      _coming.remove(key);
    });
  }

  static Future<void> _prepare(Object key, KeptPainter art, Size size) async {
    final recorder = PictureRecorder(), watch = Stopwatch()..start();
    for (final _ in art.draw(Canvas(recorder), size)) {
      if (watch.elapsed < pieceOfWork) continue;
      await letFramesPass();
      watch.reset();
    }
    final picture = recorder.endRecording();
    _kept.containsKey(key) ? picture.dispose() : _keep(key, picture);
  }

  static void forget() {
    for (final picture in _kept.values) {
      picture.dispose();
    }
    _kept.clear();
  }
}
