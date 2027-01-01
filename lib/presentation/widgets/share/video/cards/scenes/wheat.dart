import 'dart:math' hide e;
import 'dart:typed_data';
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

/// Success and thanks: a field of ripe wheat at the end of the day. The wind
/// goes through it in long waves of light.
class WheatPage extends CardPage {
  WheatPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa86a24,
          gleam: 0xffecb4,
          ink: 0x40220f,
          accent: 0x9a3a14,
          sheet: [0xfdf3d8, 0xf6d9a2, 0xd99a52],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x3c200e,
    lit: 0xa82f10,
    glow: 0xfffdf0,
    glowAlpha: .85,
    second: 0x573620,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x3e210f, second: 0x5a3922, accent: 0x99360f);
  @override
  (double, double) get coverRoom => (56, 440);
  @override
  (double, double) get ayahRoom => (48, 640);
  @override
  (double, double) get letterRoom => (44, 640);
  @override
  double get coverSize => 112;

  @override
  FilmNature get nature => around(NatureSound.evening);

  double get _down => mix(mix(0, 172, rise), 168, back);
  static const _edge = 668.0;

  static double _streaks(double x, double y) =>
      smooth(60, 260, y) * (1 - smooth(560, 650, y));

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -190, 560, 990), const [
        (0, 0xb9d3d2),
        (.22, 0xd9dfc6),
        (.42, 0xf5e6bd),
        (.6, 0xffdf9f),
        (.74, 0xffc97c),
        (.86, 0xfcab62),
        (1, 0xee8f56), //
      ], seed: 71),
      cloudBank(
        'streaks',
        box(-120, 40, 800, 620),
        seed: 23,
        light: 0xfffbe9,
        mid: 0xffe6b8,
        shade: 0xf0b98a,
        cover: .565,
        size: .0095,
        stretch: 6,
        soft: .07,
        sun: (.3, .9),
        alpha: .75,
        where: _streaks,
      ),
      mountains(
        'far',
        box(-10, 580, 560, 200),
        seed: 52,
        top: 662,
        peaks: const [
          Peak(110, 52, 100),
          Peak(440, 38, 130),
          Peak(250, 18, 70),
        ],
        light: 0xf6cf92,
        mid: 0xd9a676,
        shade: 0xa67c74,
        haze: 0xffd596,
        rough: 8,
        size: .013,
        sun: 1,
        hazeFrom: 14,
        hazeTo: 84,
      ),
      bake('field', box(-10, 640, 560, 470), _field, 2),
      bake('ears', box(0, 0, 40.0 * _kinds, 150), _ears, 3),
      bake('oak', box(20, 540, 170, 160), _oak, 2.2),
    ]);
  }

  static double _hill(double x) =>
      _edge + 9 * sin(x * .010 + 2.2) + 4 * sin(x * .027);

  void _oak() {
    shade(104, 676, 120, 14, .35, 5, 0x5a2c10);
    roundTree(
      102,
      674,
      118,
      dark: 0x5e5a2a,
      mid: 0x9a8a3a,
      hi: 0xf0cf72,
      seed: 6,
      wide: 1.18,
      side: 1,
    );
  }

  /// The far part of the field, too small for single ears.
  void _field() {
    meadow(
      _hill,
      [0xffdf92, 0xf0b757, 0xc9822f, 0x9a5a20],
      8,
      deep: 300,
      hi: 0xfff0b4,
      lo: 0xa8641e,
      strokes: 1700,
      z: .9,
      rim: .8,
    );
    final r = Random(4);
    for (int j = 0; j < 7; j++) {
      final y0 = 8.0 + j * j * 1.5 + j * 5;
      grass(
        -10,
        550,
        (x) => _hill(x) + y0 + 8,
        420,
        60 + j,
        const [0xf9d27c, 0xe3a645, 0xffe9a8, 0xc98a34],
        tall: 9 + j * 2.6,
        lean: .25,
        w: 1.1 + j * .12,
      );
    }
    for (int i = 0; i < 26; i++) {
      final x = r.nextDouble() * 540, y = _hill(x) + 6 + r.nextDouble() * 34;
      dot(x, y, 1.1 + r.nextDouble() * 1.1, 0xd23c22, .85);
    }
  }

  static const _kinds = 6;

  /// Six stalks: ears of wheat, one still a little green, and a poppy.
  void _ears() {
    for (int i = 0; i < _kinds; i++) {
      final x = 20.0 + i * 40, r = Random(20 + i);
      if (i == _kinds - 1) {
        path('M $x 150 Q ${x + 3} 90 $x 34', 0x8a8a3c, 2);
        place(
          x,
          30,
          1,
          -.1,
          () => blossom(
            0,
            0,
            15,
            .4,
            turn: .8,
            k: const [0x8e1a14, 0xe0402a, 0xff8a5c],
            heart: 0x2c1018,
          ),
        );
        continue;
      }
      final bend = (r.nextDouble() - .5) * 7, green = i == 3 ? .22 : 0.0;
      int k(int v) => blend(v, 0x9aa848, green);
      path(
        'M $x 150 Q ${x - bend * .4} 100 ${x + bend * .5} 54',
        grad(0, 54, 0, 150, [k(0xf0c469), k(0xb87a2c)]),
        2.3,
      );
      path(
        'M $x 150 Q ${x - bend * .4 - .6} 100 ${x + bend * .5 - .6} 54',
        k(0xfff0b8),
        .7,
        .8,
      );
      // A long dry leaf.
      final s = i.isEven ? 1.0 : -1.0;
      path(
        'M ${x - bend * .1} 116 Q ${x + s * 9} 92 ${x + s * 15} 104 Q ${x + s * 8} 98 ${x - bend * .1} 122 Z',
        k(0xd9a04a),
      );
      // The ear: pairs of grains with long hairs.
      for (int j = 0; j < 9; j++) {
        final y = 58 - j * 5.0,
            xx = x + bend * (.5 + j * .035),
            w = j < 8 ? 1.0 : .7;
        for (final side in const [-1.0, 1.0]) {
          path(
            'M $xx $y Q ${xx + side * 6} ${y - 12} ${xx + side * (9 - j * .3)} ${y - 26}',
            k(0xffe7a4),
            .6,
            .85,
          );
          place(xx + side * 2.2, y, w, side * .42, () {
            path(
              'M 0 2 C -3.6 -1 -3.2 -7 0 -10 C 3.2 -7 3.6 -1 0 2 Z',
              grad(
                -3,
                0,
                3,
                0,
                side < 0
                    ? [k(0xc98630), k(0xf2bf5c)]
                    : [k(0xffe49a), k(0xe0a544)],
              ),
            );
            path('M .5 1 C 1.8 -2 1.6 -6 .3 -8.6', k(0xfff6cc), .7, .7);
          });
        }
      }
      path('M ${x + bend * .8} 14 L ${x + bend * .85} 1', k(0xffe7a4), .7);
    }
  }

  /// How far the wind bends the wheat at a place: long waves that travel.
  double _gust(double x, double z) {
    final a = x * .0072 - z * .55 - t * 1.05, b = x * .019 + z * .8 - t * 1.9;
    return .62 * sin(a) + .24 * sin(b) + .14 * sin(a * 2.3 + b);
  }

  void _rows() {
    final sheet = layers['ears']!, k = sheet.height / 150, cell = 40 * k;
    for (int j = 0; j < 9; j++) {
      final f = j / 8,
          z = mix(.30, 1.34, pow(f, 1.25).toDouble()),
          base = 742 + pow(f, 1.22).toDouble() * 300;
      final n = (mix(116, 44, f)).round(), r = Random(90 + j);
      final at = Float32List(n * 4),
          from = Float32List(n * 4),
          ink = Int32List(n);
      for (int i = 0; i < n; i++) {
        final x = -24 + 588 * (i + r.nextDouble()) / n,
            y = base + (r.nextDouble() - .5) * 26 * z + 8 * sin(x * .011 + j);
        final g = _gust(x, 1 - f), size = z * (.86 + r.nextDouble() * .3);
        final bend =
            .10 + .17 * g + (r.nextDouble() - .5) * .10 + .02 * sin(t * 4 + i);
        final kind = r.nextInt(23) == 0 && j > 1
            ? _kinds - 1
            : r.nextInt(_kinds - 1);
        final cs = cos(bend) * size / k,
            sn = sin(bend) * size / k,
            ax = cell / 2,
            ay = 148 * k;
        at[i * 4] = cs;
        at[i * 4 + 1] = sn;
        at[i * 4 + 2] = x - cs * ax + sn * ay;
        at[i * 4 + 3] = y - sn * ax - cs * ay;
        from[i * 4] = kind * cell;
        from[i * 4 + 1] = 0;
        from[i * 4 + 2] = (kind + 1) * cell;
        from[i * 4 + 3] = sheet.height.toDouble();
        // Where the wind lies on the wheat it shows its light side.
        final v = clamp(.80 + .20 * g + .06 * f);
        ink[i] =
            0xff000000 |
            (255 * clamp(v + .05)).round() << 16 |
            (255 * v).round() << 8 |
            (255 * clamp(v - .05)).round();
      }
      c.drawRawAtlas(
        sheet,
        at,
        from,
        ink,
        BlendMode.modulate,
        null,
        Paint()..filterQuality = FilterQuality.low,
      );
      // Air between the rows.
      if (j < 6) {
        final h = 60.0 * z + 14;
        rect(
          -10,
          base - h,
          560,
          h,
          grad(
            0,
            base - h,
            0,
            base,
            [0xffd98c, 0xffc56e],
            null,
            [0, .20 - j * .03],
          ),
        );
      }
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    const sunX = 372.0;
    final sunY = 588 + 52 * life + down * .92;
    beams(sunX, sunY, 700, 0xfff2c4, .17, seed: 9);
    sunOrb(sunX, sunY, 36, core: 0xfffbe2, halo: 0xffd27a, glow: 1);
    group(() {
      c.translate(-t * 1.9, down * .58);
      layer('streaks');
    });
    farBirds(
      120 + t * 4,
      520 + down * .6 + under(600),
      k: 0x7a4a34,
      count: 5,
      z: .7,
      a: .75,
      away: away,
    );
    group(() {
      c.translate(0, down * .9);
      layer('far');
    });
    group(() {
      c.translate(0, down);
      layer('field');
      // The same wind over the far field: bands of light that travel with it.
      for (int j = 0; j < 9; j++) {
        final f = j / 8, y = _edge + 12 + f * 62;
        for (int i = 0; i < 15; i++) {
          final x = i * 40.0 - 10, g = _gust(x, 2.4 - f * 1.3);
          if (g.abs() < .15) continue;
          oval(
            x,
            y,
            40,
            5 + 6 * f,
            radial(
              x,
              y,
              40,
              [g > 0 ? 0xfff3c0 : 0x9a5a1e, g > 0 ? 0xfff3c0 : 0x9a5a1e],
              [.30 * g.abs(), 0],
            ),
          );
        }
      }
      swayed('oak', 676, .006 * sin(t * 1.1) + .006);
      _rows();
      rect(
        -10,
        640,
        560,
        330,
        radial(sunX, sunY - down, 330, [0xffe39a, 0xffc46a], [.30, 0]),
      );
    });
  }
}
