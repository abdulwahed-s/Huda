import 'dart:math' hide e;
import 'dart:typed_data';

import 'noise.dart';
import 'sketch.dart';

/// Things with a shape in space: petals and leaves as curved surfaces, lit
/// from one side, with their shadows on each other. Everything here is plain
/// numbers, so that it can be worked out on another isolate.

/// A point or a direction in space.
class V3 {
  const V3(this.x, this.y, this.z);
  final double x, y, z;

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double f) => V3(x * f, y * f, z * f);
  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => sqrt(x * x + y * y + z * z);
  V3 get unit {
    final l = length;
    return l < 1e-9 ? const V3(0, 1, 0) : this * (1 / l);
  }
}

/// Where we look from: above by [tilt] radians, turned by [lean].
class Eye {
  Eye(double tilt, double lean)
    : up = V3(sin(lean) * cos(tilt), cos(lean) * cos(tilt), -sin(tilt)),
      to = V3(sin(lean) * sin(tilt), cos(lean) * sin(tilt), cos(tilt)) {
    right = up.cross(to);
  }
  final V3 up, to;
  late final V3 right;

  /// Where [v] is seen, in leaf units round the middle, and how near it is.
  (double, double, double) project(V3 v, double scale) {
    final near = v.dot(to), z = scale * (1 + near * .05);
    return (v.dot(right) * z, -v.dot(up) * z, near);
  }
}

/// A piece of surface, [nu] by [nv] points, with the colour of each.
class Patch {
  Patch(this.nu, this.nv)
    : pos = Float64List(nu * nv * 3),
      nor = Float64List(nu * nv * 3),
      rgb = Float64List(nu * nv * 3);
  final int nu, nv;
  final Float64List pos, nor, rgb;

  /// Puts the whole patch in front of others, however near they are.
  double lift = 0;

  V3 at(int i, int j) {
    final k = (j * nu + i) * 3;
    return V3(pos[k], pos[k + 1], pos[k + 2]);
  }

  V3 normal(int i, int j) {
    final k = (j * nu + i) * 3;
    return V3(nor[k], nor[k + 1], nor[k + 2]);
  }

  void put(int i, int j, V3 v) {
    final k = (j * nu + i) * 3;
    pos[k] = v.x;
    pos[k + 1] = v.y;
    pos[k + 2] = v.z;
  }

  void ink(int i, int j, Rgb o) {
    final k = (j * nu + i) * 3;
    rgb[k] = o.r;
    rgb[k + 1] = o.g;
    rgb[k + 2] = o.b;
  }

  void normals() {
    for (int j = 0; j < nv; j++) {
      for (int i = 0; i < nu; i++) {
        final a = at(max(0, i - 1), j), b = at(min(nu - 1, i + 1), j);
        final c = at(i, max(0, j - 1)), d = at(i, min(nv - 1, j + 1));
        final n = (b - a).cross(d - c).unit, k = (j * nu + i) * 3;
        nor[k] = n.x;
        nor[k + 1] = n.y;
        nor[k + 2] = n.z;
      }
    }
  }
}

/// What the light sees, for the soft shadows of patches on each other.
class LightMap {
  LightMap(this.sun, this.reach) {
    _a = sun.cross(const V3(0, 1, .13)).unit;
    _b = _a.cross(sun).unit;
    _near.fillRange(0, _near.length, -1e9);
  }
  static const _n = 220;
  final V3 sun;
  final double reach;
  late final V3 _a, _b;
  final _near = Float32List(_n * _n);

  int _cell(double v) => ((v / reach * .5 + .5) * _n).floor();

  void add(Patch s) {
    final step = reach * 2 / _n;
    for (int j = 0; j < s.nv - 1; j++) {
      for (int i = 0; i < s.nu - 1; i++) {
        final p0 = s.at(i, j), p1 = s.at(i + 1, j);
        final p2 = s.at(i, j + 1), p3 = s.at(i + 1, j + 1);
        // Close enough together to leave no holes.
        final w = max((p1 - p0).length, (p3 - p2).length);
        final h = max((p2 - p0).length, (p3 - p1).length);
        final across = (w / step * 1.3).ceil().clamp(1, 9);
        final along = (h / step * 1.3).ceil().clamp(1, 9);
        for (int y = 0; y < along; y++) {
          for (int x = 0; x < across; x++) {
            final fx = (x + .5) / across, fy = (y + .5) / along;
            final q =
                (p0 * (1 - fx) + p1 * fx) * (1 - fy) +
                (p2 * (1 - fx) + p3 * fx) * fy;
            final ix = _cell(q.dot(_a)), iy = _cell(q.dot(_b));
            if (ix < 0 || iy < 0 || ix >= _n || iy >= _n) continue;
            final k = iy * _n + ix, d = q.dot(sun);
            if (d > _near[k]) _near[k] = d;
          }
        }
      }
    }
  }

  /// 1 in the light, 0 in full shadow; a larger [soft] blurs its edge.
  double lit(V3 q, double bias, int soft) {
    final cx = _cell(q.dot(_a)), cy = _cell(q.dot(_b)), d = q.dot(sun) + bias;
    double on = 0;
    for (int y = -2; y <= 2; y++) {
      for (int x = -2; x <= 2; x++) {
        final ix = cx + x * soft, iy = cy + y * soft;
        if (ix < 0 || iy < 0 || ix >= _n || iy >= _n) {
          on++;
          continue;
        }
        final over = _near[iy * _n + ix] - d;
        on += over <= 0 ? 1 : max(0, 1 - over * 9) * .8;
      }
    }
    return on / 25;
  }
}

/// Paints [patches] with a depth for every point, so that they may roll over
/// each other. It works at twice the size and averages, which keeps every rim
/// clean.
///
/// The picture covers [area], in leaf units round their middle at ([x], [y]),
/// with [scale] units for a length of 1 and [res] pixels for a unit. Returns
/// premultiplied pixels, their width and their height.
(Uint8List, int, int) paintSolids(
  List<Patch> patches,
  Eye eye,
  ({double left, double top, double width, double height}) area,
  double x,
  double y,
  double scale,
  double res,
) {
  final w = (area.width * res).round(), h = (area.height * res).round();
  final wide = w * 2, tall = h * 2, k = res * 2;
  final near = Float32List(wide * tall)..fillRange(0, wide * tall, -1e9);
  final ink = Uint32List(wide * tall);
  for (final s in patches) {
    final n = s.nu * s.nv;
    final sx = Float64List(n), sy = Float64List(n), sz = Float64List(n);
    for (int i = 0; i < n; i++) {
      final (a, b, d) = eye.project(
        V3(s.pos[i * 3], s.pos[i * 3 + 1], s.pos[i * 3 + 2]),
        scale,
      );
      sx[i] = (x + a - area.left) * k;
      sy[i] = (y + b - area.top) * k;
      sz[i] = d + s.lift;
    }
    final rgb = s.rgb;

    void triangle(int a, int b, int c) {
      final x0 = sx[a], y0 = sy[a];
      final ux = sx[b] - x0, uy = sy[b] - y0, vx = sx[c] - x0, vy = sy[c] - y0;
      final det = ux * vy - vx * uy;
      if (det.abs() < 1e-9) return;
      final left = max(0, (x0 + min(0, min(ux, vx))).floor());
      final right = min(wide - 1, (x0 + max(0, max(ux, vx))).ceil());
      final top = max(0, (y0 + min(0, min(uy, vy))).floor());
      final bottom = min(tall - 1, (y0 + max(0, max(uy, vy))).ceil());
      final inv = 1 / det, za = sz[a], zb = sz[b], zc = sz[c];
      final a3 = a * 3, b3 = b * 3, c3 = c * 3;
      for (int yy = top; yy <= bottom; yy++) {
        final qy = yy + .5 - y0;
        for (int xx = left; xx <= right; xx++) {
          final qx = xx + .5 - x0;
          final u = (qx * vy - vx * qy) * inv, v = (ux * qy - qx * uy) * inv;
          final o = 1 - u - v;
          if (u < -1e-6 || v < -1e-6 || o < -1e-6) continue;
          final d = za * o + zb * u + zc * v, at = yy * wide + xx;
          if (d <= near[at]) continue;
          near[at] = d;
          final r = rgb[a3] * o + rgb[b3] * u + rgb[c3] * v;
          final g = rgb[a3 + 1] * o + rgb[b3 + 1] * u + rgb[c3 + 1] * v;
          final e = rgb[a3 + 2] * o + rgb[b3 + 2] * u + rgb[c3 + 2] * v;
          ink[at] = 0xff000000 | _byte(e) << 16 | _byte(g) << 8 | _byte(r);
        }
      }
    }

    for (int j = 0; j < s.nv - 1; j++) {
      for (int i = 0; i < s.nu - 1; i++) {
        final a = j * s.nu + i, b = a + 1, c = a + s.nu, d = c + 1;
        triangle(a, b, c);
        triangle(b, d, c);
      }
    }
  }
  // Four points to a pixel. An empty one is 0 throughout, so the sums are
  // premultiplied already.
  final out = Uint8List(w * h * 4);
  for (int yy = 0, o = 0; yy < h; yy++) {
    for (int xx = 0; xx < w; xx++, o += 4) {
      final at = yy * 2 * wide + xx * 2;
      final p = ink[at], q = ink[at + 1];
      final r = ink[at + wide], s = ink[at + wide + 1];
      if (p | q | r | s == 0) continue;
      int sum(int shift) =>
          (p >> shift & 255) +
          (q >> shift & 255) +
          (r >> shift & 255) +
          (s >> shift & 255);
      out[o] = sum(0) >> 2;
      out[o + 1] = sum(8) >> 2;
      out[o + 2] = sum(16) >> 2;
      out[o + 3] = sum(24) >> 2;
    }
  }
  return (out, w, h);
}

int _byte(double v) => v <= 0
    ? 0
    : v >= 1
    ? 255
    : (v * 255).toInt();

/// A leaf with teeth, folded along its rib and bending under its own weight.
Patch leafPatch({
  required V3 from,
  required V3 along,
  required V3 up,
  required double length,
  required double wide,
  double bend = .5,
  double fold = .42,
  int seed = 0,
}) {
  const nu = 27, nv = 150;
  final n = Noise(300 + seed), s = Patch(nu, nv);
  final d = along.unit, side = d.cross(up).unit, top = side.cross(d).unit;
  final saws = <double>[];
  for (int j = 0; j < nv; j++) {
    final v = j / (nv - 1), tooth = (v * 17 + .2) % 1;
    saws.add(v > .05 && v < .97 ? (tooth - .4) * .075 : 0);
    final half =
        wide * pow(sin(pi * pow(v, .78)), .85).toDouble() * (1 - .10 * v);
    final a = bend * v * v;
    final mid =
        from +
        d * (length * v * (1 - .10 * bend * v)) +
        top * (-a * length * .62 * v + .06 * sin(v * 5 + seed));
    for (int i = 0; i < nu; i++) {
      final u = i / (nu - 1) * 2 - 1;
      final lift =
          u.abs() * half * fold +
          (n.at(u * 1.4 + 3, v * 4) - .5) * .05 -
          pow(u.abs(), 3) * half * .24;
      s.put(i, j, mid + side * (u * half) + top * lift);
    }
  }
  s.normals();
  // The teeth are cut after the light is worked out, so they stay fine.
  for (int j = 0; j < nv; j++) {
    for (final i in const [0, nu - 1]) {
      final a = s.at(i, j), b = s.at(i == 0 ? 2 : nu - 3, j);
      s.put(i, j, a + (a - b) * (saws[j] * 5));
    }
  }
  return s;
}

final _green = Ramp(const [
  (0, 0x12301f),
  (.25, 0x24502f),
  (.5, 0x4a7c44),
  (.75, 0x88aa62),
  (1, 0xd6dfa2),
]);

/// Colours a leaf in the light of [sun]: ribs that catch it, a little sheen,
/// and [warm] or [fresh] tones.
void lightLeaf(
  Patch s,
  Eye eye,
  V3 sun, {
  double shade = 1,
  double warm = 0,
  double fresh = 0,
}) {
  final half = (sun + eye.to).unit, rust = Rgb.hex(0xc98a63);
  for (int j = 0; j < s.nv; j++) {
    final v = j / (s.nv - 1);
    for (int i = 0; i < s.nu; i++) {
      final u = i / (s.nu - 1) * 2 - 1, off = u.abs();
      V3 n = s.normal(i, j);
      if (n.dot(eye.to) < 0) n = n * -1;
      final nl = n.dot(sun);
      double l = .20 + .62 * clamp(nl * .75 + .25);
      final rib = (pow(v, .9) * 7.6 - pow(off, .8) * 1.5 + 1) % 1;
      l +=
          .045 * (smooth(.0, .55, rib) - smooth(.55, 1, rib) - .35) +
          .10 * (1 - smooth(0, .09, min(rib, 1 - rib))) * (1 - off * .5) +
          .13 * (1 - smooth(.0, .10, off)) -
          .10 * (1 - smooth(.10, .22, off)) * smooth(.06, .12, off);
      final sheen = pow(clamp(n.dot(half)), 26).toDouble() * .34;
      s.ink(
        i,
        j,
        _green
            .read(clamp(l * shade + fresh))
            .mix(rust, warm * smooth(.55, 1, off) * .5)
            .screen(const Rgb(1, .98, .86), sheen * shade)
            .screen(const Rgb(.80, .95, .45), clamp(-nl) * .30 * shade)
            .mix(const Rgb(.86, .90, .66), smooth(.90, 1, off) * .28 * shade),
      );
    }
  }
}
