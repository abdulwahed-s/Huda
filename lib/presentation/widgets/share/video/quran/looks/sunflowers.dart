import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../quran_page.dart';

/// A field of sunflowers in the last hour of the day.
class SunflowersPage extends QuranPage {
  SunflowersPage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb36536,
          gleam: 0xffe6ad,
          ink: 0x482038,
          accent: 0x982f45,
          sheet: [0xfff6e2, 0xffe4cf, 0xe2a08c],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x47203a,
    lit: 0xb23417,
    glow: 0xfffdf0,
    glowAlpha: .85,
    second: 0x5c3548,
  );
  @override
  (double, double) get room => (72, 566);

  static double _low(double x, double y) =>
      smooth(280, 440, y) * (1 - smooth(580, 634, y));

  @override
  Future<void> prepareWorld() => Future.wait([
    washSky('sky', box(-10, -10, 560, 760), const [
      (0, 0x8fc3c6),
      (.24, 0xbfdacb),
      (.46, 0xf0e8c4),
      (.64, 0xffe0a2),
      (.80, 0xffc074),
      (.92, 0xfb9a62),
      (1, 0xee7f5e),
    ], seed: 66),
    cloudBank(
      'cloud',
      box(-80, 260, 760, 380),
      seed: 21,
      light: 0xfff2cc,
      mid: 0xffc992,
      shade: 0xe58f7c,
      cover: .565,
      size: .0088,
      stretch: 4.4,
      sun: (.1, 1),
      alpha: .85,
      where: _low,
    ),
    mountains(
      'hills',
      box(-10, 590, 560, 130),
      seed: 42,
      top: 650,
      peaks: const [Peak(110, 22, 110), Peak(440, 26, 100)],
      light: 0xf0a870,
      mid: 0xdd8a68,
      shade: 0xc07268,
      haze: 0xffc884,
      rough: 4,
      size: .008,
      sun: 1,
      hazeFrom: 4,
      hazeTo: 46,
    ),
    bake('field', box(-10, 640, 560, 330), _field, 2),
    for (int i = 0; i < 3; i++)
      bake('head$i', box(-80, -80, 160, 160), () => _head(i + 1), 4.2),
    bake('leaf', box(-34, -72, 70, 86), _leaf, 5),
  ]);

  /// Rows run to the hills. Each head is a stroke of gold far away, and a
  /// flower near us.
  void _field() {
    final r = Random(7);
    rect(
      -10,
      664,
      560,
      310,
      grad(0, 664, 0, 900, [0xc99a42, 0x7d8a3c, 0x33542f]),
    );
    for (int j = 0; j < 30; j++) {
      final f = j / 29, y = 668 + 216 * pow(f, 1.9).toDouble();
      final z = .10 + 1.25 * pow(f, 1.7).toDouble(), gap = 15 * z + 2.6;
      for (
        double x = -14 - r.nextDouble() * gap;
        x < 560;
        x += gap * (.75 + r.nextDouble() * .6)
      ) {
        final yy =
            y +
            (r.nextDouble() - .5) * 7 * z -
            6 * sin(x * .010 + j * .3) * (1 - f);
        final k = blend(0xffb93a, 0xffe684, r.nextDouble());
        if (z < .32) {
          oval(x, yy + 2.4 * z, 5 * z + 1, 2 * z + 1, 0x5d6d34, 0, .7);
          oval(x, yy, 5.4 * z + .8, 3.6 * z + .6, blend(k, 0xf6a04c, .25));
          dot(x, yy + .3, 1.6 * z + .3, 0x6b3222, .85);
          continue;
        }
        place(x, yy, z, (r.nextDouble() - .5) * .5, () {
          for (int i = 0; i < 3; i++) {
            blade(
              (i - 1) * 6.0,
              12,
              24,
              (i - 1) * 1.1 + (r.nextDouble() - .5),
              dark: 0x2c5230,
              hi: 0x9aa84a,
              wide: 1.5,
            );
          }
          c.scale(1, .82);
          for (int i = 0; i < 17; i++) {
            place(
              0,
              0,
              1,
              tau * i / 17 + r.nextDouble() * .1,
              () => path(
                'M -2 -4 C -5 -9 -3 -13 0 -17 C 3 -13 5 -9 2 -4 Z',
                i.isEven ? k : blend(k, 0xd8761f, .35),
              ),
            );
          }
          dot(
            0,
            0,
            6.6,
            radial(-1.4, -1.6, 7.4, [0x9a4a22, 0x5a261c, 0x3a1616]),
          );
          for (int i = 0; i < 12; i++) {
            final a = i * 2.4, l = 1.7 * sqrt(i.toDouble());
            dot(cos(a) * l, sin(a) * l, .8, 0xd98a34, .8);
          }
        });
      }
      if (j >= 16) continue;
      rect(
        -10,
        y - 8,
        560,
        16,
        grad(
          0,
          y - 8,
          0,
          y + 8,
          [0xffc878, 0xffc878, 0xffc878],
          null,
          [0, .16 * (1 - j / 16), 0],
        ),
      );
    }
    rect(
      -10,
      850,
      560,
      120,
      grad(0, 850, 0, 970, [0x2a3f28, 0x1f2f24], null, [0, .72]),
    );
  }

  /// Two uneven whorls of folded rays around a spiral of disc florets.
  void _head(int variant) {
    final r = Random(509 + variant);
    for (int j = 0; j < 2; j++) {
      for (int k = 0; k < 27; k++) {
        final a = tau * (k + j * .5) / 27 + rand(r, -.037, .037);
        place(0, 0, rand(r, .86, 1.14), a, () {
          outline(
            'M -2 -21 C -9 -34 -10 -43 -6 -51 Q -1 -58 -2 -67 C 12 -55 10 -44 7 -36 Q 4 -28 -2 -21',
            grad(
              -5,
              -29,
              3,
              -65,
              j == 0
                  ? [0x94312a, 0xe3630a, 0xffb21c]
                  : [0x9e3115, 0xf68a0d, 0xffd638, 0xffefa2],
            ),
            0x96391f,
            .72,
          );
          path(
            'M -2 -65 Q 0 -54 -6 -48 Q -10 -40 -1 -25 Q -6 -43 -2 -49 Q 0 -55 -2 -65',
            0xffea72,
            0,
            .85,
          );
          path(
            'M 0 -32 Q 6 -49 0 -58 M 3 -35 Q 8 -46 5 -51',
            0xc04d12,
            .62,
            .75,
          );
        }, rand(r, .89, 1.095) * (j == 0 ? 1 : .94));
      }
    }
    dot(0, 0, 31, radial(-5, -8, 39, [0x7c3123, 0x481728, 0x381623, 0xb14515]));
    for (int j = 0; j < 524; j++) {
      final a = 2.39996323 * j, l = sqrt(j) * 1.34;
      final x = l * cos(a), y = l * sin(a);
      dot(x, y, 1.13, 0x321732);
      dot(
        x - .21,
        y - .55,
        rand(r, .44, 1.02),
        blend(0x9f4420, 0xffca2f, clamp((l - 18) / 13)),
        rand(r, .49, 1),
      );
    }
    for (int j = 0; j < 86; j++) {
      final a = j * tau / 86;
      dot(31.5 * cos(a), 31.5 * sin(a), rand(r, .41, 1.4), 0xffc52e);
    }
  }

  void _leaf() {
    outline(
      'M 0 0 C -13 2 -34 -16 -15 -36 L -17 -40 L -12 -42 Q -5 -50 -4 -64 Q 27 -45 21 -26 L 24 -23 L 21 -21 C 22 -3 11 6 0 0',
      grad(-24, -14, 14, -38, [0x212737, 0x13514b, 0x508451, 0xc9af41]),
      0x342336,
      1,
    );
    path('M 0 2 Q 3 -40 -4 -64 Q 8 -43 0 2', 0xffdb76);
    for (int k = 0; k < 4; k++) {
      final y = -5.0 - k * 11;
      path(
        Path()
          ..moveTo(1, y)
          ..quadraticBezierTo(13, y - 3, 18 - k * 3.0, y - 13)
          ..moveTo(1, y - 2)
          ..quadraticBezierTo(-10, y - 7, -16.0 + k * 2, y - 15),
        0xf8cb72,
        .76,
        .73,
      );
    }
    path(
      'M -4 -64 Q 25 -45 21 -26 L 24 -23 L 21 -21 Q 20 -7 16 -6',
      0xffd177,
      1,
    );
  }

  /// Where it stands, its root, its height, the size of its head, its lean,
  /// and which head it has.
  static const _plants = [
    (-6.0, 1000.0, 236.0, .92, .03, 0),
    (548.0, 1000.0, 250.0, .96, -.03, 1),
    (186.0, 1010.0, 166.0, .80, -.05, 2),
    (366.0, 1012.0, 178.0, .84, .05, 0),
    (92.0, 1020.0, 214.0, 1.22, -.04, 1),
    (456.0, 1020.0, 204.0, 1.26, .03, 2),
    (276.0, 1030.0, 150.0, 1.34, .01, 1),
  ];

  @override
  void paintWorld() {
    layer('sky');
    final sunY = 566 + 46 * out(life);
    beams(300, sunY, 640, 0xfff3c4, .15, seed: 19);
    sunOrb(300, sunY, 38, core: 0xfffce2, halo: 0xffdf8c);
    group(() {
      c.translate(14 - glide(1.4, 120), 0);
      layer('cloud');
    });
    farBirds(120 + t * 4.4, under(580), k: 0x7a4450, count: 4, z: .8, a: .75);
    layer('hills');
    layer('field');
    dot(300, 660, 360, radial(300, 660, 360, [0xffdf98, 0xffc070], [.42, 0]));
    for (final (i, (x, y, h, z, lean, head)) in _plants.indexed) {
      final sway = .022 * sin(t * .85 + i * 1.3) + .008 * sin(t * 1.7 + i);
      place(x, y, 1, lean + sway, () {
        final stalk = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-12, -h * .5, 0, -h);
        path(stalk, 0x1f3a2a, z * 13);
        path(stalk, 0x5d8f45, z * 10);
        path(stalk.shift(p(-2.4 * z, 0)), 0xe2cf74, z * 2, .8);
        for (int k = 0; k < 5; k++) {
          final f = .10 + k * .17, side = k.isEven ? 1.0 : -1.0;
          place(
            -24 * f * (1 - f),
            -h * f,
            z * (1.75 - k * .16),
            side * (.98 + .1 * sin(t * 1.1 + k + i)),
            () => layer('leaf'),
          );
        }
        place(0, -h, z, .06 * sin(t * .9 + i * 2), () {
          dot(3, 9, 62, radial(3, 9, 62, [0x2a1a18, 0x2a1a18], [.42, 0]));
          layer('head$head');
        });
      });
    }
    // Pollen in the light.
    final r = Random(11);
    for (int i = 0; i < 34; i++) {
      final x =
          (r.nextDouble() * 600 + t * (3 + 4 * r.nextDouble())) % 600 - 30;
      final y = 610 + r.nextDouble() * 330 + 8 * sin(t * .6 + i);
      final v = .45 + .45 * sin(t * 1.1 + i * 1.9);
      dot(x, y, 4.4, radial(x, y, 4.4, [0xfffbe0, 0xffe9a0], [.75 * v, 0]));
    }
  }
}
