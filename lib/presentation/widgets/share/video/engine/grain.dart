import 'dart:async';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:huda/core/utils/in_background.dart';

import 'sketch.dart';

typedef GrainLayer = ({ui.Image texture, double strength});

class FilmGrain {
  FilmGrain._();

  static Future<ui.Image>? _texture;

  static Future<ui.Image> texture() => _texture ??= _make();

  static Future<void> release() async {
    final pending = _texture;
    _texture = null;
    (await pending)?.dispose();
  }

  static const width = 1080, height = 1920;

  static Future<ui.Image> _make() async {
    final bytes = await inBackground(pixels);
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
    final noise = List.generate(7, (i) {
      final layer = Float64List(((w >> i) + 2) * ((h >> i) + 2));
      for (var j = 0; j < layer.length; j++) {
        layer[j] = rnd.nextDouble() - .5;
      }
      return layer;
    });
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

class GrainLight {
  GrainLight._(this._shader);
  final ui.FragmentShader _shader;

  ui.Image? _fitted;
  (ui.Image, int, int, ui.Rect)? _fits;

  static Future<GrainLight?>? _opened;

  static Future<GrainLight?> open() => _opened ??= kIsWeb ? Future.value() : _open();

  static Future<GrainLight?> _open() async {
    try {
      final program = await ui.FragmentProgram.fromAsset('shaders/grain.frag');
      final light = GrainLight._(program.fragmentShader());
      final flip = await _check(light);
      if (flip == null) return null;
      return light.._shader.setFloat(2, flip);
    } on Object catch (e) {
      debugPrint('Films paint their grain themselves: $e');
      return null;
    }
  }

  void draw(
    ui.Canvas canvas,
    ui.Image picture,
    ui.Rect film,
    GrainLayer grain,
  ) {
    final width = picture.width.toDouble(), height = picture.height.toDouble();
    final fits = (grain.texture, picture.width, picture.height, film);
    if (fits != _fits) {
      forget();
      _fitted = _fit(fits);
      _fits = fits;
    }
    _shader
      ..setFloat(0, width)
      ..setFloat(1, height)
      ..setFloat(3, grain.strength)
      ..setImageSampler(0, picture)
      ..setImageSampler(1, _fitted!);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, width, height),
      ui.Paint()
        ..shader = _shader
        ..isAntiAlias = false,
    );
  }

  void forget() {
    _fitted?.dispose();
    _fitted = _fits = null;
  }

  static ui.Image _fit((ui.Image, int, int, ui.Rect) fits) {
    final (texture, width, height, film) = fits;
    final x = film.width / texture.width, y = film.height / texture.height;
    final recorder = ui.PictureRecorder();
    final shader = ui.ImageShader(
      texture,
      ui.TileMode.clamp,
      ui.TileMode.clamp,
      Float64List.fromList([
        ...[x, 0, 0, 0],
        ...[0, y, 0, 0],
        ...[0, 0, 1, 0],
        ...[film.left, film.top, 0, 1],
      ]),
      filterQuality: ui.FilterQuality.low,
    );
    ui.Canvas(recorder).drawPaint(ui.Paint()..shader = shader);
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(width, height);
    } finally {
      picture.dispose();
      shader.dispose();
    }
  }

  static Future<double?> _check(GrainLight light) async {
    final (picture, grain) = await sample();
    const all = ui.Rect.fromLTWH(0, 0, 64, 48);
    try {
      final want = await _pixels((c) {
        c.drawImage(picture, ui.Offset.zero, ui.Paint());
        paintOn(c, all, (texture: grain, strength: .42));
      });
      for (final flip in [0.0, 1.0]) {
        light._shader.setFloat(2, flip);
        final got = await _pixels(
          (c) => light.draw(c, picture, all, (texture: grain, strength: .42)),
        );
        var off = 0;
        for (var i = 0; i < want.length; i++) {
          off = max(off, (want[i] - got[i]).abs());
        }
        if (off <= 2) return flip;
      }
      debugPrint('Films paint their grain themselves: other colours on this GPU');
      return null;
    } finally {
      light.forget();
      picture.dispose();
      grain.dispose();
    }
  }

  static void paintOn(ui.Canvas canvas, ui.Rect film, GrainLayer grain) =>
      canvas.drawImageRect(
        grain.texture,
        ui.Rect.fromLTWH(
          0,
          0,
          grain.texture.width.toDouble(),
          grain.texture.height.toDouble(),
        ),
        film,
        ui.Paint()
          ..color = color(0xffffff, grain.strength)
          ..filterQuality = ui.FilterQuality.low
          ..blendMode = ui.BlendMode.softLight,
      );

  static Future<Uint8List> _pixels(void Function(ui.Canvas c) paint) async {
    final recorder = ui.PictureRecorder();
    paint(ui.Canvas(recorder));
    final picture = recorder.endRecording();
    final image = await picture.toImage(64, 48);
    picture.dispose();
    try {
      return (await image.toByteData())!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static Future<(ui.Image, ui.Image)> sample() async {
    final random = Random(7), recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (var y = 0; y < 48; y++) {
      for (var x = 0; x < 64; x++) {
        canvas.drawRect(
          ui.Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1),
          ui.Paint()
            ..isAntiAlias = false
            ..color = ui.Color(0xff000000 | random.nextInt(0x1000000)),
        );
      }
    }
    final drawn = recorder.endRecording();
    final picture = await drawn.toImage(64, 48);
    drawn.dispose();
    final bytes = Uint8List(64 * 48 * 4)..fillRange(0, 64 * 48 * 4, 255);
    for (var i = 0; i < bytes.length; i += 4) {
      bytes[i] = bytes[i + 1] = bytes[i + 2] = random.nextInt(256);
    }
    final ready = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      bytes,
      64,
      48,
      ui.PixelFormat.rgba8888,
      ready.complete,
    );
    return (picture, await ready.future);
  }
}
