import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m9/m9.dart';

/// Thanks: a table under the vine, with fruit from the garden.
class ThanksPage extends CardPage {
  ThanksPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb58a3a,
          gleam: 0xffefae,
          ink: 0x2b3a18,
          accent: 0x9c3a1c,
          sheet: [0xfff9df, 0xf6ebbd, 0xc9b56a],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x2a3615,
    lit: 0xa8380f,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x424d2a,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x2d3a17, second: 0x434e2a, accent: 0x9a3a16);
  @override
  (double, double) get coverRoom => (166, 512);
  @override
  (double, double) get ayahRoom => (164, 646);
  @override
  (double, double) get letterRoom => (194, 652);
  @override
  double get coverSize => 118;

  @override
  FilmNature get nature => around(NatureSound.birds);

  /// The figs and pomegranates of the approved card.
  late final _garden = borrow(
    M9Stage(const CardFilmSpec.pieces(CardWorld.gratitude, '36')),
  );

  double get _down => mix(mix(0, 118, rise), 104, back);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -160, 560, 960), [
        (0, 0x9cc7ae),
        (.22, 0xc7dcb4),
        (.44, 0xeff0c4),
        (.62, 0xfff0bf),
        (.78, 0xffdf9a),
        (.92, 0xfcc57c),
        (1, 0xf2ab6a),
      ], seed: 44),
      mountains(
        'hills',
        box(-10, 520, 560, 220),
        seed: 33,
        top: 608,
        peaks: const [Peak(120, 40, 110), Peak(430, 28, 120)],
        light: 0xf0dfa2,
        mid: 0xd3ca88,
        shade: 0xa9b27a,
        haze: 0xffecb8,
        rough: 7,
        size: .012,
        sun: 1,
        hazeFrom: 10,
        hazeTo: 80,
      ),
      bake('orchard', box(-10, 560, 560, 260), _orchard, 1.8),
      bake('ledge', box(-10, 0, 560, 260), _ledge, 2.2),
      bake('dish', box(-190, -150, 380, 260), _dish, 2.4),
      bake('vine', box(-60, -60, 660, 380), _vine, 2.2),
      for (int i = 0; i < 3; i++)
        bake(
          'bunch$i',
          box(-50, -22, 100, 160),
          () => _grapes(
            5 + i,
            i == 1
                ? const [0x5f7a1f, 0xb4c74c, 0xf4f3b0]
                : const [0x2a0f38, 0x6f2f6c, 0xd08cb4],
          ),
          2.6,
        ),
    ]);
  }

  void _orchard() {
    final f = Path()..moveTo(-10, 830);
    for (double x = -10; x <= 550; x += 4) {
      f.lineTo(x, 640 + 9 * sin(x * .012 + 1));
    }
    f
      ..lineTo(550, 830)
      ..close();
    path(f, grad(0, 630, 0, 780, [0xe9d47c, 0xb9b85a, 0x6f8f45]));
    final r = Random(8);
    for (int j = 0; j < 4; j++) {
      final y = 648 + j * j * 7.0 + j * 9, h = 34 + j * 17.0;
      for (double x = -20 + (j.isOdd ? h * .4 : 0); x < 570; x += h * .92) {
        if ((x - 270).abs() < 26 + j * 20) continue;
        roundTree(
          x + r.nextDouble() * 5,
          y,
          h,
          dark: blend(0x7c8f4e, 0x2f5a38, j / 3),
          mid: blend(0xa9b45c, 0x5c8a45, j / 3),
          hi: blend(0xeee08a, 0xcfd36c, j / 3),
          seed: j * 40 + x.round(),
          wide: 1.05,
          fruit: 0xc8442c,
          side: 1,
        );
      }
      rect(
        -10,
        y - 10,
        560,
        24,
        grad(
          0,
          y - 10,
          0,
          y + 14,
          [0xffe9b0, 0xffe3a0, 0xffe3a0],
          null,
          [0, .30 - j * .08, 0],
        ),
      );
    }
  }

  void _ledge() {
    // Whitewashed ledge with a row of tiles.
    rect(-10, 0, 560, 260, grad(0, 0, 0, 220, [0xfff3d6, 0xf3d3a2, 0xd99f6c]));
    line(-10, 1, 550, 1, 0xffffff, 3, .9);
    rect(-10, 66, 560, 7, 0xc98f58, .55);
    rect(-10, 73, 560, 190, 0x1f5f6a);
    for (int j = 0; j < 3; j++) {
      for (int i = -1; i < 10; i++) {
        final x = 27 + i * 54.0 + 27, y = 100 + j * 54.0;
        rect(x - 27, y - 27, 54, 54, (i + j).isEven ? 0x1f6470 : 0x1a5663);
        place(x, y, 1, 0, () {
          path(star(24, 8, .76), 0xf6e8c4);
          path(star(20, 8, .76), 0x2f8a8c);
          path(star(13, 8, .62), 0xf0b14c);
          path(star(7, 8, .62), 0xa8371f);
          dot(0, 0, 2.2, 0xfff3cf);
        });
        rule(x - 27, y - 27, 54, 54, 0xf6e8c4, 1.1, .75);
        place(
          x - 27,
          y - 27,
          1,
          0,
          () => path('M 0 -8 L 8 0 L 0 8 L -8 0 Z', 0xf0b14c),
        );
      }
    }
    rect(
      -10,
      73,
      560,
      26,
      grad(0, 73, 0, 99, [0x0c2a30, 0x0c2a30], null, [.45, 0]),
    );
  }

  void _dish() {
    c.drawOval(
      Rect.fromCenter(center: p(6, 62), width: 280, height: 44),
      brush(0x4a2414, 0, .45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    // A footed dish in turned copper.
    final metal = grad(-150, 0, 150, 0, [
      0x7a3f1f,
      0xd98f4a,
      0xffe3a6,
      0xc47a38,
      0xf0b868,
      0x7a3f1f,
    ]);
    path('M -30 24 Q -22 46 -52 58 Q 0 70 52 58 Q 22 46 30 24 Z', metal);
    path('M -52 58 Q 0 70 52 58', 0xffe9b8, 1.4);
    path(
      'M -150 -2 C -138 26 -70 36 0 36 C 70 36 138 26 150 -2 Q 0 26 -150 -2 Z',
      metal,
    );
    oval(0, -2, 150, 24, grad(0, -26, 0, 22, [0x5a2a1a, 0xa86030]));
    for (int i = 0; i < 11; i++) {
      blade(
        -130 + i * 26.0,
        2 - 10 * sin(i / 10 * pi),
        62 + 12 * cos(i * 2.0),
        -1.25 + i * .25,
        dark: 0x2f5a30,
        hi: 0xa9c25a,
        wide: 1.3,
      );
    }
    final s = _garden..begin(c, 0);
    for (final (x, y) in const [(-104.0, -30.0), (102.0, -26.0)]) {
      place(x, y, 1.35, x < 0 ? -.35 : .3, () => s.fig(0, 0, 0, false));
    }
    s
      ..pom(-52, -56, 1.62, false)
      ..pom(60, -58, 1.52, false)
      ..pom(2, -22, 1.78, true);
    place(-92, -8, 1.32, -.5, () => s.fig(0, 0, 0, true));
    place(94, -6, 1.28, .5, () => s.fig(0, 0, 0, true));
    path('M -150 -2 Q 0 48 150 -2', 0xffe9b8, 2.2);
    path(
      'M -146 6 C -120 30 -60 38 0 38 C 60 38 120 30 146 6',
      0x7a3f1f,
      1.2,
      .7,
    );
    for (int i = -7; i <= 7; i++) {
      final f = i / 7.6, x = 146 * sin(f * 1.3), y = 26 - 21 * f * f;
      group(() {
        c.translate(x, y);
        c.scale(max(.25, cos(f * 1.25)), 1);
        path('M 0 7 C -6 3 -5 -3 0 -7 C 5 -3 6 3 0 7', 0x7a3f1f, 1.2, .8);
        dot(0, 0, 1.4, 0x7a3f1f);
      });
    }
    // Seeds fallen on the ledge.
    final r = Random(3);
    for (int i = 0; i < 12; i++) {
      final x = (i.isEven ? -1 : 1) * (70 + r.nextDouble() * 78),
          y = 40 + r.nextDouble() * 17;
      oval(x + 1, y + 2.4, 5, 2.4, 0x4a2414, 0, .4);
      oval(
        x,
        y,
        4.6,
        3.6,
        radial(x - 1.2, y - 1.4, 6, [0xff8f78, 0xc5132a, 0x610b25]),
      );
      dot(x - 1.4, y - 1.2, 1, 0xfff0d8);
    }
  }

  /// A vine leaf with five lobes, seen with light through it.
  void _vineLeaf(
    double x,
    double y,
    double r,
    double a, {
    required int dark,
    required int mid,
    required int hi,
  }) => place(x, y, r / 30, a, () {
    const f =
        'M 0 6 C -4 13 -13 16 -19 12 C -18 8 -20 5 -25 4 C -24 -2 -27 -7 -31 -9 C -26 -13 -24 -18 -25 -23 C -19 -21 -15 -22 -11 -25 C -8 -29 -5 -33 0 -37 C 5 -33 8 -29 11 -25 C 15 -22 19 -21 25 -23 C 24 -18 26 -13 31 -9 C 27 -7 24 -2 25 4 C 20 5 18 8 19 12 C 13 16 4 13 0 6 Z';
    group(() {
      c.translate(2, 5);
      path(f, 0x1f3418, 0, .28);
    });
    path(f, radial(-4, -12, 38, [hi, mid, dark]));
    path(
      'M 0 6 L 0 -34 M 0 4 L -26 -8 M 0 4 L 26 -8 M 0 4 L -17 11 M 0 4 L 17 11 M 0 -4 L -20 -20 M 0 -4 L 20 -20',
      blend(hi, 0xffffe6, .5),
      1.1,
      .85,
    );
    path(
      'M 0 -14 L -8 -22 M 0 -14 L 8 -22 M -13 -2 L -18 3 M 13 -2 L 18 3 M -13 -2 L -20 -9 M 13 -2 L 20 -9 M 0 -22 L -5 -28 M 0 -22 L 5 -28',
      blend(hi, 0xffffe6, .4),
      .6,
      .7,
    );
    path(f, blend(dark, 0x14301c, .35), .9, .8);
  });

  /// A bunch of grapes hanging from (0, 0).
  void _grapes(int seed, List<int> k) {
    const r = 9.2;
    final g = Random(seed);
    path('M 0 -18 Q 3 -6 0 10', 0x7a5a2c, 3.4);
    path('M -1 -18 Q 2 -6 -1 8', 0xc9a45c, 1.1);
    final all = <(double, double)>[];
    for (final (i, n) in const [3, 5, 6, 6, 5, 4, 3, 2].indexed) {
      for (int j = 0; j < n; j++) {
        all.add((
          (j - (n - 1) / 2) * r * 1.62 + (g.nextDouble() - .5) * 3,
          12 + i * r * 1.38 + (g.nextDouble() - .5) * 3,
        ));
      }
    }
    for (final (x, y) in all) {
      dot(x + 1.5, y + 3, r, 0x14071c, .35);
    }
    for (final (x, y) in all.reversed) {
      final v = g.nextDouble();
      dot(
        x,
        y,
        r,
        radial(x - r * .34, y - r * .40, r * 1.55, [
          blend(k[2], 0xffffff, .15 + .2 * v),
          blend(k[1], k[2], .25 * v),
          k[0],
        ]),
      );
      // Bloom on the skin, a window of light, and light through the edge.
      path(
        Path()
          ..addArc(Rect.fromCircle(center: p(x, y), radius: r * .80), .5, 1.7),
        blend(k[1], 0xffa884, .55),
        1.5,
        .55,
      );
      oval(x - r * .36, y - r * .42, r * .20, r * .27, 0xffffff, 0, .85);
    }
  }

  void _vine() {
    final r = Random(61);
    mirror(() {
      const w = 'M -50 22 C 40 -10 120 40 200 10 C 230 0 260 -6 290 -20';
      bough(w, 11, 6, dark: 0x4a2c1c, mid: 0x7d5232, hi: 0xd9a968);
      bough(
        'M -40 150 C -10 100 -14 60 10 14',
        9,
        4,
        dark: 0x4a2c1c,
        mid: 0x7d5232,
        hi: 0xd9a968,
      );
      bough(
        'M -30 210 C -6 170 -8 140 -14 110',
        4,
        1.6,
        dark: 0x4a2c1c,
        mid: 0x7d5232,
        hi: 0xd9a968,
      );
    });
    for (int pass = 0; pass < 2; pass++) {
      for (int i = 0; i < 40; i++) {
        final edge = i % 4 == 0;
        final side = r.nextBool() ? 1 : -1;
        final x = edge
            ? 270 + side * (262 + r.nextDouble() * 34)
            : r.nextDouble() * 620 - 40;
        final y = edge
            ? r.nextDouble() * 210
            : 6 + r.nextDouble() * 54 + 34 * pow((x - 270).abs() / 270, 2);
        final deep = pass == 0;
        _vineLeaf(
          x,
          y,
          (deep ? 32 : 25) + r.nextDouble() * 15,
          pi + (r.nextDouble() - .5) * 2.1,
          dark: deep ? 0x2a5a34 : 0x3d7a38,
          mid: deep ? 0x55893e : 0x93bb48,
          hi: deep ? 0xa9bb58 : 0xeeea8c,
        );
      }
    }
    for (final (x, y, f) in const [
      (40.0, 60.0, 1.0),
      (500.0, 70.0, -1.0),
      (150.0, 52.0, -1.0),
    ]) {
      path(
        Path()
          ..moveTo(x, y)
          ..cubicTo(x + 26 * f, y + 14, x + 18 * f, y + 42, x + 4 * f, y + 32)
          ..cubicTo(x - 4 * f, y + 25, x + 8 * f, y + 20, x + 10 * f, y + 27),
        0x9ab04c,
        1.8,
      );
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    const sunX = 300.0;
    final sunY = 556 + down * .8 - 30 * out(life);
    beams(sunX, sunY, 640, 0xfffbe0, .18, seed: 15);
    dot(
      sunX,
      sunY,
      400,
      radial(sunX, sunY, 400, [0xfffbe2, 0xffeeb4, 0xffe39a], [.85, .30, 0]),
    );
    group(() {
      c.translate(0, down * .86);
      layer('hills');
    });
    group(() {
      c.translate(0, down * .92);
      layer('orchard');
    });
    group(() {
      c.translate(0, 790 + down);
      layer('ledge');
      place(270, 4, 1, 0, () => layer('dish'));
      // Leaf shade moving over the wall.
      for (int i = 0; i < 8; i++) {
        final x = 20 + i * 72.0 + 9 * sin(t * .6 + i),
            y = 16 + (i % 3) * 14 + 4 * sin(t * .5 + i * 2);
        oval(x, y, 34, 10, radial(x, y, 34, [0x8a5a34, 0x8a5a34], [.16, 0]));
      }
    });
    // Warm dust in the light.
    final r = Random(70);
    for (int i = 0; i < 20; i++) {
      final x = r.nextDouble() * 540 + 12 * sin(t * .3 + i),
          y =
              330 +
              r.nextDouble() * 440 +
              down * .8 +
              10 * sin(t * .24 + i * 2);
      final v = .5 + .5 * sin(t * .8 + i * 1.7);
      dot(x, y, 5, radial(x, y, 5, [0xffffff, 0xfff3c4], [.6 * v, 0]));
    }
    for (final (i, x, y, z) in const [
      (0, 74.0, 78.0, .92),
      (1, 128.0, 48.0, .70),
      (2, 470.0, 80.0, .94),
      (1, 416.0, 50.0, .72),
      (0, 520.0, 34.0, .66),
      (2, 20.0, 40.0, .66),
    ]) {
      place(x, y, z, .045 * sin(t * .9 + x), () => layer('bunch$i'));
    }
    place(270, -40, 1, .003 * sin(t * .8), () {
      c.translate(-270, 26);
      layer('vine');
    });
  }
}
