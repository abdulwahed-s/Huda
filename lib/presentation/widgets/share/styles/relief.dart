import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'craft.dart';
import 'fit.dart';
import 'palette.dart';

/// Carved stucco: a many-lobed arch on slender columns, its stones carved
/// and plain in turn, with one light from above on the reading side.
///
/// mat: stone, second stone, ground behind the carving, shade, shine.
class Relief {
  Relief(this.c, this.s, this.m, this.fit);
  final Canvas c;
  final Size s;
  final Palette m;
  final Fit fit;
  static const light = Offset(-.55, -.83);
  late final Color stone = m.mat[0], other = m.mat[1], ground = m.mat[2], shade = m.mat[3], shine = m.mat[4];

  double get w => s.width;
  double get h => s.height;
  bool get tight => fit.tight;

  /// A square has a lower, broader arch, clear of the title.
  bool get flat => !tight && h < 400;
  late final double side = tight ? 10.4 : 24.4;
  late final double apex = fit.art; // y of the crown of the opening
  late final double rise = tight ? 74 : flat ? 88 : 122;
  late final double sill = h - (tight ? 15 : fit.story ? 84 : 20);
  late final double ring = tight ? 19 : 31;
  double get spring => apex + rise;

  // The opening's edge, from the left spring over the crown to the right one,
  // evenly spaced; and which way is out.
  static const _n = 400;
  late final Pts edge = () {
    final k = 2 / (tight ? 2.9 : flat ? 2.7 : 2.45), a = w / 2 - side, raw = <Offset>[];
    for (var i = 0; i <= 1600; i++) {
      final t = pi - pi * i / 1600, x = cos(t), y = sin(t);
      raw.add(Offset(w / 2 + a * x.sign * pow(x.abs(), k), spring - rise * pow(y.abs(), k)));
    }
    final len = <double>[0];
    for (var i = 1; i < raw.length; i++) {
      len.add(len.last + (raw[i] - raw[i - 1]).distance);
    }
    final out = <Offset>[];
    var j = 0;
    for (var i = 0; i <= _n; i++) {
      final d = len.last * i / _n;
      while (j < len.length - 2 && len[j + 1] < d) {
        j++;
      }
      out.add(Offset.lerp(raw[j], raw[j + 1], ((d - len[j]) / max(1e-6, len[j + 1] - len[j])).clamp(0, 1))!);
    }
    _length = len.last;
    return out;
  }();
  double _length = 0;

  /// How thick the ring is along the arch. In the small form it is full at
  /// the crown and thins to the columns, as when the outer curve is struck
  /// from a higher centre: the sides stay free for the words.
  double _fat(double u) => tight ? .36 + .64 * pow(sin(pi * u.clamp(0.0, 1.0)), .8) : 1;

  /// The place at [u] (0 to 1) along the edge, [d] outside it.
  Offset at(double u, double d) {
    d *= _fat(u);
    final x = (u * _n).clamp(0.0, _n.toDouble()), i = min(_n - 1, x.floor());
    final p = Offset.lerp(edge[i], edge[i + 1], x - i)!;
    final a = edge[max(0, i - 3)], b = edge[min(_n, i + 4)], v = b - a;
    return p + Offset(v.dy, -v.dx) / max(1e-6, v.distance) * d;
  }

  late final int lobes = () {
    edge;
    final n = (_length / (tight ? 23 : 31)).round();
    return n.isOdd ? n : n + 1;
  }();

  /// The lobed line, [d] outside the plain edge; [deep] is how far each lobe goes.
  Pts lobed(double d, double deep) => [
    for (var i = 0; i < lobes; i++)
      for (var k = 0; k < 12; k++) at((i + k / 12) / lobes, d + deep * pow(sin(pi * k / 12), .62)),
    at(1, d),
  ];

  Pts opening(double d, double deep) => [Offset(side - d, sill), ...lobed(d, deep), Offset(w - side + d, sill)];

  void paint() {
    _wall();
    _field();
    _spandrels();
    _stones();
    _columns();
    grain(c, s, shade, shine, a: m.dark ? .10 : .13, per: .014);
  }

  void _wall() {
    c.drawRect(Offset.zero & s, ramp(Offset.zero, Offset(w * .7, h), [lerp(stone, shine, .5), stone, lerp(stone, shade, .20)]));
  }

  void _field() {
    final deep = tight ? 7.0 : 10.0, o = opening(0, deep), path = outline(o);
    c.drawPath(path, ramp(Offset(0, apex), Offset(w * .55, h), [m.edge, m.base, m.base, lerp(m.base, m.light, m.dark ? .06 : .6)], const [0, .25, .7, 1]));
    c.save();
    c.clipPath(path);
    // The wall is thick: its lobes throw their shadow on the smooth plaster.
    final off = tight ? const Offset(1.6, 7) : const Offset(4, 13);
    final hole = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & s).inflate(40))
      ..addPolygon([for (final p in o) p + off], true);
    c.drawPath(hole, soft(shade, m.dark ? .55 : .30, tight ? 1.2 : 2.4));
    c.drawPath(hole, soft(shade, m.dark ? .35 : .22, .9));
    c.restore();
  }

  /// A curling leaf along its own bent spine: scalloped outside, plain inside.
  static Pts leaf(double long, double wide, double from, double curl, {int teeth = 3}) {
    const n = 18;
    final a = <Offset>[], b = <Offset>[];
    var p = Offset.zero;
    for (var i = 0; i <= n; i++) {
      final t = i / n, dir = from + curl * t * t;
      final v = Offset(cos(dir), sin(dir)), r = Offset(-v.dy, v.dx) * (curl < 0 ? 1 : -1);
      final body = wide * pow(sin(pi * pow(t, .62)), .8);
      a.add(p + r * (body * (.72 + .38 * sin(pi * teeth * t).abs())));
      b.add(p - r * (body * .42));
      p += v * (long / n);
    }
    return [...a, ...b.reversed];
  }

  static final _drop = (Pen(0, 0)..c(-.62, -.35, -.42, -.85, 0, -1.2)..c(.42, -.85, .62, -.35, 0, 0)).pts;

  /// Raises [shapes] out of the ground: shadow, body, rounded edge, a cut vein.
  void _raise(List<Pts> shapes, Color body, {double w = 1.5, double drop = 1.4, List<Pts> veins = const []}) {
    final path = outlines(shapes);
    c.drawPath(path.shift(Offset(drop * .75, drop)), fillOf(shade, .62));
    c.drawPath(path.shift(Offset(drop * .35, drop * .45)), fillOf(shade, .55));
    c.drawPath(path, fillOf(body));
    final mesh = Mesh();
    for (final p in shapes) {
      mesh.bevel(p, w, shine, shade, from: light, power: .95);
    }
    mesh.draw(c);
    if (veins.isNotEmpty) {
      final v = Path();
      for (final p in veins) {
        v.addPolygon(p, false);
      }
      c.drawPath(v.shift(const Offset(.35, .45)), lineOf(shine, .45, .7));
      c.drawPath(v, lineOf(shade, .55, .62));
    }
  }

  void _stones() {
    final deep = tight ? 7.0 : 10.0, lip = deep + (tight ? 2 : 3), top = lip + ring;
    // A dark seat for the whole ring, then each stone on it.
    final seat = [...[for (var i = 0; i <= 160; i++) at(i / 160, top + 1.2)], ...lobed(0, deep).reversed];
    c.drawPath(outline(seat).shift(const Offset(1.6, 2.6)), soft(shade, .5, 2.2));
    c.drawPath(outline(seat), fillOf(lerp(ground, shade, .5)));
    final mesh = Mesh(), carved = <Pts>[], veins = <Pts>[], eyes = Path();
    for (var i = 0; i < lobes; i++) {
      final a = i / lobes, b = (i + 1) / lobes, g = .8 / _length;
      final plain = i.isOdd == (lobes ~/ 2).isOdd ? false : true;
      final stoneShape = <Offset>[
        for (var k = 0; k <= 6; k++) at(a + g + (b - a - 2 * g) * k / 6, top),
        for (var k = 12; k >= 0; k--) at(a + g + (b - a - 2 * g) * k / 12, .6 + deep * pow(sin(pi * k / 12), .62)),
      ];
      final body = plain ? other : stone, mid = at((a + b) / 2, lip + ring / 2);
      final v = at((a + b) / 2, top) - at((a + b) / 2, 0), face = (v.dx * light.dx + v.dy * light.dy) / v.distance;
      final lit = face >= 0 ? lerp(body, shine, .22 * face) : lerp(body, shade, -.28 * face);
      mesh.shade(stoneShape, (p) => argb(lerp(lit, p.dy < mid.dy ? shine : shade, .10 * ((p - mid).distance / ring).clamp(0, 1))), mid);
      mesh.bevel(stoneShape, tight ? 1.1 : 1.7, shine, shade, power: .9);
      if (!plain) {
        // A little plant fills the stone, bent to the arch.
        final hw = (b - a) * _length / 2 - (tight ? 1.8 : 2.6), hh = ring - (tight ? 2.6 : 4);
        Offset put(Offset q) => at((a + b) / 2 + q.dx * hw / _length, lip - (tight ? 1.4 : 1) + 1.5 - q.dy * hh);
        final frame = [for (final q in const [Offset(-1, .02), Offset(-1, -1), Offset(-.5, -1), Offset(0, -1), Offset(.5, -1), Offset(1, -1), Offset(1, .02), Offset(.45, .12), Offset(0, .15), Offset(-.45, .12)]) put(q)];
        eyes.addPolygon(frame, true);
        for (final side in [-1.0, 1.0]) {
          Pts warp(Pts p, Offset o) => [for (final q in p) put(Offset((o.dx + q.dx) * side, o.dy + q.dy))];
          final low = warp(leaf(1.05, .20, -.35, -2.5), const Offset(.04, .02));
          final up = warp(leaf(.92, .17, -1.15, 2.1), const Offset(.05, -.34));
          carved..add(low)..add(up);
          if (!tight) veins..add([for (var k = 2; k < 15; k++) Offset.lerp(low[k], low[low.length - 1 - k], .55)!])..add([for (var k = 2; k < 15; k++) Offset.lerp(up[k], up[up.length - 1 - k], .55)!]);
        }
        carved
          ..add([for (final q in _drop) put(Offset(q.dx * .5, -.52 + q.dy * .36))])
          ..add([for (final q in _drop) put(Offset(q.dx * .34, .06 + q.dy * .34))]);
      }
    }
    mesh.draw(c);
    c.drawPath(eyes, fillOf(ground));
    final sunk = Mesh();
    c.drawPath(eyes, lineOf(shade, .5, .6));
    sunk.draw(c);
    _raise(carved, lerp(stone, shine, .28), w: tight ? .8 : 1.25, drop: tight ? .8 : 1.25, veins: veins);
    // A raised roll closes the ring outside.
    final roll = [for (var i = 0; i <= 160; i++) at(i / 160, top)], over = [for (var i = 0; i <= 160; i++) at(i / 160, top + (tight ? 2.4 : 3.6))];
    final body = [...roll, ...over.reversed];
    c.drawPath(outline(body).shift(const Offset(.9, 1.5)), soft(shade, .45, 1));
    c.drawPath(outline(body), fillOf(lerp(stone, shine, .3)));
    (Mesh()..bevel(body, tight ? 1.1 : 1.7, shine, shade)).draw(c);
  }

  void _spandrels() {
    final deep = tight ? 7.0 : 10.0, top = deep + (tight ? 2 : 3) + ring + (tight ? 2.4 : 3.6);
    final f = tight ? 3.0 : 5.0;
    for (final right in [false, true]) {
      c.save();
      if (right) {
        c.translate(w, 0);
        c.scale(-1, 1);
      }
      // Light still comes from the same side on the far half.
      final from = right ? Offset(-light.dx, light.dy) : light;
      final zone = [Offset(f, f), Offset(w / 2 + 1, f), for (var i = 100; i >= 0; i--) if (at(i / 200, top).dx > f) at(i / 200, top), Offset(f, spring)];
      final path = outline(zone);
      c.drawPath(path, fillOf(ground));
      c.save();
      c.clipPath(path);
      final size = (at(.25, top) - Offset(f, f)).distance;
      _vine(size, f, from);
      c.restore();
      c.drawPath(path.shift(Offset(from.dx * -.6, .6)), lineOf(shine, .8, .8));
      c.drawPath(path, lineOf(shade, .7, .55));
      c.restore();
    }
  }

  void _vine(double size, double f, Offset from) {
    final shapes = <Pts>[], veins = <Pts>[], stems = <Pts>[];
    void spiral(Offset o, double r, double start, double turns, bool left) {
      final spine = <Offset>[];
      final n = (26 * turns).round();
      for (var i = 0; i <= n; i++) {
        final t = i / n;
        spine.add(pol(o, r * (1 - .80 * t), start + (left ? -1 : 1) * turns * 2 * pi * t));
      }
      final a = <Offset>[], b = <Offset>[];
      for (var i = 0; i <= n; i++) {
        final v = spine[min(n, i + 1)] - spine[max(0, i - 1)], u = Offset(-v.dy, v.dx) / v.distance, k = r * .045 * (1 - .35 * i / n);
        a.add(spine[i] + u * k);
        b.add(spine[i] - u * k);
      }
      stems.add([...a, ...b.reversed]);
      for (var i = 2; i < n - 3; i += 5) {
        final t = i / n, v = spine[i + 1] - spine[i], dir = atan2(v.dy, v.dx), k = r * (.62 - .28 * t);
        final outer = (left ? 1.0 : -1.0);
        final p = move(leaf(k, k * .23, dir + outer * .55, outer * 2.1), spine[i]);
        shapes.add(p);
        veins.add([for (var j = 2; j < 15; j++) Offset.lerp(p[j], p[p.length - 1 - j], .55)!]);
        if (i.isEven) shapes.add(move(leaf(k * .55, k * .17, dir - outer * .5, -outer * 2.4), spine[i + 2]));
      }
      // A five-petal flower at its heart.
      for (var j = 0; j < 5; j++) {
        shapes.add(move(_drop, pol(o, r * .02, j * 2 * pi / 5), turn: j * 2 * pi / 5, sx: r * .21));
      }
    }
    final k = size * .56;
    spiral(Offset(f + k * .95, f + k * .88), k * .80, pi * .35, 1.55, true);
    spiral(Offset(f + k * .55, f + k * 2.35), k * .50, -pi * .5, 1.35, false);
    spiral(Offset(f + k * 2.45, f + k * .48), k * .46, pi * .9, 1.35, true);
    spiral(Offset(f + k * 3.75, f + k * .28), k * .30, 0, 1.2, false);
    spiral(Offset(f + k * .34, f + k * 3.6), k * .32, -pi * .5, 1.2, true);
    final body = lerp(stone, shine, .2);
    final hold = [...stems, ...shapes], path = outlines(hold);
    c.drawPath(path.shift(Offset(from.dx * -2, 1.5)), fillOf(shade, .6));
    c.drawPath(outlines(stems), fillOf(body));
    (Mesh()..let((e) => stems.forEach((p) => e.bevel(p, .8, shine, shade, from: from)))).draw(c);
    c.drawPath(outlines(shapes).shift(Offset(from.dx * -1.1, .9)), fillOf(shade, .55));
    c.drawPath(outlines(shapes), fillOf(body));
    (Mesh()..let((e) => shapes.forEach((p) => e.bevel(p, tight ? .8 : 1.3, shine, shade, from: from)))).draw(c);
    final v = Path();
    for (final p in veins) {
      v.addPolygon(p, false);
    }
    c.drawPath(v, lineOf(shade, .5, .55));
  }

  void _columns() {
    final r = tight ? 2.7 : 4.9, cap = tight ? 14.0 : 28.0, foot = tight ? 8.0 : 15.0;
    final cube = tight ? 1.35 : 1.75, bell = tight ? 1.22 : 1.5;
    for (final right in [false, true]) {
      final x = right ? w - side + r + .5 : side - r - .5, d = right ? -1.0 : 1.0;
      // The jamb behind.
      final jamb = right ? Rect.fromLTRB(w - side, spring, w, sill) : Rect.fromLTRB(0, spring, side, sill);
      c.drawRect(jamb, ramp(jamb.topLeft, jamb.topRight, right ? [lerp(stone, shade, .22), lerp(stone, shade, .1)] : [stone, lerp(stone, shade, .28)]));
      _band(Rect.fromLTRB(right ? w - side + 2 * r + (tight ? 2.5 : 3) : (tight ? 2.0 : 4.0), spring + cap * .62, right ? w - (tight ? 2.0 : 4.0) : side - 2 * r - (tight ? 2.5 : 3), sill - foot * .6));
      // Its shadow on the jamb, then the shaft.
      final shaft = Rect.fromLTRB(x - r * .8, spring + cap - 2, x + r * .8, sill - foot + 2);
      c.drawRect(shaft.shift(Offset(right ? (tight ? 1.8 : 3.2) : -1.5, 1)), soft(shade, .5, tight ? 1.2 : 2));
      c.drawRect(shaft, ramp(shaft.topLeft, shaft.topRight, [lerp(other, shade, .25), lerp(other, shine, .75), lerp(other, shine, .2), lerp(other, shade, .35), lerp(other, shade, .75), lerp(other, shade, .5)], const [0, .22, .42, .66, .92, 1]));
      void drum(double y, double k, double hw, Color body) {
        final box = Rect.fromLTRB(x - hw, y, x + hw, y + k);
        c.drawRRect(RRect.fromRectAndRadius(box.shift(const Offset(.6, 1)), Radius.circular(k * .4)), fillOf(shade, .5));
        c.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(k * .4)), ramp(box.topLeft, box.topRight, [lerp(body, shade, .2), lerp(body, shine, .8), body, lerp(body, shade, .6)], const [0, .25, .55, 1]));
      }
      drum(spring + cap - 1, tight ? 2 : 2.8, r, stone);
      drum(spring + cap + (tight ? 2 : 3), tight ? 1.4 : 1.8, r * .92, stone);
      // The capital: a cup of leaves under a cube.
      final y = spring + cap - 1, cup = (Pen(x - r * .85, y)..c(x - r * .9, y - cap * .3, x - r * bell, y - cap * .35, x - r * bell, y - cap * .55)..l(x + r * bell, y - cap * .55)..c(x + r * bell, y - cap * .35, x + r * .9, y - cap * .3, x + r * .85, y)).pts;
      c.drawPath(outline(cup).shift(const Offset(1.2, 1.4)), soft(shade, .5, 1.2));
      c.drawPath(outline(cup), ramp(Offset(x - r * 1.5, 0), Offset(x + r * 1.5, 0), [lerp(stone, shade, .15), lerp(stone, shine, .7), stone, lerp(stone, shade, .55)], const [0, .28, .55, 1]));
      final leaves = <Pts>[for (var i = -1; i <= 1; i++) move(_drop, Offset(x + i * r * .82, y - .5), sx: r * .42, sy: cap * .33)];
      _raise(leaves, lerp(stone, shine, .2), w: .8, drop: .8);
      final block = Rect.fromLTRB(x - r * cube, spring - .5, x + r * cube, y - cap * .52);
      c.drawRect(block.shift(const Offset(1, 1.6)), soft(shade, .55, 1.2));
      c.drawRect(block, ramp(block.topLeft, block.bottomRight, [lerp(stone, shine, .6), stone, lerp(stone, shade, .3)]));
      final box = [block.topLeft, block.topRight, block.bottomRight, block.bottomLeft];
      (Mesh()..bevel(box, 1.1, shine, shade)).draw(c);
      _raise([for (final i in [-1.0, 1.0]) move(leaf(r * 1.35, r * .3, -pi / 2 + i * .2, i * 2.6), Offset(x + i * .4, block.bottom - 1.2))], lerp(stone, shine, .3), w: .7, drop: .6);
      // Foot.
      drum(sill - foot, foot * .28, r * 1.02, stone);
      drum(sill - foot * .72, foot * .28, r * (tight ? 1.15 : 1.3), stone);
      c.drawRect(Rect.fromLTRB(x - r * cube, sill - foot * .42, x + r * cube, sill + .5), ramp(Offset(x - r * 1.7, 0), Offset(x + r * 1.7, 0), [lerp(stone, shine, .3), lerp(stone, shine, .5), lerp(stone, shade, .4)]));
      if (d == 0) break;
    }
    // The sill.
    final rest = Rect.fromLTRB(0, sill, w, h);
    c.drawRect(rest, ramp(rest.topLeft, rest.bottomLeft, [lerp(stone, shine, .5), stone, lerp(stone, shade, .25)]));
    c.drawRect(Rect.fromLTWH(0, sill, w, 1.1), fillOf(shine, .9));
    c.drawRect(Rect.fromLTWH(0, sill + 5, w, .9), fillOf(shade, .5));
    c.drawRect(Rect.fromLTWH(0, sill + 6, w, .8), fillOf(shine, .7));
  }

  /// A carved strip: a stem going up from side to side, a leaf in each bend.
  void _band(Rect r) {
    if (r.width < 3 || r.height < 20) return;
    c.drawRect(r, fillOf(ground));
    c.save();
    c.clipRect(r);
    final step = r.width * 1.5, n = (r.height / step).round(), dy = r.height / n, k = r.width;
    final shapes = <Pts>[], a = <Offset>[], b = <Offset>[];
    for (var i = 0; i <= n * 8; i++) {
      final t = i / 8, x = r.center.dx + sin(t * pi) * k * .22, y = r.bottom - t * dy;
      a.add(Offset(x - k * .045, y));
      b.add(Offset(x + k * .045, y));
    }
    shapes.add([...a, ...b.reversed]);
    for (var i = 0; i < n; i++) {
      final sgn = i.isEven ? 1.0 : -1.0, o = Offset(r.center.dx + sgn * k * .1, r.bottom - (i + .05) * dy);
      shapes
        ..add(move(leaf(k * 1.05, k * .19, -pi / 2 + sgn * .1, -sgn * 2.9), o))
        ..add(move(leaf(k * .6, k * .14, -pi / 2 + sgn * .9, -sgn * 1.9), o + Offset(sgn * k * .1, -dy * .1)));
    }
    _raise(shapes, lerp(stone, shine, .15), w: k * .07, drop: k * .07);
    c.restore();
    c.drawRect(r, lineOf(shade, .6, .6));
    c.drawLine(r.bottomLeft + const Offset(0, .7), r.bottomRight + const Offset(0, .7), lineOf(shine, .7, .8));
  }
}

extension Let<T> on T {
  void let(void Function(T) f) => f(this);
}
