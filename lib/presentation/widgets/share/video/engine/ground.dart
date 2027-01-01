import 'dart:isolate';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'noise.dart';
import 'sketch.dart';

/// A place on some ground: how far to the side and how far away it is, its
/// height, the direction it faces, and how much of the light it gets.
typedef GroundPoint = ({
  double x,
  double z,
  double h,
  double nx,
  double ny,
  double nz,
  double lit,
});

/// Ground in perspective: its height everywhere, and the colour of a place.
class Ground {
  const Ground(this.height, this.ink);
  final double Function(double x, double z) height;
  final Rgb Function(GroundPoint at) ink;
}

/// Land that is looked at from [eye] above it, computed column by column from
/// its heights, away from the UI. The ground itself is made there too, so its
/// maker must be a static function, or one that a static function returns.
extension GroundBrush on Sketch {
  /// Dunes and hills, every point lit from [sun]; [shadow] is the depth of the
  /// shadows that crests throw on each other.
  Future<void> terrain(
    String id,
    Rect area,
    Ground Function() land, {
    required double eye,
    required double horizon,
    required double focal,
    required double near,
    required double far,
    required (double, double, double) sun,
    required double shadow,
    required int steps,
    double scale = 2,
  }) => _ground(
    id,
    area,
    _Ground(
      land: land,
      area: (area.left, area.top, area.width, area.height),
      eye: eye,
      horizon: horizon,
      focal: focal,
      near: near,
      far: far,
      steps: steps,
      scale: scale,
      sun: sun,
      shadow: shadow,
    ),
  );

  /// The same from one table of heights: quick, for soft things like clouds
  /// seen from above. Its places come unlit.
  Future<void> deck(
    String id,
    Rect area,
    Ground Function() land, {
    required double eye,
    required double horizon,
    required double focal,
    required double near,
    required double far,
    required double scale,
    int steps = 260,
  }) => _ground(
    id,
    area,
    _Ground(
      land: land,
      area: (area.left, area.top, area.width, area.height),
      eye: eye,
      horizon: horizon,
      focal: focal,
      near: near,
      far: far,
      steps: steps,
      scale: scale,
    ),
  );

  Future<void> _ground(String id, Rect area, _Ground job) async => keep(
    id,
    area,
    await imageOf(await _Ground.run(job), job.width, job.height),
  );
}

class _Ground {
  const _Ground({
    required this.land,
    required this.area,
    required this.eye,
    required this.horizon,
    required this.focal,
    required this.near,
    required this.far,
    required this.steps,
    required this.scale,
    this.sun,
    this.shadow = 0,
  });
  final Ground Function() land;
  final (double, double, double, double) area;
  final double eye, horizon, focal, near, far, scale, shadow;
  final int steps;
  final (double, double, double)? sun;

  int get width => (area.$3 * scale).round();
  int get height => (area.$4 * scale).round();

  static Future<Uint8List> run(_Ground job) => Isolate.run(job._picture);

  Uint8List _picture() {
    final out = ColumnPicture(width, height);
    sun == null ? _table(out) : _exact(out);
    return out.pixels;
  }

  /// How far to the side one unit of distance leads in a column.
  double _aside(double column) =>
      (area.$1 + (column + .5) / scale - 270) / focal;
  double _row(double z, double h) =>
      (horizon + (eye - h) / z * focal - area.$2) * scale;

  void _exact(ColumnPicture out) {
    final ground = land(), height = ground.height;
    final (sx, sy, sz) = sun!;
    final n = sqrt(sx * sx + sy * sy + sz * sz);
    final lx = sx / n, ly = sy / n, lz = sz / n;
    final ratio = pow(far / near, 1 / steps).toDouble();
    for (int i = 0; i < width; i++) {
      final aside = _aside(i.toDouble());
      double z = near;
      out.start(i);
      for (int k = 0; k < steps && !out.full; k++) {
        z *= ratio;
        final x = aside * z, h = height(x, z), y = _row(z, h);
        if (out.hidden(y)) continue;
        final q = .012 * z + .02;
        final nx = height(x - q, z) - height(x + q, z);
        final nz = height(x, z - q) - height(x, z + q);
        final ny = 2 * q, nn = sqrt(nx * nx + ny * ny + nz * nz);
        double lit = (nx * lx + ny * ly + nz * lz) / nn;
        if (lit > 0) {
          // Does another crest stand between here and the sun?
          double open = 1;
          for (double s = q * 2; s < 34; s *= 1.5) {
            final over = height(x + lx * s, z + lz * s) - (h + ly * s);
            if (over > 0) open = min(open, 1 - smooth(0, .04 * s + .05, over));
          }
          lit *= mix(1, open, shadow);
        }
        out.fill(
          y,
          ground.ink((
            x: x,
            z: z,
            h: h,
            nx: nx / nn,
            ny: ny / nn,
            nz: nz / nn,
            lit: lit,
          )),
        );
      }
    }
  }

  void _table(ColumnPicture out) {
    final ground = land(), stride = width + 2;
    final ratio = pow(far / near, 1 / steps).toDouble();
    final g = Float64List(stride * (steps + 2)), zs = Float64List(steps + 2);
    double z = near;
    for (int k = 0; k < steps + 2; k++, z *= ratio) {
      zs[k] = z;
      for (int i = 0; i < stride; i++) {
        g[k * stride + i] = ground.height(_aside(i - 1.0) * z, z);
      }
    }
    for (int i = 0; i < width; i++) {
      final aside = _aside(i.toDouble());
      out.start(i);
      for (int k = 0; k <= steps && !out.full; k++) {
        final z = zs[k], o = k * stride + i + 1, h = g[o], y = _row(z, h);
        if (out.hidden(y)) continue;
        final sx = (g[o + 1] - g[o - 1]) / (2 * z / (focal * scale));
        final sz = (g[o + stride] - h) / (zs[k + 1] - z) - sx * aside;
        final nn = sqrt(sx * sx + 1 + sz * sz);
        out.fill(
          y,
          ground.ink((
            x: aside * z,
            z: z,
            h: h,
            nx: -sx / nn,
            ny: 1 / nn,
            nz: -sz / nn,
            lit: 1,
          )),
        );
      }
    }
  }
}

/// A picture that is filled column by column from its foot up, near places
/// first, so that they hide what is behind them.
class ColumnPicture {
  ColumnPicture(this.width, this.height)
    : pixels = Uint8List(width * height * 4);
  final int width, height;

  /// Premultiplied.
  final Uint8List pixels;

  late int _i;

  /// Everything under this row is filled.
  late double _low;

  /// The place before, when it touches the next one.
  Rgb? _last;
  late double _lastY;

  /// Begins column [i].
  void start(int i) {
    _i = i;
    _low = _lastY = height.toDouble();
    _last = null;
  }

  bool get full => _low <= 0;

  /// Whether a place at row [y] is behind a nearer one.
  bool hidden(double y) {
    if (y < _low) return false;
    _last = null;
    _lastY = _low;
    return true;
  }

  /// Fills from the last place up to row [y], from its colour into [ink].
  void fill(double y, Rgb ink) {
    final from = max(0, y.floor()), to = min(height - 1, _low.ceil() - 1);
    final below = _last ?? ink, span = max(1e-3, _lastY - y);
    for (int j = from; j <= to; j++) {
      final at = (j * width + _i) * 4;
      if (pixels[at + 3] == 255) continue;
      final k = ink.mix(below, clamp((j + .5 - y) / span));
      final cover = j == from ? clamp(1 - (y - y.floor())) : 1.0;
      final a = max(pixels[at + 3] / 255, cover) * 255;
      pixels[at] = (clamp(k.r) * a).round();
      pixels[at + 1] = (clamp(k.g) * a).round();
      pixels[at + 2] = (clamp(k.b) * a).round();
      pixels[at + 3] = a.round();
    }
    _low = _lastY = y;
    _last = ink;
  }
}
