import 'dart:async';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:huda/core/utils/in_background.dart';

import 'sketch.dart';

class Noise {
  Noise(int seed) : _v = _kept.remove(seed) ?? _table(seed) {
    _kept[seed] = _v;
    if (_kept.length > 4) _kept.remove(_kept.keys.first);
  }

  final Float64List _v;

  static final _kept = <int, Float64List>{};

  static Float64List _table(int seed) {
    final r = Random(seed), v = Float64List(65536);
    if (_likeRandom(seed, v)) return v;
    for (int i = 0; i < v.length; i++) {
      v[i] = r.nextDouble();
    }
    return v;
  }

  static bool _likeRandom(int seed, Float64List v) {
    const low = 0xffffffff, by = 0xffffda61;
    int n = ~seed + (seed << 21);
    n ^= n >>> 24;
    n *= 265;
    n ^= n >>> 14;
    n *= 21;
    n ^= n >>> 28;
    n += n << 31;
    if (n == 0) n = 0x5a17;
    for (int i = 0; i < 4; i++) {
      n = by * (n & low) + (n >>> 32);
    }
    for (int i = 0; i < v.length; i++) {
      n = by * (n & low) + (n >>> 32);
      final high = n & 0x3ffffff;
      n = by * (n & low) + (n >>> 32);
      v[i] = (high * 0x8000000 + (n & 0x7ffffff)) / 0x20000000000000;
    }
    final r = Random(seed);
    for (int i = 0; i < 8; i++) {
      if (v[i] != r.nextDouble()) return false;
    }
    return true;
  }

  @visibleForTesting
  static bool likeRandom(int seed, Float64List v) => _likeRandom(seed, v);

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

double smooth(double a, double b, double x) => s(clamp((x - a) / (b - a)));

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

  Rgb screen(Rgb o, double a) => Rgb(
    1 - (1 - r) * (1 - o.r * a),
    1 - (1 - g) * (1 - o.g * a),
    1 - (1 - b) * (1 - o.b * a),
  );

  int argb([double a = 1]) =>
      (clamp(a) * 255).round() << 24 |
      (clamp(r) * 255).round() << 16 |
      (clamp(g) * 255).round() << 8 |
      (clamp(b) * 255).round();
}

class Paintbrush {
  double r = 0, g = 0, b = 0;

  void dip(Rgb o) {
    r = o.r;
    g = o.g;
    b = o.b;
  }

  void mix(Rgb o, double f) {
    r += (o.r - r) * f;
    g += (o.g - g) * f;
    b += (o.b - b) * f;
  }

  void screen(Rgb o, double a) {
    r = 1 - (1 - r) * (1 - o.r * a);
    g = 1 - (1 - g) * (1 - o.g * a);
    b = 1 - (1 - b) * (1 - o.b * a);
  }

  void times(double f) {
    r *= f;
    g *= f;
    b *= f;
  }

  int argb(double a) =>
      (clamp(a) * 255).round() << 24 |
      (clamp(r) * 255).round() << 16 |
      (clamp(g) * 255).round() << 8 |
      (clamp(b) * 255).round();
}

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

typedef PixelField = (Rgb, double) Function(Noise n, double x, double y);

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
        final q = clamp(a) * 255;
        out[i] = (clamp(c.r) * q).round();
        out[i + 1] = (clamp(c.g) * q).round();
        out[i + 2] = (clamp(c.b) * q).round();
        out[i + 3] = q.round();
      }
    }
    return out;
  }

  static Future<Uint8List> run(_PixelJob job) => inBackground(job.compute);
}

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
      inBackground(job.compute);
}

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
