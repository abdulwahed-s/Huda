import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'grain.dart';

class Nv12Packer {
  Nv12Packer._(this._shader, this.grains);

  final ui.FragmentShader _shader;

  final bool grains;

  static Future<(double, bool)?>? _way;

  static bool fits(int width, int height) => width % 4 == 0 && height.isEven;

  static Future<Nv12Packer?> open() async {
    try {
      final program = await ui.FragmentProgram.fromAsset('shaders/nv12.frag');
      final way = await (_way ??= _check(program));
      if (way == null) return null;
      return Nv12Packer._(program.fragmentShader()..setFloat(2, way.$1), way.$2);
    } on Object catch (e) {
      _way = null;
      debugPrint('Video frames stay RGBA: $e');
      return null;
    }
  }

  Future<ui.Image> pack(
    ui.Image frame, {
    GrainLayer? grain,
    int top = 0,
    int? of,
  }) => _pack(_shader, frame, grain: grain, top: top, of: of);

  Future<Uint8List> read(ui.Image packed) async =>
      bytesOf((await packed.toByteData())!);

  void dispose() => _shader.dispose();

  static Future<ui.Image> _pack(
    ui.FragmentShader shader,
    ui.Image frame, {
    GrainLayer? grain,
    int top = 0,
    int? of,
  }) async {
    final width = frame.width ~/ 4, height = frame.height * 3 ~/ 2;
    shader
      ..setFloat(0, frame.width.toDouble())
      ..setFloat(1, frame.height.toDouble())
      ..setFloat(3, grain?.strength ?? 0)
      ..setFloat(4, top.toDouble())
      ..setFloat(5, (of ?? frame.height).toDouble())
      ..setImageSampler(0, frame)
      ..setImageSampler(
        1,
        grain?.texture ?? frame,
        filterQuality: ui.FilterQuality.low,
      );
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()
        ..shader = shader
        ..isAntiAlias = false
        ..blendMode = ui.BlendMode.src,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }

  static Uint8List bytesOf(ByteData data) =>
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

  static Future<(double, bool)?> _check(ui.FragmentProgram program) async {
    final (frame, texture) = await GrainLight.sample();
    final width = frame.width, height = frame.height;
    final grain = (texture: texture, strength: .42);
    final shader = program.fragmentShader();
    Future<Uint8List> packed(GrainLayer? grain) async {
      final packed = await _pack(shader, frame, grain: grain);
      try {
        return bytesOf((await packed.toByteData())!);
      } finally {
        packed.dispose();
      }
    }

    int off(Uint8List want, Uint8List got) {
      var most = 0;
      for (var i = 0; i < want.length; i++) {
        most = math.max(most, (want[i] - got[i]).abs());
      }
      return most;
    }

    try {
      final plain = reference(bytesOf((await frame.toByteData())!), width, height);
      for (final flip in [0.0, 1.0]) {
        shader.setFloat(2, flip);
        if (off(plain, await packed(null)) > 1) continue;
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder)
          ..drawImage(frame, ui.Offset.zero, ui.Paint());
        GrainLight.paintOn(
          canvas,
          ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          grain,
        );
        final picture = recorder.endRecording();
        final grained = await picture.toImage(width, height);
        picture.dispose();
        final want = reference(
          bytesOf((await grained.toByteData())!),
          width,
          height,
        );
        grained.dispose();
        return (flip, off(want, await packed(grain)) <= 2);
      }
      debugPrint('Video frames stay RGBA: other colours on this GPU');
      return null;
    } finally {
      shader.dispose();
      frame.dispose();
      texture.dispose();
    }
  }

  @visibleForTesting
  static Uint8List reference(Uint8List rgba, int width, int height) {
    final out = Uint8List(width * height * 3 ~/ 2);
    int c(int x, int y, int i) => rgba[(y * width + x) * 4 + i];
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        out[y * width + x] =
            ((11966 * c(x, y, 0) +
                    40254 * c(x, y, 1) +
                    4064 * c(x, y, 2) +
                    32768) >>
                16) +
            16;
      }
    }
    for (var y = 0; y < height; y += 2) {
      for (var x = 0; x < width; x += 2) {
        int sum(int i) =>
            c(x, y, i) + c(x + 1, y, i) + c(x, y + 1, i) + c(x + 1, y + 1, i);
        final r = sum(0), g = sum(1), b = sum(2);
        final at = (height + y ~/ 2) * width + x;
        out[at] =
            (((-6596 * r - 22189 * g + 28785 * b + (1 << 17)) >> 18) + 128)
                .clamp(16, 240);
        out[at +
            1] = (((28785 * r - 26145 * g - 2640 * b + (1 << 17)) >> 18) + 128)
            .clamp(16, 240);
      }
    }
    return out;
  }
}
