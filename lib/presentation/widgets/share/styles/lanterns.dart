import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'craft.dart';
import 'fit.dart';
import 'palette.dart';

/// Real lanterns on a cord over still water, lit: glass, brass and light.
///
/// mat: brass shade, brass, brass shine, three glasses, water, far light.
class Lanterns {
  Lanterns(this.c, this.s, this.m, this.fit);
  final Canvas c;
  final Size s;
  final Palette m;
  final Fit fit;
  late final Color shade = m.mat[0], brass = m.mat[1], shine = m.mat[2], water = m.mat[6], far = m.mat[7];
  List<Color> get glass => m.mat.sublist(3, 6);
  double get w => s.width;
  double get h => s.height;
  static const flame = Color(0xffffc266), core = Color(0xfffff3c8);

  late final Paint metal = ramp(const Offset(-30, 0), const Offset(30, 0), [shade, brass, shine, brass, lerp(brass, shine, .55), shade], const [0, .2, .4, .62, .8, 1]);
  late final Paint band = ramp(const Offset(-30, 0), const Offset(30, 0), [lerp(shade, brass, .3), shine, brass, lerp(brass, shine, .6), shade], const [0, .33, .58, .78, 1]);

  void paint() {
    final story = fit.story, tight = fit.tight, d = fit.art;
    _air();
    final line = h - (story ? 122 : tight ? 11 : fit.bottom - 14);
    _pond(line);
    // The cord goes from one side to the other; each lantern hangs from it.
    double cord(double x) => (tight ? (story ? 5 : 3) : 10) + (story ? 14 : 0) + (tight ? (story ? 9 : 5) : 20) * (1 - pow((x - w / 2) / (w / 2), 2).toDouble());
    // x, where its foot is (part of the depth), size, kind.
    final hung = tight && story
        ? const [(180.0, .69, .34, 1), (92.0, .67, .35, 1), (268.0, .67, .35, 0), (38.0, 1.0, .66, 0), (322.0, 1.0, .66, 2)]
        : tight
        ? const [(27.0, 1.0, .52, 0), (63.0, .60, .34, 1), (333.0, 1.0, .52, 2), (297.0, .60, .34, 0)]
        : const [(180.0, .475, .40, 1), (109.0, .64, .50, 2), (252.0, .69, .54, 0), (40.0, 1.0, .82, 0), (321.0, .93, .82, 1)];
    // Light on the air behind, then the reflections, then the things.
    for (final (x, y, z, k) in hung) {
      final at = Offset(x, d * y - 48 * z);
      c.drawCircle(at, 118 * z, pool(at, 118 * z, [flame.withValues(alpha: m.dark ? .42 : .50), glass[k].withValues(alpha: m.dark ? .16 : .15), glass[k].withValues(alpha: 0)], const [0, .42, 1]));
      _streak(x, line, z * (.35 + .65 * y), glass[k]);
    }
    c.drawPath(outline([for (var x = -6.0; x <= w + 6; x += 6) Offset(x, cord(x))], false), lineOf(lerp(shade, m.dark ? Colors.black : m.ink, .3), 1.7));
    c.drawPath(outline([for (var x = -6.0; x <= w + 6; x += 6) Offset(x, cord(x) - .4)], false), lineOf(brass, .6, .8));
    for (var i = 0; i < (tight ? 9 : 13); i++) {
      final x = w * (i + .5) / (tight ? 9 : 13);
      if (hung.any((e) => (e.$1 - x).abs() < (tight ? 14 : 13))) continue;
      if (tight && !story && (x < 84 || x > w - 84)) continue;
      _cup(Offset(x, cord(x)), tight ? (story ? .62 : .42) : .95, glass[i % 3]);
    }
    for (final (x, y, z, k) in hung) {
      final foot = d * y, top = cord(x), head = foot - 121 * z;
      _chain(Offset(x, top), Offset(x, head + 2), z);
      c.save();
      c.translate(x, head);
      c.scale(z);
      switch (k) {
        case 0: _fanous();
        case 1: _pierced();
        default: _lamp();
      }
      c.restore();
    }
    grain(c, s, Colors.black, Colors.white, a: m.dark ? .05 : .05, per: .012);
  }

  void _air() {
    final sky = Offset.zero & s;
    c.drawRect(sky, ramp(Offset.zero, Offset(0, h), [m.edge, lerp(m.edge, m.base, .75), m.base, lerp(m.base, far, m.dark ? .30 : .42)], const [0, .28, .62, 1]));
    final r = Random(5);
    if (m.dark) {
      for (var i = 0; i < 70; i++) {
        final p = Offset(r.nextDouble() * w, pow(r.nextDouble(), 1.6) * h * .5);
        final k = .3 + .5 * r.nextDouble(), a = .18 + .4 * r.nextDouble();
        if (fit.free(p, s)) c.drawCircle(p, k, fillOf(m.light, a));
      }
    }
  }

  void _pond(double y) {
    // Far hills in the evening air, one behind the other, then the shore
    // with a few lit windows.
    if (h - y > 20) {
      final r = Random(21);
      for (final (i, tall) in const [15.0, 9.0].indexed) {
        final ridge = [Offset(-4, y + 1), for (var x = -4.0; x <= w + 6; x += 6) Offset(x, y - tall * (.42 + .30 * sin(x / (57 - 14 * i) + i * 2.3) + .20 * sin(x / 23 + i) + .06 * sin(x / 7))), Offset(w + 6, y + 1)];
        c.drawPath(outline(ridge), ramp(Offset(0, y - tall), Offset(0, y), [lerp(m.base, water, m.dark ? .55 : .30 + .30 * i), lerp(far, water, .45 + .25 * i)]));
      }
      c.drawPath(outline([Offset(-4, y + 1), for (var x = -4.0; x <= w + 6; x += 4) Offset(x, y - 1.6 - 1.5 * (sin(x / 9) * sin(x / 31 + 1)).abs() - 1.2 * r.nextDouble()), Offset(w + 6, y + 1)]), fillOf(lerp(water, m.dark ? Colors.black : m.deep, m.dark ? .45 : .5)));
      for (var i = 0; i < 9; i++) {
        final p = Offset(12 + r.nextDouble() * (w - 24), y - 2.2 - r.nextDouble() * 1.2);
        c.drawCircle(p, 3, pool(p, 3, [flame.withValues(alpha: .7), flame.withValues(alpha: 0)]));
        c.drawCircle(p, .6, fillOf(core));
      }
    }
    final pond = Rect.fromLTRB(0, y, w, h);
    c.drawRect(pond, ramp(pond.topLeft, pond.bottomLeft, [lerp(water, far, .55), water, lerp(water, m.edge, .45)], const [0, .35, 1]));
    final r = Random(4), n = ((h - y) * 1.1).round();
    for (var i = 0; i < n; i++) {
      final t = pow(r.nextDouble(), 1.4).toDouble(), v = y + 1 + (h - y - 2) * t, half = (5 + 22 * r.nextDouble()) * (.4 + t), x = r.nextDouble() * w;
      c.drawPath(outline([Offset(x - half, v), Offset(x, v - .35 - .5 * t), Offset(x + half, v), Offset(x, v + .35 + .5 * t)]), fillOf(i.isEven ? lerp(water, m.light, .55) : lerp(water, m.dark ? Colors.black : m.glaze, .3), .30));
    }
  }

  /// A light's own path on the water, broken by the ripples.
  void _streak(double x, double y, double power, Color tint) {
    final r = Random(x.round()), depth = h - y, n = max(4, (depth / 3.1).round());
    for (var i = 0; i < n; i++) {
      final t = (i + .4) / n, v = y + 1.5 + (depth - 2) * t, half = (3.2 + 9 * t) * (.55 + .75 * r.nextDouble()) * (.6 + .5 * power), dx = (r.nextDouble() - .5) * 7 * t;
      final shape = outline([Offset(x + dx - half, v), Offset(x + dx, v - .9 - .5 * t), Offset(x + dx + half, v), Offset(x + dx, v + .9 + .5 * t)]);
      c.drawPath(shape, fillOf(i % 3 == 1 ? tint : flame, (m.dark ? .85 : .85) * power * (1 - .72 * t)));
      if (t < .7) c.drawPath(outline([Offset(x + dx - half * .4, v), Offset(x + dx, v - .5), Offset(x + dx + half * .4, v), Offset(x + dx, v + .5)]), fillOf(core, .85 * power * (1 - t)));
    }
  }

  void _chain(Offset a, Offset b, double z) {
    final n = max(1, ((b.dy - a.dy) / (4.4 * z)).round());
    if (b.dy <= a.dy) return;
    c.drawLine(a, b, lineOf(shade, 1.1 * z + .25));
    for (var i = 0; i < n; i++) {
      final y = a.dy + (b.dy - a.dy) * (i + .5) / n;
      c.drawOval(Rect.fromCenter(center: Offset(a.dx, y), width: (i.isEven ? 2.6 : 1.1) * z, height: 4.6 * z), lineOf(i.isEven ? brass : shine, .75 * z));
    }
  }

  /// A little glass cup of oil on three wires.
  void _cup(Offset at, double z, Color g) {
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(z);
    c.drawCircle(const Offset(0, 12), 17, pool(const Offset(0, 12), 17, [flame.withValues(alpha: .55), flame.withValues(alpha: 0)]));
    for (final x in [-3.6, 0.0, 3.6]) {
      c.drawLine(Offset.zero, Offset(x, 8.6), lineOf(brass, .5));
    }
    final cup = outline((Pen(-4.4, 8.4)..c(-4.4, 13, -2.6, 16.6, 0, 17.4)..c(2.6, 16.6, 4.4, 13, 4.4, 8.4)).pts);
    c.drawPath(cup, ramp(const Offset(0, 8), const Offset(0, 18), [lerp(g, core, .75), lerp(g, flame, .35), lerp(g, Colors.black, .25)]));
    c.drawOval(Rect.fromCenter(center: const Offset(0, 8.5), width: 9.2, height: 2.6), fillOf(core));
    c.drawOval(Rect.fromCenter(center: const Offset(0, 8.5), width: 9.2, height: 2.6), lineOf(brass, .8));
    c.drawLine(const Offset(-2.7, 10.4), const Offset(-1.8, 14), lineOf(Colors.white, .7, .8));
    c.restore();
  }

  void _solid(Path p, [double edge = .9]) {
    c.drawPath(p, metal);
    c.drawPath(p, lineOf(lerp(shade, Colors.black, .35), edge, .85));
  }

  void _ring() {
    c.drawOval(Rect.fromCenter(center: const Offset(0, 4.5), width: 9.5, height: 10.5), lineOf(shade, 2.4));
    c.drawOval(Rect.fromCenter(center: const Offset(0, 4.5), width: 9.5, height: 10.5), lineOf(shine, 1.1));
  }

  Path _dome(double y0, double y1, double r, double neck) =>
      outline((Pen(-neck, y0)..c(-neck - 2, y0 + (y1 - y0) * .1, -r, y0 + (y1 - y0) * .28, -r, y1)..l(r, y1)..c(r, y0 + (y1 - y0) * .28, neck + 2, y0 + (y1 - y0) * .1, neck, y0)).pts);

  /// Six sides of coloured glass in brass, a ribbed cap: the fanous.
  void _fanous() {
    _ring();
    _solid(outline([const Offset(-3.5, 9), const Offset(3.5, 9), const Offset(5.5, 16), const Offset(-5.5, 16)]));
    _solid(_dome(15, 37, 24, 5));
    for (var i = -3; i <= 3; i++) {
      c.drawPath((Path()..moveTo(i * 1.4, 15.5)..cubicTo(i * 2.6, 18, i * 7.0, 23, i * 7.1, 37)), lineOf(i.isEven ? shade : shine, .8, .75));
    }
    // Pierced lights round the cap.
    for (var i = -2; i <= 2; i++) {
      final p = Offset(i * 8.4, 31.5 - (i.abs() == 2 ? 0 : .6));
      c.drawPath(outline(move(const [Offset(0, -3), Offset(2, 0), Offset(0, 2.2), Offset(-2, 0)], p, sx: i.abs() == 2 ? .6 : 1, sy: 1)), fillOf(core));
    }
    _solid(outline(const [Offset(-29, 37), Offset(29, 37), Offset(27, 43), Offset(-27, 43)]));
    c.drawLine(const Offset(-27, 38.2), const Offset(27, 38.2), lineOf(shine, .9, .9));
    const x = [-25.0, -17.0, -5.8, 5.8, 17.0, 25.0];
    final body = outline(const [Offset(-25, 43), Offset(25, 43), Offset(21.5, 95), Offset(-21.5, 95)]);
    c.drawPath(body, fillOf(shade));
    for (var i = 0; i < 5; i++) {
      final l = x[i], r = x[i + 1], g = glass[const [1, 0, 1, 2, 1][i]], out = i == 0 || i == 4;
      final pane = [Offset(l + .7, 44), Offset(r - .7, 44), Offset(r * .86 - .7, 94), Offset(l * .86 + .7, 94)], path = outline(pane);
      c.drawPath(path, ramp(const Offset(0, 43), const Offset(0, 95), [lerp(g, shade, out ? .55 : .35), lerp(g, core, out ? .15 : .30), lerp(g, flame, out ? .2 : .42), lerp(g, shade, out ? .5 : .3)], const [0, .42, .66, 1]));
      c.save();
      c.clipPath(path);
      final mid = (l + r) / 2, hw = (r - l) / 2;
      // Tracery: a pointed arch and a small eight-fold star over it.
      final arch = (Pen(mid * .86 - hw * .62, 96)..l(mid * .95 - hw * .72, 66)..q(mid * .97 - hw * .7, 58, mid, 53)..q(mid * .97 + hw * .7, 58, mid * .95 + hw * .72, 66)..l(mid * .86 + hw * .62, 96)).pts;
      c.drawPath(outline(arch, false), lineOf(shade, 1.7));
      c.drawPath(outline(arch, false), lineOf(shine, .8));
      for (var k = 0; k < 2; k++) {
        final a = [for (var j = 0; j < 4; j++) pol(Offset.zero, 3, j * pi / 2 + k * pi / 4)];
        c.drawPath(outline(move(a, Offset(mid, 48.6), sx: hw / 6, sy: 1)), fillOf(core, .95));
      }
      if (!out) {
        for (final y in [72.0, 80.0, 88.0]) {
          c.drawLine(Offset(mid - hw, y), Offset(mid + hw, y), lineOf(brass, .6, .8));
        }
      }
      c.restore();
      c.drawPath(path, metal..style = PaintingStyle.stroke..strokeWidth = 1.6);
      metal.style = PaintingStyle.fill;
      c.drawLine(Offset(l + 1.6, 46), Offset(l * .9 + 1.6, 84), lineOf(Colors.white, .6, .5));
    }
    _glowAt(const Offset(0, 76), 22);
    _solid(outline(const [Offset(-22, 94), Offset(22, 94), Offset(28, 100), Offset(20, 106.5), Offset(-20, 106.5), Offset(-28, 100)]));
    c.drawLine(const Offset(-26, 99.6), const Offset(26, 99.6), lineOf(shine, .9, .9));
    for (var i = -3; i <= 3; i++) {
      c.drawCircle(Offset(i * 5.6, 103.2), 1, fillOf(shade));
    }
    _solid(outline((Pen(-11, 106.5)..l(11, 106.5)..q(8, 113, 0, 117)..q(-8, 113, -11, 106.5)).pts));
    c.drawCircle(const Offset(0, 118.6), 2.3, fillOf(shine));
  }

  void _glowAt(Offset o, double r) {
    c.drawOval(Rect.fromCenter(center: o, width: r * 2, height: r * 2.4), pool(o, r, [core.withValues(alpha: .98), flame.withValues(alpha: .55), flame.withValues(alpha: 0)], const [0, .36, 1]));
    c.drawPath(outline((Pen(o.dx, o.dy + 7)..c(o.dx - 4, o.dy + 4, o.dx - 1.2, o.dy - 4, o.dx, o.dy - 9)..c(o.dx + 1.6, o.dy - 4, o.dx + 4, o.dy + 4, o.dx, o.dy + 7)).pts), fillOf(const Color(0xfffffdf0)));
  }

  /// A brass drop cut with stars; the light comes out through them.
  void _pierced() {
    _ring();
    _solid(outline((Pen(-2.6, 9)..l(2.6, 9)..q(3, 14, 6.5, 16)..q(7, 19, 4, 21)..l(-4, 21)..q(-7, 19, -6.5, 16)..q(-3, 14, -2.6, 9)).pts));
    _solid(_dome(21, 42, 20, 4));
    final body = (Pen(-20, 45)..c(-27, 50, -27.5, 66, -24, 74)..c(-20, 86, -9, 96, -4, 102)..l(4, 102)..c(9, 96, 20, 86, 24, 74)..c(27.5, 66, 27, 50, 20, 45)).pts;
    _solid(outline(body));
    c.save();
    c.clipPath(outline(body));
    for (var row = 0; row < 6; row++) {
      final y = 52.0 + row * 8.2, hw = const [25.0, 26.2, 25.0, 20.5, 14.5, 8.5][row], n = const [7, 8, 7, 6, 5, 3][row];
      for (var i = 0; i < n; i++) {
        // Turned round the drop: narrow and closer near its sides.
        final a = (i + .5) / n * pi - pi / 2, x = hw * sin(a), k = cos(a) * .88 + .12, z = (row > 3 ? .72 : 1.0);
        final o = Offset(x, y);
        c.drawOval(Rect.fromCenter(center: o, width: 11 * k * z, height: 11 * z), pool(o, 6 * z, [flame.withValues(alpha: .75), flame.withValues(alpha: 0)]));
        for (var q = 0; q < 2; q++) {
          final star = [for (var j = 0; j < 4; j++) pol(Offset.zero, 3.4 * z, j * pi / 2 + q * pi / 4)];
          c.drawPath(outline(move(star, o, sx: k, sy: 1)), fillOf(core));
        }
        if (row.isEven) continue;
        c.drawCircle(Offset(hw * sin(a + pi / n / 2), y - 4.1), .8, fillOf(core, .95));
      }
    }
    c.restore();
    for (final (y, hw) in const [(43.5, 21.5), (75.5, 24.0)]) {
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, y), width: hw * 2, height: 4), const Radius.circular(2));
      if (y > 60) continue;
      c.drawRRect(r, band);
      c.drawRRect(r, lineOf(lerp(shade, Colors.black, .3), .7, .8));
    }
    for (var i = -2; i <= 2; i++) {
      final a = i * .52, o = Offset(17.5 * sin(a), 35);
      c.drawPath(outline(move(const [Offset(0, -4), Offset(2, 1), Offset(0, 3), Offset(-2, 1)], o, sx: cos(a), sy: 1)), fillOf(core, .95));
    }
    _solid(outline((Pen(-5, 101)..l(5, 101)..q(5.6, 105, 2.4, 107)..q(4.6, 112, 0, 118)..q(-4.6, 112, -2.4, 107)..q(-5.6, 105, -5, 101)).pts));
    c.drawCircle(const Offset(0, 119), 1.7, fillOf(shine));
  }

  /// A Mamluk glass lamp on three chains, gilt and enamelled.
  void _lamp() {
    _ring();
    _solid(outline(const [Offset(-4, 9), Offset(4, 9), Offset(5, 14), Offset(-5, 14)]));
    for (final x in [-19.0, 19.0, 0.0]) {
      c.drawLine(Offset(x * .2, 13), Offset(x, 63), lineOf(shade, 1.1));
      c.drawLine(Offset(x * .2, 13), Offset(x, 63), lineOf(shine, .55));
    }
    final g = glass[0], e = glass[2];
    // Flared mouth, waist, round belly, foot.
    final body = (Pen(-20, 40)..c(-17, 50, -11, 55, -11.5, 60)..c(-25, 63, -29, 74, -25, 85)..c(-22, 94, -12, 99, -8, 101)..l(8, 101)..c(12, 99, 22, 94, 25, 85)..c(29, 74, 25, 63, 11.5, 60)..c(11, 55, 17, 50, 20, 40)).pts, path = outline(body);
    c.drawPath(path, ramp(const Offset(-27, 0), const Offset(27, 0), [lerp(g, shade, .45), lerp(g, core, .35), lerp(g, core, .62), lerp(g, flame, .42), lerp(g, shade, .4)], const [0, .25, .5, .76, 1]));
    c.save();
    c.clipPath(path);
    c.drawCircle(const Offset(0, 80), 30, pool(const Offset(0, 80), 30, [core.withValues(alpha: .95), flame.withValues(alpha: .55), flame.withValues(alpha: 0)], const [0, .4, 1]));
    c.drawCircle(const Offset(0, 48), 16, pool(const Offset(0, 48), 16, [core.withValues(alpha: .6), flame.withValues(alpha: 0)]));
    // Gilt lines follow the round of the glass.
    for (final (y, hw, k) in const [(44.0, 19.0, 3.2), (52.0, 14.0, 2.4), (59.5, 12.0, 2.2), (68.0, 24.0, 4.2), (88.0, 23.0, 4.0), (96.0, 14.0, 2.4)]) {
      final r = Rect.fromCenter(center: Offset(0, y), width: hw * 2.1, height: k * 2);
      c.drawArc(r, 0, pi, false, lineOf(e, 2.1, .95));
      c.drawArc(r.shift(const Offset(0, -1.5)), 0, pi, false, lineOf(shine, .7));
      c.drawArc(r.shift(const Offset(0, 1.5)), 0, pi, false, lineOf(shine, .7));
    }
    // Enamel roundels between them.
    for (var i = -2; i <= 2; i++) {
      final a = i * .62, o = Offset(26 * sin(a), 79.5 + 1.6 * cos(a)), k = cos(a) * .9 + .1;
      c.drawOval(Rect.fromCenter(center: o, width: 11 * k, height: 11), fillOf(e));
      c.drawOval(Rect.fromCenter(center: o, width: 11 * k, height: 11), lineOf(shine, .8));
      for (var j = 0; j < 5; j++) {
        final p = pol(Offset.zero, 2.6, j * 2 * pi / 5 - pi / 2);
        c.drawOval(Rect.fromCenter(center: o + Offset(p.dx * k, p.dy), width: 2.7 * k, height: 2.7), fillOf(core));
      }
      c.drawOval(Rect.fromCenter(center: o, width: 2.2 * k, height: 2.2), fillOf(glass[1]));
    }
    c.drawPath((Path()..moveTo(-15, 43)..cubicTo(-12, 51, -9, 54, -8.6, 59)), lineOf(Colors.white, 1.3, .7));
    c.drawPath((Path()..moveTo(-20, 68)..cubicTo(-23, 74, -22, 82, -18, 88)), lineOf(Colors.white, 1.6, .7));
    c.restore();
    c.drawPath(path, lineOf(lerp(g, shade, .6), .9));
    c.drawOval(Rect.fromCenter(center: const Offset(0, 40), width: 40, height: 7), fillOf(lerp(g, core, .7), .9));
    c.drawOval(Rect.fromCenter(center: const Offset(0, 40), width: 40, height: 7), lineOf(shine, 1.1));
    for (final x in [-24.5, 24.5]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 68), width: 5, height: 7), lineOf(brass, 1.4));
    }
    _solid(outline(const [Offset(-8, 101), Offset(8, 101), Offset(12.5, 108), Offset(-12.5, 108)]));
    c.drawOval(Rect.fromCenter(center: const Offset(0, 108), width: 25, height: 4), band);
    c.drawCircle(const Offset(0, 112.5), 2, fillOf(shine));
    c.drawCircle(const Offset(0, 117), 1.4, fillOf(shine));
  }
}
