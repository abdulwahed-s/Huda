import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'craft.dart';
import 'fit.dart';
import 'palette.dart';

/// Cut and glazed mosaic: a tiled foot to a polished lime wall, as in the
/// houses of Fez. Sixteen-fold roses, with an eight-fold star between each
/// four, laid out by the makers' own rule: from the middle of every side of
/// a hidden grid of polygons two lines leave at the same angle, and the
/// pieces are what lies between the lines.
///
/// mat: strap, five glazes, the darkest glaze, grout.
class Zellige {
  Zellige(this.c, this.s, this.m, this.fit);
  final Canvas c;
  final Size s;
  final Palette m;
  final Fit fit;
  double get w => s.width;
  double get h => s.height;
  late final Color strap = m.mat[0], black = m.mat[6], grout = m.mat[7];
  Color g(int i) => m.mat[i];
  static const light = Offset(-.55, -.83);
  static const _angle = 67.5 * pi / 180;

  void paint() {
    _wall();
    final foot = h - fit.art;
    if (fit.tight) {
      _mosaic(Rect.fromLTRB(0, foot, w, h), Offset(w / 2, foot + fit.art / 2 + 1), 49);
      _mosaic(Rect.fromLTRB(0, 0, w, 12.4), Offset(w / 2, -1), 34);
      _rail(foot, 2.6);
      _rail(13.4, 2.1);
      _merlons(foot - 1.3, 7.6, 9.8);
    } else {
      final l = fit.story ? 150.0 : 128.0;
      _mosaic(Rect.fromLTRB(0, foot, w, h), Offset(w / 2, foot + l * .5 + 3), l);
      _mosaic(Rect.fromLTRB(0, 0, w, fit.story ? 74 : h < 400 ? 13.5 : 17), Offset(w / 2, fit.story ? 17 : -1), fit.story ? 128 : h < 400 ? 36 : 44);
      _rail(foot, 3.6);
      _rail(fit.story ? 75 : h < 400 ? 14.5 : 18, h < 400 ? 2.2 : 2.6);
      _merlons(foot - 1.8, 11.6, 15.2);
    }
    // The tiles stand a little proud of the wall and catch its light.
    grain(c, s, Colors.black, Colors.white, a: .05, per: .012);
  }

  /// Lime plaster rubbed with a stone until it shines, never quite even.
  void _wall() {
    c.drawRect(Offset.zero & s, ramp(Offset.zero, Offset(w * .8, h), [lerp(m.base, m.light, m.dark ? .10 : .55), m.base, lerp(m.base, m.edge, .75)], const [0, .45, 1]));
    final r = Random(31);
    for (var i = 0; i < 13; i++) {
      final p = Offset(r.nextDouble() * w, r.nextDouble() * h), k = 46 + 70 * r.nextDouble();
      final tone = i.isEven ? lerp(m.base, m.light, m.dark ? .16 : .9) : lerp(m.base, m.edge, .9);
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(r.nextDouble() * 3);
      c.scale(1, .42);
      c.drawCircle(Offset.zero, k, pool(Offset.zero, k, [tone.withValues(alpha: .34), tone.withValues(alpha: 0)]));
      c.restore();
    }
  }

  void _rail(double y, double k) {
    final r = Rect.fromLTWH(0, y - k / 2, w, k);
    c.drawRect(r.shift(const Offset(0, 1.4)), soft(Colors.black, .35, 1.4));
    c.drawRect(r, ramp(r.topLeft, r.bottomLeft, [lerp(strap, Colors.white, .5), strap, lerp(strap, grout, .5)]));
  }

  /// The stepped crest every tiled foot ends in.
  void _merlons(double y, double tall, double wide) {
    final n = (w / wide).round() | 1, k = w / n, u = k / 10, v = tall / 5;
    final dark = Mesh(), all = <Pts>[];
    for (var i = -1; i <= n; i++) {
      final x = (i + .5) * k;
      final p = [
        for (final (a, b) in const [(-4.6, 0.0), (-4.6, 1.0), (-3.2, 1.0), (-3.2, 2.2), (-1.9, 2.2), (-1.9, 3.5), (-.75, 3.5), (0.0, 5.0), (.75, 3.5), (1.9, 3.5), (1.9, 2.2), (3.2, 2.2), (3.2, 1.0), (4.6, 1.0), (4.6, 0.0)]) Offset(x + a * u, y - b * v),
      ];
      all.add(p);
    }
    c.drawPath(outlines(all).shift(const Offset(.9, 1.2)), soft(Colors.black, .30, .9));
    c.drawPath(outlines(all), fillOf(black));
    for (final (i, p) in all.indexed) {
      dark.bevel(p, tall * .10, lerp(black, Colors.white, .75), Colors.black, power: .75);
      // A chip of colour set in each.
      final o = Offset(p[7].dx, y - 1.85 * v);
      dark.fan([o + Offset(0, -1.35 * v), o + Offset(1.9 * u, 0), o + Offset(0, 1.35 * v), o + Offset(-1.9 * u, 0)], argb(lerp(g(i.isEven ? 1 : 3), Colors.white, .35)), argb(g(i.isEven ? 1 : 3)));
    }
    dark.draw(c);
  }

  /// Every piece whose polygon touches [clip], from a rose at [at].
  void _mosaic(Rect clip, Offset at, double l) {
    c.save();
    c.clipRect(clip);
    c.drawRect(clip, fillOf(grout));
    final e = l * tan(pi / 16), a = l / 2, mesh = Mesh(), straps = <Offset>[], r = Random(9);
    final fine = l < 90;
    final corners = <(int, int), (Offset, List<Offset>)>{};
    final gap = fine ? .28 : .45;

    // One piece of glaze: no two fired quite alike, thicker in the middle.
    void piece(Pts p, Color glaze) {
      if (!p.any((q) => clip.inflate(2).contains(q))) return;
      final v = r.nextDouble(), body = v < .5 ? lerp(glaze, Colors.black, .20 * (.5 - v) * 2) : lerp(glaze, Colors.white, .15 * (v - .5) * 2);
      final q = inset(p, gap), o = centre(q);
      mesh.shade(q, (z) {
        final d = z - o, k = d.distance < .01 ? 0.0 : (d.dx * light.dx + d.dy * light.dy) / d.distance;
        return argb(d.distance < .01 ? lerp(body, Colors.white, .10) : k > 0 ? lerp(body, Colors.white, .24 * k) : lerp(body, Colors.black, -.20 * k));
      }, o);
      if (!fine) mesh.bevel(q, .8, Colors.white, Colors.black, power: .5);
    }

    /// Lines from the sides of a polygon; returns the sides' middles and the
    /// places where neighbouring lines meet.
    (Pts, Pts) cast(Pts v) {
      final n = v.length, mid = <Offset>[], meet = <Offset>[];
      final o = centre(v);
      Offset inward(int i, double side) {
        final d = (v[(i + 1) % n] - v[i]) / (v[(i + 1) % n] - v[i]).distance;
        var k = Offset(-d.dy, d.dx);
        if ((o - v[i]).dx * k.dx + (o - v[i]).dy * k.dy < 0) k = -k;
        return d * (cos(_angle) * side) + k * sin(_angle);
      }
      for (var i = 0; i < n; i++) {
        mid.add((v[i] + v[(i + 1) % n]) / 2);
      }
      for (var i = 0; i < n; i++) {
        final j = (i + 1) % n, p = mid[i], d = inward(i, 1), q = mid[j], f = inward(j, -1);
        final x = d.dx * f.dy - d.dy * f.dx, t = ((q.dx - p.dx) * f.dy - (q.dy - p.dy) * f.dx) / x, z = p + d * t;
        meet.add(z);
        straps..add(p)..add(z)..add(z)..add(q);
        // The same corner reached from another polygon differs by a hair.
        final kx = (v[j].dx / 2).round(), ky = (v[j].dy / 2).round();
        (Offset, List<Offset>)? hold;
        for (var u = -1; u <= 1 && hold == null; u++) {
          for (var t = -1; t <= 1 && hold == null; t++) {
            final near = corners[(kx + u, ky + t)];
            if (near != null && (near.$1 - v[j]).distance < .8) hold = near;
          }
        }
        hold ??= corners[(kx, ky)] = (v[j], []);
        for (final add in [p, z, q]) {
          if (!hold.$2.any((b) => (b - add).distance < .3)) hold.$2.add(add);
        }
      }
      return (mid, meet);
    }

    /// Rings of kites closing on a star.
    void rose(Offset o, Pts mid, Pts meet, List<double> rings, List<Color> colors) {
      final n = mid.length;
      var tips = mid, low = meet, back = true;
      for (final (i, k) in rings.indexed) {
        final from = i.isEven ? mid : meet, next = [for (final p in from) o + (p - o) / (p - o).distance * k];
        for (var j = 0; j < n; j++) {
          final a = low[j], b = low[(j + (back ? n - 1 : 1)) % n];
          piece([tips[j], a, next[j], b], colors[i]);
        }
        tips = low;
        low = next;
        back = !back;
      }
      // tips and low now alternate round the core.
      final core = [...tips, ...low]..sort((p, q) => (p - o).direction.compareTo((q - o).direction));
      piece(core, colors.last);
    }

    final ni = (w / l).ceil() + 1;
    for (var i = -ni; i <= ni; i++) {
      for (var j = -2; j <= (h / l).ceil() + 1; j++) {
        final o = at + Offset(i * l, j * l), box = Rect.fromCircle(center: o, radius: l * .72);
        if (!box.overlaps(clip) && !box.shift(Offset(a, a)).overlaps(clip)) continue;
        final (mid, meet) = cast([for (var k = 0; k < 16; k++) pol(o, a / cos(pi / 16), (k - .5) * pi / 8)]);
        final odd = (i + j).isOdd;
        rose(o, mid, meet, [a * .50, a * .355, a * .235], [g(odd ? 2 : 1), black, g(odd ? 1 : 3), g(3)]);
        final hub = [for (var k = 0; k < 16; k++) pol(o, a * (k.isEven ? .165 : .118), k * pi / 8)];
        piece(hub, g(odd ? 3 : 2));
        // The octagon between four roses, and its four small triangles.
        final f = o + Offset(a, a), p = .3827 * e, q = 1.0898 * e;
        final (om, ox) = cast([f + Offset(q, -p), f + Offset(q, p), f + Offset(p, q), f + Offset(-p, q), f + Offset(-q, p), f + Offset(-q, -p), f + Offset(-p, -q), f + Offset(p, -q)]);
        rose(f, om, ox, [e * .52], [g(4), strap]);
        piece([for (var k = 0; k < 16; k++) pol(f, e * (k.isEven ? .40 : .30), k * pi / 8 + pi / 8)], g(1));
        for (var k = 0; k < 4; k++) {
          final t = k * pi / 2;
          Offset turn(double x, double y) => f + Offset(x * cos(t) - y * sin(t), x * sin(t) + y * cos(t));
          final (tm, tx) = cast([turn(-p, q), turn(p, q), turn(0, a - e / 2)]);
          piece([tm[0], tx[0], tm[1], tx[1], tm[2], tx[2]], g(3));
        }
      }
    }
    for (final (o, pts) in corners.values) {
      if (pts.length < 5) continue;
      pts.sort((p, q) => (p - o).direction.compareTo((q - o).direction));
      // Next to a side shared by two roses, or by the octagon.
      final d = o - at, near = min((d.dx / a - (d.dx / a).round()).abs(), (d.dy / a - (d.dy / a).round()).abs());
      piece(pts, near < .02 ? g(5) : g(2));
    }
    mesh.draw(c);
    lines(c, straps, lineOf(grout, l * .030 + .8, .85));
    lines(c, straps, lineOf(strap, l * .030));
    if (!fine) lines(c, [for (final p in straps) p + const Offset(-.4, -.5)], lineOf(Colors.white, .5, .55));
    // Light slides over the glaze.
    c.drawRect(clip, ramp(Offset(clip.left, clip.top), Offset(clip.right, clip.bottom), [Colors.white.withValues(alpha: .20), Colors.white.withValues(alpha: 0), Colors.black.withValues(alpha: .03), Colors.black.withValues(alpha: .22)], const [0, .38, .6, 1]));
    c.restore();
  }
}
