import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A colour as three numbers from 0 to 1: the garden mixes thousands a frame.
typedef Rgb = (double, double, double);

double mix(double a, double b, double t) => a + (b - a) * t;

Rgb mix3(Rgb a, Rgb b, double t) =>
    (mix(a.$1, b.$1, t), mix(a.$2, b.$2, t), mix(a.$3, b.$3, t));

double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

double smooth(double a, double b, double x) {
  final t = clamp01((x - a) / (b - a));
  return t * t * (3 - 2 * t);
}

/// Moves [a] towards [b], the same at any frame rate.
double ease(double a, double b, double k, double dt) =>
    a + (b - a) * (1 - math.exp(-dt * k));

/// Hue in degrees, any range.
Rgb hsl(double h, double s, double l) {
  final hue = ((h % 360) + 360) % 360, a = s * math.min(l, 1 - l);
  double f(int n) {
    final k = (n + hue / 30) % 12;
    return l - a * math.max(-1.0, math.min(math.min(k - 3, 9 - k), 1.0));
  }

  return (f(0), f(8), f(4));
}

Color rgbColor(Rgb c, [double a = 1]) => Color.from(
  alpha: clamp01(a),
  red: clamp01(c.$1),
  green: clamp01(c.$2),
  blue: clamp01(c.$3),
);

/// The pictures on the sheet, in its order.
enum GardenCell {
  glow,
  drop,
  peony,
  poppy,
  rose,
  anemone,
  ray,
  tulip,
  ranunculus,
  lance,
  strap,
  lobed,
  fern,
  bell,
  bud,
  stem,
  beam,
  heartGold,
  heartPoppy,
  heartInk,
  heartDome;

  /// Where it is on the sheet, a little inside its box.
  double get left => (index % 6) * 256.0 + 5;
  double get top => (index ~/ 6) * 256.0 + 5;
  double get right => left + 246;
  double get bottom => top + 246;
}

/// Every petal, leaf and heart in greys, on one picture, so any theme can
/// colour them.
class GardenSheet {
  GardenSheet._(this.image)
    : shader = ui.ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.medium,
      );

  static const asset = 'assets/images/living_light/garden_sheet.webp';

  final ui.Image image;
  final ui.ImageShader shader;

  static GardenSheet? _shared;
  static Future<GardenSheet>? _loading;

  static GardenSheet? get ready => _shared;

  static Future<GardenSheet> load() => _loading ??= _load();

  static Future<GardenSheet> _load() async {
    try {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      return _shared = GardenSheet._(frame.image);
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }
}

/// A flower's own directions: [a] is where it faces, [u] and [v] lie across.
class Axes {
  double ax = 0, ay = 0, az = 0, ux = 0, uy = 0, uz = 0, vx = 0, vy = 0, vz = 0;

  void face(double q, double tau) {
    final ct = math.cos(tau), st = math.sin(tau);
    ax = math.sin(q) * ct;
    ay = -math.cos(q) * ct;
    az = st;
    ux = math.cos(q);
    uy = math.sin(q);
    uz = 0;
    vx = ay * uz - az * uy;
    vy = az * ux - ax * uz;
    vz = ax * uy - ay * ux;
  }
}

/// What a petal is painted with, from its foot to its tip and side to side.
class PetalTone {
  const PetalTone({
    required this.foot,
    required this.mid,
    required this.tip,
    required this.left,
    required this.right,
    this.core,
    this.halo = const (0, 0, 0),
    this.aFoot = 1,
    this.aMid = 1,
    this.aTip = 1,
    this.melt = 0,
  });

  final Rgb foot, mid, tip, left, right, halo;
  final Rgb? core;
  final double aFoot, aMid, aTip, melt;

  PetalTone _with(Rgb Function(Rgb c, int part) f) => PetalTone(
    foot: f(foot, 0),
    mid: f(mid, 1),
    tip: f(tip, 2),
    left: f(left, 3),
    right: f(right, 4),
    core: core == null ? null : f(core!, 5),
    halo: halo,
    aFoot: aFoot,
    aMid: aMid,
    aTip: aTip,
    melt: melt,
  );

  /// No internet: the colour drains towards [to].
  PetalTone paler(Rgb to, double k) =>
      k < .004 ? this : _with((c, _) => mix3(c, to, k));

  /// Inner petals take the light of the heart.
  PetalTone nearHeart(double t) {
    if (t < .01) return this;
    final c = core ?? tip;
    const share = [.45, .62, .45, .55, .55, 0.0];
    return _with((v, i) => mix3(v, c, t * share[i]));
  }
}

/// How the light falls on petals.
class PetalLight {
  const PetalLight(
    this.ambient,
    this.diffuse,
    this.through,
    this.back,
    this.foot,
  );
  final double ambient, diffuse, through, back, foot;
  static const x = -.42, y = -.66, z = .62;
}

/// A growing list of coloured triangles, sent to the screen in one call.
class GardenMesh {
  /// Indices are 16 bits, so one call can never hold more points than this.
  static const int limit = 60000;

  Float32List _xy = Float32List(16000 * 2), _uv = Float32List(16000 * 2);
  Int32List _color = Int32List(16000);
  Uint16List _index = Uint16List(56000);
  int _nv = 0, _ni = 0;

  /// From the garden's own space to the screen.
  double k = 1, ox = 0, oy = 0;

  int get points => _nv;
  int get triangles => _ni ~/ 3;

  void begin() => _nv = _ni = 0;

  bool _room(int v, int i) {
    if (_nv + v > limit) return false;
    if (_nv + v > _color.length) {
      final n = math.min(limit, _color.length * 2);
      _xy = Float32List(n * 2)..setRange(0, _nv * 2, _xy);
      _uv = Float32List(n * 2)..setRange(0, _nv * 2, _uv);
      _color = Int32List(n)..setRange(0, _nv, _color);
    }
    if (_ni + i > _index.length) {
      _index = Uint16List(_index.length * 2)..setRange(0, _ni, _index);
    }
    return true;
  }

  static int _byte(double v) =>
      v <= 0 ? 0 : (v >= 1 ? 255 : (v * 255 + .5).toInt());

  void _put(
    double x,
    double y,
    double u,
    double v,
    double r,
    double g,
    double b,
    double a,
  ) {
    final n = _nv++, i = n * 2;
    _xy[i] = ox + x * k;
    _xy[i + 1] = oy + y * k;
    _uv[i] = u;
    _uv[i + 1] = v;
    _color[n] = _byte(a) << 24 | _byte(r) << 16 | _byte(g) << 8 | _byte(b);
  }

  void _tri(int a, int b, int c) {
    _index[_ni++] = a;
    _index[_ni++] = b;
    _index[_ni++] = c;
  }

  void _square(int n) {
    _tri(n, n + 1, n + 2);
    _tri(n + 1, n + 3, n + 2);
  }

  /// A grid of plain colour, [cols] by [rows] points, filled in by [point].
  void grid(
    int cols,
    int rows,
    (double, double, Rgb, double) Function(int c, int r) point,
  ) {
    if (!_room(cols * rows, (cols - 1) * (rows - 1) * 6)) return;
    const cell = GardenCell.glow;
    final n0 = _nv, u = (cell.left + cell.right) / 2;
    final v = (cell.top + cell.bottom) / 2;
    for (var c = 0; c < cols; c++) {
      for (var r = 0; r < rows; r++) {
        final (x, y, q, a) = point(c, r);
        _put(x, y, u, v, q.$1, q.$2, q.$3, a);
      }
    }
    for (var c = 0; c < cols - 1; c++) {
      for (var r = 0; r < rows - 1; r++) {
        final n = n0 + c * rows + r;
        _tri(n, n + 1, n + rows);
        _tri(n + 1, n + rows + 1, n + rows);
      }
    }
  }

  void quad(
    GardenCell cell,
    double x,
    double y,
    double w,
    double h,
    double turn,
    Rgb c,
    double a,
  ) {
    if (a <= .003 || !_room(4, 6)) return;
    final cs = math.cos(turn), sn = math.sin(turn), n = _nv;
    for (var q = 0; q < 4; q++) {
      final far = q & 1 == 1, low = q & 2 == 2;
      final ux = (far ? .5 : -.5) * w, uy = (low ? .5 : -.5) * h;
      _put(
        x + ux * cs - uy * sn,
        y + ux * sn + uy * cs,
        far ? cell.right : cell.left,
        low ? cell.bottom : cell.top,
        c.$1,
        c.$2,
        c.$3,
        a,
      );
    }
    _square(n);
  }

  /// A flat picture lying across two directions.
  void disc(
    GardenCell cell,
    double x,
    double y,
    double ux,
    double uy,
    double vx,
    double vy,
    double r,
    Rgb c,
    double a, [
    double turn = 0,
  ]) {
    if (a <= .003 || !_room(4, 6)) return;
    final cs = math.cos(turn) * r, sn = math.sin(turn) * r, n = _nv;
    for (var q = 0; q < 4; q++) {
      final far = q & 1 == 1, low = q & 2 == 2;
      final i = far ? 1 : -1, j = low ? 1 : -1;
      final p = i * cs - j * sn, s = i * sn + j * cs;
      _put(
        x + ux * p + vx * s,
        y + uy * p + vy * s,
        far ? cell.right : cell.left,
        low ? cell.bottom : cell.top,
        c.$1,
        c.$2,
        c.$3,
        a,
      );
    }
    _square(n);
  }

  /// A soft line; [tone] gives its colour and strength along the way.
  void ribbon(
    GardenCell cell,
    List<double> xs,
    List<double> ys,
    int n,
    double w0,
    double w1,
    double a,
    (Rgb, double) Function(double q) tone,
  ) {
    if (!_room(n * 2, n * 6)) return;
    final v = (cell.top + cell.bottom) / 2, n0 = _nv;
    for (var i = 0; i < n; i++) {
      final j = math.min(n - 1, i + 1), h = math.max(0, i - 1);
      var dx = xs[j] - xs[h], dy = ys[j] - ys[h];
      final l = math.sqrt(dx * dx + dy * dy), q = i / (n - 1);
      final w = mix(w0, w1, q) / 2;
      if (l > 0) {
        dx /= l;
        dy /= l;
      }
      final (c, z) = tone(q);
      _put(
        xs[i] + dy * w,
        ys[i] - dx * w,
        cell.left,
        v,
        c.$1,
        c.$2,
        c.$3,
        a * z,
      );
      _put(
        xs[i] - dy * w,
        ys[i] + dx * w,
        cell.right,
        v,
        c.$1,
        c.$2,
        c.$3,
        a * z,
      );
    }
    for (var i = 0; i < n - 1; i++) {
      _square(n0 + i * 2);
    }
  }

  /// One petal. It leaves ([x], [y]) at angle [ph] round the flower and [th]
  /// away from where it faces, curls on the way, is cupped across and may be
  /// wavy ([ruffle]) at the hem.
  void petal(
    GardenCell cell,
    double x,
    double y,
    Axes f,
    double ph,
    double th,
    double curl,
    double length,
    double width,
    double cup,
    double ruffle,
    PetalTone m,
    PetalLight li,
    int rows,
    int cols,
    double r0,
    double a,
    double dry,
    Rgb dead,
    int seed,
    double inner,
  ) {
    if (a < .004 || !_room((rows + 1) * cols, rows * (cols - 1) * 6)) return;
    final cp = math.cos(ph), sp = math.sin(ph);
    final rx = f.ux * cp + f.vx * sp,
        ry = f.uy * cp + f.vy * sp,
        rz = f.uz * cp + f.vz * sp;
    final tx = -f.ux * sp + f.vx * cp,
        ty = -f.uy * sp + f.vy * cp,
        tz = -f.uz * sp + f.vz * cp;
    final st = length / rows, n0 = _nv, w2 = width / 2, half = cols >> 1;
    final cl = cell.left, cw = cell.right - cl;
    var px = x + rx * r0, py = y + ry * r0;
    for (var i = 0; i <= rows; i++) {
      final t = i / rows, q = th + curl * t;
      final cq = math.cos(q), sq = math.sin(q);
      final nx = -cq * rx + sq * f.ax,
          ny = -cq * ry + sq * f.ay,
          nz = -cq * rz + sq * f.az;
      final s = nz < 0 ? -1.0 : 1.0;
      final up =
          cup * width * math.sin(math.min(1.0, t * 1.25) * math.pi * .55);
      final v = mix(cell.bottom, cell.top, t);
      final k1 = t < .5 ? t * 2 : 1.0, k2 = t < .5 ? 0.0 : t * 2 - 1;
      final al = mix(mix(m.aFoot, m.aMid, k1), m.aTip, k2) * a;
      final shade = mix(
        li.foot + .10 * inner,
        1 + .12 * inner,
        math.min(1.0, t * 1.6),
      );
      final wave = ruffle * width * t * t, side = m.melt * math.sin(t * 2.5);
      final r1 = mix(mix(m.foot.$1, m.mid.$1, k1), m.tip.$1, k2),
          g1 = mix(mix(m.foot.$2, m.mid.$2, k1), m.tip.$2, k2),
          b1 = mix(mix(m.foot.$3, m.mid.$3, k1), m.tip.$3, k2);
      for (var g = -half; g <= half; g++) {
        final e = g / half, ee = e * e;
        final mx = (nx - tx * e * .55) * s,
            my = (ny - ty * e * .55) * s,
            mz = (nz - tz * e * .55) * s;
        final dd =
            (mx * PetalLight.x + my * PetalLight.y + mz * PetalLight.z) /
            math.sqrt(mx * mx + my * my + mz * mz);
        final wv = wave == 0 ? 0.0 : wave * math.sin(e * 7.3 + seed * 2.1);
        final l =
            (li.ambient +
                (dd > 0 ? li.diffuse * dd : -li.through * dd) +
                (s < 0 ? li.back : 0) +
                (wave == 0 ? 0 : wv / width * 1.6)) *
            shade;
        final edge = e < 0 ? m.left : m.right, sk = ee * side;
        var r = mix(r1, edge.$1, sk),
            gg = mix(g1, edge.$2, sk),
            b = mix(b1, edge.$3, sk);
        if (dry > .004) {
          r = mix(r, dead.$1, dry * .88);
          gg = mix(gg, dead.$2, dry * .88);
          b = mix(b, dead.$3, dry * .88);
        }
        final lift = up * ee + wv;
        _put(
          px + tx * e * w2 + nx * lift,
          py + ty * e * w2 + ny * lift,
          cl + cw * (e + 1) / 2,
          v,
          r * l,
          gg * l,
          b * l,
          al,
        );
      }
      px += (cq * f.ax + sq * rx) * st;
      py += (cq * f.ay + sq * ry) * st;
    }
    for (var i = 0; i < rows; i++) {
      for (var g = 0; g < cols - 1; g++) {
        final n = n0 + i * cols + g;
        if (g < half) {
          _tri(n, n + 1, n + cols);
          _tri(n + 1, n + cols + 1, n + cols);
        } else {
          _tri(n, n + 1, n + cols + 1);
          _tri(n, n + cols + 1, n + cols);
        }
      }
    }
  }

  /// One leaf in the plane of the picture: it arches and folds along its rib,
  /// so both halves catch different light.
  void leaf(
    GardenCell cell,
    double x,
    double y,
    double q,
    double length,
    double width,
    double bend,
    double roll,
    PetalTone f,
    int side,
    double a,
    double dry,
    Rgb dead,
    int rows,
  ) {
    if (a < .004 || !_room((rows + 1) * 3, rows * 12)) return;
    final n0 = _nv, um = (cell.left + cell.right) / 2, w = width / 2;
    final la = side < 0 ? 1.06 : .84, lb = side < 0 ? .82 : 1.04;
    for (var i = 0; i <= rows; i++) {
      final t = i / rows, z = q + bend * t * t * 1.2, r = roll * (1 - t * .7);
      final wl = w * math.max(.18, math.cos(r + .45)),
          wr = w * math.max(.18, math.cos(r - .45));
      final nx = math.cos(z), ny = math.sin(z);
      var c = t < .5
          ? mix3(f.foot, f.mid, t * 2)
          : mix3(f.mid, f.tip, t * 2 - 1);
      if (dry > .004) c = mix3(c, dead, dry * .9);
      final v = mix(cell.bottom, cell.top, t);
      final al = a * mix(f.aFoot, 1, math.min(1, t * 3));
      _put(
        x - nx * wl,
        y - ny * wl,
        cell.left,
        v,
        c.$1 * la,
        c.$2 * la,
        c.$3 * la,
        al,
      );
      _put(x, y, um, v, c.$1 * .95, c.$2 * .95, c.$3 * .95, al);
      _put(
        x + nx * wr,
        y + ny * wr,
        cell.right,
        v,
        c.$1 * lb,
        c.$2 * lb,
        c.$3 * lb,
        al,
      );
      x += math.sin(z) * length / rows;
      y -= math.cos(z) * length / rows;
    }
    for (var i = 0; i < rows; i++) {
      final n = n0 + i * 3;
      _tri(n, n + 1, n + 3);
      _tri(n + 1, n + 4, n + 3);
      _tri(n + 1, n + 2, n + 4);
      _tri(n + 2, n + 5, n + 4);
    }
  }

  static final _paint = Paint();

  void draw(Canvas canvas, GardenSheet sheet) {
    if (_ni == 0) return;
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_xy, 0, _nv * 2),
      textureCoordinates: Float32List.sublistView(_uv, 0, _nv * 2),
      colors: Int32List.sublistView(_color, 0, _nv),
      indices: Uint16List.sublistView(_index, 0, _ni),
    );
    canvas.drawVertices(
      vertices,
      BlendMode.modulate,
      _paint..shader = sheet.shader,
    );
    vertices.dispose();
  }
}
