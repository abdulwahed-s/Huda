import 'dart:async';
import 'dart:isolate';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Rect;

import 'sketch.dart';

/// Seeded value noise, the same on every device: the grain of water, haze
/// and other things that are computed point by point instead of drawn.
class Noise {
  Noise(int seed) {
    final r = Random(seed);
    for (int i = 0; i < _v.length; i++) {
      _v[i] = r.nextDouble();
    }
  }
  final _v = Float64List(65536);

  /// 0..1 at a point; repeats every 256 units.
  double at(double x, double y) {
    final ix = x.floor(), iy = y.floor();
    double fx = x - ix, fy = y - iy;
    fx = fx * fx * fx * (fx * (fx * 6 - 15) + 10);
    fy = fy * fy * fy * (fy * (fy * 6 - 15) + 10);
    final a = (iy & 255) << 8, b = ((iy + 1) & 255) << 8;
    final l = ix & 255, r = (ix + 1) & 255;
    final p = _v[a | l] + (_v[a | r] - _v[a | l]) * fx;
    final q = _v[b | l] + (_v[b | r] - _v[b | l]) * fx;
    return p + (q - p) * fy;
  }

  /// The value at a point and how it rises along x and y.
  (double, double, double) slope(double x, double y) {
    final ix = x.floor(), iy = y.floor();
    final fx = x - ix, fy = y - iy;
    final ux = fx * fx * fx * (fx * (fx * 6 - 15) + 10);
    final uy = fy * fy * fy * (fy * (fy * 6 - 15) + 10);
    final dx = 30 * fx * fx * (fx * (fx - 2) + 1);
    final dy = 30 * fy * fy * (fy * (fy - 2) + 1);
    final a = (iy & 255) << 8, b = ((iy + 1) & 255) << 8;
    final l = ix & 255, r = (ix + 1) & 255;
    final p = _v[a | l], q = _v[a | r], s = _v[b | l], t = _v[b | r];
    final k = p - q - s + t;
    return (
      p + (q - p) * ux + (s - p) * uy + k * ux * uy,
      dx * (q - p + k * uy),
      dy * (s - p + k * ux),
    );
  }

  /// Several sizes of noise on top of each other, 0..1 around .5.
  double fbm(double x, double y, [int octaves = 5, double gain = .5]) {
    double v = 0, a = 1, n = 0;
    for (int i = 0; i < octaves; i++) {
      v += at(x + i * 17.3, y + i * 9.1) * a;
      n += a;
      a *= gain;
      x *= 2.03;
      y *= 2.03;
    }
    return v / n;
  }

  /// Like [fbm], but it repeats every [wrap] units, for a picture that is laid
  /// side by side.
  double tile(double x, double y, int wrap, [int octaves = 4]) {
    double v = 0, a = 1, n = 0;
    for (int i = 0; i < octaves; i++) {
      v += _wrapped(x + i * 3, y + i * 5, wrap) * a;
      n += a;
      a *= .5;
      x *= 2;
      y *= 2;
      wrap *= 2;
    }
    return v / n;
  }

  double _wrapped(double x, double y, int wrap) {
    final ix = x.floor(), iy = y.floor();
    double fx = x - ix, fy = y - iy;
    fx = fx * fx * fx * (fx * (fx * 6 - 15) + 10);
    fy = fy * fy * fy * (fy * (fy * 6 - 15) + 10);
    final a = (iy % wrap) << 8, b = ((iy + 1) % wrap) << 8;
    final l = ix % wrap, r = (ix + 1) % wrap;
    final p = _v[a | l] + (_v[a | r] - _v[a | l]) * fx;
    final q = _v[b | l] + (_v[b | r] - _v[b | l]) * fx;
    return p + (q - p) * fy;
  }

  /// How far the nearest and the second nearest of many scattered points are;
  /// there is about one in every unit square. Repeats every [wrap] units.
  (double, double) cells(double x, double y, [int wrap = 256]) {
    final ix = x.floor(), iy = y.floor();
    double a = 9, b = 9;
    for (int j = -1; j <= 1; j++) {
      for (int i = -1; i <= 1; i++) {
        final k = ((iy + j) % wrap) << 8 | ((ix + i) % wrap);
        final dx = ix + i + .12 + .76 * _v[k] - x;
        final dy = iy + j + .12 + .76 * _v[(k * 7 + 131) & 65535] - y;
        final d = dx * dx + dy * dy;
        if (d < a) {
          b = a;
          a = d;
        } else if (d < b) {
          b = d;
        }
      }
    }
    return (sqrt(a), sqrt(b));
  }

  double nearest(double x, double y) => cells(x, y).$1;
}

/// 0 below [a], 1 above [b], easing in between.
double smooth(double a, double b, double x) => s(clamp((x - a) / (b - a)));

/// A colour as red, green and blue in 0..1.
class Rgb {
  const Rgb(this.r, this.g, this.b);
  Rgb.hex(int k)
    : r = (k >> 16 & 255) / 255,
      g = (k >> 8 & 255) / 255,
      b = (k & 255) / 255;
  final double r, g, b;

  Rgb mix(Rgb o, double f) =>
      Rgb(r + (o.r - r) * f, g + (o.g - g) * f, b + (o.b - b) * f);
  Rgb operator *(double f) => Rgb(r * f, g * f, b * f);

  /// [o] laid over it as light, [a] strong.
  Rgb screen(Rgb o, double a) => Rgb(
    1 - (1 - r) * (1 - o.r * a),
    1 - (1 - g) * (1 - o.g * a),
    1 - (1 - b) * (1 - o.b * a),
  );

  /// As a colour with the opacity [a].
  int argb([double a = 1]) =>
      (clamp(a) * 255).round() << 24 |
      (clamp(r) * 255).round() << 16 |
      (clamp(g) * 255).round() << 8 |
      (clamp(b) * 255).round();
}

/// A ramp through colours at given places, read in between.
class Ramp {
  Ramp(List<(double, int)> stops)
    : _at = [for (final v in stops) v.$1],
      _inks = [for (final v in stops) Rgb.hex(v.$2)];
  final List<double> _at;
  final List<Rgb> _inks;

  Rgb read(double x) {
    if (x <= _at.first) return _inks.first;
    for (int i = 1; i < _at.length; i++) {
      if (x >= _at[i]) continue;
      final f = (x - _at[i - 1]) / (_at[i] - _at[i - 1]);
      return _inks[i - 1].mix(_inks[i], (s(f) + f) / 2);
    }
    return _inks.last;
  }
}

/// The colour and opacity (straight) of one point, in leaf units. It runs on
/// another isolate, so it may hold plain data only: use a static function, or
/// one that a top-level function returns.
typedef PixelField = (Rgb, double) Function(Noise n, double x, double y);

/// A picture to compute: [area] of the leaf at [scale] pixels per unit.
class _PixelJob {
  const _PixelJob(this.area, this.scale, this.seed, this.field);
  final (double, double, double, double) area;
  final double scale;
  final int seed;
  final PixelField field;

  int get width => (area.$3 * scale).round();
  int get height => (area.$4 * scale).round();

  Uint8List compute() {
    final n = Noise(seed), out = Uint8List(width * height * 4);
    for (int y = 0, i = 0; y < height; y++) {
      for (int x = 0; x < width; x++, i += 4) {
        final (c, a) = field(
          n,
          area.$1 + (x + .5) / scale,
          area.$2 + (y + .5) / scale,
        );
        // Premultiplied, as decodeImageFromPixels expects.
        final q = clamp(a) * 255;
        out[i] = (clamp(c.r) * q).round();
        out[i + 1] = (clamp(c.g) * q).round();
        out[i + 2] = (clamp(c.b) * q).round();
        out[i + 3] = q.round();
      }
    }
    return out;
  }

  static Future<Uint8List> run(_PixelJob job) => Isolate.run(job.compute);
}

/// Computes layer [id] of [k] with [field], away from the UI.
Future<void> bakePixels(
  Sketch k,
  String id,
  Rect area,
  double scale,
  int seed,
  PixelField field,
) async {
  final job = _PixelJob(
    (area.left, area.top, area.width, area.height),
    scale,
    seed,
    field,
  );
  k.keep(
    id,
    area,
    await imageOf(await _PixelJob.run(job), job.width, job.height),
  );
}

/// The same for several layers at once, so that what they share is worked out
/// only once: [put] says what a point is in one of them.
typedef PixelLayers =
    void Function(
      Noise n,
      double x,
      double y,
      void Function(int layer, Rgb ink, double a) put,
    );

class _LayersJob {
  const _LayersJob(this.area, this.scale, this.seed, this.count, this.field);
  final (double, double, double, double) area;
  final double scale;
  final int seed, count;
  final PixelLayers field;

  int get width => (area.$3 * scale).round();
  int get height => (area.$4 * scale).round();

  List<Uint8List> compute() {
    final n = Noise(seed);
    final out = List.generate(count, (_) => Uint8List(width * height * 4));
    int i = 0;
    void put(int layer, Rgb c, double a) {
      final to = out[layer], q = clamp(a) * 255;
      to[i] = (clamp(c.r) * q).round();
      to[i + 1] = (clamp(c.g) * q).round();
      to[i + 2] = (clamp(c.b) * q).round();
      to[i + 3] = q.round();
    }

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++, i += 4) {
        field(n, area.$1 + (x + .5) / scale, area.$2 + (y + .5) / scale, put);
      }
    }
    return out;
  }

  static Future<List<Uint8List>> run(_LayersJob job) =>
      Isolate.run(job.compute);
}

/// Computes the layers `[id]0`, `[id]1`… of [k], [count] of them.
Future<void> bakeLayers(
  Sketch k,
  String id,
  int count,
  Rect area,
  double scale,
  int seed,
  PixelLayers field,
) async {
  final job = _LayersJob(
    (area.left, area.top, area.width, area.height),
    scale,
    seed,
    count,
    field,
  );
  for (final (i, bytes) in (await _LayersJob.run(job)).indexed) {
    k.keep('$id$i', area, await imageOf(bytes, job.width, job.height));
  }
}

/// Premultiplied RGBA bytes as a picture.
Future<ui.Image> imageOf(Uint8List bytes, int width, int height) {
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
