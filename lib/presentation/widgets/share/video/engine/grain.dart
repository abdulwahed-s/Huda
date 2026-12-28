import 'dart:async';
import 'dart:isolate';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'sketch.dart';

/// The seeded paper grain laid over every frame in soft light. Seven octaves
/// of value noise at 1080 × 1920, identical in every film.
class FilmGrain {
  FilmGrain._();

  static Future<ui.Image>? _texture;

  /// Process-wide; the pixels are computed off the UI isolate once.
  static Future<ui.Image> texture() => _texture ??= _make();

  /// Frees the texture (about 8 MB) when no film is being made.
  static Future<void> release() async {
    final pending = _texture;
    _texture = null;
    (await pending)?.dispose();
  }

  static const width = 1080, height = 1920;

  static Future<ui.Image> _make() async {
    final bytes = await Isolate.run(pixels);
    final ready = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      bytes,
      width,
      height,
      ui.PixelFormat.rgba8888,
      ready.complete,
    );
    return ready.future;
  }

  static Uint8List pixels() {
    final rnd = Random(987);
    const w = width, h = height;
    var bytes = Uint8List(w * h * 4);
    final noise = List.generate(
      7,
      (i) => Float64List.fromList(
        List<double>.generate(
          ((w >> i) + 2) * ((h >> i) + 2),
          (j) => rnd.nextDouble() - .5,
        ),
      ),
    );
    const weight = [59, 39, 22, 16, 12, 12, 11];
    for (int y = 0, j = 0; y < h; y++) {
      for (int x = 0; x < w; x++, j += 4) {
        double v = 128;
        for (int i = 0; i < 7; i++) {
          int ix = x >> i,
              iy = y >> i,
              pitch = (w >> i) + 2,
              idx = iy * pitch + ix;
          double dx = (x / (1 << i)) - ix, dy = (y / (1 << i)) - iy;
          var f = noise[i];
          v +=
              mix(
                mix(f[idx], f[idx + 1], dx),
                mix(f[idx + pitch], f[idx + pitch + 1], dx),
                dy,
              ) *
              weight[i];
        }
        bytes[j] = bytes[j + 1] = bytes[j + 2] = v.round().clamp(0, 255);
        bytes[j + 3] = 255;
      }
    }
    return bytes;
  }
}
