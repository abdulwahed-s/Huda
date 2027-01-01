import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// Your du'a still reaches them: an old olive tree in the evening light. At
/// its root a young shoot grows, and the old crown fills with leaves again.
class OlivePage extends CardPage {
  OlivePage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa08044,
          gleam: 0xfff0c4,
          ink: 0x303a28,
          accent: 0x8f4a1a,
          sheet: [0xf6f2e0, 0xe2dcbc, 0xb0ac80],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x2c3625,
    lit: 0x9e4410,
    glow: 0xffffff,
    glowAlpha: .88,
    second: 0x4a5340,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x2e3826, second: 0x585f48, accent: 0x8f4710);
  @override
  (double, double) get coverRoom => (54, 420);
  @override
  (double, double) get ayahRoom => (42, 590);
  @override
  (double, double) get letterRoom => (42, 588);
  @override
  double get coverSize => 122;
  @override
  FilmNature get nature => around(NatureSound.leaves);

  double get _down => mix(mix(0, 126, rise), 118, back);
  static double _soft(double x, double y) =>
      smooth(60, 240, y) * (1 - smooth(480, 580, y));

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -190, 560, 1120), const [
        (0, 0xb9c9bc),
        (.30, 0xd8ddc4),
        (.54, 0xf1e9c8),
        (.68, 0xffe5b0),
        (.78, 0xffd08c),
        (1, 0xffc47c),
      ], seed: 221),
      cloudBank(
        'clouds',
        box(-120, 60, 820, 540),
        seed: 36,
        light: 0xfffbee,
        mid: 0xfdebcb,
        shade: 0xd6cdb4,
        cover: .60,
        size: .0078,
        stretch: 5,
        soft: .07,
        sun: (-.3, .9),
        alpha: .75,
        where: _soft,
      ),
      mountains(
        'hills',
        box(-10, 560, 560, 200),
        seed: 71,
        top: 700,
        peaks: const [
          Peak(120, 62, 120),
          Peak(330, 34, 120),
          Peak(500, 70, 120),
        ],
        light: 0xf2dca0,
        mid: 0xc3bb88,
        shade: 0x8f9a7c,
        haze: 0xffe4b0,
        rough: 9,
        sun: -1,
        hazeFrom: 10,
        hazeTo: 100,
      ),
      bake('ground', box(-10, 690, 560, 420), _ground, 2.2),
      bake('wood', box(110, 480, 380, 420), _wood, 2.4),
    ]);
  }

  static double _crest(double x) => 742 + 8 * sin(x * .013 + 1);

  void _ground() {
    meadow(
      _crest,
      const [0xe6d694, 0xc3bf70, 0x95a058, 0x6c824c],
      5,
      deep: 260,
      hi: 0xfff0b8,
      lo: 0x66703c,
      strokes: 2400,
      z: 1.2,
    );
    final r = Random(14);
    for (int i = 0; i < 15; i++) {
      final x = i * 39.0 - 6 + r.nextDouble() * 12, y = _crest(x) + 5;
      if ((x - 300).abs() < 40) continue;
      roundTree(
        x,
        y,
        34 + r.nextDouble() * 18,
        dark: 0x67784c,
        mid: 0xa5ab70,
        hi: 0xf8e8ac,
        seed: i,
        wide: 1.3,
        side: -1,
      );
    }
    // A dry wall of field stones.
    for (int j = 0; j < 3; j++) {
      double x = -16.0 + j * 9;
      while (x < 556) {
        final w = 20 + r.nextDouble() * 20,
            y = 800 - j * 11.5 + 5 * sin(x * .012);
        path(
          Path()..addRRect(
            RRect.fromRectAndRadius(
              box(x, y - 12, w, 12.6),
              const Radius.circular(5),
            ),
          ),
          grad(0, y - 12, 0, y, [
            const [0xf6ecce, 0xe6d8b4, 0xd8cda8][r.nextInt(3)],
            0xb0a47c,
          ]),
        );
        path(
          Path()..addRRect(
            RRect.fromRectAndRadius(
              box(x, y - 12, w, 12.6),
              const Radius.circular(5),
            ),
          ),
          0x6f6a4c,
          1,
          .5,
        );
        x += w + 1;
      }
    }
    shade(300, 876, 280, 32, .30, 10, 0x3a3a20);
    grass(
      -10,
      550,
      (x) => 822 + 6 * sin(x * .02),
      360,
      8,
      const [0x7f8f4c, 0xc3be6c, 0xf0de94],
      tall: 20,
      lean: .2,
      w: 1.4,
    );
    for (int i = 0; i < 46; i++) {
      final x = r.nextDouble() * 550,
          y = 842 + r.nextDouble() * 100,
          z = .7 + (y - 830) / 160;
      path('M $x $y L ${x + 1} ${y - 13 * z}', 0x6f8446, 1.2 * z);
      blossom(
        x + 1,
        y - 14 * z,
        5 * z,
        i * 1.0,
        turn: .74,
        k: const [
          [0xe2a43c, 0xffde86, 0xfff6cc],
          [0xe6e2ea, 0xffffff, 0xffffff],
        ][i % 2],
      );
    }
  }

  static const _boughs = [
    ('M 286 762 C 262 716 214 706 178 668', 17.0, 4.0),
    ('M 178 668 C 160 648 158 628 146 610', 4.5, 1.6),
    ('M 214 704 C 206 668 212 640 200 606', 7.0, 1.8),
    ('M 292 758 C 286 700 262 660 254 604', 16.0, 3.0),
    ('M 262 650 C 246 624 232 600 228 566', 6.0, 1.6),
    ('M 308 760 C 318 706 330 664 324 596', 16.0, 3.0),
    ('M 326 650 C 340 620 352 600 354 568', 6.0, 1.6),
    ('M 316 764 C 342 720 388 712 418 672', 16.0, 4.0),
    ('M 418 672 C 434 652 438 632 452 612', 4.5, 1.6),
    ('M 384 706 C 394 674 390 644 400 612', 7.0, 1.8), //
  ];

  void _wood() {
    // One broad old trunk, and the strands that wind round it.
    path(
      'M 214 892 C 250 878 258 852 256 818 C 254 786 268 770 282 748 L 320 748 C 330 772 348 788 344 820 C 342 852 356 880 388 892 C 344 900 258 900 214 892 Z',
      grad(214, 0, 388, 0, const [0xd9c898, 0x8f8468, 0x4a4434]),
    );
    for (final (f, a, b) in const [
      ('M 372 889 C 336 860 342 800 316 756', 11.0, 8.0),
      ('M 230 890 C 266 862 252 806 286 756', 11.0, 8.0),
      ('M 330 892 C 316 850 334 810 306 752', 13.0, 8.0),
      ('M 262 893 C 286 856 266 806 296 754', 13.0, 8.0),
      ('M 298 893 C 292 852 312 812 300 756', 14.0, 9.0), //
    ]) {
      bough(f, a, b, dark: 0x4a4434, mid: 0x8f8468, hi: 0xf0e0b4);
    }
    path(
      'M 296 850 C 286 838 288 812 298 802 C 306 814 308 838 296 850 Z',
      0x2c281e,
      0,
      .8,
    );
    for (final (f, a, b) in _boughs) {
      bough(f, a * .62, b * .8, dark: 0x4a4434, mid: 0x8f8468, hi: 0xf0e0b4);
    }
  }

  /// Every leaf of the crown: where, how long, which way, when it comes.
  late final List<(double, double, double, double, double, int)> _leaves = () {
    final r = Random(19),
        out = <(double, double, double, double, double, int)>[];
    for (final (shape, _, _) in _boughs) {
      for (final m in d(shape).computeMetrics()) {
        final n = (m.length / 2.1).round();
        for (int i = (n * .22).round(); i < n; i++) {
          final q = m.getTangentForOffset(m.length * i / n)!,
              side = r.nextBool() ? 1.0 : -1.0,
              w = r.nextDouble() * 26,
              a = q.vector.direction + side * (.5 + r.nextDouble() * .7);
          out.add((
            q.position.dx + cos(a) * w,
            q.position.dy + sin(a) * w,
            17 + r.nextDouble() * 9,
            a + (r.nextDouble() - .5) * .9,
            r.nextDouble(),
            r.nextInt(4),
          ));
        }
      }
    }
    // The outer crown.
    for (int i = 0; i < 330; i++) {
      final a = i * 2.39996,
          l = sqrt((i + .5) / 330),
          x = 300 + cos(a) * l * 172,
          y = 634 + sin(a) * l * (sin(a) < 0 ? 100 : 62);
      out.add((
        x,
        y,
        17 + r.nextDouble() * 9,
        atan2(y - 700, x - 300) + (r.nextDouble() - .5) * 1.7,
        .25 + .75 * r.nextDouble(),
        r.nextInt(4),
      ));
    }
    return out;
  }();

  @override
  void paintWorld() {
    final down = _down, grow = life;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
      group(() {
        c.translate(t * 1.5 - 40, 0);
        layer('clouds');
      });
    });
    final sx = 92.0, sy = 640 + 18 * grow + down * .95;
    dot(
      sx,
      sy,
      330,
      radial(
        sx,
        sy,
        330,
        const [0xfff6d4, 0xffe0a0, 0xffe0a0],
        const [.90, .26, 0],
      ),
    );
    dot(sx, sy, 25, 0xfffdf0);
    group(() {
      c.translate(0, down * .97);
      layer('hills');
    });
    group(() {
      c.translate(0, down);
      layer('ground');
      rect(
        -10,
        690,
        560,
        420,
        radial(60, 720, 460, const [0xfff0c0, 0xffe09a], const [.34, 0]),
      );
      group(() {
        c.translate(300, 740);
        c.scale(.90);
        c.translate(-300, -740);
        layer('wood');
        // The crown, leaf by leaf; the late ones unfold while we listen.
        final tone = [for (int i = 0; i < 4; i++) Path()], vein = Path();
        for (final (x, y, l, a, when0, k) in _leaves) {
          final from = when0 < .42
                  ? -9.0
                  : 1.5 + (when0 - .42) / .58 * duration * .66,
              open = out(u(from, from + 4.5));
          if (open <= .02) continue;
          final far = (762 - y) / 200,
              lean =
                  (.9 * sin(t * .9 + x * .012) +
                      .35 * sin(t * 2.2 + x * .05 + y * .03)) *
                  far;
          final turn = a + .10 * lean + (1 - open) * .7,
              px = x + 3.4 * lean,
              py = y + .8 * lean,
              len = l * open;
          final dx = cos(turn),
              dy = sin(turn),
              w = len * .15,
              mx = px + dx * len * .5,
              my = py + dy * len * .5;
          tone[k]
            ..moveTo(px, py)
            ..quadraticBezierTo(
              mx - dy * w * 1.6,
              my + dx * w * 1.6,
              px + dx * len,
              py + dy * len,
            )
            ..quadraticBezierTo(mx + dy * w * 1.6, my - dx * w * 1.6, px, py);
          if (k > 1) {
            vein
              ..moveTo(px, py)
              ..lineTo(px + dx * len * .86, py + dy * len * .86);
          }
        }
        const inks = [0x5f7248, 0x7f8f5a, 0xaab27c, 0xd9d8a4];
        for (int i = 0; i < 4; i++) {
          path(tone[i], inks[i]);
        }
        path(vein, 0xfff6d0, .7, .5);
        // Small white blossom at the very end.
        final r = Random(3);
        for (int i = 0; i < 44; i++) {
          final (x, y, _, _, _, _) = _leaves[(i * 37 + 11) % _leaves.length];
          final from = duration * (.55 + .3 * r.nextDouble()),
              open = out(u(from, from + 3));
          if (open <= 0) continue;
          final far = (762 - y) / 200, lean = .9 * sin(t * .9 + x * .012) * far;
          for (int j = 0; j < 3; j++) {
            dot(
              x + 3.4 * lean + (j - 1) * 4.4,
              y + 4 + (j == 1 ? 3.4 : 0),
              2.5 * open,
              0xfffcec,
            );
            dot(
              x + 3.4 * lean + (j - 1) * 4.4,
              y + 4 + (j == 1 ? 3.4 : 0),
              .9 * open,
              0xe2b23c,
            );
          }
        }
        _shoot(mix(.24, 1, e(1.5, duration * .88)));
      });
      grass(
        180,
        400,
        (x) => 880 + 3 * sin(x * .05),
        80,
        21,
        const [0x7f8f4c, 0xc3be6c, 0xf0de94],
        tall: 19,
        lean: .25 + .1 * sin(t),
        w: 1.5,
      );
    });
  }

  /// The young one, straight out of the old root.
  void _shoot(double grow) {
    final h = 132 * grow, sway = 4 * sin(t * 1.05 + 1) * grow;
    final from = p(206, 892),
        tip = p(196 + sway, 892 - h),
        bend = p(216 + sway * .3, 892 - h * .55);
    final stem = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(bend.dx, bend.dy, tip.dx, tip.dy);
    path(stem, 0x5f7a3c, 1.6 + 3 * grow);
    path(stem, 0xd6dc8c, .5 + .9 * grow, .8);
    for (final m in stem.computeMetrics()) {
      for (int i = 0; i < 6; i++) {
        final at = .20 + i * .145, open = out(clamp((grow - at) * 5));
        if (open <= 0) continue;
        final q = m.getTangentForOffset(
          m.length * (at / max(grow, at + .02)).clamp(0, 1),
        )!;
        for (final s in const [-1.0, 1.0]) {
          final a =
              q.vector.direction + s * (1.0 - .04 * i) + .06 * sin(t * 1.6 + i);
          blade(
            q.position.dx,
            q.position.dy,
            (36 - i * 1.6) * open,
            a + pi / 2,
            dark: 0x5f8a3c,
            hi: 0xeef0a4,
            wide: .62,
          );
        }
      }
    }
    blade(tip.dx, tip.dy, 20, -.12, dark: 0x6f9a44, hi: 0xf4f4b0, wide: .7);
    blade(tip.dx, tip.dy, 17, .34, dark: 0x5f8a3c, hi: 0xeef0a4, wide: .7);
  }
}
