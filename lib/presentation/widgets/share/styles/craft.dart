import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';

typedef Pts = List<Offset>;

int argb(Color c, [double a = 1]) => c.withValues(alpha: (c.a * a).clamp(0, 1)).toARGB32();
Color hex(int v) => Color(0xff000000 | v);
Color lerp(Color a, Color b, double t) => Color.lerp(a, b, t.clamp(0, 1))!;
Offset pol(Offset o, double r, double a) => o + Offset(cos(a), sin(a)) * r;
double smooth(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

class Pen {
  Pen(double x, double y) { pts.add(Offset(x, y)); }
  final Pts pts = [];
  Offset get at => pts.last;
  void l(double x, double y) => pts.add(Offset(x, y));
  void q(double a, double b, double x, double y, [int n = 8]) {
    final p = at;
    for (var i = 1; i <= n; i++) {
      final t = i / n, u = 1 - t;
      pts.add(Offset(u * u * p.dx + 2 * u * t * a + t * t * x, u * u * p.dy + 2 * u * t * b + t * t * y));
    }
  }
  void c(double a, double b, double d, double e, double x, double y, [int n = 10]) {
    final p = at;
    for (var i = 1; i <= n; i++) {
      final t = i / n, u = 1 - t, k = u * u * u, l = 3 * u * u * t, m = 3 * u * t * t, o = t * t * t;
      pts.add(Offset(k * p.dx + l * a + m * d + o * x, k * p.dy + l * b + m * e + o * y));
    }
  }
}

Pts move(Pts p, Offset o, {double turn = 0, double sx = 1, double? sy}) {
  final a = cos(turn), b = sin(turn), v = sy ?? sx.abs();
  return [for (final q in p) Offset(o.dx + q.dx * sx * a - q.dy * v * b, o.dy + q.dx * sx * b + q.dy * v * a)];
}

Path outline(Pts p, [bool close = true]) => Path()..addPolygon(p, close);
Path outlines(Iterable<Pts> all) {
  final path = Path();
  for (final p in all) {
    path.addPolygon(p, true);
  }
  return path;
}

double area(Pts p) {
  var s = 0.0;
  for (var i = 0; i < p.length; i++) {
    final a = p[i], b = p[(i + 1) % p.length];
    s += a.dx * b.dy - b.dx * a.dy;
  }
  return s / 2;
}

Offset centre(Pts p) => p.reduce((a, b) => a + b) / p.length.toDouble();

Pts inset(Pts p, double w) {
  final n = p.length, s = area(p) > 0 ? 1.0 : -1.0;
  final out = <Offset>[];
  for (var i = 0; i < n; i++) {
    final a = p[(i + n - 1) % n], b = p[i], c = p[(i + 1) % n];
    var u = b - a, v = c - b;
    if (u.distanceSquared < 1e-9) u = v;
    if (v.distanceSquared < 1e-9) v = u;
    final nu = Offset(-u.dy, u.dx) / max(u.distance, 1e-6), nv = Offset(-v.dy, v.dx) / max(v.distance, 1e-6);
    var m = nu + nv;
    final d = m.distance;
    m = d < .2 ? nu : m / d;
    final k = min(1.8, 1 / max(.35, m.dx * nu.dx + m.dy * nu.dy));
    out.add(b + m * (w * s * k));
  }
  return out;
}

class Mesh {
  var _p = Float32List(1536);
  var _c = Int32List(768);
  int _n = 0;
  bool get isEmpty => _n == 0;
  int get triangles => _n ~/ 3;
  void tri(Offset a, Offset b, Offset c, int ca, [int? cb, int? cc]) {
    final n = _n, i = n * 2;
    if (n + 3 > _c.length) {
      _p = Float32List(_p.length * 2)..setAll(0, _p);
      _c = Int32List(_c.length * 2)..setAll(0, _c);
    }
    final p = _p, k = _c;
    p[i] = a.dx;
    p[i + 1] = a.dy;
    p[i + 2] = b.dx;
    p[i + 3] = b.dy;
    p[i + 4] = c.dx;
    p[i + 5] = c.dy;
    k[n] = ca;
    k[n + 1] = cb ?? ca;
    k[n + 2] = cc ?? cb ?? ca;
    _n = n + 3;
  }
  void quad(Offset a, Offset b, Offset c, Offset d, int ca, [int? cb, int? cc, int? cd]) {
    tri(a, b, c, ca, cb ?? ca, cc ?? ca);
    tri(a, c, d, ca, cc ?? ca, cd ?? ca);
  }

  void fan(Pts p, int mid, int rim, [Offset? at]) {
    final o = at ?? centre(p);
    for (var i = 0; i < p.length; i++) {
      tri(o, p[i], p[(i + 1) % p.length], mid, rim, rim);
    }
  }

  void shade(Pts p, int Function(Offset) at, [Offset? o]) {
    final m = o ?? centre(p), k = at(m);
    for (var i = 0; i < p.length; i++) {
      final a = p[i], b = p[(i + 1) % p.length];
      tri(m, a, b, k, at(a), at(b));
    }
  }

  void band(Pts a, Pts b, int Function(int) ca, int Function(int) cb, {bool close = true}) {
    final n = a.length;
    for (var i = 0; i < (close ? n : n - 1); i++) {
      final j = (i + 1) % n;
      quad(a[i], a[j], b[j], b[i], ca(i), ca(j), cb(j), cb(i));
    }
  }

  void soft(Pts p, double soft, int color) {
    final inner = inset(p, soft), outer = inset(p, -soft), off = color & 0xffffff;
    fan(inner, color, color);
    band(inner, outer, (_) => color, (_) => off);
  }

  void bevel(Pts p, double w, Color hi, Color lo, {Offset from = const Offset(-.55, -.83), double power = 1, bool sunk = false}) {
    final n = p.length, s = (area(p) > 0 ? 1.0 : -1.0) * (sunk ? -1 : 1);
    final a = inset(p, w), k = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final v = p[(i + 1) % n] - p[(i + n - 1) % n], d = max(v.distance, 1e-6);
      k[i] = (v.dy * from.dx - v.dx * from.dy) / d * s;
    }
    int edge(int i) => k[i] >= 0 ? argb(hi, k[i] * power) : argb(lo, -k[i] * power);
    int off(int i) => (k[i] >= 0 ? argb(hi, 0) : argb(lo, 0));
    band(p, a, edge, off);
  }

  void draw(Canvas c, [Paint? paint]) {
    if (_n == 0) return;
    c.drawVertices(
      ui.Vertices.raw(VertexMode.triangles, Float32List.sublistView(_p, 0, _n * 2), colors: Int32List.sublistView(_c, 0, _n)),
      BlendMode.dst,
      paint ?? Paint(),
    );
    _n = 0;
  }
}

Paint fillOf(Color c, [double a = 1]) => Paint()..color = c.withValues(alpha: (c.a * a).clamp(0, 1));
Paint lineOf(Color c, double w, [double a = 1]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = c.withValues(alpha: (c.a * a).clamp(0, 1));
Paint soft(Color c, double a, double blur) => fillOf(c, a)..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
Paint ramp(Offset a, Offset b, List<Color> colors, [List<double>? stops]) =>
    Paint()..shader = ui.Gradient.linear(a, b, colors, stops ?? [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]);
Paint pool(Offset o, double r, List<Color> colors, [List<double>? stops]) =>
    Paint()..shader = ui.Gradient.radial(o, r, colors, stops ?? [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]);

void lines(Canvas c, Pts pairs, Paint paint) {
  if (pairs.isEmpty) return;
  final path = Path();
  for (var i = 0; i + 1 < pairs.length; i += 2) {
    path
      ..moveTo(pairs[i].dx, pairs[i].dy)
      ..lineTo(pairs[i + 1].dx, pairs[i + 1].dy);
  }
  c.drawPath(path, paint);
}

void grain(Canvas c, Size s, Color dark, Color light, {int seed = 7, double per = .012, double a = .10, double size = .5}) {
  final r = Random(seed), n = (s.width * s.height * per).round();
  for (final (k, color) in [dark, light].indexed) {
    final f = Float32List(n * 2);
    for (var i = 0; i < n; i++) {
      f[2 * i] = r.nextDouble() * s.width;
      f[2 * i + 1] = r.nextDouble() * s.height;
    }
    c.drawRawPoints(ui.PointMode.points, f, lineOf(color, size * (k == 0 ? 1 : 1.2), a));
  }
}
