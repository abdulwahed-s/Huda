import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/lanterns.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// To my wife: a seat in the shade under climbing roses, two cups on it. The
/// buds open one after another while the day goes down behind the garden.
class ArbourPage extends CardPage {
  ArbourPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa8703f,
          gleam: 0xfff0ce,
          ink: 0x45222f,
          accent: 0xa82f4c,
          sheet: [0xfdf3ea, 0xf6dcd2, 0xd6a19c],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x42202d,
    lit: 0xb52742,
    glow: 0xffffff,
    glowAlpha: .88,
    second: 0x5f3b45,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x45222f, second: 0x67424c, accent: 0xa82a47);
  @override
  (double, double) get coverRoom => (50, 420);
  @override
  (double, double) get ayahRoom => (44, 580);
  @override
  (double, double) get letterRoom => (48, 574);
  @override
  double get coverSize => 122;
  @override
  FilmNature get nature => around(NatureSound.evening);

  double get _down => mix(mix(0, 132, rise), 118, back);
  static double _wisps(double x, double y) =>
      smooth(60, 240, y) * (1 - smooth(540, 640, y));
  static double _ground(double x) => 792 - 5 * sin(x * .014 + 1);

  static const _arch =
      'M 88 930 C 90 820 82 720 92 640 C 104 560 180 506 270 500 C 360 506 436 560 448 640 C 458 720 450 820 452 930';

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -150, 560, 960), const [
        (0, 0xd9cfe2),
        (.26, 0xf0dcdf),
        (.48, 0xfde9d6),
        (.64, 0xffe0b8),
        (.78, 0xffc79a),
        (.90, 0xfaa584),
        (1, 0xe98a7c), //
      ], seed: 141),
      cloudBank(
        'wisps',
        box(-120, 40, 820, 620),
        seed: 57,
        light: 0xfffaf2,
        mid: 0xffe2d2,
        shade: 0xe6b9bf,
        cover: .58,
        size: .0082,
        stretch: 5,
        soft: .07,
        sun: (.2, .9),
        alpha: .8,
        where: _wisps,
      ),
      bake('garden', box(-10, 600, 560, 490), _garden, 2),
      bake('seat', box(110, 690, 330, 240), _seat, 2.4),
      for (int i = 0; i < 2; i++)
        bake('vine$i', box(20, 440, 500, 510), () => _vine(i), 2.2),
      bake(
        'lantern',
        box(-40, -2, 80, 130),
        () => fanoos(
          glass: const [0xc8435c, 0xf0a65a, 0xf7d79a, 0xf0a65a, 0xc8435c],
        ),
        1.8,
      ),
    ]);
  }

  void _garden() {
    final r = Random(7);
    meadow(
      (x) => 742 - 16 * sin(x * .009 + .6),
      const [0xe9b48a, 0xc79a74, 0xa58a6a],
      2,
      deep: 60,
      strokes: 300,
    );
    for (int i = 0; i < 26; i++) {
      final x = i * 23.0 - 12 + r.nextDouble() * 12;
      roundTree(
        x,
        758 + r.nextDouble() * 8,
        38 + r.nextDouble() * 44,
        dark: 0x5a5a4e,
        mid: 0x9a8a5e,
        hi: 0xffd79a,
        seed: i,
        wide: 1.2,
        side: 1,
      );
    }
    for (final (x, h) in const [
      (24.0, 150.0),
      (520.0, 160.0),
      (498.0, 120.0),
    ]) {
      cypress(
        x,
        780,
        h,
        dark: 0x3f4f46,
        mid: 0x7a8058,
        hi: 0xffd894,
        seed: x.round(),
        side: 1,
      );
    }
    meadow(
      _ground,
      const [0xc9c07a, 0x93a868, 0x5f8a58, 0x3d6a4c],
      6,
      deep: 180,
      hi: 0xffeeb4,
      lo: 0x3f6a48,
      strokes: 1700,
      z: 1.2,
    );
    shade(276, 906, 330, 40, .30, 9, 0x2a2434);
    for (int i = 0; i < 70; i++) {
      final x = r.nextDouble() * 560 - 10,
          y = 812 + r.nextDouble() * 210,
          z = .5 + (y - 800) / 190;
      if (x > 110 && x < 430 && y > 850 && y < 930) continue;
      path(
        'M $x $y Q ${x + 2} ${y - 9 * z} ${x + 1} ${y - 16 * z}',
        0x4b7a4a,
        1.4 * z,
      );
      blossom(
        x + 1,
        y - 17 * z,
        6 * z,
        i * 1.0,
        turn: .76,
        k: const [
          [0xe6e0f0, 0xffffff, 0xffffff],
          [0xd86a8a, 0xffc0cc, 0xffffff],
          [0xf0b04a, 0xffe49a, 0xfffadc],
        ][i % 3],
      );
    }
  }

  void _seat() {
    // A wooden seat with a carved back, two cushions, a tray with two cups.
    for (final x in const [134.0, 400.0]) {
      rect(
        x,
        716,
        11,
        194,
        grad(x, 0, x + 11, 0, const [0x7a4c34, 0xc48a5e, 0x8a5a3e]),
      );
      dot(x + 5.5, 712, 8, radial(x + 3, 709, 10, const [0xf0c08a, 0x8a5a3e]));
    }
    rect(140, 726, 266, 10, grad(0, 726, 0, 736, const [0xe0ae7a, 0x9a6844]));
    rect(140, 790, 266, 8, grad(0, 790, 0, 798, const [0xd9a270, 0x8a5a3e]));
    for (int i = 0; i < 9; i++) {
      place(158 + i * 28.6, 763, 1, 0, () {
        path(star(15, 8, .72), 0xa87048, 3);
        path(star(15, 8, .72), 0xe6b684, 1.1);
        path(star(6, 8, .6), 0xc48a5e);
      });
    }
    path(
      'M 122 832 L 424 832 L 432 850 L 114 850 Z',
      grad(0, 832, 0, 850, const [0xf0c494, 0xb47e54]),
    );
    rect(114, 850, 318, 12, grad(0, 850, 0, 862, const [0x9a6844, 0x6a432c]));
    for (final x in const [126.0, 408.0]) {
      rect(x, 860, 12, 54, grad(x, 0, x + 12, 0, const [0x6a432c, 0xb47e54]));
    }
    for (final (x, a, k) in const [
      (188.0, -.06, [0xb94a62, 0xe58a92, 0xffd6cc]),
      (352.0, .07, [0x5a7f70, 0x9ab894, 0xeaf0cc]),
    ]) {
      place(x, 798, 1, a, () {
        shade(0, 38, 100, 14, .35, 5, 0x3a2028);
        path(
          'M -46 -34 Q 0 -44 46 -34 Q 54 0 47 36 Q 0 44 -47 36 Q -54 0 -46 -34 Z',
          grad(-48, -30, 48, 34, [k[2], k[1], k[0]]),
        );
        path(star(21, 8, .72), k[2], 1.6);
        path(star(12, 8, .6), 0xfff4dc, 0, .9);
        path(star(5, 8, .6), k[0]);
        for (final sx in const [-1.0, 1.0]) {
          for (final sy in const [-1.0, 1.0]) {
            dot(sx * 47, sy * 35, 4, 0xe9b45c);
          }
        }
      });
    }
    // The tray.
    oval(
      270,
      834,
      41,
      7,
      grad(229, 0, 311, 0, const [0xb07c3c, 0xffe3a0, 0xb07c3c]),
    );
    oval(270, 832.6, 37, 5.4, 0xd9a656);
    for (final x in const [255.0, 285.0]) {
      path(
        'M ${x - 10} 812 Q ${x - 9} 831 $x 831 Q ${x + 9} 831 ${x + 10} 812 Z',
        grad(x - 10, 0, x + 10, 0, const [0xffffff, 0xf2e6da, 0xc2aea6]),
      );
      oval(x, 812, 10, 2.6, 0xffffff);
      oval(x, 812.4, 8, 1.8, 0x9a5326);
      line(x - 9, 818, x + 9, 818, 0xb94a62, 1.2, .8);
    }
  }

  /// The wood and leaves of the roses: 0 behind, 1 in front.
  void _vine(int depth) {
    if (depth == 0) {
      path(_arch, 0x7a5444, 13);
      path(_arch, 0xc79a78, 6);
      path(_arch, 0xf2d2ac, 1.6, .8);
    }
    final r = Random(40 + depth);
    for (final m in d(_arch).computeMetrics()) {
      for (double l = 0; l < m.length; l += depth == 0 ? 2.6 : 4.6) {
        final q = m.getTangentForOffset(l)!,
            w = (depth == 0 ? 34.0 : 26.0) * (.7 + .5 * sin(l * .03).abs()),
            off = (r.nextDouble() - .5) * 2 * w;
        final o = q.position + Offset(-q.vector.dy, q.vector.dx) * off;
        blade(
          o.dx,
          o.dy,
          15 + r.nextDouble() * 10,
          r.nextDouble() * tau,
          dark: depth == 0 ? 0x33553f : 0x4a7a4c,
          hi: depth == 0 ? 0x7f9a5c : 0xc6cc7c,
          wide: 1.1,
        );
      }
    }
  }

  late final _roses = memo(#roses, () {
    final r = Random(12), out = <(double, double, double, int, double)>[];
    for (final m in d(_arch).computeMetrics()) {
      for (int i = 0; i < 92; i++) {
        final q = m.getTangentForOffset(
              m.length * (i + r.nextDouble() * .8) / 92,
            )!,
            off = (r.nextDouble() - .5) * 56;
        final o = q.position + Offset(-q.vector.dy, q.vector.dx) * off;
        out.add((
          o.dx,
          o.dy,
          9.5 + r.nextDouble() * 7.5,
          r.nextInt(5),
          r.nextDouble(),
        ));
      }
    }
    return out;
  });

  static const _inks = [
    [0xb92c4c, 0xf07a90, 0xffc9cf],
    [0xd9637e, 0xffb3bf, 0xffe9ea],
    [0xe9b7a4, 0xfff0e2, 0xffffff],
    [0xc23a56, 0xf58f9d, 0xffd9da],
    [0xe08a7c, 0xffcfb8, 0xfff2e2], //
  ];

  @override
  void paintWorld() {
    final down = _down, wind = .6 * sin(t * .8) + .4 * sin(t * 1.6 + 1);
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    final sunY = 640 + 44 * life + down * .85;
    beams(290, sunY, 720, 0xfff4d6, .15, seed: 15);
    sunOrb(290, sunY, 30, core: 0xfffae8, halo: 0xffcf94, glow: 1);
    group(() {
      c.translate(t * 1.8 - 40, down * .55);
      layer('wisps');
    });
    group(() {
      c.translate(0, down);
      layer('garden');
      swayed('vine0', 930, .004 * wind);
      layer('seat');
      // Warm light wanders over the seat.
      for (int i = 0; i < 16; i++) {
        final x = 150 + i * 17.0 + 6 * sin(t * .7 + i),
            y = 800 + 26 * sin(i * 2.3) + 3 * sin(t * .9 + i * 2);
        dot(
          x,
          y,
          13,
          radial(
            x,
            y,
            13,
            const [0xfff2c4, 0xffe3a0],
            [.34 * (.6 + .4 * sin(t + i)), 0],
          ),
        );
      }
      for (final x in const [255.0, 285.0]) {
        final at = [
          for (int i = 0; i <= 7; i++)
            p(x + 5 * sin(i * .9 + t * 1.1 + x) * i / 7, 808.0 - i * 7),
        ];
        path(through(at), 0xffffff, 5, .16);
        path(through(at), 0xffffff, 1.7, .28);
      }
      swayed('vine1', 930, .007 * sin(t * .85 + .6));
      group(() {
        c.translate(0, 930);
        c.skew(.007 * sin(t * .85 + .6), 0);
        c.translate(0, -930);
        for (final (i, (x, y, z, k, late)) in _roses.indexed) {
          final from = -2 + late * duration * .78,
              open = out(u(from, from + 3.6));
          // It unfolds from the middle of its bud.
          final r = s(clamp((open - .10) / .90));
          if (r < .9) {
            place(
              x,
              y,
              z / 15 * (1 - .25 * smooth(.6, .9, r)),
              i * 1.0,
              () => path(
                'M 0 7 C -8 2 -7 -8 0 -13 C 7 -8 8 2 0 7 Z',
                grad(-6, 0, 6, 0, [_inks[k][1], _inks[k][0]]),
              ),
            );
          }
          if (r > 0) _rose(x, y, z * r, i * 1.3, _inks[k], open);
        }
      });
      place(270, 526, .66, .06 * sin(t * 1.1), () {
        layer('lantern');
        lanternLight(.35 + .45 * life, 1);
      });
      // Petals come down.
      final r = Random(9);
      for (int i = 0; i < 26; i++) {
        final long = 7.0 + r.nextDouble() * 4,
            f = (r.nextDouble() + t / long) % 1,
            x0 = 70 + r.nextDouble() * 400,
            ph = r.nextDouble() * tau;
        final x = x0 + 20 * sin(f * 8 + ph) - 26 * f,
            y = mix(560 + 60 * r.nextDouble(), 930 + 40 * r.nextDouble(), f);
        place(
          x,
          y,
          1,
          f * 9 + ph,
          () => path(
            'M -5 0 C -4 -5 3 -5 5.4 -1 C 4 3.6 -3 4 -5 0 Z',
            _inks[i % 5][1],
            0,
            sin(pi * min(1, f * 1.02)) > .12 ? 1 : 8 * sin(pi * f),
          ),
          .4 + .6 * sin(f * 10 + ph).abs(),
        );
      }
    });
  }

  /// A full rose, seen from the front.
  void _rose(
    double x,
    double y,
    double r,
    double a,
    List<int> k,
    double open,
  ) => place(x, y, r / 15, a, () {
    for (int j = 0; j < 3; j++) {
      final n = 6 - j, l = 15.0 - j * 4.4;
      for (int i = 0; i < n; i++) {
        place(
          0,
          0,
          1,
          tau * i / n + j * .6,
          () => path(
            'M 0 1 C ${-l * .72} ${-l * .2} ${-l * .66} ${-l * .98} 0 ${-l} C ${l * .66} ${-l * .98} ${l * .72} ${-l * .2} 0 1 Z',
            grad(0, 0, 0, -l, [k[0], blend(k[1], k[0], .25 * j), k[2]]),
          ),
        );
      }
    }
    path('M -3 0 C -3 -4 3 -4 3 0 C 3 3 -1.6 3 -1.4 .4', k[0], 1.3, .8);
  });
}
