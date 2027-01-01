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

/// To my mother: one great old tree in flower. Its petals come down all the
/// while, and the ground in its shade turns into a garden.
class GreatTreePage extends CardPage {
  GreatTreePage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa67a3c,
          gleam: 0xfff0c8,
          ink: 0x35234f,
          accent: 0x7d3a86,
          sheet: [0xfdf6ea, 0xeee0ee, 0xb79fce],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x33214d,
    lit: 0xa8321f,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x4d3c63,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x35234f, second: 0x55446a, accent: 0x7f3380);
  @override
  (double, double) get coverRoom => (50, 440);
  @override
  (double, double) get ayahRoom => (40, 566);
  @override
  (double, double) get letterRoom => (36, 524);
  @override
  double get coverSize => 128;

  @override
  FilmNature get nature => around(NatureSound.leaves);

  /// Without an ayah above it the tree stays higher, so that the flowers in
  /// its shade are seen.
  double get _down =>
      recited ? mix(mix(0, 112, rise), 38, back) : mix(0, 38, rise);

  /// The tree is painted large and stands a little further away.
  static const _size = .85;

  static double _ground(double x) =>
      806 - 10 * sin(x * .0085 + .4) + 4 * sin(x * .024);
  static double _wisps(double x, double y) =>
      smooth(40, 220, y) * (1 - smooth(560, 660, y));

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -130, 560, 900), const [
        (0, 0xcfc4e4),
        (.26, 0xe6d8ea),
        (.5, 0xf8e8e0),
        (.7, 0xffefcf),
        (.86, 0xffe0a8),
        (1, 0xfbca8c), //
      ], seed: 15),
      cloudBank(
        'wisps',
        box(-120, 20, 820, 640),
        seed: 48,
        light: 0xfffdf6,
        mid: 0xfff0e2,
        shade: 0xe6cfdc,
        cover: .57,
        size: .008,
        stretch: 4.4,
        soft: .07,
        sun: (.4, .8),
        alpha: .8,
        where: _wisps,
      ),
      mountains(
        'far',
        box(-10, 620, 560, 220),
        seed: 63,
        top: 744,
        peaks: const [Peak(80, 54, 100), Peak(470, 66, 120), Peak(270, 20, 80)],
        light: 0xf3d9b8,
        mid: 0xcfb2ba,
        shade: 0x9d8bb0,
        haze: 0xffe4b8,
        rough: 8,
        size: .012,
        sun: 1,
        hazeFrom: 18,
        hazeTo: 100,
      ),
      bake('land', box(-10, 740, 560, 360), _land, 2),
      bake('wood', box(20, 520, 500, 340), _wood, 2.4),
      for (int i = 0; i < 3; i++)
        bake('crown$i', box(0, 420, 540, 330), () => _crown(i), 2),
      bake('grass', box(-40, 850, 620, 240), _front, 2),
    ]);
  }

  void _land() {
    meadow(
      (x) => 772 - 12 * sin(x * .013 + 2),
      const [0xe3dc9c, 0xb7c07e, 0x93a86e],
      2,
      deep: 60,
      strokes: 420,
    );
    final r = Random(5);
    for (int i = 0; i < 22; i++) {
      final x = r.nextDouble() * 560 - 10;
      roundTree(
        x,
        775 - 12 * sin(x * .013 + 2),
        13 + r.nextDouble() * 14,
        dark: 0x6f7f58,
        mid: 0xa3a664,
        hi: 0xf1de93,
        seed: i,
        wide: 1.25,
        side: 1,
      );
    }
    meadow(
      _ground,
      const [0xdcd884, 0xa5bb62, 0x6c9a54, 0x47794a],
      6,
      deep: 200,
      hi: 0xf8f0ae,
      lo: 0x4d7a48,
      strokes: 1700,
      z: 1.2,
    );
    // The wide shade of the tree.
    for (final (w, h, a) in const [
      (470.0, 70.0, .20),
      (390.0, 52.0, .22),
      (260.0, 34.0, .22),
    ]) {
      shade(254, 838, w, h, a, 12, 0x2f2a55);
    }
  }

  static const _boughs = [
    ('M 270 700 C 240 672 190 662 150 628 C 130 612 110 604 84 602', 21.0),
    ('M 274 690 C 262 650 226 622 214 580 C 208 560 196 548 186 536', 17.0),
    ('M 280 688 C 286 640 270 606 286 560 C 290 548 292 540 290 528', 16.0),
    ('M 288 694 C 316 660 326 620 356 594 C 370 582 380 566 388 550', 17.0),
    ('M 292 704 C 330 682 372 676 404 644 C 424 626 440 618 464 616', 20.0),
  ];

  void _wood() {
    // The old trunk, wide at its foot, with roots that hold the ground.
    final trunk = Path()
      ..moveTo(196, 846)
      ..cubicTo(232, 836, 246, 812, 248, 776)
      ..cubicTo(250, 742, 246, 716, 258, 690)
      ..lineTo(300, 690)
      ..cubicTo(306, 720, 300, 748, 306, 780)
      ..cubicTo(312, 814, 330, 834, 366, 844)
      ..cubicTo(336, 846, 318, 842, 304, 850)
      ..cubicTo(290, 842, 276, 844, 262, 852)
      ..cubicTo(246, 842, 226, 846, 196, 846)
      ..close();
    path(trunk, grad(236, 0, 322, 0, [0x4a3548, 0x77585a, 0xb58f74, 0x8a6a5c]));
    final r = Random(3);
    mask(trunk, () {
      for (int i = 0; i < 120; i++) {
        final x = 240 + r.nextDouble() * 74,
            y = 690 + r.nextDouble() * 120,
            l = 20 + r.nextDouble() * 50;
        path(
          'M $x $y Q ${x + 6 * sin(i * 1.0)} ${y + l / 2} ${x + (x - 276) * .34} ${y + l}',
          i % 3 == 0 ? 0xf2d2a4 : 0x38263a,
          .7 + r.nextDouble() * 1.6,
          .22 + r.nextDouble() * .3,
        );
      }
    });
    for (final (shape, w) in _boughs) {
      bough(shape, w, 3, dark: 0x45323f, mid: 0x7a5c58, hi: 0xdab48c);
    }
  }

  /// Clusters of violet bells: 0 behind, 2 in front, where the sun is.
  void _crown(int depth) {
    final r = Random(100 + depth);
    const inks = [
      [0x7c62a8, 0x9076bb, 0x6b5398],
      [0x9b7cc8, 0xb193d8, 0x8a6bba],
      [0xc2a2e4, 0xdcc3f2, 0xf0ddfa],
    ];
    final n = [150, 150, 96][depth];
    for (int i = 0; i < n; i++) {
      final a = i * 2.39996 + depth, l = sqrt((i + .5) / n);
      // A broad dome, flatter below, with a few loose edges.
      final cx =
          272 + cos(a) * l * (236 - depth * 8) + r.nextDouble() * 22 - 11;
      final cy =
          588 +
          sin(a) * l * (sin(a) < 0 ? 122 : 62) -
          depth * 7 +
          16 * sin(cx * .035 + 1) +
          r.nextDouble() * 16 -
          8;
      if (depth == 2 && cx < 170 + r.nextDouble() * 70 && r.nextBool()) {
        continue;
      }
      final z = 1.0 + r.nextDouble() * .5 - depth * .08;
      for (int j = 0; j < 19; j++) {
        final b = r.nextDouble() * tau, q = sqrt(r.nextDouble()) * 21 * z;
        final x = cx + cos(b) * q, y = cy + sin(b) * q * .78;
        final k = inks[depth][r.nextInt(3)];
        oval(
          x,
          y,
          3.2 + r.nextDouble() * 2.4,
          2.5 + r.nextDouble() * 1.8,
          blend(
            k,
            sin(b) < -.2 ? 0xfff2e0 : 0x57408a,
            .16 + .18 * r.nextDouble(),
          ),
          0,
          .93,
        );
      }
      if (i % 4 == 0) {
        for (int j = 0; j < 4; j++) {
          final x = cx + r.nextDouble() * 34 - 17,
              y = cy + r.nextDouble() * 26 - 13;
          blade(
            x,
            y,
            9 + r.nextDouble() * 6,
            r.nextDouble() * tau,
            dark: 0x5f7f50,
            hi: 0xc3cf86,
          );
        }
      }
    }
  }

  void _front() {
    double y(double x) => 930 + 14 * sin(x * .013 + 2);
    grass(
      -40,
      580,
      (x) => y(x) + 22,
      420,
      8,
      const [0x47794a, 0x76a254, 0xcfd272],
      tall: 34,
      lean: .35,
      w: 2,
    );
  }

  /// Flowers that come up in the shade, one after another.
  void _garden() {
    final r = Random(44),
        all = <(double, double, double, int, double, double)>[];
    for (int i = 0; i < 92; i++) {
      final a = r.nextDouble() * tau, l = sqrt(r.nextDouble());
      final x = 262 + cos(a) * l * 262, y = 872 + sin(a) * l * 62;
      if ((x - 278).abs() < 46 && y < 858) continue;
      all.add((
        x,
        y,
        .62 + (y - 806) / 130,
        i % 4,
        r.nextDouble(),
        r.nextDouble() * 2 - 1,
      ));
    }
    all.sort((a, b) => a.$2.compareTo(b.$2));
    const inks = [
      [0xdc7f9c, 0xffd3dd, 0xffffff],
      [0xf0ad3c, 0xffe08a, 0xfff8d6],
      [0xe6e0f4, 0xffffff, 0xffffff],
      [0x9a78cc, 0xd7c2f2, 0xf6ecff],
    ];
    for (final (x, y, z, k, late, lean) in all) {
      final from = 1.0 + late * duration * .62,
          up = out(u(from, from + 2.4)),
          open = smooth(.5, 1, u(from + .6, from + 3.4));
      if (up <= 0) continue;
      final h = 27 * z * up, sway = 2.4 * z * sin(t * 1.1 + x * .03) * up;
      final tip = p(x + lean * 7 * up + sway, y - h);
      path(
        'M $x $y Q ${x + lean * 1.5} ${y - h * .6} ${tip.dx} ${tip.dy}',
        0x4b8048,
        1.5 * z,
      );
      blade(
        x,
        y - h * .15,
        13 * z * up,
        .7 * (lean < 0 ? -1 : 1),
        dark: 0x3f7446,
        hi: 0xa7c46c,
      );
      // The flower grows out of its bud.
      final bud = .34 * z * smooth(0, .3, up) * (1 - smooth(.06, .34, open));
      if (bud > .01) {
        place(
          tip.dx,
          tip.dy,
          bud,
          lean * .3,
          () => path('M 0 6 C -8 0 -6 -12 0 -20 C 6 -12 8 0 0 6 Z', inks[k][1]),
        );
      }
      if (open > .01) {
        blossom(
          tip.dx,
          tip.dy,
          8.8 * z * smooth(0, .9, open),
          x,
          turn: .5 + .28 * open,
          k: inks[k],
          heart: 0xc88a3a,
        );
      }
    }
  }

  /// Every petal falls once and stays where it lands.
  void _petals() {
    final r = Random(9), lying = <int, Path>{};
    const inks = [0xb795dd, 0xd3baf0, 0x9a78cc];
    for (int i = 0; i < 230; i++) {
      final x0 = 90 + r.nextDouble() * 360, y0 = 600 + r.nextDouble() * 80;
      final x1 = x0 + 30 * r.nextDouble() - 34,
          y1 = 826 + 104 * pow(r.nextDouble(), 1.2).toDouble();
      final from = -16 + r.nextDouble() * (duration + 14),
          long = 5.2 + r.nextDouble() * 2.6,
          phase = r.nextDouble() * tau,
          z = .75 + (y1 - 826) / 150;
      if (t < from) continue;
      final f = (t - from) / long;
      if (f >= 1) {
        (lying[i % 3] ??= Path()).addOval(
          Rect.fromCenter(center: p(x1, y1), width: 6.4 * z, height: 3 * z),
        );
        continue;
      }
      final x = mix(x0, x1, f) + 17 * sin(f * 9 + phase) * (1 - f),
          y = mix(y0, y1, f),
          loose = z * smooth(0, .06, f);
      place(
        x,
        y,
        loose,
        sin(f * 13 + phase) * 1.1,
        () =>
            path('M -4 0 C -3 -4 3 -4 4.6 -.6 C 3 3 -2 3 -4 0 Z', inks[i % 3]),
        loose * (.35 + .65 * sin(f * 10 + phase).abs()),
      );
    }
    lying.forEach((k, f) => path(f, inks[k], 0, .92));
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    const sunX = 432.0;
    final sunY = 640 + 26 * life + down * .8;
    beams(sunX, sunY, 700, 0xfff6d2, .15, seed: 4);
    sunOrb(sunX, sunY, 28, core: 0xfffdec, halo: 0xffdf9c, glow: .9);
    group(() {
      c.translate(t * 1.8 - 40, down * .55);
      layer('wisps');
    });
    group(() {
      c.translate(0, down * .85);
      layer('far');
    });
    group(() {
      c.translate(0, down);
      layer('land');
      final wind = .5 * sin(t * .7) + .3 * sin(t * 1.3 + 1);
      group(() {
        c.translate(270 * (1 - _size), 846 * (1 - _size));
        c.scale(_size);
        swayed('crown0', 760, .010 * wind);
        layer('wood');
        swayed('crown1', 760, .014 * sin(t * .75 + .5) + .004 * wind);
        swayed('crown2', 760, .018 * sin(t * .8 + 1));
      });
      _petals();
      _garden();
      swayed('grass', 950, -.05 * wind);
    });
  }
}
