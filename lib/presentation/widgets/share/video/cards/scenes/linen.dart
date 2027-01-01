import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// To my aunt: two roses from one branch are embroidered on linen, stitch by
/// stitch, with one thread that never breaks.
class LinenPage extends CardPage {
  LinenPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa8743c,
          gleam: 0xfff0d0,
          ink: 0x3f2226,
          accent: 0xa82a3c,
          sheet: [0xf8efdf, 0xeadbc2, 0xc7ae8c],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x3c2024,
    lit: 0xb3202f,
    glow: 0xffffff,
    glowAlpha: .8,
    second: 0x5b4038,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x3e2226, second: 0x64483e, accent: 0xa82536);
  @override
  (double, double) get coverRoom => (50, 430);
  @override
  (double, double) get ayahRoom => (44, 584);
  @override
  (double, double) get letterRoom => (46, 580);
  @override
  double get coverSize => 124;
  @override
  FilmNature get nature => around(NatureSound.page);

  double get _down => mix(mix(0, 130, rise), 116, back);
  static const _cx = 270.0, _cy = 712.0, _r = 212.0;

  static PixelField _weave(int light, int mid, int shade) => (n, x, y) {
    // Warp and weft, each thread a little different.
    final a = sin(x * 2.1) * .5 + .5,
        b = sin(y * 2.1) * .5 + .5,
        over = ((x * .334).floor() + (y * .334).floor()).isEven;
    final v =
        .46 +
        .30 * (over ? a : b) +
        .16 * (n.at(x * .05, y * 1.4) - .5) +
        .16 * (n.at(x * 1.4, y * .05) - .5) +
        .18 * (n.fbm(x * .006, y * .006, 4) - .5);
    return (
      Rgb.hex(shade)
          .mix(Rgb.hex(mid), smooth(.2, .5, v))
          .mix(Rgb.hex(light), smooth(.5, .85, v)),
      1,
    );
  };

  static (Rgb, double) _hoop(Noise n, double x, double y) {
    if (pow(x - _cx, 2) + pow(y - _cy, 2) > pow(_r + 1, 2)) {
      return (const Rgb(0, 0, 0), 0);
    }
    return _weave(0xfffaee, 0xf6ecd8, 0xdfcdb0)(n, x, y);
  }

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bakePixels(
        this,
        'cloth',
        box(-10, -150, 560, 1270),
        1.5,
        5,
        _weave(0xf6ead2, 0xe9d8b8, 0xcbb48e),
      ),
      bakePixels(
        this,
        'inside',
        box(_cx - _r - 4, _cy - _r - 4, _r * 2 + 8, _r * 2 + 8),
        2,
        6,
        _hoop,
      ),
      bake('folds', box(-10, -150, 560, 1270), _folds, 1),
      bake(
        'ring',
        box(_cx - _r - 30, _cy - _r - 56, _r * 2 + 60, _r * 2 + 90),
        _ring,
        2.2,
      ),
      bake('things', box(330, 880, 230, 230), _things, 2.4),
    ]);
  }

  void _folds() {
    Paint soft(int k, double w, double a) =>
        brush(k, w, a)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .45);
    for (final (f, k, w, a) in const [
      ('M -20 520 C 60 500 90 560 60 640', 0x8a6a44, 26.0, .22),
      ('M -20 540 C 50 526 74 570 44 640', 0xffffff, 18.0, .40),
      ('M 560 560 C 500 530 470 560 490 640', 0x8a6a44, 26.0, .20),
      ('M 560 582 C 512 554 488 576 506 640', 0xffffff, 18.0, .36),
      ('M 60 1110 C 90 1010 40 960 90 900', 0x8a6a44, 28.0, .22),
      ('M 84 1110 C 112 1010 62 970 108 912', 0xffffff, 18.0, .36),
      ('M -20 900 C 60 890 60 930 120 924', 0x8a6a44, 20.0, .16),
    ]) {
      c.drawPath(d(f), soft(k, w, a));
    }
  }

  void _ring() {
    c.drawCircle(
      p(_cx + 5, _cy + 10),
      _r + 6,
      brush(0x4a3018, 20, .42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    dot(_cx, _cy, _r + 8, 0, 0);
    oval(
      _cx,
      _cy,
      _r + 8,
      _r + 8,
      grad(_cx - _r, _cy - _r, _cx + _r, _cy + _r, const [
        0xf7dcac,
        0xd6a468,
        0x9a6a3c,
      ]),
      17,
    );
    oval(_cx, _cy, _r + 15.6, _r + 15.6, 0x7a4f2c, 1.2, .8);
    oval(_cx, _cy, _r + 12, _r + 12, 0xfff0cc, 1.6, .7);
    oval(_cx, _cy, _r - .4, _r - .4, 0x7a4f2c, 1.4, .8);
    oval(_cx, _cy, _r + 7, _r + 7, 0x8a5c34, 1.6, .7);
    // Its screw, on top.
    rect(
      _cx - 19,
      _cy - _r - 26,
      38,
      13,
      grad(0, _cy - _r - 26, 0, _cy - _r - 13, const [
        0xfff0cc,
        0xb98a50,
        0x7a5a30,
      ]),
    );
    rect(
      _cx - 6,
      _cy - _r - 42,
      12,
      34,
      grad(_cx - 6, 0, _cx + 6, 0, const [0xfff6de, 0xc99c5a, 0x8a6434]),
    );
    for (int i = 0; i < 6; i++) {
      line(
        _cx - 6,
        _cy - _r - 38 + i * 4.6,
        _cx + 6,
        _cy - _r - 39.6 + i * 4.6,
        0x6a4a24,
        1,
        .7,
      );
    }
  }

  void _things() {
    // A spool of the same red thread, and a pair of small scissors.
    shade(470, 988, 96, 26, .4, 7, 0x4a3018);
    place(466, 968, 1, -.12, () {
      rect(
        -30,
        -32,
        60,
        64,
        grad(-30, 0, 30, 0, const [0x7e1622, 0xd8384a, 0x8a1a28]),
      );
      for (int i = 0; i < 22; i++) {
        line(
          -30,
          -31 + i * 2.9,
          30,
          -32.4 + i * 2.9,
          i.isEven ? 0xff8a90 : 0x6a101c,
          .9,
          .5,
        );
      }
      for (final y in const [-40.0, 33.0]) {
        path(
          Path()..addRRect(
            RRect.fromRectAndRadius(
              box(-37, y, 74, 9),
              const Radius.circular(4),
            ),
          ),
          grad(-37, 0, 37, 0, const [0xb07c48, 0xf6dcae, 0xb07c48]),
        );
      }
    });
  }

  // ------------------------------------------------------------- the stitches

  static const _reds = [0x8e1626, 0xc4283c, 0xe85a62, 0xffa09a],
      _pinks = [0xb84a5c, 0xe5808a, 0xffb7b4, 0xffdcd2];
  static const _greens = [0x3f6a44, 0x5f8f52, 0x8fb56a];

  late final _stitches = memo(#stitches, () {
    final out = <(double, double, double, double, int, double)>[],
        r = Random(3);
    // A stem in small stitches that overlap.
    void stem(String shape, double w, [bool back = false]) {
      for (final m in d(shape).computeMetrics()) {
        final all = <(double, double, double, double, int, double)>[];
        for (double l = 0; l < m.length - 2; l += 3.0) {
          final a = m.getTangentForOffset(l)!,
              b = m.getTangentForOffset(min(m.length, l + 9))!,
              o = Offset(-a.vector.dy, a.vector.dx) * w * .3;
          all.add((
            a.position.dx + o.dx,
            a.position.dy + o.dy,
            b.position.dx - o.dx,
            b.position.dy - o.dy,
            _greens[r.nextInt(3)],
            w,
          ));
        }
        out.addAll(back ? all.reversed : all);
      }
    }

    // A leaf: slanted threads from its middle to both edges.
    void leaf(double x, double y, double l, double a) {
      final dir = Offset(cos(a), sin(a)), side = Offset(-dir.dy, dir.dx);
      for (double s = 0; s <= 1; s += 2.1 / l) {
        final w = l * .26 * pow(sin(pi * pow(s, .8)), .9),
            at = Offset(x, y) + dir * l * s;
        for (final q in const [-1.0, 1.0]) {
          final to = at + side * w * q + dir * w * .9;
          out.add((
            at.dx,
            at.dy,
            to.dx,
            to.dy,
            q > 0 ? _greens[2 - (s > .5 ? 1 : 0)] : _greens[s > .5 ? 1 : 0],
            2.0,
          ));
        }
      }
    }

    // A petal in satin stitch, lighter towards its edge.
    void petal(
      double x,
      double y,
      double l,
      double wide,
      double a,
      List<int> k,
    ) {
      final dir = Offset(cos(a), sin(a)),
          side = Offset(-dir.dy, dir.dx),
          n = (wide * 2.2 / 1.9).round();
      for (int i = 0; i <= n; i++) {
        final u = i / n * 2 - 1,
            top = l * (1 - .34 * u * u - .06 * cos(u * 9).abs()),
            foot = l * .10 + 3 * u * u;
        final a0 = Offset(x, y) + dir * foot + side * u * wide * .30,
            a1 = Offset(x, y) + dir * (l * .55) + side * u * wide * .86,
            a2 = Offset(x, y) + dir * top + side * u * wide;
        out.add((a0.dx, a0.dy, a1.dx, a1.dy, k[u.abs() > .6 ? 0 : 1], 2.0));
        out.add((
          a1.dx,
          a1.dy,
          a2.dx,
          a2.dy,
          k[u.abs() > .72 ? 1 : (i.isEven ? 2 : 3)],
          2.0,
        ));
      }
    }

    void rose(double x, double y, double z, List<int> k, double turn) {
      for (int i = 0; i < 7; i++) {
        petal(x, y, 62 * z, 25 * z, turn + tau * i / 7, k);
      }
      for (int i = 0; i < 5; i++) {
        petal(x, y, 36 * z, 17 * z, turn + .4 + tau * i / 5, [
          k[0],
          k[0],
          k[1],
          k[2],
        ]);
      }
      for (int i = 0; i < 22; i++) {
        final a = i * 2.4, l = sqrt(i / 22) * 11 * z;
        out.add((
          x + cos(a) * l - 1.6,
          y + sin(a) * l,
          x + cos(a) * l + 1.6,
          y + sin(a) * l + .6,
          i.isEven ? 0xe9a83c : 0xffd97a,
          2.8,
        ));
      }
    }

    stem('M 262 886 C 258 840 276 812 268 776', 3.0);
    leaf(263, 846, 54, 2.6);
    leaf(268, 832, 50, .35);
    stem('M 268 776 C 262 744 222 728 182 666', 2.8);
    leaf(240, 736, 46, 2.9);
    leaf(222, 722, 40, .9);
    rose(180, 662, 1.0, _reds, .2);
    stem('M 268 776 C 280 742 324 738 360 680', 2.8);
    leaf(296, 744, 44, -.9);
    leaf(320, 726, 42, 1.2);
    rose(362, 676, .92, _pinks, .5);
    // The band that joins them once more, over the top.
    stem('M 196 604 C 220 566 320 562 346 612', 2.4);
    for (final (x, y, a) in const [
      (222.0, 580.0, -2.2),
      (246.0, 573.0, -1.2),
      (292.0, 573.0, -1.9),
      (318.0, 584.0, -.8),
    ]) {
      leaf(x, y, 25, a);
    }
    petal(270, 566, 18, 7, -1.57 - .7, _reds);
    petal(270, 566, 20, 8, -1.57, _reds);
    petal(270, 566, 18, 7, -1.57 + .7, _reds);
    // A border of crosses along the hoop.
    for (int i = 0; i < 26; i++) {
      final a = pi - .32 - i * (pi - .64) / 25;
      if ((a - pi / 2).abs() < .16) continue;
      final x = _cx + cos(a) * 184, y = _cy + sin(a) * 184;
      out.add((x - 4, y - 4, x + 4, y + 4, _cross, 2.6));
      out.add((x + 4, y - 4, x - 4, y + 4, _cross + 0x243226, 2.6));
    }
    return out;
  });
  static const _cross = 0xc4283c;

  /// The way of the needle, in steps of the same length: where it is, its
  /// thread and how many stitches are done. From one part of the picture to
  /// the next it travels and sews nothing.
  late final _way = memo(#way, () {
    final all = _stitches, way = <(Offset, int, double)>[];
    for (final (i, (x0, y0, x1, y1, k, w)) in all.indexed) {
      final at = p((x0 + x1) / 2, (y0 + y1) / 2);
      if (way.isNotEmpty) {
        final (from, thread, _) = way.last;
        final far = (at - from).distance;
        if (far > 32) {
          for (int n = 1, m = (far / 5).ceil(); n <= m; n++) {
            final v = smooth(0, 1, n / m);
            way.add((Offset.lerp(from, at, v)!, blend(thread, k, v), i + 0.0));
          }
        }
      }
      // A cross takes longer than one of the many threads of a petal.
      final long = w == 2.6 ? 5 : 1;
      for (int n = 1; n <= long; n++) {
        way.add((at, k, i + n / long));
      }
    }
    return way;
  });

  @override
  void paintWorld() {
    final down = _down, all = _stitches, end = duration - 3;
    group(() {
      c.translate(0, down);
      layer('cloth');
      layer('folds');
      layer('inside');
      // Light from the left, over the hoop.
      dot(
        _cx - 60,
        _cy - 70,
        270,
        radial(_cx - 60, _cy - 70, 270, const [0xffffff, 0xfff6e2], [.42, 0]),
      );
      final way = _way, first = way.indexWhere((s) => s.$3 >= all.length * .16);
      final at = mix(first + 0.0, way.length - 1.0, u(.4, end)),
          sewn = mix(way[at.floor()].$3, way[at.ceil()].$3, at - at.floor());
      final shadows = <int, Path>{},
          threads = <int, Path>{},
          shine = <int, Path>{};
      for (int i = 0; i < sewn; i++) {
        final (x0, y0, xe, ye, k, w) = all[i];
        final part = min(1.0, sewn - i);
        final x1 = mix(x0, xe, part), y1 = mix(y0, ye, part);
        final key = (w * 10).round() << 24 | k;
        (shadows[(w * 10).round()] ??= Path())
          ..moveTo(x0 + .9, y0 + 1.7)
          ..lineTo(x1 + .9, y1 + 1.7);
        (threads[key] ??= Path())
          ..moveTo(x0, y0)
          ..lineTo(x1, y1);
        final o =
            Offset(y0 - y1, x1 - x0) /
            max(1, sqrt(pow(x1 - x0, 2) + pow(y1 - y0, 2))) *
            w *
            .22;
        (shine[(w * 10).round()] ??= Path())
          ..moveTo(mix(x0, x1, .24) + o.dx, mix(y0, y1, .24) + o.dy)
          ..lineTo(mix(x0, x1, .70) + o.dx, mix(y0, y1, .70) + o.dy);
      }
      shadows.forEach((w, f) => path(f, 0x5a3018, w / 10, .26));
      threads.forEach((k, f) => path(f, k & 0xffffff, (k >> 24) / 10));
      shine.forEach((w, f) => path(f, 0xffffff, w / 34, .34));
      // The needle with its thread glides over the work, never leaps, and
      // rests beside it at the end.
      final rate = (way.length - first) / (end - .4),
          rest = e(end - .2, end + 2.5);
      (Offset, int) near(double v) {
        double x = 0, y = 0, r = 0, g = 0, b = 0;
        const m = 15;
        for (int i = 0; i < m; i++) {
          final (at, k, _) =
              way[(v + rate * .14 * (i / (m - 1) * 2 - 1)).round().clamp(
                0,
                way.length - 1,
              )];
          x += at.dx / m;
          y += at.dy / m;
          r += (k >> 16 & 255) / m;
          g += (k >> 8 & 255) / m;
          b += (k & 255) / m;
        }
        return (p(x, y), r.round() << 16 | g.round() << 8 | b.round());
      }

      final (tip, k) = near(at);
      final (from, _) = near(at - rate * .10);
      final hop = 3.5 * sin(t * 9) * (1 - rest);
      final nx = mix(tip.dx, 398, rest), ny = mix(tip.dy - 4 - hop, 822, rest);
      final lean = mix(-.62 + .10 * sin(t * 2.4), -.9, rest);
      final tail = p(nx + cos(lean) * 52, ny + sin(lean) * 52),
          last = (0, 0, from.dx, from.dy);
      final loop = Path()
        ..moveTo(last.$3, last.$4)
        ..cubicTo(
          last.$3 + 30,
          last.$4 + 40 + 6 * sin(t),
          tail.dx + 40,
          tail.dy + 40 + 8 * sin(t * 1.3),
          tail.dx,
          tail.dy,
        );
      path(loop.shift(const Offset(2, 5)), 0x5a3018, 1.8, .22);
      path(loop, k, 1.8);
      c.drawLine(p(nx + 3, ny + 7), tail + p(3, 7), brush(0x5a3018, 2.6, .28));
      c.drawLine(p(nx, ny), tail, brush(0x7d8790, 2.6));
      c.drawLine(p(nx, ny), tail, brush(0xf2f6f8, 1.1));
      oval(tail.dx, tail.dy, 1.8, 1.8, 0x59636c, 1.2);
      layer('ring');
      layer('things');
    });
  }
}
